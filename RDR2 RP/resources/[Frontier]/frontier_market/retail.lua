local C,R=MarketConfig,MarketRetailRules
local I,E,T=exports.frontier_inventory,exports.frontier_economy,exports.frontier_trade
local Q,S,U,V=MySQL.query.await,MySQL.single.await,MySQL.update.await,MySQL.scalar.await
local Scan=FrontierState and FrontierState.scan or Q
local busy,ready=false,false
local snapshot,issue,lastCycle,nextPoll,nextRead,nextReview,nextFreight,nextRecovery
local P=C.performance
local prices={}
local trendHistory={}
local trendCycle
local function need(ok,msg)if not ok then error(tostring(msg),0) end;return ok end
local function uuid()return need(V('SELECT LOWER(UUID())'),'UUID unavailable') end
local function wallet(typ,id)
 local r=S("SELECT id,balance_minor FROM frontier_economy_accounts WHERE owner_type=? AND owner_id=? AND account_type=? AND currency='USD'",{typ,id,typ=='character' and 'cash' or 'bank'})
 if not r then return nil end
 return {id=tonumber(r.id),balance=tonumber(r.balance_minor)}
end
local function stock(m)
 if MarketSimple then return MarketSimple.stock(m) end
 local ok,data=I:MarketStock(m);need(ok,data);return data
end
local function policy(site,p,item,d)
 if C.pilot[site] then
  local region=C.regions[C.merchants[p.merchant].region]
  local demand=R.demand(region.population,C.products[item].demand)
  local target,minimum,minOrder=R.stockPolicy(demand,C.stockPolicy)
  if MarketSimple then
   local cap=MarketSimple.capacity(p.merchant,item)
   if cap then return cap,math.floor(cap*.70),math.min(15,math.max(5,math.floor(cap*.1))),1,demand end
  end
  return target,minimum,minOrder,C.stockPolicy.maxOpenOrders,demand
 end
 return d.target,d.minimum,d.minOrder or 1,d.maxOpenOrders or 1,nil
end
local function priceKey(merchant,item)return merchant..':'..item end
local function priceFor(merchant,item,d)
 if MarketSimple then return {retail=d.retail and MarketSimple.price(merchant,item,d.retail),wholesale=d.wholesale,cap=math.ceil(d.wholesale*C.supply.importPremium)} end
 return prices[priceKey(merchant,item)] or {retail=d.retail,wholesale=d.wholesale,cap=math.ceil(d.wholesale*C.supply.importPremium)}
end
local function loadPrices()
 local rows=Q('SELECT merchant,item_id,retail_minor,wholesale_minor,cap_minor,cycle_key,stock_ratio FROM frontier_market_prices')
 need(type(rows)=='table','Real prices unavailable')
 local out={}
 for _,v in ipairs(rows) do
  out[priceKey(v.merchant,v.item_id)]={retail=tonumber(v.retail_minor),wholesale=tonumber(v.wholesale_minor),cap=tonumber(v.cap_minor),cycle=v.cycle_key,ratio=tonumber(v.stock_ratio)}
 end
 prices=out
end
local function updatePrices(cycle)
 -- Once per processed simulation tick per product. Restart or retry of the
 -- same cycle cannot apply the smoothing step a second time.
 local sites={}
 for site,p in pairs(C.pilot) do sites[site]=p end
 for id,p in pairs(C.supply.producers) do sites[id]={merchant=id,items=p.inputs} end
 for site,p in pairs(sites) do
  local counts=stock(p.merchant)
  for item,d in pairs(p.items) do
   local old=priceFor(p.merchant,item,d)
   if old.cycle~=cycle then
    local target=policy(site,p,item,d)
    local region=C.merchants[p.merchant].region
    local intensity=d.retail and R.demandProfile(cycle,region,1,C.demandPattern) or 1
    local v=R.prices(d,counts[item] or 0,target,old,C.pricing,C.supply.importPremium,intensity)
    need(U([[INSERT INTO frontier_market_prices(merchant,item_id,retail_minor,wholesale_minor,cap_minor,cycle_key,stock_ratio,updated_at)
     VALUES(?,?,NULLIF(?,0),?,?,?,?,UTC_TIMESTAMP(6))
     ON DUPLICATE KEY UPDATE
     retail_minor=IF(cycle_key<>VALUES(cycle_key),VALUES(retail_minor),retail_minor),
     wholesale_minor=IF(cycle_key<>VALUES(cycle_key),VALUES(wholesale_minor),wholesale_minor),
     cap_minor=IF(cycle_key<>VALUES(cycle_key),VALUES(cap_minor),cap_minor),
     stock_ratio=IF(cycle_key<>VALUES(cycle_key),VALUES(stock_ratio),stock_ratio),
     updated_at=IF(cycle_key<>VALUES(cycle_key),VALUES(updated_at),updated_at),
     cycle_key=VALUES(cycle_key)]],{p.merchant,item,v.retail or 0,v.wholesale,v.cap,cycle,v.ratio})~=nil,'Real price update failed')
   end
  end
 end
 loadPrices()
end
local function inbound(merchant,item)
 local row=S([[SELECT
 (SELECT COALESCE(SUM(r.quantity-r.settled_quantity),0) FROM frontier_market_procurement p
 JOIN frontier_trade_requests r ON r.id=p.request_id WHERE p.merchant=? AND p.item_id=? AND r.state IN ('funding','open')) AS ordered,
 (SELECT COUNT(*) FROM frontier_market_procurement p JOIN frontier_trade_requests r ON r.id=p.request_id
 WHERE p.merchant=? AND p.item_id=? AND r.state IN ('funding','open')) AS open_orders,
 (SELECT COUNT(*) FROM frontier_market_procurement p JOIN frontier_trade_requests r ON r.id=p.request_id
 WHERE p.merchant=? AND p.item_id=? AND (r.state='funding' OR (r.state='open' AND r.active_contract IS NULL))) AS available_orders,
 (SELECT COUNT(*) FROM frontier_market_procurement p JOIN frontier_trade_requests r ON r.id=p.request_id
 WHERE p.merchant=? AND p.item_id=? AND r.state IN ('funding','open') AND p.cycle_key LIKE 'e:%') AS emergency_orders,
 (SELECT COALESCE(SUM(d.quantity),0) FROM frontier_market_procurement p JOIN frontier_trade_contracts c ON c.request_id=p.request_id
 JOIN frontier_trade_deliveries d ON d.contract_id=c.id WHERE p.merchant=? AND p.item_id=? AND (d.state IN ('stock','payment') OR (d.state='complete' AND d.claimed_at IS NULL AND NOT EXISTS(SELECT 1 FROM frontier_market_freight f WHERE f.delivery_id=d.id AND f.state='pending')))) AS committed,
 (SELECT COALESCE(SUM(d.quantity),0) FROM frontier_market_procurement p JOIN frontier_trade_contracts c ON c.request_id=p.request_id
 JOIN frontier_trade_deliveries d ON d.contract_id=c.id WHERE p.merchant=? AND p.item_id=? AND d.state='complete' AND d.claimed_at IS NULL) AS unclaimed]],
 {merchant,item,merchant,item,merchant,item,merchant,item,merchant,item,merchant,item})
 need(row,'Incoming stock unavailable')
 return (tonumber(row.ordered) or 0)+(tonumber(row.unclaimed) or 0),tonumber(row.open_orders) or 0,tonumber(row.committed) or 0,tonumber(row.available_orders) or 0,tonumber(row.emergency_orders) or 0
end
local function bootstrap()
 local existing={}
 for _,r in ipairs(need(Q('SELECT merchant,item_id,quantity,state FROM frontier_market_stock_buffer'),'Opening buffer unavailable'))do existing[priceKey(r.merchant,r.item_id)]=r end
 local sites={}
 for site,p in pairs(C.pilot) do sites[site]=p end
 for id,p in pairs(C.supply.producers) do sites[id]={merchant=id,items=p.inputs} end
 for site,p in pairs(sites) do
  local counts
  for item,d in pairs(p.items) do
   local row=existing[priceKey(p.merchant,item)]
   if not row then
    counts=counts or stock(p.merchant)
    local target=policy(site,p,item,d)
    local incoming=inbound(p.merchant,item)
    local n=math.max(0,target-(counts[item] or 0)-incoming)
    need(n<=1000,'Opening buffer exceeds limit')
    need(U([[INSERT IGNORE INTO frontier_market_stock_buffer(merchant,item_id,quantity,state)
     VALUES(?,?,?,?)]],{p.merchant,item,n,n==0 and 'done' or 'pending'})~=nil,'Opening buffer journal unavailable')
    row=S('SELECT quantity,state FROM frontier_market_stock_buffer WHERE merchant=? AND item_id=?',{p.merchant,item})
   end
   need(row,'Opening buffer intent unavailable')
   if row.state=='pending' then
    local ok,e=I:MarketBufferStock(p.merchant,item);need(ok,e)
    need(U("UPDATE frontier_market_stock_buffer SET state='done' WHERE merchant=? AND item_id=? AND state='pending'",{p.merchant,item})~=nil,'Opening buffer confirmation failed')
   end
  end
 end
end
local function seed()
 local existing={}
 for _,r in ipairs(need(Q('SELECT merchant,item_id,quantity,state FROM frontier_market_seeds'),'Seed journal unavailable'))do existing[priceKey(r.merchant,r.item_id)]=r end
 local sites={}
 for site,p in pairs(C.pilot) do sites[site]=p end
 for id,p in pairs(C.supply.producers) do sites[id]={merchant=id,items=p.inputs} end
 for site,p in pairs(sites) do
  need(C.merchants[p.merchant],'Unknown pilot merchant')
  for item,d in pairs(p.items) do
   local r=existing[priceKey(p.merchant,item)]
   if not r then
    need(U('INSERT IGNORE INTO frontier_market_seeds(merchant,item_id,quantity) VALUES(?,?,?)',{p.merchant,item,d.seed})~=nil,'Seed journal unavailable')
    r=S('SELECT * FROM frontier_market_seeds WHERE merchant=? AND item_id=?',{p.merchant,item})
   end
   need(r,'Missing seed intent')
   if r.state=='pending' then
    local ok,e=I:MarketSeed(p.merchant,item,tonumber(r.quantity));need(ok,e)
    need(U("UPDATE frontier_market_seeds SET state='done' WHERE merchant=? AND item_id=? AND state='pending'",{p.merchant,item})~=nil,'Seed completion unavailable')
   end
  end
 end
 bootstrap()
 loadPrices()
 ready=true
end
local function transition(id,old,new,why,receipt)
 return U([[UPDATE frontier_market_retail SET state=?,issue=?,receipt=COALESCE(NULLIF(?,''),receipt) WHERE id=? AND state=?]],{new,why or '',receipt or '',id,old})
end
local definite={insufficient_stock=true,weight=true,slots=true,invalid_item=true,invalid_request=true,forbidden=true,quantity=true}
local function advanceInner(id)
 for _=1,5 do
  local o=S('SELECT * FROM frontier_market_retail WHERE id=?',{id})
  if not o or o.state=='done' or o.state=='failed' then return o end
  if o.payer_type=='character' then need(MarketSimple.reserve('retail:'..id,o.merchant,json.decode(o.lines),true),'Invalid saved basket') end
  if o.state=='goods' then
   local ok,e=I:MarketDeliverRetail(id)
   if ok then transition(id,'goods','settle')
   elseif definite[e] then transition(id,'goods','refund',e)
   else return o end
  else
   local ok,e=E:MarketRetailPayment(id,o.state)
   if ok then
    local nextState=o.state=='pay' and 'goods' or (o.state=='settle' and 'done' or 'failed')
    transition(id,o.state,nextState,o.issue,e.operationId)
   elseif o.state=='pay' and (e=='insufficient_funds' or e=='invalid_amount') then transition(id,'pay','failed',e)
   else return o end
  end
 end
 return S('SELECT * FROM frontier_market_retail WHERE id=?',{id})
end
local advancing={}
local function advance(id)
 if advancing[id] then return S('SELECT * FROM frontier_market_retail WHERE id=?',{id}) end
 advancing[id]=true
 local ok,result=pcall(advanceInner,id)
 advancing[id]=nil
 if not ok then error(result,0) end
 if result and result.payer_type=='character' then MarketSimple.resolve('retail:'..id,result.state) end
 return result
end
local function create(id,cycle,site,p,typ,owner,w,merchant,lines,amount)
 local payload=json.encode(lines)
 -- No nullable parameter holes: use NULLIF for optional cycle id.
 need(U([[INSERT IGNORE INTO frontier_market_retail(id,cycle_key,site,merchant,payer_type,payer_id,payer_account,merchant_account,amount,`lines`)
 VALUES(?,NULLIF(?,''),?,?,?,?,?,?,?,?)]],{id,cycle or '',site,p.merchant,typ,owner,w.id,merchant.id,amount,payload})~=nil,'Retail order write failed')
 return advance(id)
end
local function processPlayer(id)
 local prior=S('SELECT * FROM frontier_market_retail WHERE id=?',{id})
 if prior then return advance(id) end
 local o=S("SELECT * FROM frontier_shops_orders WHERE id=? AND state='market' AND mode='buy'",{id})
 if not o then return nil end
 local p=C.pilot[o.shop];if not p then return {state='failed',issue='Invalid pilot store'} end
 local lines=json.decode(o.lines);local amount=R.total(p,lines,C.pricing)
 if not amount or amount~=tonumber(o.total) then
  local old={items={}};for item,d in pairs(p.items) do old.items[item]={retail=d.legacyRetail or d.retail} end
  amount=R.total(old,lines,C.pricing)
 end
 if not amount or amount~=tonumber(o.total) then return {state='failed',issue='Invalid pilot basket'} end
 local w=wallet('character',o.character_id);local m=wallet('market_merchant',p.merchant)
 if not w or not m then return {state='pay',issue='Wallet unavailable'} end
 if w.id~=tonumber(o.account) then return {state='failed',issue='Cash account mismatch'} end
 if not MarketSimple.reserve('retail:'..id,p.merchant,lines,false) then return {state='failed',issue='Insufficient shop stock'} end
 return create(id,nil,o.shop,p,'character',o.character_id,w,m,lines,amount)
end
exports('ProcessPlayerRetail',function(id)
 if GetInvokingResource()~='frontier_shops' or type(id)~='string' or #id~=36 or not id:match('^[a-f0-9-]+$') then return false,'forbidden' end
 if not ready or busy then return false,'Market checkout pending' end
 busy=true;local ok,r=pcall(processPlayer,id);busy=false
 if not ok then print('[frontier_market/retail] '..tostring(r));return false,'Market checkout pending' end
 if not r then return false,'Unknown checkout' end
 return true,{state=r.state,receipt=r.receipt,issue=r.issue}
end)
exports('GetRetailCatalog',function(site)
 if GetInvokingResource()~='frontier_shops' or not ready or not C.pilot[site] then return false,'Market stock unavailable' end
 local p=C.pilot[site];local ok,counts=pcall(stock,p.merchant)
 if not ok then return false,'Market stock unavailable' end
 local out={};for item,d in pairs(p.items) do
  local n=counts[item] or 0;local cap=MarketSimple.capacity(p.merchant,item) or n
  local price=MarketSimple.price(p.merchant,item,d.retail,n)
  out[item]={stock=n,price=price,buyback=n<(d.localBuyer and cap or cap/4) and math.max(1,math.floor(price*.55)) or nil,buybackSpace=math.max(0,cap-n)}
 end
 return true,out
end)
exports('ProcessPlayerSale',function(order)
 if GetInvokingResource()~='frontier_shops' or not ready then return false,'forbidden' end
 local o=S("SELECT shop,mode,lines FROM frontier_shops_orders WHERE id=?",{order})
 local p=o and o.mode=='sell' and C.pilot[o.shop];if not p then return false,'invalid_request' end
 local caps={};for item in pairs(p.items)do caps[item]=MarketSimple.capacity(p.merchant,item) end
 local ok,why=I:MarketRetailSale(order,p.merchant,caps)
 if ok then MarketSimple.sale('sale:'..order,p.merchant,json.decode(o.lines)) end
 return ok,why
end)
local function consume(cycle,site,p,item,d)
 local key=cycle..':'..site..':'..item
 local prior=S('SELECT id FROM frontier_market_retail WHERE cycle_key=?',{key})
 if prior then advance(prior.id);return end
 local region=C.merchants[p.merchant].region
 local w=wallet('market_population',region);local m=wallet('market_merchant',p.merchant)
 if not w or not m then return end
 local counts=stock(p.merchant)
 local base=R.demand(C.regions[region].population,C.products[item].demand)
 local _,demand=R.demandProfile(cycle,region,base,C.demandPattern)
 local price=priceFor(p.merchant,item,d).retail
 local n=R.consume(counts[item] or 0,demand,w.balance,price)
 if n>0 then create(uuid(),key,site,p,'market_population',region,w,m,{{id=item,quantity=n,unitMinor=price}},n*price) end
end
local function procure(cycle,site,p,item,d,counts)
 counts=counts or stock(p.merchant);local n=counts[item] or 0
 local target,minimum,minOrder,maxOrders,demand=policy(site,p,item,d)
 if n>minimum then return end
 local incoming,open,committed,available,emergency=inbound(p.merchant,item)
 if not demand and (n+incoming>minimum or open>=maxOrders) then return end
 if demand and n>minimum and n+incoming>minimum then return end
 local m=wallet('market_merchant',p.merchant);if not m then return end
 local key=cycle..':'..site..':'..item
 if S('SELECT request_id FROM frontier_market_procurement WHERE cycle_key=?',{key}) then return end
 local reserved=tonumber(V("SELECT COALESCE(SUM(budget_minor),0) FROM frontier_trade_requests WHERE buyer_id=? AND state='funding'",{p.merchant}))
 need(reserved~=nil,'Pending budget unavailable')
 local current=priceFor(p.merchant,item,d)
 local cap=current.cap
 local qty=R.orderQuantity(n,incoming,open,m.balance,reserved,cap,target,minimum,minOrder,maxOrders,demand and demand*4 or minOrder,demand~=nil)
 if qty<1 and demand then
  qty=R.extraEmergency(n,committed,demand,C.stockPolicy,open,available,emergency,m.balance,reserved,cap)
  if qty>0 then key='e:'..key end
 end
 qty=math.min(qty,60)
 if qty<1 or S('SELECT request_id FROM frontier_market_procurement WHERE cycle_key=?',{key}) then return end
 local id=uuid();local region=C.merchants[p.merchant].region
 local urgency=n<=minimum*.25 and 5 or n<=minimum*.6 and 15 or 30
 local ok=MySQL.transaction.await({
  {query=[[INSERT INTO frontier_trade_requests(id,buyer_id,bank_id,market_id,item_id,quantity,price_minor,budget_minor,state,expires_at,retry_at,base_quote_minor,quote_minor,next_quote_at)
   VALUES(?,?,?,?,?,?,?,?,'funding',DATE_ADD(UTC_TIMESTAMP(),INTERVAL 24 HOUR),UTC_TIMESTAMP(),?,?,DATE_ADD(UTC_TIMESTAMP(),INTERVAL ? MINUTE))]],values={id,p.merchant,m.id,region,item,qty,cap,qty*cap,cap,cap,urgency}},
  {query='INSERT INTO frontier_market_procurement(request_id,merchant,item_id,cycle_key) VALUES(?,?,?,?)',values={id,p.merchant,item,key}}
 })
 need(ok,'Procurement transaction failed')
end
local recoveryCursor=''
local freightCursor=0
local function recover()
 local rows=Scan([[SELECT id FROM frontier_market_retail WHERE state IN ('pay','goods','settle','refund') ORDER BY (id<=?),id LIMIT ?]],{recoveryCursor,P.recoveryBatch})
 need(rows,'Retail recovery unavailable')
 local started=GetGameTimer()
 for _,o in ipairs(rows) do recoveryCursor=o.id;advance(o.id);if GetGameTimer()-started>=P.backgroundBudgetMs then break end;Wait(0) end
end
local function freight()
 -- The queue itself tells us which merchant has an actual delivery. No
 -- catalogue-wide scan and no creation of new NPC freight contracts.
 need(MarketCommercial.drainFreight(),'Legacy delivery recovery unavailable')
end
local function simulate(cycle)
 local tasks={}
 for site,p in pairs(C.pilot) do
  for item,d in pairs(p.items) do tasks[#tasks+1]={site=site,p=p,item=item,d=d,key=site..':'..item} end
 end
 table.sort(tasks,function(a,b)return a.key<b.key end)
 -- Rotate first access to the shared population wallet so one product does not
 -- always exhaust it before another can be purchased.
 local offset=R.tickIndex(cycle)%math.max(1,#tasks)
 for i=1,#tasks do
  local t=tasks[(i-1+offset)%#tasks+1];consume(cycle,t.site,t.p,t.item,t.d)
 end
end
local reviewCursor,nextProcurement=0,0
local function reviewStock(now)
 local tasks={}
 for site,p in pairs(C.pilot)do local counts=stock(p.merchant);for item,d in pairs(p.items)do
  local _,minimum=policy(site,p,item,d);if (counts[item] or 0)<=minimum then tasks[#tasks+1]={site=site,p=p,item=item,d=d,counts=counts,key=site..':'..item}end
 end end
 table.sort(tasks,function(a,b)return a.key<b.key end)
 if #tasks==0 then return end
 reviewCursor=reviewCursor%#tasks+1;local t=tasks[reviewCursor]
 procure('r:'..math.floor(now/900),t.site,t.p,t.item,t.d,t.counts)
end
local function recordTrend(cycle,data)
 if not cycle or cycle==trendCycle then return end
 local point={cycle=cycle,at=data.asOf,items={}}
 for _,shop in pairs(data.shops) do
  for item,v in pairs(shop.items) do point.items[shop.merchant..':'..item]={price=v.price,stock=v.stock,target=v.target,bid=v.wholesale} end
 end
 trendHistory[#trendHistory+1]=point;trendCycle=cycle
 if #trendHistory>97 then table.remove(trendHistory,1) end
end
local function read()
 local out={asOf=os.time(),shops={},orders={},requests={},inputPrices={}}
 -- Read-only admin totals: group all incoming stock in two queries instead
 -- of running six correlated subqueries per catalogue item.
 local requests,deliveries,allStock={},{},{}
 for _,r in ipairs(need(Q([[SELECT p.merchant,p.item_id,SUM(r.quantity-r.settled_quantity) AS ordered,COUNT(*) AS open_orders
 FROM frontier_market_procurement p JOIN frontier_trade_requests r ON r.id=p.request_id
 WHERE r.state IN ('funding','open') GROUP BY p.merchant,p.item_id]]),'Incoming requests unavailable'))do requests[priceKey(r.merchant,r.item_id)]=r end
 for _,r in ipairs(need(Q([[SELECT p.merchant,p.item_id,
 SUM(CASE WHEN d.state='complete' AND d.claimed_at IS NULL THEN d.quantity ELSE 0 END) AS unclaimed,
 SUM(CASE WHEN d.state IN ('stock','payment') OR (d.state='complete' AND d.claimed_at IS NULL AND NOT EXISTS(SELECT 1 FROM frontier_market_freight f WHERE f.delivery_id=d.id AND f.state='pending')) THEN d.quantity ELSE 0 END) AS committed
 FROM frontier_market_procurement p JOIN frontier_trade_contracts c ON c.request_id=p.request_id
 JOIN frontier_trade_deliveries d ON d.contract_id=c.id
 WHERE d.state IN ('stock','payment') OR (d.state='complete' AND d.claimed_at IS NULL)
 GROUP BY p.merchant,p.item_id]]),'Incoming deliveries unavailable'))do deliveries[priceKey(r.merchant,r.item_id)]=r end
 for id in pairs(C.merchants)do allStock[id]=MarketSimple.stock(id) end
 for id,p in pairs(C.supply.producers) do
  for item,d in pairs(p.inputs) do
   local current=priceFor(id,item,d)
   out.inputPrices[#out.inputPrices+1]={merchant=C.merchants[id].name,item=C.products[item].name,base=d.wholesale,quote=current.wholesale,cap=current.cap,ratio=current.ratio}
  end
 end
 for site,p in pairs(C.pilot) do
  local counts=allStock[p.merchant] or {};local v={name=C.merchants[p.merchant].name,region=C.merchants[p.merchant].region,merchant=p.merchant,items={}}
  for item,d in pairs(p.items) do
   local target,minimum,_,_,demand=policy(site,p,item,d)
   local k=priceKey(p.merchant,item);local a,b=requests[k] or {},deliveries[k] or {}
   local incoming,open,committed=(tonumber(a.ordered) or 0)+(tonumber(b.unclaimed) or 0),tonumber(a.open_orders) or 0,tonumber(b.committed) or 0
   local current=priceFor(p.merchant,item,d)
   local intensity,planned,phase=1,demand,0
   target=MarketSimple.capacity(p.merchant,item) or target;minimum=math.floor(target/4)
   v.items[item]={name=C.products[item].name,stock=counts[item] or 0,target=target,minimum=minimum,price=priceFor(p.merchant,item,d).retail,wholesale=priceFor(p.merchant,item,d).wholesale,priceBase=d.retail,wholesaleBase=d.wholesale,importCap=priceFor(p.merchant,item,d).cap,incoming=incoming,openOrders=open,demand=demand,committed=committed,demandFactor=intensity,plannedDemand=planned,demandHour=phase/4,urgent=R.urgentNeed(counts[item] or 0,committed,demand,C.stockPolicy)>0}
  end
  out.shops[site]=v
 end
 out.orders=Q([[SELECT merchant,payer_type,amount,`lines`,state,receipt,cycle_key FROM frontier_market_retail ORDER BY created_at DESC LIMIT 30]])
 out.requests=Q([[SELECT p.merchant,p.item_id,r.id,r.state,r.quantity,r.settled_quantity,r.price_minor,COALESCE(r.quote_minor,r.price_minor) AS quote_minor,r.budget_minor,r.active_contract,c.seller_id,d.state AS delivery_state,r.last_error
 FROM frontier_market_procurement p JOIN frontier_trade_requests r ON r.id=p.request_id
 LEFT JOIN frontier_trade_contracts c ON c.id=r.active_contract LEFT JOIN frontier_trade_deliveries d ON d.id=c.active_delivery ORDER BY r.expires_at DESC LIMIT 30]])
 need(out.orders and out.requests,'Retail overview unavailable');return out
end
MarketRetail={}
function MarketRetail.isReady()return ready end
function MarketRetail.urgentNeed(merchant,item)
 for site,p in pairs(C.pilot) do
  if p.merchant==merchant and p.items[item] then
   local _,_,_,_,demand=policy(site,p,item,p.items[item])
   local _,_,committed=inbound(merchant,item)
   return R.urgentNeed(stock(merchant)[item] or 0,committed,demand,C.stockPolicy)
  end
 end
 return 0
end
function MarketRetail.procureInput(cycle,id,item,d)
 return procure(cycle,id,{merchant=id},item,d)
end
function MarketRetail.step(cycle,admin)
 local now=os.time()
 if nextPoll and now<nextPoll and (not cycle or cycle==lastCycle) then return end
 local ok,e=pcall(function()
  if not ready then
   if busy then return end
   busy=true;local seeded,err=pcall(function()ready=true end);busy=false
   if not seeded then error(err,0) end
  end
  if not nextRecovery or now>=nextRecovery then recover();nextRecovery=os.time()+P.recoverySeconds end
  if not nextFreight or now>=nextFreight then freight();nextFreight=os.time()+P.freightSeconds end
  local changed=cycle and cycle~=lastCycle
  if changed then lastCycle=cycle end
  if MarketSimple and now>=nextProcurement then nextProcurement=now+60;reviewStock(now)end
  -- Read-only statistics must not hold the player checkout lock.
  if admin and (not nextRead or now>=nextRead) then
   snapshot=read();nextRead=os.time()+P.adminOverviewSeconds
   -- Detailed simulated history is retired.
  end
 end)
 nextPoll=os.time()+(ok and 2 or P.recoverySeconds)
 if ok then issue=nil else local msg=tostring(e);if issue~=msg then print('[frontier_market/retail] '..msg) end;issue=msg end
end
function MarketRetail.reviewSite(site,cycle)
 local p=C.pilot[site];if not p then return end
 local counts=stock(p.merchant)
 for item,d in pairs(p.items) do procure(cycle,site,p,item,d,counts);Wait(0) end
end
function MarketRetail.refreshPrices(cycle) updatePrices(cycle) end
function MarketRetail.price(site,item)
 local p=C.pilot[site];local d=p and p.items[item];return d and MarketSimple.price(p.merchant,item,d.retail)
end
function MarketRetail.overview()return {data=snapshot,history=trendHistory,issue=issue and 'Retail delayed; see server console' or (not snapshot and 'Waiting for real shop stock' or nil)} end
