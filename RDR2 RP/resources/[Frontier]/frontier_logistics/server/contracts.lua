local L=LogisticsRuntime
local C=L.C
local terminal={complete=true,cancelled=true,failed=true}
local function contract(id)
 if type(id)=='string' and #id==36 and id:match('^[a-f0-9-]+$') then return L.S('SELECT * FROM fl_contracts WHERE id=?',{id}) end
end
local function update(c,state,issue)
 L.U('UPDATE fl_contracts SET state=?,issue=? WHERE id=? AND state=?',{state,tostring(issue or ''):sub(1,255),c.id,c.state})
end
local function authority(src,typ,id,perm)
 return typ=='character' and L.cid(src)==id or typ=='company' and L.B:HasCompanyPermission(id,L.cid(src),perm)==true or typ=='employment' and L.employmentAuthorized and L.employmentAuthorized(src,id)~=nil
end
local function stock(src,id,perm,all)
 for _,s in ipairs(L.B:LogisticsStock(src,all)) do if s.id==id and s[perm] then return s end end
end
local function freightPoint(c,origin)
 if c.customer_type=='market' then local d=json.decode(c.payload);return origin and d.origin or d.destination end
 return L.B:LogisticsStockPoint(origin and c.origin_id or c.destination_id)
end
local function nearStock(src,w,c,origin)
 local p=freightPoint(c,origin)
 local reach=c.carrier_type=='employment' and C.EmploymentReach or C.InteractionDistance
 return p and w and w.state=='world' and L.near(src,p,reach) and L.near(src,L.point(w),reach) and L.dist(p,L.point(w))<=C.LoadDistance and L.stationary(w)
end
local function reservePlan(src,origin,route,lines,key,revision)
 local ok,box=L.I:LogisticsRead('s_'..origin);L.check(ok,'Origin stock unavailable')
 L.check(revision~=nil and revision==box.revision,'Origin stock changed; refresh and select cargo again')
 local found,freight=L.I:LogisticsRead(route);L.check(found,'Freight hold unavailable')
 L.check(type(lines)=='table' and #lines>=1 and #lines<=60,'Select cargo stacks')
 local bySlot={};for _,s in ipairs(box.slots) do bySlot[s.slot]=s end
 local plan={lines={},revisions={['s_'..origin]=box.revision,[route]=freight.revision},fingerprint='freight:'..key}
 for _,v in ipairs(lines) do
  L.check(type(v)=='table' and L.R.integer(v.slot,1,200) and L.R.integer(v.quantity,1,10000),'Invalid freight quantity')
  local s=bySlot[v.slot];L.check(s,'Source stack missing')
  plan.lines[#plan.lines+1]={from='s_'..origin,to=route,slot=s.slot,item=s.item,instance=s.instance,metadata=s.metadata,quantity=v.quantity}
 end
 local valid,metrics=L.I:LogisticsPlan('lg:'..key..':reserve',plan,true);L.check(valid,metrics)
 return plan,metrics
end
function L.createContract(src,d)
 local origin=stock(src,d.origin,'retrieve',false);local dest=stock(src,d.destination,'deposit',true)
 L.check(origin and dest and origin.id~=dest.id,'Select an accessible origin and destination warehouse')
 L.check(origin.ownerType==dest.ownerType and origin.ownerId==dest.ownerId,'Both warehouses must belong to the customer')
 L.check(authority(src,origin.ownerType,origin.ownerId,'trade'),'Trade permission required')
 local reward=tonumber(d.reward);local hours=tonumber(d.hours)
 L.check(L.R.integer(reward,1,1000000) and L.R.integer(hours,1,168),'Invalid reward or deadline')
 local bank=L.account(src,origin.ownerType,origin.ownerId,'finance');L.check(bank,'Finance permission required')
 local id=L.uuid(true);local route=L.freightRoute(id)
 L.check(L.I:LogisticsEnsure(route,60,1200000),'Freight hold unavailable')
 local plan,metrics=reservePlan(src,origin.id,route,d.lines,id,d.revision)
 L.U("INSERT INTO fl_contracts(id,customer_type,customer_id,customer_bank,origin_id,destination_id,reward,payload,state,deadline,created_at) VALUES(?,?,?,?,?,?,?,?,'fund',?,?)",{id,origin.ownerType,origin.ownerId,bank,origin.id,dest.id,reward,json.encode({plan=plan,grams=metrics.grams,units=metrics.units}),L.now()+hours*3600,L.now()})
 return id
end
function L.acceptContract(src,w,id)
 local c=contract(id);L.check(c and c.state=='open' and tonumber(c.deadline)>L.now(),'Contract unavailable')
 L.check(w and (not w.rental or w.rental.expires>L.now()) and w.state=='world' and L.right(src,w,'trade') and L.licensed(w.owner_type,w.owner_id),'Licensed carrier wagon with active rental required')
 L.check(L.near(src,L.point(w),C.InteractionDistance) and L.stationary(w) and not L.wagonBusy(w.id),'Approach your stationary wagon')
 L.check(c.customer_type~=w.owner_type or c.customer_id~=w.owner_id,'Cannot carry your own paid contract')
 if w.owner_type=='employment' then
  L.check(c.customer_type=='market','Company loan wagons carry market freight only')
  L.check(L.employmentCanDispatch(src,w.owner_id),'Complete current work or end duty')
 end
 L.check(#L.freight(w.id)==0,'Only one freight contract per wagon')
 local ok,b=L.I:LogisticsRead(L.route(w.id));local got,f=L.I:LogisticsRead(L.freightRoute(c.id))
 L.check(ok and got and b.weight+f.weight<=b.weightLimit and #b.slots+#f.slots<=b.capacity,'Not enough free wagon capacity')
 local bank=L.account(src,w.owner_type,w.owner_id,'trade');L.check(bank,'Carrier account unavailable')
 local d=json.decode(c.payload)
 local due=c.customer_type=='market' and L.now()+(d.pickupSeconds or 43200) or c.deadline
 if w.owner_type=='employment' then
  L.check(L.U("UPDATE fl_contracts SET state='pickup',carrier_type=?,carrier_id=?,carrier_bank=?,carrier_actor=?,wagon_id=?,deadline=?,employment_started=?,employment_picked=0,employment_delivered=0 WHERE id=? AND state='open' AND deadline>?",{w.owner_type,w.owner_id,bank,L.cid(src),w.id,due,L.now(),c.id,L.now()})==1,'Contract no longer available')
  L.U("UPDATE frontier_employment_shifts SET last_action=? WHERE id=? AND state='active'",{L.now(),w.owner_id})
 else
  L.check(L.U("UPDATE fl_contracts SET state='pickup',carrier_type=?,carrier_id=?,carrier_bank=?,carrier_actor=?,wagon_id=?,deadline=? WHERE id=? AND state='open' AND deadline>?",{w.owner_type,w.owner_id,bank,L.cid(src),w.id,due,c.id,L.now()})==1,'Contract no longer available')
 end
 if GetResourceState('frontier_character')=='started' then pcall(function()exports.frontier_character:QuestProgress(L.cid(src),'freight_accept')end)end
 L.broadcastWagon(w)
end
-- Opt-in dispatch for an existing licensed wagon. Does not fabricate orders, stock or a loan vehicle.
function L.dispatchNext(src,w)
 L.check(w and (not w.rental or w.rental.expires>L.now()) and w.state=='world' and L.right(src,w,'trade') and L.licensed(w.owner_type,w.owner_id),'Licensed carrier wagon with active rental required')
 L.check(L.near(src,L.point(w),C.InteractionDistance) and L.stationary(w) and not L.wagonBusy(w.id),'Approach your stationary wagon')
 L.check(#L.freight(w.id)==0,'Complete current freight before requesting another assignment')
 if w.owner_type=='employment' then L.check(L.employmentCanDispatch(src,w.owner_id),'Complete current work or end duty') end
 local ok,b=L.I:LogisticsRead(L.route(w.id));L.check(ok,'Wagon cargo unavailable')
 local rows=L.Q("SELECT id,payload,deadline FROM fl_contracts WHERE customer_type='market' AND state='open' AND deadline>? ORDER BY deadline,id LIMIT 40",{L.now()}) or {}
 local candidates={}
 for _,c in ipairs(rows)do
  local decoded,d=pcall(json.decode,c.payload)
  if decoded and type(d)=='table' then candidates[#candidates+1]={id=c.id,point=d.origin,deadline=c.deadline} end
 end
 local at=L.point(w);L.check(at and L.stationary(w) and L.near(src,at,C.InteractionDistance),'Wagon moved; retry while stationary')
 for _,c in ipairs(L.R.dispatchRank(candidates,at,L.now()))do
  local got,f=L.I:LogisticsRead(L.freightRoute(c.id))
  if got and (w.owner_type~='employment' or c.distance<=2500^2) and b.weight+f.weight<=b.weightLimit and #b.slots+#f.slots<=b.capacity then
   L.acceptContract(src,w,c.id)
   return 'Market freight assigned. Open Active deliveries to mark pickup.'
  end
 end
 L.check(false,'No suitable market freight currently available')
end
function L.contractAction(src,w,id,a)
 local c=contract(id);L.check(c,'Contract unavailable')
 if a=='stealFreight' then
  L.check(w and c.wagon_id==w.id and c.state=='in_transit' and not L.right(src,w,'trade') and tonumber(w.locked)==0 and L.access(src,w,'retrieve') and not L.wagonBusy(w.id),'Unlocked loaded wagon required')
  update(c,'steal','Freight stolen from wagon');if GetResourceState('frontier_sheriff')=='started' then pcall(function()exports.frontier_sheriff:RecordVerifiedOffence(src,'theft','Stolen freight from a registered transport contract.')end)end;return
 end
 if a=='cancelContract' then
  L.check(authority(src,c.customer_type,c.customer_id,'trade') and c.state=='open','Only unaccepted contracts may be cancelled')
  update(c,'return');return
 end
 L.check(w and w.state=='world' and c.wagon_id==w.id and authority(src,c.carrier_type,c.carrier_id,'trade') and L.right(src,w,'trade') and L.near(src,L.point(w),c.carrier_type=='employment' and C.EmploymentReach or C.InteractionDistance) and L.stationary(w) and not L.wagonBusy(w.id),'Approach your stationary carrier wagon')
 if a=='pickup' then
  L.check(c.state=='pickup' and tonumber(c.deadline)>L.now() and nearStock(src,w,c,true),'Approach origin with the assigned wagon before deadline')
  -- Cargo was frozen at order creation. Pickup associates the reserved hold with the physical wagon.
  if c.carrier_type=='employment' then
   L.check(L.U("UPDATE fl_contracts SET state='in_transit',employment_picked=?,deadline=? WHERE id=? AND state='pickup'",{L.now(),L.now()+7200,c.id})==1,'Assignment changed')
   L.U("UPDATE frontier_employment_shifts SET last_action=? WHERE id=? AND state='active'",{L.now(),c.carrier_id})
  else update(c,'in_transit') end;L.broadcastWagon(w)
 elseif a=='deliver' then
  L.check(c.state=='in_transit' and nearStock(src,w,c,false),'Approach destination with the assigned wagon')
  if c.carrier_type=='employment' then
   L.check(tonumber(c.deadline)>L.now() and L.employmentTransitValid(c),'Travel to the destination with the company wagon before the deadline')
   L.check(L.U("UPDATE fl_contracts SET state='deliver',employment_delivered=? WHERE id=? AND state='in_transit'",{L.now(),c.id})==1,'Assignment changed')
  else update(c,'deliver') end
 elseif a=='abandonContract' then
  L.check(c.state=='pickup','Loaded freight must be delivered or returned to origin')
  update(c,'return')
 elseif a=='returnFreight' then
  L.check(c.state=='in_transit' and nearStock(src,w,c,true),'Return freight at its original warehouse')
  update(c,'return')
 else L.check(false,'Unknown contract action') end
end
function L.contractView(src,w)
 local who=L.cid(src);local out={}
 for _,c in ipairs(L.Q("SELECT * FROM fl_contracts WHERE state NOT IN ('complete','cancelled','failed') ORDER BY created_at DESC LIMIT 100")) do
  local customer=authority(src,c.customer_type,c.customer_id,'trade')
  local carrier=c.carrier_id and authority(src,c.carrier_type,c.carrier_id,'trade')
  local theft=w and c.wagon_id==w.id and c.state=='in_transit' and not L.right(src,w,'trade') and tonumber(w.locked)==0
  if c.state=='open' or customer or carrier or theft then
   local d=json.decode(c.payload);local origin=freightPoint(c,true);local dest=freightPoint(c,false)
   out[#out+1]={id=c.id,market=c.customer_type=='market',state=c.state,origin=origin and origin.name or c.origin_id,destination=dest and dest.name or c.destination_id,
    originPoint=origin,destinationPoint=dest,reward=c.reward,deadline=c.deadline,grams=d.grams,units=d.units,customer=customer,carrier=carrier==true,wagon=c.wagon_id,issue=c.issue,
    canSteal=theft==true,canAccept=w and (not w.rental or w.rental.expires>L.now()) and c.state=='open' and tonumber(c.deadline)>L.now() and (c.customer_type~=w.owner_type or c.customer_id~=w.owner_id) and L.right(src,w,'trade') and L.licensed(w.owner_type,w.owner_id) or false}
  end
 end
 return out
end

local function marketFreightMark(c,state)
 L.check(MySQL.transaction.await({
  {query="UPDATE frontier_market_freight SET state=? WHERE id=? AND state='pending'",values={state,c.id}},
  {query="UPDATE frontier_trade_deliveries d JOIN frontier_market_freight f ON f.delivery_id=d.id SET d.claimed_at=UTC_TIMESTAMP() WHERE f.id=? AND d.claimed_at IS NULL",values={c.id}}
 }),'Could not confirm freight delivery')
end
local function marketFreight(c,d)
 if c.state=='fund' then
  local paid,why=L.ECO:MarketFreightPayment(c.id,'fund')
  if paid then update(c,'reserve')
  elseif why=='insufficient_funds' then update(c,'direct','Buyer cannot fund carrier; NPC fallback')
  else L.check(false,why) end
 elseif c.state=='reserve' then
  local ok,e=L.I:MarketFreightMove(c.id,'reserve');L.check(ok,e)
  L.U("UPDATE fl_contracts SET state='open',deadline=?,issue='' WHERE id=? AND state='reserve'",{L.now()+(d.waitSeconds or 900),c.id})
 elseif (c.state=='open' or c.state=='pickup' or (c.carrier_type=='employment' and c.state=='in_transit')) and tonumber(c.deadline)<=L.now() then
  update(c,'fallback','Unassigned or missed pickup; NPC carrier')
 elseif c.state=='return' then
  update(c,'fallback','Returned to origin; NPC carrier')
 elseif c.state=='deliver' or c.state=='fallback' or c.state=='direct' then
  local ok,e=L.I:MarketFreightMove(c.id,c.state);L.check(ok,e)
  marketFreightMark(c,'arrived')
  local nextState=c.state=='deliver' and 'pay' or c.state=='direct' and 'complete' or 'market_refund'
  update(c,nextState,c.state=='deliver' and '' or 'NPC fallback delivered')
  local w=c.wagon_id and L.wagon(c.wagon_id);if w then L.broadcastWagon(w) end
 elseif c.state=='pay' then
  local ok,e=L.ECO:MarketFreightPayment(c.id,'pay');L.check(ok,e);update(c,'xp')
 elseif c.state=='xp' then
  local ok,e=L.K:GrantXP(c.carrier_actor,'transportation',math.min(1000,math.max(10,math.floor(d.grams/10000))),c.id);L.check(ok,e)
  if c.carrier_type=='employment' then L.finishEmploymentFreight(c) else update(c,'complete') end
 if GetResourceState('frontier_character')=='started' then pcall(function()exports.frontier_character:QuestProgress(c.carrier_actor,'freight_deliver')end)end
 elseif c.state=='steal' then
  local w=L.wagon(c.wagon_id);L.check(w and (w.state=='world' or w.state=='wreck_pending'),'Wagon unavailable')
  local ok,e=L.I:LogisticsMoveAll('lg:'..c.id..':steal',L.freightRoute(c.id),L.route(w.id));L.check(ok,e)
  update(c,'refund','Freight stolen; carrier not paid');L.broadcastWagon(w)
 elseif c.state=='refund' or c.state=='market_refund' then
  if c.state=='refund' then marketFreightMark(c,'lost') end
  local ok,e=L.ECO:MarketFreightPayment(c.id,'refund');L.check(ok,e);update(c,c.state=='refund' and 'cancelled' or 'complete',c.issue)
 end
end
local marketCursor,playerCursor,nextMarket='','',0
function L.contractTick()
 local due="state NOT IN ('complete','cancelled','failed','wreck') AND (state NOT IN ('open','pickup','in_transit') OR (state IN ('open','pickup') AND deadline<=UNIX_TIMESTAMP()) OR (carrier_type='employment' AND state='in_transit' AND deadline<=UNIX_TIMESTAMP()))"
 local rows=L.Scan("SELECT * FROM fl_contracts WHERE customer_type<>'market' AND "..due.." ORDER BY (id<=?),id LIMIT 3",{playerCursor},60) or {}
 if L.now()>=nextMarket then
  local market=L.Scan("SELECT * FROM fl_contracts WHERE customer_type='market' AND "..due.." ORDER BY (id<=?),id LIMIT 2",{marketCursor},60)
  nextMarket=L.now()+5
  for _,c in ipairs(market or {}) do rows[#rows+1]=c end
 end
 for _,c in ipairs(rows) do
  if c.customer_type=='market' then marketCursor=c.id else playerCursor=c.id end
  local ok,err=pcall(function()
   local d=json.decode(c.payload)
   if c.customer_type=='market' then marketFreight(c,d);return end
   if c.state=='fund' then
    local paid,why=L.ECO:FundTradeHold(c.id,c.customer_id,tonumber(c.customer_bank),tonumber(c.reward))
    if paid then update(c,'reserve') elseif why=='insufficient_funds' then update(c,'failed',why) else L.check(false,why) end
   elseif c.state=='reserve' then
    local moved,why=L.I:LogisticsPlan('lg:'..c.id..':reserve',d.plan,false)
    if moved then update(c,'open')
    elseif why=='conflict' or why=='forbidden' or why=='weight' or why=='slots' or why=='capacity' or why=='insufficient_stock' then update(c,'refund','Stock changed: '..tostring(why))
    else L.check(false,why) end
   elseif (c.state=='open' or c.state=='pickup') and tonumber(c.deadline)<=L.now() then
    update(c,'return','Pickup deadline expired')
   elseif c.state=='return' then
    local p=L.B:LogisticsStockPoint(c.origin_id);L.check(p and p.ownerType==c.customer_type and p.ownerId==c.customer_id,'Original warehouse unavailable; restore it for freight recovery')
    local moved,why=L.I:LogisticsMoveAll('lg:'..c.id..':return',L.freightRoute(c.id),'s_'..c.origin_id)
    L.check(moved,why);update(c,'refund')
    local w=c.wagon_id and L.wagon(c.wagon_id);if w then L.broadcastWagon(w) end
   elseif c.state=='steal' then
    local w=L.wagon(c.wagon_id);L.check(w and (w.state=='world' or w.state=='wreck_pending'),'Wagon unavailable')
    local moved,why=L.I:LogisticsMoveAll('lg:'..c.id..':steal',L.freightRoute(c.id),L.route(w.id));L.check(moved,why)
    update(c,'refund','Freight stolen; carrier not paid');L.broadcastWagon(w)
   elseif c.state=='deliver' then
    local p=L.B:LogisticsStockPoint(c.destination_id);L.check(p and p.ownerType==c.customer_type and p.ownerId==c.customer_id,'Destination unavailable; restore warehouse')
    local moved,why=L.I:LogisticsMoveAll('lg:'..c.id..':deliver',L.freightRoute(c.id),'s_'..c.destination_id)
    L.check(moved,why);update(c,'pay')
    local w=c.wagon_id and L.wagon(c.wagon_id);if w then L.broadcastWagon(w) end
   elseif c.state=='pay' then
    local paid,why=L.ECO:PayTradeDelivery(c.id,c.id,c.carrier_id,tonumber(c.carrier_bank),tonumber(c.reward));L.check(paid,why)
    update(c,'xp')
   elseif c.state=='xp' then
    local granted,why=L.K:GrantXP(c.carrier_actor,'transportation',math.min(1000,math.max(10,math.floor(d.grams/10000))),c.id)
    L.check(granted,why);update(c,'complete')
 if GetResourceState('frontier_character')=='started' then pcall(function()exports.frontier_character:QuestProgress(c.carrier_actor,'freight_deliver')end)end
   elseif c.state=='refund' then
    local paid,why=L.ECO:ReleaseTradeHold(c.id,c.customer_id,tonumber(c.customer_bank),tonumber(c.reward));L.check(paid,why)
    update(c,'cancelled',c.issue)
   end
  end)
  if not ok then local msg=tostring(err):sub(1,255);if msg~=c.issue then L.U('UPDATE fl_contracts SET issue=? WHERE id=?',{msg,c.id}) end end
 end
end
exports('StockBound',function(id)
 if GetInvokingResource()~='frontier_business' or not L.ready then return true end
 return L.V("SELECT id FROM fl_contracts WHERE (origin_id=? OR destination_id=?) AND state NOT IN ('complete','cancelled','failed') LIMIT 1",{id,id})~=nil
end)
