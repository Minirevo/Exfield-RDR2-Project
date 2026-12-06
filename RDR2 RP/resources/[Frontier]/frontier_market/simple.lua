-- V4: independent NPC shop and producer stock. All player-owned goods and
-- cash remain in the existing transactional system. Stock adjustments are
-- relative to the committed quantities and lock the same container revisions
-- used by player transactions. No NPC orders, wages, freight or escrow created.
MarketSimple={}
local C=MarketConfig
local Q,U=MySQL.query.await,MySQL.update.await
local products,low,stock={},{},{}
local interval,delay=300,3600
local nextTick=0
local stats={tasks=0,auctions=0,failed=0,lastMs=0,queueDue=0,mode='independent-stock'}
local function key(m,i)return m..':'..i end
local function add(m,i,cap,rate)
 cap=math.max(10,math.min(1000,math.floor(cap)))
 products[key(m,i)]={merchant=m,item=i,cap=cap,rate=math.max(0,math.floor(rate))}
end
local function ordered()
 local out={};for _,v in pairs(products)do out[#out+1]=v end
 table.sort(out,function(a,b)return key(a.merchant,a.item)<key(b.merchant,b.item)end);return out
end
local function refresh()
 local rows=assert(Q([[SELECT q.container_id,q.item_id,q.quantity,q.reserved FROM frontier_stock_quantities q
 JOIN frontier_market_merchants m ON q.container_id=CONVERT(CONCAT('mkt_',m.id) USING ascii) COLLATE ascii_bin WHERE m.enabled=1]]))
 local nextStock={}
 for _,r in ipairs(rows)do nextStock[key(r.container_id:sub(5),r.item_id)]={quantity=tonumber(r.quantity),reserved=tonumber(r.reserved)}end
 stock=nextStock
end
local function data(rows)
 local selects,params={},{}
 for _,r in ipairs(rows)do
  selects[#selects+1]=#selects==0 and 'SELECT CAST(? AS CHAR CHARACTER SET ascii) COLLATE ascii_bin AS container_id, CAST(? AS CHAR CHARACTER SET ascii) COLLATE ascii_bin AS item_id, ? AS amount' or 'SELECT ?,?,?'
  params[#params+1]='mkt_'..r.merchant;params[#params+1]=r.item;params[#params+1]=r.amount
 end
 return table.concat(selects,' UNION ALL '),params
end
local function batch(dec,fill)
 local ids,seen={},{}
 for _,rows in ipairs({dec,fill})do for _,r in ipairs(rows)do local id='mkt_'..r.merchant;if not seen[id]then seen[id]=true;ids[#ids+1]=id end end end
 if #ids==0 then return end
 table.sort(ids);local marks={};for _ in ipairs(ids)do marks[#marks+1]='?' end
 local tx={{query='UPDATE frontier_inventory_containers SET revision=revision+1 WHERE id IN ('..table.concat(marks,',')..') ORDER BY id',values=ids}}
 if #dec>0 then
  local sql,args=data(dec)
  tx[#tx+1]={query='UPDATE frontier_stock_quantities q JOIN ('..sql..') d ON q.container_id=d.container_id AND q.item_id=d.item_id SET q.quantity=GREATEST(q.reserved,CAST(q.quantity AS SIGNED)-d.amount)',values=args}
 end
 if #fill>0 then
  local sql,args=data(fill)
  tx[#tx+1]={query='INSERT INTO frontier_stock_quantities(container_id,item_id,quantity) SELECT d.container_id,d.item_id,d.amount FROM ('..sql..') d JOIN frontier_inventory_items i ON i.id=d.item_id AND i.max_stack>1 JOIN frontier_inventory_containers c ON c.id=d.container_id ON DUPLICATE KEY UPDATE quantity=IF(frontier_stock_quantities.quantity<=FLOOR(VALUES(quantity)/4),GREATEST(frontier_stock_quantities.quantity,VALUES(quantity)),frontier_stock_quantities.quantity)',values=args}
 end
 assert(MySQL.transaction.await(tx),'Independent stock transaction failed')
end
function MarketSimple.initialize()
 for _,p in pairs(C.pilot)do for i,d in pairs(p.items)do
  local r=C.regions[C.merchants[p.merchant].region]
  local demand=MarketRetailRules.demand(r.population,C.products[i].demand)
  local cap=math.max(40,math.min(250,d.target or demand*20))
  add(p.merchant,i,cap,math.max(1,math.ceil(demand/3)))
 end end
 for m,p in pairs(C.primary)do for i,d in pairs(p.items)do add(m,i,d.cap,d.rate or 1)end end
 for i,d in pairs(C.harbour.items)do add(C.harbour.id,i,d.cap,d.rate or 1)end
 for m,p in pairs(C.supply.producers)do
  add(m,p.output,p.target,2)
  -- Real workers still need ingredients; independent workplace reserves
  -- are not purchased through NPC contracts or depleted by the simulation.
  for i,d in pairs(p.inputs or {})do if i~=p.output then add(m,i,d.target or 120,0) end end
 end
 assert(U([[INSERT IGNORE INTO frontier_inventory_containers(id,kind,slot_limit,weight_limit)
 SELECT CONCAT('mkt_',id),'storage',200,100000000 FROM frontier_market_merchants WHERE enabled=1 AND kind IN ('retail','production','wholesale')]])~=nil,'Market containers unavailable')
 -- Wallet identities are retained for existing player-facing transaction APIs,
 -- not funded periodically or used to simulate trading between NPCs.
 local wallets={}
 for _,r in ipairs(assert(Q("SELECT owner_type,owner_id FROM frontier_economy_accounts WHERE owner_type IN ('market_merchant','market_population') AND account_type='bank' AND currency='USD'")))do wallets[key(r.owner_type,r.owner_id)]=true end
 local function ensure(t,id)
  if not wallets[key(t,id)] then local ok,e=exports.frontier_economy:ProvisionMarketWallet(t,id);assert(ok,tostring(e));wallets[key(t,id)]=true end
 end
 for id in pairs(C.merchants)do ensure('market_merchant',id)end
 for id in pairs(C.regions)do ensure('market_population',id);ensure('market_population','specialty_'..id)end
 refresh()
 local fill={}
 for _,p in ipairs(ordered())do if not stock[key(p.merchant,p.item)] then fill[#fill+1]={merchant=p.merchant,item=p.item,amount=p.cap} end end
 for i=1,#fill,80 do local part={};for j=i,math.min(i+79,#fill)do part[#part+1]=fill[j]end;batch({},part)end
 refresh();nextTick=os.time()+interval
end
function MarketSimple.capacity(m,i)local p=products[key(m,i)];return p and p.cap end
function MarketSimple.price(m,i,base,count)
 local k=key(m,i);local p=products[k]
 if not p then return base end
 local s=stock[k];local n=count or (s and s.quantity-s.reserved or 0)
 local ratio=n/p.cap
 local f=ratio>=.8 and .90 or ratio>=.5 and 1 or ratio>=.25 and 1.10 or ratio>=.1 and 1.20 or 1.30
 return math.max(1,math.floor(base*f+.5))
end
function MarketSimple.step()
 if os.time()<nextTick then return end
 local started=GetGameTimer();local now=os.time();nextTick=now+interval
 refresh()
 local dec,fill={},{}
 local protected={}
 for _,r in ipairs(assert(Q([[SELECT DISTINCT s.supplier,s.item_id FROM frontier_market_supply s JOIN frontier_trade_deliveries d ON d.id=s.delivery_id WHERE d.state='stock']])) )do protected[key(r.supplier,r.item_id)]=true end
 for _,p in ipairs(ordered())do
  local k=key(p.merchant,p.item);local s=stock[k];local quantity=s and s.quantity or 0
  local available=math.max(0,quantity-(s and s.reserved or 0))
  if quantity<=math.floor(p.cap/4) then low[k]=low[k] or now else low[k]=nil end
  if low[k] and now-low[k]>=delay then
   fill[#fill+1]={merchant=p.merchant,item=p.item,amount=p.cap}
  elseif available>0 and p.rate>0 and not protected[k] then
   dec[#dec+1]={merchant=p.merchant,item=p.item,amount=math.min(available,p.rate)}
  end
 end
 -- Bounded transactions; no per-item journals. A conflicting player transfer
 -- retries through its existing revision checks rather than losing items.
 for i=1,math.max(#dec,#fill),80 do
  local a,b={},{};for j=i,math.min(i+79,#dec)do a[#a+1]=dec[j]end;for j=i,math.min(i+79,#fill)do b[#b+1]=fill[j]end
  batch(a,b)
 end
 for _,r in ipairs(fill)do low[key(r.merchant,r.item)]=nil end
 refresh();stats.tasks=stats.tasks+1;stats.lastMs=GetGameTimer()-started
end
function MarketSimple.snapshot()
 local v={epoch=math.floor(os.time()/C.tickSeconds),created=os.time(),mode='independent-stock',regions={},products=C.products,merchants=C.merchants}
 for id,r in pairs(C.regions)do v.regions[id]={name=r.name,population=r.population,focus=r.focus,items={},availability=0} end
 for k,p in pairs(products)do
  local s=stock[k];local n=s and math.max(0,s.quantity-s.reserved) or 0
  local region=v.regions[C.merchants[p.merchant].region]
  if region then
   local a=region.items[p.item] or {shadowStock=0,target=0,demand=0,production=0,unmet=0,offers=0,requests=0}
   a.shadowStock=a.shadowStock+n;a.target=a.target+p.cap;a.demand=a.demand+p.rate
   a.price=MarketSimple.price(p.merchant,p.item,C.products[p.item].base,n);a.reference=a.price
   a.shortage=math.max(0,a.target-a.shadowStock);a.availability=math.min(100,a.shadowStock/math.max(1,a.target)*100)
   region.items[p.item]=a
  end
 end
 for _,r in pairs(v.regions)do local n=0;for _,a in pairs(r.items)do r.availability=r.availability+a.availability;n=n+1 end;r.availability=r.availability/math.max(1,n) end
 return v
end
function MarketSimple.overview()return stats end
