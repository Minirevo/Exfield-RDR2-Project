-- Independent, session-only NPC stock. No stock SQL writes, simulated
-- orders, production receipts, freight, wallets or price history per tick.
-- Real orders retain their durable payment and inventory receipts.
MarketSimple={}
local M,C=MarketSimple,MarketConfig
local products,byMerchant,orders={},{},{}
local interval,delay=300,3600
local nextTick,nextEssentials=0,0
local essentials={}
local stats={tasks=0,auctions=0,failed=0,lastMs=0,queueDue=0,mode='session-stock'}
local function key(m,i)return m..':'..i end
-- The existing event registry is authoritative; no SQL or new stock journals.
local function factors(m,i,all,now)
 local merchant=C.merchants[m];local a,d,r=1,1,1
 local rows=all and all[i]
 if not rows then return a,d,r end
 if rows.expires then rows={rows}end
 for _,e in ipairs(rows)do
  if (tonumber(e.expires) or 0)>now then
   if e.region=='' or e.region==nil then
    if m==C.harbour.id then r=r*(tonumber(e.rate) or 1)end
   elseif merchant and merchant.region==e.region then
    a=a*(tonumber(e.ask) or 1);d=d*(tonumber(e.demand) or 1);r=r*(tonumber(e.localRate) or 1)
    if m==C.harbour.id then r=r*(tonumber(e.rate) or 1)end
   end
  end
 end
 local function clamp(v)return math.max(.4,math.min(2,v))end
 return clamp(a),clamp(d),clamp(r)
end
local function eventState()return GlobalState and GlobalState.frontierEventMarket or {} end
function M.factors(m,i)return factors(m,i,eventState(),os.time())end
local function add(m,i,cap,rate)
 cap=math.max(10,math.min(1000,math.floor(cap)))
 local p={merchant=m,item=i,cap=cap,rate=math.max(0,math.floor(rate)),quantity=cap}
 products[key(m,i)]=p;byMerchant[m]=byMerchant[m] or {};byMerchant[m][i]=p
end
local function adjust(p,n,now)
 p.quantity=math.max(0,math.min(p.cap,n))
 if p.quantity<=math.floor(p.cap/4)then p.lowSince=p.lowSince or now else p.lowSince=nil end
end
function M.initialize()
 products={};byMerchant={};orders={};essentials={};nextEssentials=0
 for _,p in pairs(C.pilot)do for i,d in pairs(p.items)do
  local r=C.regions[C.merchants[p.merchant].region]
  local demand=MarketRetailRules.demand(r.population,C.products[i].demand)
  local cap=math.max(40,math.min(250,d.target or demand*20))
  if i=='water' or i=='bread' then cap=math.max(cap,80)end
  add(p.merchant,i,cap,math.max(1,math.ceil(demand/3)))
  local item=products[key(p.merchant,i)];item.quantity=math.floor(cap*.60)
  if i=='water' or i=='bread' then essentials[key(p.merchant,i)]=item end
 end end
 for m,p in pairs(C.primary)do for i,d in pairs(p.items)do add(m,i,d.cap,d.rate or 1)end end
 for m,p in pairs(C.exportBuyers or {})do for i,d in pairs(p.items)do
  add(m,i,d.cap,d.rate or 12);local v=products[key(m,i)];v.quantity=0;v.buyerOnly=true
 end end
 for i,d in pairs(C.harbour.items)do add(C.harbour.id,i,d.cap,d.rate or 1)end
 for m,p in pairs(C.supply.producers)do
  add(m,p.output,p.target,2)
  -- Actual worker inputs remain in the legacy transactional buffer and are
  -- provisioned only when a real employee needs ingredients.
 end
 -- Compatibility account identities only; there are no periodic NPC budgets.
 local wallets={}
 for _,r in ipairs(assert(MySQL.query.await("SELECT owner_type,owner_id FROM frontier_economy_accounts WHERE owner_type IN ('market_merchant','market_population') AND account_type='bank' AND currency='USD'")))do wallets[key(r.owner_type,r.owner_id)]=true end
 local function ensure(t,id)
  if not wallets[key(t,id)]then local ok,e=exports.frontier_economy:ProvisionMarketWallet(t,id);assert(ok,tostring(e));wallets[key(t,id)]=true end
 end
 for id in pairs(C.merchants)do ensure('market_merchant',id)end
 for id in pairs(C.regions)do ensure('market_population',id);ensure('market_population','specialty_'..id)end
 nextTick=os.time()+interval
end
function M.stock(m)
 local out={};for i,p in pairs(byMerchant[m] or {})do out[i]=p.quantity end;return out
end
function M.capacity(m,i)local p=products[key(m,i)];return p and p.cap end
function M.price(m,i,base,count)
 local p=products[key(m,i)];if not p then return base end
 local ratio=(count or p.quantity)/p.cap
 local f=ratio>=.8 and .90 or ratio>=.5 and 1 or ratio>=.25 and 1.10 or ratio>=.1 and 1.20 or 1.30
 local ask=M.factors(m,i)
 return math.max(1,math.floor(base*f*ask+.5))
end
-- Reserve only virtual stock, once per durable order key. A persisted order
-- recovered after restart may be fulfilled even if its old virtual stock was
-- reset. The asset debit/grant is still protected by the durable receipt.
function M.reserve(id,m,lines,force)
 if orders[id] then return orders[id].merchant==m end
 if type(lines)~='table' or #lines<1 then return false end
 local entries,seen={},{}
 for _,l in ipairs(lines)do
  local p=products[key(m,l.id)];local n=tonumber(l.quantity)
  if not n or n<1 or n%1~=0 or seen[l.id] then return false end
  seen[l.id]=true
  if not p and not force then return false end
  if p then
   if not force and p.quantity<n then return false end
   entries[#entries+1]={item=l.id,quantity=math.min(n,p.quantity)}
  end
 end
 local now=os.time();for _,l in ipairs(entries)do local p=products[key(m,l.item)];adjust(p,p.quantity-l.quantity,now)end
 orders[id]={merchant=m,entries=entries,state='reserved'}
 return true
end
-- Reserve incoming demand once per durable exchange order. Restart recovery
-- must honor an already-authorized order even if its virtual quota reset.
function M.reserveSale(id,m,item,n,force)
 if orders[id] then return orders[id].merchant==m and orders[id].incoming==true end
 local p=products[key(m,item)]
 if not p or not p.buyerOnly or type(n)~='number' or n<1 or n%1~=0 then return false end
 if not force and p.quantity+n>p.cap then return false end
 local added=math.min(n,p.cap-p.quantity);adjust(p,p.quantity+added,os.time())
 orders[id]={merchant=m,state='reserved',incoming=true,entries={{item=item,quantity=added}}}
 return true
end
function M.resolve(id,state)
 local r=orders[id];if not r or r.state~='reserved' then return end
 if state=='failed'then for _,l in ipairs(r.entries)do local p=products[key(r.merchant,l.item)];if p then adjust(p,p.quantity+(r.incoming and -l.quantity or l.quantity),os.time())end end end
 if state=='failed' or state=='done'then r.state=state end
end
function M.sale(id,m,lines)
 if orders[id]then return end
 orders[id]={merchant=m,state='done'}
 for _,l in ipairs(lines or {})do
  local p=products[key(m,l.id)];local n=tonumber(l.quantity)
  if p and n and n>0 then adjust(p,p.quantity+n,os.time())end
 end
end
function M.step()
 local now=os.time()
 if now>=nextEssentials then
  nextEssentials=now+60;local events=eventState()
  for k,p in pairs(essentials)do
   if products[k]==p and p.lowSince then
    local _,_,supply=factors(p.merchant,p.item,events,now)
    if now-p.lowSince>=120/supply then adjust(p,math.max(p.quantity,math.floor(p.cap*.60)),now)end
   end
  end
 end
 if now<nextTick then return end
 local started=GetGameTimer();nextTick=now+interval
 local events=eventState()
 for _,p in pairs(products)do
  local _,demand,supply=factors(p.merchant,p.item,events,now)
  local restockDelay=delay
   if not p.buyerOnly and p.lowSince and now-p.lowSince>=restockDelay/supply then adjust(p,math.max(1,math.floor(p.cap*math.min(1,supply))),now)
  elseif p.rate>0 then
   -- Carry fractional consumption so low-volume goods still respond to events.
   local n=p.rate*demand+(p.fraction or 0);p.fraction=n-math.floor(n)
   adjust(p,p.quantity-math.floor(n),now)
  end
 end
 stats.tasks=stats.tasks+1;stats.lastMs=GetGameTimer()-started
end
function M.snapshot()
 local v={epoch=math.floor(os.time()/C.tickSeconds),created=os.time(),mode='session-stock',regions={},products=C.products,merchants=C.merchants}
 for id,r in pairs(C.regions)do v.regions[id]={name=r.name,population=r.population,focus=r.focus,items={},availability=0} end
 for _,p in pairs(products)do
  local n=p.quantity;local region=v.regions[C.merchants[p.merchant].region]
  if region and not p.buyerOnly then
   local a=region.items[p.item] or {shadowStock=0,target=0,demand=0,production=0,unmet=0,offers=0,requests=0}
   local _,demand=M.factors(p.merchant,p.item)
   a.shadowStock=a.shadowStock+n;a.target=a.target+p.cap;a.demand=a.demand+p.rate*demand
   a.priceSum=(a.priceSum or 0)+M.price(p.merchant,p.item,C.products[p.item].base,n);a.priceCount=(a.priceCount or 0)+1
   a.shortage=math.max(0,a.target-a.shadowStock);a.availability=math.min(100,a.shadowStock/math.max(1,a.target)*100)
   region.items[p.item]=a
  end
 end
 for _,r in pairs(v.regions)do local n=0;for _,a in pairs(r.items)do a.price=math.floor(a.priceSum/math.max(1,a.priceCount)+.5);a.reference=a.price;a.priceSum=nil;a.priceCount=nil;r.availability=r.availability+a.availability;n=n+1 end;r.availability=r.availability/math.max(1,n) end
 return v
end
function M.overview()return stats end
