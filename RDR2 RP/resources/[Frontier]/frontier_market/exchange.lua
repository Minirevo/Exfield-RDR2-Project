
local C,R=MarketConfig,MarketExchangeRules
local I,E,B=exports.frontier_inventory,exports.frontier_economy,exports.frontier_business
local Q,S,U,V=MySQL.query.await,MySQL.single.await,MySQL.update.await,MySQL.scalar.await
local Scan=FrontierState and FrontierState.scan or Q
local busy=false;local lastCycle;local view;local nextRead,nextRecover=0,0;local issue
local P=C.performance
local openUntil=0
local nextHistory=0;local history={}
local function need(ok,msg)if not ok then error(tostring(msg),0) end;return ok end
local function uuid()return need(V('SELECT LOWER(UUID())'),'UUID unavailable') end
local function stock(id)if MarketSimple then return MarketSimple.stock(id) end;local ok,v=I:MarketStock(id);need(ok,v);return v end
local function sources()
 local out={}
 for id,p in pairs(C.primary) do out[id]={point=p.point,items=p.items} end
 out[C.harbour.id]={point=C.harbour.point,items=C.harbour.items}
 for id,p in pairs(C.wholesaleManufacturers) do
  local m=C.supply.producers[id];out[id]={point=p.point,items={[m.output]={ask=p.ask,cap=m.target,reserve=0,manufactured=true}}}
 end
 return out
end
local function reserved(id,item)
 return tonumber(need(V([[SELECT COALESCE(SUM(s.quantity),0) FROM frontier_market_supply s JOIN frontier_trade_deliveries d ON d.id=s.delivery_id
 WHERE s.supplier=? AND s.item_id=? AND d.state='stock']],{id,item}),'Pending supply unavailable')) or 0
end
MarketExchange={}
function MarketExchange.available(id,item)
 return stock(id)[item] or 0
end
local function eventFactor(id,item,key)
 if GetResourceState('frontier_events')~='started' then return 1 end
 local all=GlobalState.frontierEventMarket or {};local rows=all[item]
 if not rows then return 1 end
 if rows.expires then rows={rows}end -- compatibility with older event registry
 local merchant=C.merchants[id];local result=1;local now=os.time()
 for _,e in ipairs(rows)do
  if tonumber(e.expires or 0)>now then
   if id==C.harbour.id and (not e.region or e.region=='') then result=result*(tonumber(e[key]) or 1)
   elseif merchant and merchant.region==e.region then
    if key=='rate' then result=result*(tonumber(e.localRate) or 1)
    elseif id==C.harbour.id and key=='bid' then result=result*(tonumber(e.bid) or 1) end
   end
  end
 end
 return math.max(.4,math.min(2,result))
end
local function exportBid(id,item,d)
 return math.max(1,math.floor(d.bid*eventFactor(id,item,'bid')+.5))
end
local function price(id,item,d,count,quotes)
 local ask=R.ask(d.ask,count,d.cap,id==C.harbour.id and C.harbour.items[item].bid or nil)
 if MarketSimple then ask=MarketSimple.price(id,item,d.ask,count) end
 if id==C.harbour.id then ask=math.max(d.bid and exportBid(id,item,d)+1 or 1,math.ceil(ask*eventFactor(id,item,'ask')))end
 return ask
end
local function regionalQuote(id,item,d,count,wholesale)
 local p=C.exportBuyers[id];local nearest
 local at={x=p.point.x,y=p.point.y,z=p.point.z,bucket=0}
 -- Full-stock price is the cheapest local ask, even if a player just bought
 -- the last unit. Depleting local supply must not unlock an arbitrage loop.
 for source,entry in pairs(wholesale or sources())do
  local sale=entry.items[item]
  if sale and R.near(at,entry.point,C.harbour.reach*2) then
   local ask=price(source,item,sale,MarketSimple.capacity(source,item) or sale.cap)
   nearest=math.min(nearest or ask,ask)
  end
 end
 for _,shop in pairs(C.pilot)do
  local point=C.depotPoints[shop.merchant];local sale=shop.items[item]
  if point and sale and sale.retail and R.near(at,point,C.harbour.reach*2)then
   local ask=MarketSimple.price(shop.merchant,item,sale.retail,MarketSimple.capacity(shop.merchant,item) or 1000)
   nearest=math.min(nearest or ask,ask)
  end
 end
 return R.regionalBid(d.bid,count,d.cap,nearest)
end
local skip={stock_cap=true,slots=true,weight=true,invalid_item=true}
local sourceCursor=''
local function recoverSources()
 local started=GetGameTimer()
 local rows=need(Scan("SELECT id FROM frontier_market_source_runs WHERE state='pending' ORDER BY (id<=?),id LIMIT ?",{sourceCursor,P.sourceRecoveryBatch}),'Source journal unavailable')
 for _,r in ipairs(rows) do
  sourceCursor=r.id
  local ok,e=I:MarketSourceRun(r.id)
  if ok or skip[e] then U("UPDATE frontier_market_source_runs SET state=? WHERE id=? AND state='pending'",{ok and 'done' or 'skipped',r.id})
  else print('[frontier_market/source] '..r.id..' '..tostring(e)) end
  if GetGameTimer()-started>=P.backgroundBudgetMs then break end
 end
end
local function produce(cycle,only)
 for id,p in pairs(sources()) do
  if id==only then
  -- Planning is one batched write, not a UUID round trip and an insert for
  -- each commodity. Use total physical stock, including reserved units.
  local counts,pending={},{}
  for _,r in ipairs(need(Q('SELECT item_id,quantity FROM frontier_stock_quantities WHERE container_id=?',{'mkt_'..id}),'Source stock unavailable'))do counts[r.item_id]=tonumber(r.quantity) or 0 end
  for _,r in ipairs(need(Q("SELECT DISTINCT item_id FROM frontier_market_source_runs WHERE merchant=? AND state='pending'",{id}),'Pending source runs unavailable'))do pending[r.item_id]=true end
  local playerOutput={}
  local due=type(cycle)=='string' and tonumber(cycle:match('^v3:(%d+)$'))
  if due and GetResourceState('frontier_jobs')=='started' and ({strawberry_mill=true,annesburg_mine=true,annesburg_metals=true,strawberry_hunters=true,blackwater_fish=true,rhodes_quarry=true,emerald_ranch_farm=true,rhodes_fields=true})[id] then
   playerOutput=exports.frontier_jobs:MarketEmploymentOutput(id,due-C.v3.sourceSeconds,due) or {}
  end
  local values,params={},{}
  local items={};for item in pairs(p.items)do items[#items+1]=item end;table.sort(items)
  for _,item in ipairs(items) do
   local d=p.items[item]
   if d.rate and not pending[item] then
    local n=R.stockRun(counts[item] or 0,math.max(0,math.floor(d.rate*eventFactor(id,item,'rate')+.5)-(playerOutput[item] or 0)),d.cap)
    if n>0 then
     values[#values+1]='(LOWER(UUID()),?,?,?,?,?)'
     for _,v in ipairs({id,item,cycle,n,d.cap})do params[#params+1]=v end
    end
   end
  end
  if #values>0 then need(U('INSERT IGNORE INTO frontier_market_source_runs(id,merchant,item_id,cycle_key,quantity,stock_cap) VALUES '..table.concat(values,','),params)~=nil,'Source plan unavailable') end
  end
 end
end
function MarketExchange.planSource(id,cycle) produce(cycle,id) end
local definite={insufficient_stock=true,quantity=true,slots=true,weight=true,invalid_item=true,not_found=true}
local function advance(id)
 for _=1,4 do
  local o=S('SELECT * FROM frontier_market_exchange_orders WHERE id=?',{id})
  if not o or o.state=='done' or o.state=='failed' then
   if o then MarketSimple.resolve('exchange:'..id,o.state) end
   return o
  end
  if o.direction=='buy' then need(MarketSimple.reserve('exchange:'..id,o.merchant,{{id=o.item_id,quantity=tonumber(o.quantity)}},true),'Invalid saved exchange')
  elseif C.exportBuyers and C.exportBuyers[o.merchant] then need(MarketSimple.reserveSale('exchange:'..id,o.merchant,o.item_id,tonumber(o.quantity),true),'Invalid saved regional sale') end
  local ok,e;local nextState
  if o.state=='goods' then
   ok,e=I:MarketExchangeGoods(id)
   if ok then nextState='settle' elseif definite[e] then nextState=o.direction=='buy' and 'refund' or 'failed' end
  else
   ok,e=E:MarketExchangePayment(id,o.state)
   if ok then nextState=o.state=='pay' and 'goods' or (o.state=='refund' and 'failed' or 'done')
   elseif o.state=='pay' and (e=='insufficient_funds' or e=='insufficient_balance') then nextState='failed' end
  end
  if not nextState then U('UPDATE frontier_market_exchange_orders SET issue=? WHERE id=?',{tostring(e):sub(1,160),id});return o end
  local receipt=ok and type(e)=='table' and e.operationId or ''
  U([[UPDATE frontier_market_exchange_orders SET state=?,issue=?,receipt=COALESCE(NULLIF(?,''),receipt) WHERE id=? AND state=?]],{nextState,ok and (o.issue or '') or tostring(e),receipt,id,o.state})
 if nextState=='done' then if o.direction=='buy' then if GetResourceState('frontier_character')=='started' then pcall(function()exports.frontier_character:QuestProgress(o.character_id,'wholesale_buy')end)end else if GetResourceState('frontier_character')=='started' then pcall(function()exports.frontier_character:QuestProgress(o.character_id,'wholesale_sell')end)end end end
 end
 local o=S('SELECT * FROM frontier_market_exchange_orders WHERE id=?',{id})
 if o then MarketSimple.resolve('exchange:'..id,o.state) end
 return o
end
local function recoverOrders()
 for _,o in ipairs(need(Scan("SELECT id FROM frontier_market_exchange_orders WHERE state IN ('pay','goods','settle','refund') ORDER BY created_at LIMIT "..P.recoveryBatch),'Exchange recovery unavailable')) do
  local ok,e=pcall(advance,o.id);if not ok then print('[frontier_market/exchange] '..tostring(e)) end
 end
end
local function read()
 local out={offers={},requests={},products=C.products,asOf=os.time()}
 local allStock,quotes={},{};local wholesale=sources()
 for id in pairs(wholesale)do allStock[id]=stock(id)end
 for id,p in pairs(wholesale) do
  local counts=allStock[id] or {}
  for item,d in pairs(p.items) do
   local count=counts[item] or 0
   local n=count
   local base={merchant=id,name=C.merchants[id].name,region=C.merchants[id].region,item=item,point=p.point}
   out.offers[#out.offers+1]={merchant=base.merchant,name=base.name,region=base.region,item=item,point=base.point,kind='buy',price=price(id,item,d,count,quotes),quantity=n}
   if id==C.harbour.id and d.bid then out.offers[#out.offers+1]={merchant=id,name=base.name,region=base.region,item=item,point=p.point,kind='export',price=exportBid(id,item,d)} end
  end
 end
 for id,p in pairs(C.exportBuyers or {})do
  local counts=stock(id)
  for item,d in pairs(p.items)do
   local count=counts[item] or 0;local space=math.max(0,d.cap-count)
   local bid=regionalQuote(id,item,d,count,wholesale)
   if space>0 and bid>0 then out.offers[#out.offers+1]={merchant=id,name=C.merchants[id].name,region=C.merchants[id].region,item=item,point=p.point,kind='export',regional=true,quantity=space,price=bid} end
  end
 end
 local depots=C.depotPoints
 local rows=need(Q([[SELECT r.id,r.item_id AS item,r.buyer_id AS merchant,m.name,m.region_id AS region,
  r.quantity-r.settled_quantity AS quantity,COALESCE(r.quote_minor,r.price_minor) AS price
  FROM frontier_market_procurement p JOIN frontier_trade_requests r ON r.id=p.request_id
  JOIN frontier_market_merchants m ON m.id=p.merchant
  WHERE r.state='open' AND r.active_contract IS NULL AND r.expires_at>UTC_TIMESTAMP() ORDER BY r.quote_minor DESC,r.id LIMIT 300]]),'Procurement unavailable')
 for _,r in ipairs(rows) do r.kind='request';r.point=depots[r.merchant];out.requests[#out.requests+1]=r end
 if MarketCommercial then for _,o in ipairs(MarketCommercial.offers()) do out.offers[#out.offers+1]=o end end
 return out
end
local function sample(v)
 if os.time()<nextHistory then return end;nextHistory=os.time()+900
 local h={at=os.time(),items={}}
 local function add(o,k)
  if k=='ask' and tonumber(o.quantity or 0)<=0 then return end
  local n=tonumber(o.price);if not n then return end
  local a=h.items[o.item] or {places={}};h.items[o.item]=a
  local p=a.places[o.merchant] or {};a.places[o.merchant]=p;p[k]=n
  a[k..'Sum']=(a[k..'Sum'] or 0)+n;a[k..'Count']=(a[k..'Count'] or 0)+1
 end
 for _,o in ipairs(v.offers)do if o.kind=='buy' then add(o,'ask')elseif o.kind=='export' then add(o,'bid')end end
 for _,o in ipairs(v.requests)do add(o,'bid')end
 for _,a in pairs(h.items)do for _,k in ipairs({'ask','bid'})do if a[k..'Count'] then a[k]=a[k..'Sum']/a[k..'Count'];a[k..'Sum']=nil;a[k..'Count']=nil end end end
 history[#history+1]=h;if #history>48 then table.remove(history,1)end
end
function MarketExchange.step(cycle)
 if busy then return end
 local now=os.time();local changed=cycle and cycle~=lastCycle
 local refresh=(now<openUntil and now>=nextRead) or now>=nextHistory
 if not changed and now<nextRecover and not refresh then return end
 local ok,e=pcall(function()
  if now>=nextRecover then
   busy=true
   local ran,err=pcall(function()
    recoverOrders();recoverSources()
    -- Primary source runs are scheduled by MarketV3.
   end)
   busy=false;nextRecover=os.time()+P.recoverySeconds
   if not ran then error(err,0) end
  end
  -- Snapshot reads are not part of the checkout critical section.
  if refresh then
   view=read();sample(view)
   if changed then lastCycle=cycle end
   nextRead=os.time()+P.overviewSeconds
  end
 end)
 if ok then issue=nil else if issue~=tostring(e) then print('[frontier_market/exchange] '..tostring(e)) end;issue=tostring(e);nextRead=os.time()+P.overviewSeconds;nextRecover=os.time()+P.recoverySeconds end
end
exports('ExchangeSnapshot',function(src)
 if GetInvokingResource()~='frontier_trade' then return false,'unavailable' end
 if not view or os.time()>=nextRead then
  local ok,v=pcall(read);if not ok then return false,'Exchange unavailable' end
  view=v;sample(v);nextRead=os.time()+P.overviewSeconds
 end
 local who=exports.frontier_core:GetPlayerCharacterId(src);if not who then return false,'character_unavailable' end
 openUntil=os.time()+P.adminLeaseSeconds
 local result={offers=view.offers,requests=view.requests,products=view.products,asOf=view.asOf,issue=issue and 'Exchange update delayed' or (os.time()-view.asOf>P.overviewSeconds and 'Refreshing cached market data; reopen or refresh shortly' or nil)}
 result.history=history
 result.orders=Q([[SELECT id,merchant,item_id,direction,quantity,unit_minor,amount,state,receipt,issue FROM frontier_market_exchange_orders WHERE character_id=? ORDER BY created_at DESC LIMIT 15]],{who}) or {}
 result.businessReady=GetResourceState('frontier_business')=='started'
 result.licensed=result.businessReady and B:VerifyLicense('character',who,'commerce')==true
 result.commerceCompanies=result.businessReady and B:ExchangeCompanies(who) or {}
 result.wagons=GetResourceState('frontier_logistics')=='started' and exports.frontier_logistics:MarketExchangeWagons(src) or {}
 local loaded,owned=I:MarketExchangeOwned(src);if loaded then result.owned=owned end
 return true,result
end)
exports('ExchangeOrder',function(src,kind,merchant,item,qty,quote,wagonId,personalBank)
 if GetInvokingResource()~='frontier_trade' or busy or not R.validQuantity(qty,C.harbour.maxBatch) or not R.validQuantity(quote,10000) then return false,'Exchange busy or invalid order' end
 if kind~='buy' and kind~='export' then return false,'Invalid order' end
 busy=true
 local ok,result=pcall(function()
  local regional=kind=='export' and C.exportBuyers and C.exportBuyers[merchant]
  local p=regional or sources()[merchant];local d=p and p.items[item];need(d,'Unknown commodity or supplier')
  local valid,pos=I:MarketExchangePosition(src);need(valid and R.near(pos,p.point,C.harbour.reach),'Approach the selected depot first')
  local who=pos.character
  local typ,owner,account,wagon='character',who,personalBank,''
  if wagonId and wagonId~='' then
   need(GetResourceState('frontier_logistics')=='started','Logistics unavailable')
   local w=exports.frontier_logistics:AuthorizeMarketExchangeWagon(src,wagonId,kind)
   need(w and R.near({x=w.point.x,y=w.point.y,z=w.point.z,bucket=0},p.point,C.harbour.reach),'Bring an authorised stationary wagon to the depot; no active freight')
   typ,owner,account,wagon=w.ownerType,w.ownerId,w.account,w.id
  end
  if kind=='buy' then need(GetResourceState('frontier_business')=='started' and B:VerifyLicense(typ,owner,'commerce'),typ=='company' and 'Selected wagon company needs an active Commerce licence' or 'Personal Commerce licence required. Company licence requires that company\'s wagon.')
  else need((merchant==C.harbour.id or regional) and d.bid,'This counter does not purchase that commodity') end
  if kind=='export' and item:match('^farm_') then need(GetResourceState('frontier_business')=='started' and (B:VerifyLicense(typ,owner,'agriculture') or B:VerifyLicense(typ,owner,'commerce')),'Agriculture or Commerce licence required for the selected owner') end
  local pending=V("SELECT COUNT(*) FROM frontier_market_exchange_orders WHERE character_id=? AND state IN ('pay','goods','settle','refund')",{who});need(tonumber(pending)==0,'Previous exchange order still pending')
  local n=stock(merchant)[item] or 0
  local priceNow=kind=='buy' and price(merchant,item,d,n) or regional and regionalQuote(merchant,item,d,n) or exportBid(merchant,item,d)
  if regional then need(qty<=math.max(0,d.cap-n) and priceNow>0,'Regional buyer demand changed — refresh the exchange') end
  need(quote==priceNow,'Price changed — refresh the exchange')
  need(qty*priceNow<=250000,'Order exceeds settlement limit; reduce quantity')
  local reserve=d.reserve or 0
  if kind=='buy' then need(qty<=n,'Insufficient available wholesale stock') end
  local bank=S([[SELECT id,balance_minor FROM frontier_economy_accounts WHERE id=? AND owner_id=? AND owner_type=? AND account_type='bank' AND currency='USD']],{account,owner,typ=='company' and 'business' or 'character'})
  need(bank,'Bank unavailable');if kind=='buy' then need(tonumber(bank.balance_minor)>=qty*priceNow,('Insufficient bank funds: need %.2f USD, available %.2f USD'):format(qty*priceNow/100,tonumber(bank.balance_minor)/100))end
  local still,at=I:MarketExchangePosition(src);need(still and at.character==who and R.near(at,p.point,C.harbour.reach),'Location or character changed')
  local id=uuid()
  if wagon~='' then
   local w=exports.frontier_logistics:AuthorizeMarketExchangeWagon(src,wagon,kind)
   need(w and w.ownerType==typ and w.ownerId==owner and w.account==account and R.near({x=w.point.x,y=w.point.y,z=w.point.z,bucket=0},p.point,C.harbour.reach),'Wagon no longer available')
  end
  if kind=='buy' then need(MarketSimple.reserve('exchange:'..id,merchant,{{id=item,quantity=qty}},false),'Insufficient available wholesale stock') end
  need(U([[INSERT INTO frontier_market_exchange_orders(id,character_id,owner_type,owner_id,wagon_id,account_id,merchant,item_id,direction,quantity,unit_minor,amount,reserve_qty,state)
   VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?)]],{id,who,typ,owner,wagon,account,merchant,item,kind,qty,priceNow,qty*priceNow,reserve,kind=='buy' and 'pay' or 'goods'})==1,'Order not saved')
  local row=advance(id)
  return (row and row.state=='done' and (kind=='buy' and 'Purchased and loaded ' or 'Sold ')..qty..' × '..item..' for '..string.format('%.2f USD',qty*priceNow/100) or row and row.state=='failed' and ('Order failed: '..tostring(row.issue)) or 'Order saved; settlement pending. Check Counter receipts.')
 end)
 busy=false;nextRead=0
 if not ok then return false,tostring(result) end
 return true,result
end)

exports('MarketDepotPoint',function(id)
 local caller=GetInvokingResource()
 if caller~='frontier_trade' and caller~='frontier_logistics' then return nil end
 local p=C.depotPoints[id];local m=C.merchants[id]
 if p and m then return {id=id,name=m.name,x=p.x,y=p.y,z=p.z,ownerType='market',ownerId=id} end
end)
exports('AtMarketDepot',function(src,id)
 if GetInvokingResource()~='frontier_trade' then return false end
 local p=C.depotPoints[id];if not p then return false end
 local ok,pos=I:MarketExchangePosition(src)
 return ok and R.near(pos,p,C.harbour.reach)==true
end)
RegisterNetEvent('frontier_market:depotList',function()
 local src=source
 if not exports.frontier_core:GetPlayerCharacterId(src) then return end
 local out={}
 for id,p in pairs(C.depotPoints) do
  -- Existing retail shop NPCs remain separate; only wholesale counters get a new ped.
  if C.primary[id] or C.wholesaleManufacturers[id] or C.exportBuyers[id] or id==C.harbour.id then
   out[#out+1]={id=id,name=C.merchants[id].name,region=C.merchants[id].region,x=p.x,y=p.y,z=p.z}
  end
 end
 TriggerClientEvent('frontier_market:depotList',src,out)
end)
