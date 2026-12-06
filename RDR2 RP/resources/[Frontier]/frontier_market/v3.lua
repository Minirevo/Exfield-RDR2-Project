-- Persistent due-time scheduler. One FXServer per schema; all monetary and
-- physical settlements remain in existing idempotent journals.
MarketV3={}
local C,R=MarketConfig,MarketV3Rules
local Q,S,U,V=MySQL.query.await,MySQL.single.await,MySQL.update.await,MySQL.scalar.await
local B=exports.frontier_business
local configured,initialized=false,false
local nextPass=0
local stats={tasks=0,auctions=0,counterRounds=0,counterbids=0,failed=0,lastMs=0,queueDue=0}
local function need(v,msg)if v==nil or v==false then error(msg or 'Economy V3 unavailable',0) end;return v end
local function code(rows)return rows and rows[1] and rows[1][1] and rows[1][1].code end
local function sorted(t)local out={};for id in pairs(t) do out[#out+1]=id end;table.sort(out);return out end
function MarketV3.configure()
 if configured then return end
 local ok,recipes=exports.frontier_production:MarketCommodityRecipes();need(ok,recipes)
 for _,r in ipairs(MarketCatalogV3.recipes) do
  local id,reg,rid,output,name=table.unpack(r)
  local rec=need(recipes[rid],'Missing station recipe '..rid)
  assert(rec.output==output and C.products[output],'Invalid production profile '..id)
  local p={recipe='v3_'..rid,output=output,target=180,reserve=20,lines=2,maxBatches=12,inputs={}}
  local cost=0
  for item,n in pairs(rec.inputs) do
   local d=need(C.products[item],'Missing recipe input '..item)
   local base=C.harbour.items[item].ask
   p.inputs[item]={seed=8,target=120,minimum=60,wholesale=math.ceil(base*1.10),minOrder=12,maxOpenOrders=2}
   cost=cost+n*p.inputs[item].wholesale
  end
  C.supply.producers[id]=p
  C.merchants[id]={name=C.regions[reg].name..' '..name,region=reg,kind='production',products={output},inputs=sorted(rec.inputs)}
  C.wholesaleManufacturers[id]={point=C.v3.points[reg],ask=math.ceil(cost/rec.quantity*1.30)+2}
  C.depotPoints[id]=C.v3.points[reg]
 end
 configured=true
end
local function schedule(tx,kind,id,period,offset)
 tx[#tx+1]={query=[[INSERT IGNORE INTO frontier_market_v3_tasks(task_key,kind,subject,due_at,interval_seconds)
 VALUES(?,?,?,?,?)]],values={kind..':'..id,kind,id,R.nextDue(os.time(),period,offset%period),period}}
end
function MarketV3.initialize()
 if initialized then return end
 local tx={{query='DELETE FROM frontier_market_v3_suppliers',values={}}}
 local function supply(id,item,price,reserve,chance)
  tx[#tx+1]={query='INSERT INTO frontier_market_v3_suppliers(item_id,merchant,cost_minor,reserve_qty,chance_pct) VALUES(?,?,?,?,?)',
   values={item,id,math.max(1,math.floor(price)),reserve or 0,chance}}
 end
 local i=0
 for id,p in pairs(C.primary) do
  for item,d in pairs(p.items) do supply(id,item,d.ask*.80,0,90) end
  i=i+1;schedule(tx,'source',id,C.v3.sourceSeconds,i*13)
 end
 for item,d in pairs(C.harbour.items) do supply(C.harbour.id,item,d.ask*.90,0,65) end
 schedule(tx,'source',C.harbour.id,C.v3.sourceSeconds,3)
 for id,p in pairs(C.supply.producers) do
  local ok,r=exports.frontier_production:MarketRecipe(p.recipe);need(ok,r)
  local cost=0;for item,n in pairs(r.inputs) do cost=cost+n*p.inputs[item].wholesale end
  supply(id,p.output,math.ceil(cost/r.quantity)+1,p.reserve,92)
  i=i+1;schedule(tx,'production',id,C.v3.productionSeconds,i*17)
 end
 for site in pairs(C.pilot) do i=i+1;schedule(tx,'restock',site,C.v3.reviewSeconds,i*19) end
 for reg in pairs(C.regions) do i=i+1;schedule(tx,'demand',reg,C.v3.demandSeconds,i*23) end
 schedule(tx,'prices','all',3600,0)
 need(MySQL.transaction.await(tx),'Scheduler setup failed')
 initialized=true
end
local function auctions()
 local started=GetGameTimer()
 local scan=FrontierState and FrontierState.scan or Q
 local rows=need(scan([[SELECT request_id,stage,award_id,winner,IF(close_at<=UTC_TIMESTAMP(),1,0) AS closing FROM frontier_market_auctions
 WHERE (stage IN ('prepare','award') OR (stage='open' AND close_at<=UTC_TIMESTAMP())) AND due_at<=UTC_TIMESTAMP() ORDER BY due_at,request_id LIMIT ?]],{C.v3.auctionBatch},60),'Auction queue unavailable')
 for _,r in ipairs(rows) do
  local ok,e=pcall(function()
   if r.stage=='award' then
    local j=S('SELECT state FROM frontier_market_commercial_contracts WHERE id=?',{r.award_id})
    if j and j.state=='failed' then
     need(MySQL.transaction.await({
      {query='DELETE FROM frontier_market_bids WHERE request_id=? AND seller=?',values={r.request_id,r.winner}},
      {query="UPDATE frontier_market_auctions SET stage='open',due_at=UTC_TIMESTAMP(),award_id=NULL,winner=NULL,winning_price=NULL WHERE request_id=? AND stage='award' AND award_id=?",values={r.request_id,r.award_id}}
     }),'Award retry failed')
    elseif j and (j.state=='active' or j.state=='done') then
     U("UPDATE frontier_market_auctions SET stage='closed' WHERE request_id=? AND stage='award' AND award_id=?",{r.request_id,r.award_id})
    else
     U("UPDATE frontier_market_auctions SET due_at=DATE_ADD(UTC_TIMESTAMP(),INTERVAL 30 SECOND) WHERE request_id=? AND stage='award'",{r.request_id})
    end
   else
    local rivalry=r.stage=='open' and tonumber(r.closing)==0
    local proc=r.stage=='prepare' and 'CALL frontier_auction_prepare(?)' or (rivalry and 'CALL frontier_auction_rivalry(?)' or 'CALL frontier_auction_close(?)')
    local rows=Q(proc,{r.request_id})
    local v=code(rows)
    need(v=='ok' or v=='retry' or v=='unavailable','Auction procedure failed')
    if rivalry and v=='ok' then
     stats.counterRounds=stats.counterRounds+1
     stats.counterbids=stats.counterbids+(tonumber(rows[1][1].counterbids) or 0)
    end
   end
   stats.auctions=stats.auctions+1
  end)
  if not ok then
   stats.failed=stats.failed+1
   U("UPDATE frontier_market_auctions SET due_at=DATE_ADD(UTC_TIMESTAMP(),INTERVAL 30 SECOND) WHERE request_id=? AND stage<>'closed'",{r.request_id})
   print('[frontier_market/v3] auction '..r.request_id..': '..tostring(e))
  end
  if GetGameTimer()-started>=(C.v3.passBudgetMs or 500) then break end
  Wait(0)
 end
end
local function regionOf(p)
 local best,reg=math.huge,nil
 for id,a in pairs(C.v3.points) do local d=(p.x-a.x)^2+(p.y-a.y)^2;if d<best then best=d;reg=id end end
 return reg
end
local cache,cacheUntil=nil,0
local function counters()
 if cache and os.time()<cacheUntil then return cache end
 -- Inventory and specialty keys are ascii_bin; business IDs and SHA2 output
 -- inherit database/connection collations. Normalize the lookup expressions,
 -- not the indexed stock or active_asset columns.
 local rows=need(Q([[SELECT f.id AS fixture,f.owner_id AS company,p.item_id,p.price,SUM(s.quantity) AS stock,COALESCE(MAX(rep.rating),50) AS reputation
 FROM fb_prices p JOIN fb_fixtures f ON f.id=p.fixture_id AND f.kind='counter' AND f.owner_type='company'
 JOIN fb_companies b ON b.id=f.owner_id AND b.status='active'
 JOIN frontier_inventory_slots s ON s.container_id=CONVERT(CONCAT('s_business_',f.id) USING ascii) COLLATE ascii_bin AND s.item_id=CONVERT(p.item_id USING ascii) COLLATE ascii_bin AND s.instance_id IS NULL
 JOIN frontier_inventory_items i ON i.id=s.item_id AND i.max_stack>1
 LEFT JOIN (SELECT company,GREATEST(0,LEAST(100,50+SUM(delta))) AS rating FROM frontier_market_commercial_contracts WHERE state='done' GROUP BY company) rep ON rep.company=CONVERT(f.owner_id USING ascii) COLLATE ascii_bin
 WHERE p.price>0 AND COALESCE(JSON_UNQUOTE(JSON_EXTRACT(s.metadata,'$.medical_department')),'false')<>'true'
 AND NOT EXISTS(SELECT 1 FROM frontier_market_specialty m WHERE m.active_asset=CONVERT(SHA2(CONCAT(f.id,':',p.item_id),256) USING ascii) COLLATE ascii_bin)
 GROUP BY f.id,f.owner_id,p.item_id,p.price]],{}),'Counter catalogue unavailable')
 local out,owners,agri={}, {},{}
 for _,o in ipairs(rows) do
  local p=C.products[o.item_id]
  if p then
   if owners[o.fixture]==nil then owners[o.fixture]=B:MarketSpecialtySeller(o.company,'commodity',o.fixture) or false end
   local info=owners[o.fixture]
   if info and o.item_id:match('^farm_') and agri[o.company]==nil then agri[o.company]=B:VerifyLicense('company',o.company,'agriculture') or B:VerifyLicense('company',o.company,'commerce') end
   if info and (not o.item_id:match('^farm_') or agri[o.company]) then
    local reg=regionOf(info);local price=tonumber(o.price);local h=C.harbour.items[o.item_id]
    if reg and price<=math.ceil(math.max(p.base,h and h.ask*1.6 or 0)*1.5) then
     out[reg]=out[reg] or {};out[reg][o.item_id]=out[reg][o.item_id] or {}
     table.insert(out[reg][o.item_id],{id=o.fixture..':'..o.item_id,fixture=o.fixture,company=o.company,bank=info.bank,stock=tonumber(o.stock),price=price,maxBatch=100,kind='counter',reputation=tonumber(o.reputation) or 50})
    end
   end
  end
 end
 cache=out;cacheUntil=os.time()+60;return out
end
local function population(reg,cycle,due)
 if S('SELECT region FROM frontier_market_v3_demand WHERE cycle_key=? AND region=?',{cycle,reg}) then return end
 local wallet=S([[SELECT id,balance_minor FROM frontier_economy_accounts WHERE owner_type='market_population' AND owner_id=? AND currency='USD' AND account_type='bank']],{reg})
 if not wallet then error('Regional wallet not ready') end
 local pending=tonumber(V([[SELECT (SELECT COALESCE(SUM(amount),0) FROM frontier_market_retail WHERE payer_account=? AND state='pay')+
 (SELECT COALESCE(SUM(amount),0) FROM frontier_market_specialty WHERE buyer_bank=? AND state='pay')]],{wallet.id,wallet.id})) or 0
 local budget=math.max(0,tonumber(wallet.balance_minor)-pending)
 local offers={}
 for item,rows in pairs(counters()[reg] or {}) do
  offers[item]={};for _,o in ipairs(rows) do offers[item][#offers[item]+1]=o end
 end
 local stockRows=need(Q([[SELECT m.id AS merchant,q.item_id,q.quantity-q.reserved AS stock,a.id AS bank
 FROM frontier_market_merchants m JOIN frontier_stock_quantities q ON q.container_id=CONVERT(CONCAT('mkt_',m.id) USING ascii) COLLATE ascii_bin
 JOIN frontier_economy_accounts a ON a.owner_type='market_merchant' AND a.owner_id=m.id AND a.currency='USD' AND a.account_type='bank'
 WHERE m.region_id=? AND m.kind='retail' AND m.enabled=1 AND q.quantity>q.reserved]],{reg}),'Retail stock index unavailable')
 local siteByMerchant={};for site,p in pairs(C.pilot) do siteByMerchant[p.merchant]=site end
 for _,o in ipairs(stockRows) do
  local site=siteByMerchant[o.merchant];local price=site and MarketRetail.price(site,o.item_id)
  if price then
   offers[o.item_id]=offers[o.item_id] or {}
   table.insert(offers[o.item_id],{id=o.merchant,merchant=o.merchant,site=site,bank=o.bank,price=price,stock=tonumber(o.stock),kind='npc',maxBatch=100,reputation=50})
  end
 end
 local tx={{query='INSERT INTO frontier_market_v3_demand(cycle_key,region) VALUES(?,?)',values={cycle,reg}}}
 local baskets={}
 local keys=sorted(offers);local epoch=math.floor(due/900)
 for i=1,#keys do
  local item=keys[(i-1+epoch)%#keys+1];local p=C.products[item]
  local rate=p.demand
  local events=GetResourceState('frontier_events')=='started' and GlobalState.frontierEventMarket or {}
  local effects=events[item];local multiplier=1
  if effects then
   if effects.expires then effects={effects}end
   for _,e in ipairs(effects)do if e.region==reg and tonumber(e.expires or 0)>os.time()then multiplier=multiplier*(tonumber(e.demand) or 1)end end
  end
  rate=rate*math.max(.4,math.min(2,multiplier))
  if p.category=='industrial' then rate=rate*.20 elseif p.category=='durable' then rate=rate*.12 end
  local factor=MarketRetailRules.demandProfile('n:'..epoch,reg,1,C.demandPattern)
  local stride=p.category=='industrial' and 4 or p.category=='durable' and 24 or 1
  local demand=epoch%stride==0 and R.demand(C.regions[reg].population,rate,factor,900*stride,math.floor(epoch/stride)%(96/stride)) or 0
  local allocation,_,remaining=R.allocate(offers[item],demand,budget,epoch+i);budget=remaining
  for _,line in ipairs(allocation) do
   local o,n=line.offer,line.quantity;local amount=n*o.price
   if o.kind=='npc' then
    local basket=baskets[o.site] or {merchant=o.merchant,bank=o.bank,lines={}}
    baskets[o.site]=basket
    basket.lines[#basket.lines+1]={id=item,quantity=n,unitMinor=o.price}
   else
    tx[#tx+1]={query=[[INSERT IGNORE INTO frontier_market_specialty(id,company,seller_bank,region,category,asset_id,item_id,fixture_id,asset_snapshot,quantity,amount,buyer_bank,profile,mode,state,matched_at)
     VALUES(LOWER(UUID()),?,?,?,'commodity',SHA2(?,256),?,?,'{}',?,?,?,'regional customer batch','counter','pay',UTC_TIMESTAMP())]],
     values={o.company,o.bank,reg,o.id,item,o.fixture,n,amount,wallet.id}}
   end
  end
 end
 for _,site in ipairs(sorted(baskets)) do
  local b=baskets[site]
  for start=1,#b.lines,20 do
   local lines,amount={},0
   for j=start,math.min(start+19,#b.lines) do local l=b.lines[j];lines[#lines+1]=l;amount=amount+l.quantity*l.unitMinor end
   tx[#tx+1]={query=[[INSERT INTO frontier_market_retail(id,cycle_key,site,merchant,payer_type,payer_id,payer_account,merchant_account,amount,`lines`)
    VALUES(LOWER(UUID()),?,?,?,'market_population',?,?,?,?,?)]],values={cycle..':'..site..':'..start,site,b.merchant,reg,wallet.id,b.bank,amount,json.encode(lines)}}
  end
 end
 need(MySQL.transaction.await(tx),'Regional purchase batch failed')
end
local function task(r)
 local due=tonumber(r.due_at);local cycle='v3:'..due
 if r.kind=='source' then MarketExchange.planSource(r.subject,cycle)
 elseif r.kind=='production' then MarketSupply.plan(r.subject,cycle)
 elseif r.kind=='restock' then MarketRetail.reviewSite(r.subject,cycle)
 elseif r.kind=='demand' then population(r.subject,cycle,due)
 elseif r.kind=='prices' then MarketRetail.refreshPrices('n:'..math.floor(due/900)) end
 -- No offline catch-up. Stable original due key survives a failed acknowledgement.
 local period=tonumber(r.interval_seconds);local nextDue=R.nextDue(os.time(),period,due%period)
 need(U('UPDATE frontier_market_v3_tasks SET due_at=?,next_attempt=0 WHERE task_key=? AND due_at=?',{nextDue,r.task_key,due})~=nil,'Scheduler acknowledgement failed')
end
function MarketV3.step()
 if os.time()<nextPass then return end
 local started=GetGameTimer()
 local ok,e=pcall(function()
  MarketV3.initialize()
  auctions()
  local rows=need(Q('SELECT * FROM frontier_market_v3_tasks WHERE due_at<=? AND next_attempt<=? ORDER BY due_at,task_key LIMIT ?',{os.time(),os.time(),C.v3.taskBatch}),'Task queue unavailable')
  stats.queueDue=#rows;stats.oldestDueLag=#rows>0 and math.max(0,os.time()-tonumber(rows[1].due_at)) or 0
  for _,r in ipairs(rows) do
   local done,why=pcall(task,r)
   if done then stats.tasks=stats.tasks+1 else
    stats.failed=stats.failed+1
    -- Retain the original cycle for replay; stop this pass to avoid repeated
    -- execution under a database outage.
    U('UPDATE frontier_market_v3_tasks SET next_attempt=? WHERE task_key=? AND due_at=?',{os.time()+60,r.task_key,r.due_at})
    print('[frontier_market/v3] '..r.task_key..': '..tostring(why))
   end
   if GetGameTimer()-started>=(C.v3.passBudgetMs or 500) then break end
   Wait(0)
  end
 end)
 stats.lastMs=GetGameTimer()-started
 -- Delay begins after work completes; never immediately repeat an overdue pass.
 local pause=C.v3.passSeconds or 3
 if stats.lastMs>2000 then pause=math.max(pause,15) end
 if not ok then stats.failed=stats.failed+1;print('[frontier_market/v3] '..tostring(e));pause=math.max(pause,30) end
 nextPass=os.time()+pause
 stats.cooldownSeconds=pause
end
local nextDrain=0
function MarketV3.drainAuctions()
 if os.time()<nextDrain then return end
 local ok,e=pcall(auctions)
 nextDrain=os.time()+30
 if not ok then print('[frontier_market] Legacy auction recovery: '..tostring(e)) end
end
function MarketV3.overview()return stats end
RegisterCommand('marketv3stats',function(src)
 if src~=0 and not IsPlayerAceAllowed(src,'frontier.trade.admin') then return end
 local s=json.encode(stats)
 if src==0 then print(s) else TriggerClientEvent('chat:addMessage',src,{args={'Economy V3',s}}) end
end,false)
