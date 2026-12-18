local C,R=HorseConfig,HorseRules
local E='frontier_horses:'
local core,eco,inv,biz=exports.frontier_core,exports.frontier_economy,exports.frontier_inventory,exports.frontier_business
local Q,S,U,V=MySQL.query.await,MySQL.single.await,MySQL.update.await,MySQL.scalar.await
local ready,busy=false,false
local startupStage,startupError='Waiting for database',nil
local lastStartupLog=nil
local active,leases,views,rate={}, {}, {}, {}
local function check(ok,msg) if not ok then error(msg or 'Denied',0) end;return ok end
local function cid(src) return core:GetPlayerCharacterId(src) end
local function tell(src,msg) if src then TriggerClientEvent(E..'notice',src,tostring(msg)) else print('[frontier_horses] '..tostring(msg)) end end
local function uuid() return FrontierState and FrontierState.uuid() or V('SELECT LOWER(UUID())') end
local function pos(src)
 local p=GetPlayerPed(src);if p==0 or GetPlayerRoutingBucket(src)~=0 or not cid(src) then return end
 if GetResourceState('frontier_medical')=='started' and not exports.frontier_medical:CanAct(src) then return end
 local v=GetEntityCoords(p);return {x=v.x,y=v.y,z=v.z}
end
local function nearest(p,r)
 local best,dist=nil,r or math.huge
 for id,s in pairs(C.sites) do local d=R.distance(p,s);if d<dist then best,dist=id,d end end
 return best
end
local function localStable(src)
 local p=pos(src);local sites={};for id,s in pairs(C.sites) do sites[id]=s end
 if GetResourceState('frontier_property')=='started' then
  for _,s in ipairs(exports.frontier_property:TransportStables(src)) do sites[s.id]=s end
 end
 local best,dist=nil,math.huge
 for id,s in pairs(sites) do local d=R.distance(p,s);if d<dist and d<=(s.private and 8 or C.reach) then best,dist=id,d end end
 return best,sites
end
local function draftReservations(site,wid)
 return tonumber(V([[SELECT COUNT(*) FROM fl_harnesses a JOIN fl_jobs j ON j.wagon_id=a.wagon_id JOIN frontier_horses h ON h.id=a.horse_id WHERE j.kind='transfer' AND j.state='transport_service' AND JSON_UNQUOTE(JSON_EXTRACT(j.payload,'$.stable'))=? AND h.stable<>? AND j.wagon_id<>?]],{site,site,wid or ''}))
end
local function space(site,s,hid)
 if not s.private then return true end
 local n=tonumber(V("SELECT COUNT(*) FROM frontier_horses WHERE stable=? AND status IN ('stored','out') AND id<>?",{site,hid or ''})) or s.horses
 local reserved=tonumber(V("SELECT COUNT(*) FROM frontier_horse_orders WHERE state IN ('payment','apply','refund') AND JSON_UNQUOTE(JSON_EXTRACT(payload,'$.stable'))=? AND JSON_UNQUOTE(JSON_EXTRACT(payload,'$.horse'))<>?",{site,hid or ''})) or s.horses
 return n+reserved+(draftReservations(site) or s.horses)<s.horses
end
local function horse(id) return R.id(id) and S('SELECT * FROM frontier_horses WHERE id=?',{id}) end
local function rec(h)
 local d=json.decode(h.record);d.gear=d.gear or {};d.name=h.name
 -- Foals continue to mature in public boarding, even if their owner is offline.
 local age=tonumber(d.age) or C.adultAge;d.age=math.max(age,math.min(C.adultAge,age+math.max(0,os.time()-(tonumber(h.updated) or os.time()))))
 return d
end
local function allowed(src,h)
 local who=cid(src);if who and h and h.record then local d=json.decode(h.record);if d.rental and d.rental.renter then return d.rental.renter==who end end
 return who and h and ((h.owner_type=='character' and h.owner_id==who) or (h.owner_type=='company' and biz:HasCompanyPermission(h.owner_id,who,'trade')))
end
local function assigned(id) return V('SELECT wagon_id FROM fl_harnesses WHERE horse_id=?',{id}) end
local function pending(id)
 return V("SELECT id FROM frontier_horse_orders WHERE state IN ('payment','apply','refund') AND JSON_UNQUOTE(JSON_EXTRACT(payload,'$.horse'))=? LIMIT 1",{id})
  or V("SELECT id FROM fl_transport_offers WHERE active_asset=? AND state IN ('open','payment') LIMIT 1",{id})
end
local function save(h,d) U('UPDATE frontier_horses SET record=?,updated=? WHERE id=?',{json.encode(d),os.time(),h.id}) end
local function run(src,fn)
 if not ready then
  if src then tell(src,'Stables initializing: '..startupStage..'. See server console for details.') end
  return
 end
 if busy then if src then tell(src,'Stables are processing another transaction. Try again shortly.') end;return end
 busy=true;local ok,e=pcall(fn);busy=false
 if not ok then print('[frontier_horses] Operation failed: '..tostring(e));if src then tell(src,e) end end
end

local function marketStock(site)
 local region=C.market.regions[site];if not region then return {} end
 local now=os.time()
 -- Failed payments release the exact reserved animal. Successful orders remove it.
 U([[UPDATE frontier_horse_stock s JOIN frontier_horse_orders o ON o.id=s.order_id
 SET s.state='open',s.order_id=NULL WHERE s.stable=? AND s.state='reserved' AND o.state='failed']],{site})
 local due=tonumber(V('SELECT next_rotation FROM frontier_horse_stock_clock WHERE stable=?',{site}))
 if due and due<=now then
  local rows=Q("SELECT id FROM frontier_horse_stock WHERE stable=? AND state='open' ORDER BY created,id",{site})
  for i=1,math.min(#rows,math.random(1,2)) do
   local n=math.random(1,#rows);U("DELETE FROM frontier_horse_stock WHERE id=? AND state='open'",{rows[n].id});table.remove(rows,n)
  end
 end
 if not due or due<=now then U('INSERT INTO frontier_horse_stock_clock(stable,next_rotation) VALUES(?,?) ON DUPLICATE KEY UPDATE next_rotation=VALUES(next_rotation)',{site,now+math.random(C.market.intervalMin,C.market.intervalMax)}) end
 local count=tonumber(V("SELECT COUNT(*) FROM frontier_horse_stock WHERE stable=? AND state IN ('open','reserved')",{site})) or 0
 for i=count+1,region.size do
  local d=R.makeOffer(site);local id=uuid():gsub('-','')
  U("INSERT INTO frontier_horse_stock(id,stable,data,state,created) VALUES(?,?,?,'open',?)",{id,site,json.encode(d),now})
 end
 local out={}
 for _,row in ipairs(Q("SELECT id,data FROM frontier_horse_stock WHERE stable=? AND state='open' ORDER BY created,id",{site})) do local d=json.decode(row.data);d.appearance=C.appearance[d.model];out[row.id]=d end
 return out
end
local function view(src,site)
 local current,sites=localStable(src);if not site or current~=site then views[src]=nil;return end
 local location=sites[site]
 local who=cid(src);local ok,a=eco:GetCharacterAccounts(src);check(ok and a.characterId==who,'Cash unavailable')
 local list={}
 for _,h in ipairs(Q("SELECT * FROM frontier_horses WHERE status<>'dead' ORDER BY name,id")) do
  if allowed(src,h) then local d=rec(h);d.tags=d.tags or (C.market.profiles[d.breed] and C.market.profiles[d.breed].tags);d.breedName=C.breeds[d.breed] and C.breeds[d.breed].name or d.breed;d.id=h.id;d.name=h.name;d.model=h.model;d.appearance=C.appearance[h.model:lower()];d.ownerType=h.owner_type;d.ownerId=h.owner_id;d.stable=h.stable;d.status=h.status;d.assigned=assigned(h.id);d.pending=not not pending(h.id);list[#list+1]=d end
 end
 for _,h in ipairs(list)do if h.ownerType=='character' and h.ownerId==who or (h.rental and h.rental.renter==who) then if GetResourceState('frontier_character')=='started' then pcall(function()exports.frontier_character:QuestProgress(who,'horse_get')end)end;break end end
 local gear={};for id,d in pairs(C.equipment) do local ok,n=inv:GetItemCount(src,id);gear[id]={name=d.name,price=d.price,slot=d.slot,owned=ok and n or 0} end
 local listings,companies={},{}
 local ok,l=pcall(function() return exports.frontier_farming:PublicHorseListings(src) end)
 if ok and type(l)=='table' then listings=l else print('[frontier_horses] Ranch listings unavailable: '..tostring(l)) end
 local ok,c=pcall(function() return biz:HorseCompanies(who) end)
 if ok and type(c)=='table' then companies=c else print('[frontier_horses] Company purchases unavailable: '..tostring(c)) end
 for _,h in ipairs(listings) do if type(h.model)=='string' then h.appearance=C.appearance[h.model:lower()] end end
 local offers=marketStock(site)
 local rentals={};if not location.private then for _,k in ipairs({'morgan','kentucky','standardbred','turkoman'}) do local b,p=C.breeds[k],C.market.profiles[k];rentals[#rentals+1]={breed=k,name=b.name,model=b.model,genes=b.genes,tags=p.tags,rate=p.rent,deposit=p.deposit,appearance=C.appearance[b.model]} end end
 if location.private then
  offers={};listings={}
  if location.public then
   U([[UPDATE fl_transport_offers o JOIN frontier_horse_orders j ON j.id=JSON_UNQUOTE(JSON_EXTRACT(o.details,'$.order')) SET o.state='open',o.buyer_id='',o.buyer_type='',o.buyer_bank=0 WHERE o.kind='horse' AND o.mode='rent' AND o.state='payment' AND j.state='failed' AND o.stable=?]],{site})
   for _,o in ipairs(Q("SELECT * FROM fl_transport_offers WHERE kind='horse' AND mode='rent' AND stable=? AND state='open' ORDER BY created,id",{site})) do local d=json.decode(o.details);d.offer=o.id;d.rate=tonumber(o.price);d.deposit=tonumber(o.deposit);d.appearance=C.appearance[d.model];d.own=o.seller_type=='character' and o.seller_id==who or o.seller_type=='company' and biz:HasCompanyPermission(o.seller_id,who,'trade');rentals[#rentals+1]=d end
  end
 end
 local v={site=site,who=who,ticket=uuid(),offers=offers};views[src]=v
 if GetResourceState('frontier_character')=='started' then pcall(function()exports.frontier_character:QuestProgress(who,'stable_visit')end)end
 TriggerClientEvent(E..'view',src,{ticket=v.ticket,site=site,sites=sites,private=location.private,work=location.work,manage=location.manage,public=location.public,capacity=location.horses,horses=list,breeds=offers,rentals=rentals,rentalHours=C.rentalHours,now=os.time(),gear=gear,listings=listings,companies=companies,cash=a.cash.balance_minor,carePrice=C.carePrice,healPrice=C.healPrice,transferPrice=C.transferPrice})
end
local function finishOrder(o)
 local p=json.decode(o.payload);local amount,account=tonumber(o.amount),tonumber(o.account)
 if o.state=='payment' then
  if amount>0 then
   local ok,e
   if o.kind=='buy' and p.ownerType=='company' then ok,e=biz:PayStableCompanyHorse(o.id)
   else ok,e=eco:DebitAccount(account,amount,{key='horse:'..o.id..':pay',reason='Stable purchase',reference=o.id}) end
   if not ok then if e=='insufficient_funds' or e=='insufficient_balance' then U("UPDATE frontier_horse_orders SET state='failed' WHERE id=?",{o.id}) end;return false,e end
  end
  U("UPDATE frontier_horse_orders SET state='apply' WHERE id=? AND state='payment'",{o.id});o.state='apply'
 end
 if o.state=='refund' then
  local ok,e=eco:CreditAccount(account,amount,{key='horse:'..o.id..':refund',reason='Stable refund',reference=o.id})
  if not ok then return false,e end
  U("UPDATE frontier_horse_orders SET state='failed' WHERE id=?",{o.id});return false,'Refunded'
 end
 if o.state~='apply' then return o.state=='done',o.state end
 if o.kind=='gear' or o.kind=='equip' or o.kind=='unequip' then
  local mode=(o.kind=='gear' or o.kind=='unequip') and 'grant' or 'take'
  local ok,e=inv:ShopBasket(o.actor,o.id,mode,p.basket)
  if not ok then
   if ({weight=true,slots=true,capacity=true,insufficient_stock=true,invalid_item=true,invalid_request=true,stack_conflict=true})[e] then
    U("UPDATE frontier_horse_orders SET state=? WHERE id=?",{amount>0 and 'refund' or 'failed',o.id})
   end
   return false,e
  end
 end
 local statements={}
 if o.kind=='buy' or o.kind=='rent' then
  statements[#statements+1]={query='INSERT IGNORE INTO frontier_horses(id,owner_type,owner_id,stable,status,model,name,record,updated) VALUES(?,?,?,?,?,?,?,?,?)',values={p.horse,p.ownerType or 'character',p.ownerId or o.actor,p.stable,'stored',p.model,p.name,json.encode(p.record),os.time()}}
   if p.offer then statements[#statements+1]={query="DELETE FROM frontier_horse_stock WHERE id=? AND order_id=? AND state='reserved'",values={p.offer,o.id}} end
 elseif o.kind=='rentPrivate' then
  statements[#statements+1]={query='UPDATE frontier_horses SET record=?,updated=? WHERE id=?',values={json.encode(p.record),os.time(),p.horse}}
  statements[#statements+1]={query="UPDATE fl_transport_offers SET state='done',active_asset=NULL WHERE id=? AND state='payment'",values={p.privateOffer}}
 elseif o.kind=='rentExtend' then
  statements[#statements+1]={query='UPDATE frontier_horses SET record=?,updated=? WHERE id=?',values={json.encode(p.record),os.time(),p.horse}}
 elseif o.kind=='rentReturn' then
  local refund=tonumber(p.refund) or 0
  if refund>0 then local ok,why=eco:CreditAccount(account,refund,{key='horse:'..o.id..':rental-return',reason='Horse rental refund',reference=o.id});if not ok then return false,why end end
  if p.provider then
   local ok,why=eco:HorseHireProvider(o.id);if not ok then return false,why end
   statements[#statements+1]={query="UPDATE frontier_horses SET record=?,stable=?,status='stored',updated=? WHERE id=?",values={json.encode(p.record),p.stable,os.time(),p.horse}}
  else statements[#statements+1]={query='DELETE FROM frontier_horses WHERE id=?',values={p.horse}} end
 elseif o.kind=='equip' or o.kind=='unequip' or o.kind=='care' or o.kind=='transfer' then
  statements[#statements+1]={query='UPDATE frontier_horses SET record=?,stable=?,updated=? WHERE id=?',values={json.encode(p.record),p.stable,os.time(),p.horse}}
 end
 statements[#statements+1]={query="UPDATE frontier_horse_orders SET state='done' WHERE id=?",values={o.id}}
 check(MySQL.transaction.await(statements),'Stable transaction pending')
 if o.kind=='buy' or o.kind=='rent' or o.kind=='rentPrivate' then if GetResourceState('frontier_character')=='started' then pcall(function()exports.frontier_character:QuestProgress(o.actor,'horse_get')end)end end
 return true,'Completed'
end
local function order(src,id,kind,amount,payload)
 local who=cid(src);local ok,a=eco:GetCharacterAccounts(src);check(ok and a.characterId==who,'Cash unavailable')
 local account=a.cash.id
 if kind=='buy' and payload.ownerType=='company' then
  account=check(biz:GetCompanyAccount(payload.ownerId,who,'withdraw'),'Company funding unavailable')
  check(biz:HasCompanyPermission(payload.ownerId,who,'trade'),'Company trade permission required')
 elseif amount>0 then check(a.cash.balance_minor>=amount,'Not enough cash') end
 local existing=S('SELECT * FROM frontier_horse_orders WHERE id=?',{id})
 if not existing then
  if payload.offer then
   check(V("SELECT id FROM frontier_horse_stock WHERE id=? AND stable=? AND state='open'",{payload.offer,payload.stable}),'This horse has already sold. Refresh the market.')
   check(MySQL.transaction.await({
    {query="UPDATE frontier_horse_stock SET state='reserved',order_id=? WHERE id=? AND state='open'",values={id,payload.offer}},
    {query="INSERT INTO frontier_horse_orders(id,actor,kind,state,account,amount,payload,created) VALUES(?,?,?,'payment',?,?,?,?)",values={id,who,kind,account,amount,json.encode(payload),os.time()}}
   }),'Horse reservation failed')
  elseif payload.privateOffer then
   check(V("SELECT id FROM fl_transport_offers WHERE id=? AND kind='horse' AND mode='rent' AND state='open'",{payload.privateOffer}),'Rental already reserved')
   check(MySQL.transaction.await({{query="UPDATE fl_transport_offers SET state='payment',buyer_type='character',buyer_id=?,buyer_bank=?,details=JSON_SET(details,'$.order',?) WHERE id=? AND state='open'",values={who,account,id,payload.privateOffer}},{query="INSERT INTO frontier_horse_orders(id,actor,kind,state,account,amount,payload,created) SELECT ?,?,?,'payment',?,?,?,? FROM fl_transport_offers WHERE id=? AND state='payment' AND buyer_id=? AND JSON_UNQUOTE(JSON_EXTRACT(details,'$.order'))=?",values={id,who,kind,account,amount,json.encode(payload),os.time(),payload.privateOffer,who,id}}}),'Hire reservation failed')
  else U("INSERT INTO frontier_horse_orders(id,actor,kind,state,account,amount,payload,created) VALUES(?,?,?,'payment',?,?,?,?)",{id,who,kind,account,amount,json.encode(payload),os.time()}) end
  existing=S('SELECT * FROM frontier_horse_orders WHERE id=?',{id})
 end
 check(existing and existing.actor==who,'Reservation changed. Refresh the stable.')
 return finishOrder(existing)
end
local function equip(src,h,item)
 local gear=C.equipment[item];check(gear,'Unknown equipment')
 local d=rec(h);check(not d.gear[gear.slot],'Equipment slot already occupied')
 local basket=json.encode({{id=item,quantity=1}});local id=uuid()
 local ok,e=inv:ShopBasket(cid(src),id,'previewTake',basket);check(ok,'You need '..gear.name..' in your satchel')
 d.gear[gear.slot]=item
 return order(src,id,'equip',0,{horse=h.id,record=d,stable=h.stable,basket=basket})
end
local function delete(ped) if ped and ped~=0 and DoesEntityExist(ped) then DeleteEntity(ped) end end
local function store(src,site,dead,reason)
 local m=active[src];if not m then return end
 local h=horse(m.id)
 if h then
  local d=rec(h)
  if dead==true then d.health=0;if m.department then d.serviceInjuryUntil=os.time()+C.service.healSeconds end end
  if m.department then site=h.stable end
  if reason=='city impound' then d.impounded={at=os.time(),stable=site} end
  local changed=U('UPDATE frontier_horses SET status=?,stable=?,record=?,updated=? WHERE id=?',{'stored',site or h.stable,json.encode(d),os.time(),h.id})
  if reason=='city impound' and (not changed or changed<1) then return false end
 end
 print(('[frontier_horses] Horse %s boarded: %s (injured=%s, clientHP=%s, serverHP=%s)'):format(m.id,reason or 'requested/cleanup',tostring(dead==true),tostring(m.lastHealth),tostring(m.lastServerHealth)))
 delete(m.ped);active[src]=nil;leases[src]=nil
 TriggerClientEvent(E..'stored',src)
 return true
end
local function spawn(src,h,serviceDepartment)
 check(not active[src] and not leases[src],'Board your current horse first')
 check(h and h.status=='stored' and (serviceDepartment and h.owner_type=='department' and h.owner_id==serviceDepartment or not serviceDepartment and allowed(src,h)) and not assigned(h.id) and not pending(h.id),'Horse unavailable')
 local d=rec(h);check(not d.rental or d.rental.expires>os.time(),'Rental expired. Return the horse at a public stable.');check(R.ride(d),'An adult, healthy horse with a saddle is required')
 d.impounded=nil
 local p=check(pos(src),'Cannot retrieve here')
 local _,sites=localStable(src);local home=sites[h.stable];if home and home.private then p=home.spawn end
 check(U("UPDATE frontier_horses SET status='out',record=?,updated=? WHERE id=? AND status='stored'",{json.encode(d),os.time(),h.id})==1,'Horse already in use')
 local token=uuid();local old={};for _,ped in ipairs(GetAllPeds()) do old[ped]=true end
 leases[src]={id=h.id,token=token,point={x=p.x+2,y=p.y,z=p.z+.2},model=h.model,untilTime=os.time()+C.spawnSeconds,old=old}
 active[src]={id=h.id,ped=0,actor=cid(src),last=os.time(),department=serviceDepartment}
 TriggerClientEvent(E..'spawn',src,{token=token,model=h.model,point=leases[src].point,horse=d,service=serviceDepartment~=nil})
end
RegisterNetEvent(E..'spawnAck',function(token,net)
 local src=source;run(src,function()
  local l=leases[src];check(l and l.token==token and os.time()<=l.untilTime and type(net)=='number','Invalid horse lease')
  local ped=NetworkGetEntityFromNetworkId(net);local deadline=GetGameTimer()+3000
  while (not ped or ped==0 or not DoesEntityExist(ped)) and GetGameTimer()<deadline do Wait(50);ped=NetworkGetEntityFromNetworkId(net) end
  check(ped and ped~=0 and DoesEntityExist(ped) and not l.old[ped] and GetEntityType(ped)==1 and NetworkGetEntityOwner(ped)==src,'Horse did not replicate')
  check(GetEntityModel(ped)==joaat(l.model) and GetEntityRoutingBucket(ped)==0 and R.distance(GetEntityCoords(ped),l.point)<12,'Horse validation failed')
  local m=active[src];m.ped=ped;m.net=net;m.token=token;m.acceptedAt=GetGameTimer();leases[src]=nil
  pcall(SetEntityOrphanMode,ped,2);Entity(ped).state:set('frontierHorse',l.id,true)
  local hh=horse(l.id);if hh then local d=rec(hh);Entity(ped).state:set('frontierHorseHud',{name=hh.name,health=d.health,care=d.care,training=d.training or 0},true) end
  TriggerClientEvent(E..'accepted',src,net,token)
 if m.actor==cid(src) then if GetResourceState('frontier_character')=='started' then pcall(function()exports.frontier_character:QuestProgress(m.actor,'horse_spawn')end)end end
 end)
end)
-- Only the accepted entity's current network-owning character may report samples.
-- This is telemetry, not an arbitrary client death or health mutation request.
RegisterNetEvent(E..'healthSample',function(token,net,h,dead)
 local src=source;local m=active[src]
 if not m or m.token~=token or m.net~=net or m.actor~=cid(src) or not m.ped or m.ped==0 then return end
 if not DoesEntityExist(m.ped) or NetworkGetEntityFromNetworkId(net)~=m.ped or NetworkGetEntityOwner(m.ped)~=src then return end
 if Entity(m.ped).state.frontierHorse~=m.id then return end
 R.healthSample(m,h,dead,GetGameTimer())
end)
local function serverHealth(p)
 local ok,h=pcall(GetEntityHealth,p)
 if ok and type(h)=='number' and h>=0 then return h end
end
RegisterNetEvent(E..'spawnFail',function(token) local src=source;run(src,function() if leases[src] and leases[src].token==token then store(src);tell(src,'Horse returned to its stable record; retry.') end end) end)
RegisterNetEvent(E..'open',function()local src=source;run(src,function() view(src,check(localStable(src),'Approach a stable.')) end)end)
RegisterNetEvent(E..'action',function(ticket,op,d)
 local src=source;run(src,function()
  local v=views[src];local current,sites=localStable(src);check(v and v.ticket==ticket and v.who==cid(src) and current==v.site,'Stable session expired')
  local location=sites[v.site];check(not location.private or location.work or (location.public and ({refresh=true,rentPrivate=true,rentReturn=true,rentExtend=true,retrieve=true,board=true,feed=true})[op]),'Stable access required for horse management')
  check(not location.private or (op~='buy' and op~='rent' and op~='buyRanch' and op~='gear' and op~='care' and op~='heal'),'NPC shop and services are only available at public stables')
  check(type(d)=='table','Invalid request')
  if op=='refresh' then return view(src,v.site) end
  if op~='buyRanch' then check(not S('SELECT id FROM ff_public_horse_sales WHERE id=?',{(ticket:gsub('-',''))}),'This ticket already has a ranch purchase. Refresh.') end
  if op=='buy' then
   check(not S('SELECT id FROM frontier_horse_orders WHERE id=?',{ticket}),'Order already submitted. Refresh.')
   local row=check(S("SELECT data FROM frontier_horse_stock WHERE id=? AND stable=? AND state='open'",{d.offer,v.site}),'Horse no longer available. Refresh.')
   local b=json.decode(row.data);check(v.offers[d.offer],'Refresh the market first')
   local id=ticket:gsub('-','');local record={id=id,breed=b.breed,sex=b.sex,age=b.age,years=b.years,genes=b.genes,tags=b.tags,model=b.model,health=b.health,care=b.care,training=b.training,trainedAt=0,neglectSeconds=0,gear={}}
   local ok,e=order(src,ticket,'buy',b.price,{offer=d.offer,horse=id,stable=v.site,model=b.model,name=b.name,record=record,ownerType=type(d.company)=='string' and d.company~='' and 'company' or 'character',ownerId=type(d.company)=='string' and d.company~='' and d.company or cid(src)});tell(src,ok and 'Horse purchased and boarded.' or e)
  elseif op=='listRental' then
   check(location.private and location.manage and location.public,'Enable your private dealership first')
   local hh=check(horse(d.id),'Horse unavailable');local recd=rec(hh)
   check(allowed(src,hh) and not recd.rental and hh.status=='stored' and hh.stable==v.site and not assigned(hh.id) and not pending(hh.id) and R.ride(recd) and recd.health>=90,'Board a healthy, saddled, unassigned horse here first')
   check(not recd.gear.bags and tonumber(V('SELECT COUNT(*) FROM frontier_inventory_slots WHERE container_id=?',{'s_horse_'..hh.id}))==0,'Remove bags and empty storage first')
   check(not V("SELECT id FROM frontier_market_specialty WHERE asset_id=? AND state IN ('open','pay','goods','settle','commission') LIMIT 1",{hh.id}),'Cancel NPC listing first')
   check(type(d.rate)=='number' and d.rate%1==0 and d.rate>=1 and d.rate<=100000 and type(d.deposit)=='number' and d.deposit%1==0 and d.deposit>=0 and d.deposit<=1000000,'Invalid rental pricing')
   local who=cid(src);local ok,a=eco:GetCharacterAccounts(src);check(ok and a.characterId==who,'Bank unavailable')
   local bank=a.bank.id;if hh.owner_type=='company' then bank=check(biz:GetCompanyAccount(hh.owner_id,who,'withdraw'),'Company finance permission required') end
   local details={name=hh.name,breed=recd.breed,breedName=C.breeds[recd.breed] and C.breeds[recd.breed].name or recd.breed,model=hh.model,genes=recd.genes,tags=recd.tags or (C.market.profiles[recd.breed] and C.market.profiles[recd.breed].tags),sex=recd.sex,years=recd.years,health=recd.health,training=recd.training,gear=recd.gear}
   check(U([[INSERT INTO fl_transport_offers(id,asset_id,active_asset,kind,mode,stable,seller_type,seller_id,seller_bank,target_id,price,deposit,state,details,created) VALUES(?,?,?,'horse','rent',?,?,?,?,'',?,?,'open',?,?)]],{uuid():gsub('-',''),hh.id,hh.id,v.site,hh.owner_type,hh.owner_id,bank,d.rate,d.deposit,json.encode(details),os.time()})==1,'Rental listing failed');tell(src,'Horse listed for hire.')
  elseif op=='cancelRental' then
   local o=check(S("SELECT * FROM fl_transport_offers WHERE id=? AND kind='horse' AND mode='rent' AND stable=? AND state='open'",{d.offer,v.site}),'Rental unavailable')
   check(allowed(src,{owner_type=o.seller_type,owner_id=o.seller_id}) and location.manage,'Listing owner required');U("UPDATE fl_transport_offers SET state='cancelled',active_asset=NULL WHERE id=? AND state='open'",{o.id});tell(src,'Rental listing cancelled.')
  elseif op=='rentPrivate' then
   check(location.private and location.public,'Private dealership required')
   local o=check(S("SELECT * FROM fl_transport_offers WHERE id=? AND kind='horse' AND mode='rent' AND stable=? AND state='open'",{d.offer,v.site}),'Rental no longer available')
   local who=cid(src);check(not allowed(src,{owner_type=o.seller_type,owner_id=o.seller_id}),'Cannot rent your own horse')
   check(not V([[SELECT id FROM frontier_horses WHERE (owner_type='character' AND owner_id=? AND JSON_EXTRACT(record,'$.rental') IS NOT NULL AND JSON_EXTRACT(record,'$.rental.renter') IS NULL) OR JSON_UNQUOTE(JSON_EXTRACT(record,'$.rental.renter'))=? LIMIT 1]],{who,who}),'Return existing rental first')
   check(not V("SELECT id FROM frontier_horse_orders WHERE actor=? AND kind IN ('rent','rentPrivate') AND state IN ('payment','apply','refund') LIMIT 1",{who}),'Rental pending')
   local hh=check(horse(o.asset_id),'Horse unavailable');local rr=rec(hh);check(hh.owner_type==o.seller_type and hh.owner_id==o.seller_id and hh.stable==v.site and hh.status=='stored' and not rr.rental and not assigned(hh.id) and R.ride(rr) and rr.health>=90,'Horse unavailable')
   local rate,deposit=tonumber(o.price),tonumber(o.deposit);local amount=check(R.rentalQuote(rate,deposit,d.hours),'Invalid hire duration')
   rr.rental={renter=who,home=v.site,provider=tonumber(o.seller_bank),providerType=o.seller_type,providerId=o.seller_id,rate=rate,deposit=deposit,fee=rate*d.hours,expires=os.time()+d.hours*3600,value=C.breeds[rr.breed] and C.breeds[rr.breed].price or 6500,initialHealth=rr.health}
   local ok,why=order(src,ticket,'rentPrivate',amount,{privateOffer=o.id,horse=hh.id,stable=v.site,record=rr});tell(src,ok and 'Rental ready. Retrieve under My horses.' or why)
  elseif op=='rent' then
   check(not S('SELECT id FROM frontier_horse_orders WHERE id=?',{ticket}),'Order already submitted. Refresh.')
   local b,p=C.breeds[d.breed],C.market.profiles[d.breed];check(b and p and d.breed~='shire','Rental breed unavailable')
   local amount=check(R.rentalQuote(p.rent,p.deposit,d.hours),'Invalid rental duration')
   local who=cid(src);check(not V([[SELECT id FROM frontier_horses WHERE (owner_type='character' AND owner_id=? AND JSON_EXTRACT(record,'$.rental') IS NOT NULL AND JSON_EXTRACT(record,'$.rental.renter') IS NULL) OR JSON_UNQUOTE(JSON_EXTRACT(record,'$.rental.renter'))=? LIMIT 1]],{who,who}),'Return your existing rental first')
   check(not V([[SELECT id FROM frontier_horse_orders WHERE actor=? AND kind IN ('rent','rentPrivate') AND state IN ('payment','apply','refund') LIMIT 1]],{who}),'Rental already pending')
   local id=ticket:gsub('-','');local record={id=id,breed=d.breed,model=b.model,sex='male',age=C.adultAge,years=5,genes=b.genes,tags=p.tags,health=100,care=100,training=0,gear={saddle='horse_saddle'},rental={rate=p.rent,deposit=p.deposit,fee=p.rent*d.hours,expires=os.time()+d.hours*3600,value=b.price}}
   local ok,why=order(src,ticket,'rent',amount,{horse=id,stable=v.site,model=b.model,name='Rental '..b.name,record=record});tell(src,ok and 'Rental ready. Retrieve it under My horses.' or why)
  elseif op=='buyRanch' then
   check(not S('SELECT id FROM frontier_horse_orders WHERE id=?',{ticket}),'This ticket already has an order. Refresh.')
   local ok,e=exports.frontier_farming:BuyPublicHorse(src,d,v.site,(ticket:gsub('-','')));tell(src,ok and 'Ranch horse purchased and boarded.' or e or 'Purchase pending. Refresh.')
  elseif op=='gear' then
   local g=check(C.equipment[d.item],'Unknown equipment');local basket=json.encode({{id=d.item,quantity=1}})
   local ok,e=inv:ShopBasket(cid(src),ticket,'previewGrant',basket);check(ok,e)
   local done,why=order(src,ticket,'gear',g.price,{basket=basket});tell(src,done and 'Equipment in satchel.' or why)
  elseif op=='board' then
   local m=check(active[src],'No active horse');check(m.ped~=0 and DoesEntityExist(m.ped) and R.distance(GetEntityCoords(m.ped),location)<=C.storeReach,'Bring your horse to the stable.')
   local h=check(horse(m.id),'Horse unavailable');check(not m.department,'Return the department mount using /lawhorse return');local rr=rec(h);check(not rr.rental or (rr.rental.home and rr.rental.home==v.site) or (not rr.rental.home and not location.private),'Return the rental at its authorized stable');check(location.work or not location.private or rr.rental and rr.rental.home==v.site,'Stable access required');check(space(v.site,location,m.id),'Stable horse capacity reached');store(src,v.site);tell(src,'Horse boarded.')
  else
   local h=check(horse(d.id),'Unknown horse');check(allowed(src,h) and not pending(h.id),'Horse unavailable')
   local r=rec(h)
   if r.rental then
    check(not location.private or r.rental.home==v.site,'Visit the issuing dealership')
    if op=='rentExtend' then
     check(r.rental.expires>os.time(),'Overdue rentals cannot be extended')
     local amount=check(R.rentalQuote(r.rental.rate,0,d.hours),'Invalid rental duration')
     r.rental.expires=r.rental.expires+d.hours*3600;r.rental.fee=r.rental.fee+amount
     local ok,why=order(src,ticket,'rentExtend',amount,{horse=h.id,stable=h.stable,record=r});tell(src,ok and 'Rental extended.' or why);return view(src,v.site)
    elseif op=='rentReturn' then
     check(h.status=='stored' and h.stable==v.site,'Board the rental here first')
     check(not r.rental.home or r.rental.home==v.site,'Return to issuing dealership')
     local hire=r.rental;local refund,debt=R.rentalRefund(hire,os.time(),r.health);local payload={horse=h.id,stable=h.stable,refund=refund}
     if hire.provider then payload.provider=hire.provider;payload.providerType=hire.providerType;payload.providerId=hire.providerId;payload.providerDue=hire.fee+hire.deposit+debt-refund;r.rental=nil;payload.record=r end
     local ok,why=order(src,ticket,'rentReturn',debt,payload);tell(src,ok and 'Rental returned.' or why);return view(src,v.site)
    else check(op=='retrieve' or op=='care' or op=='heal' or op=='feed','Rental equipment and ownership cannot be modified') end
   end
   if op=='transfer' then
    check(not location.private or location.work,'Stable access required');check(h.status=='stored' and not assigned(h.id) and sites[d.site] and d.site==v.site and h.stable~=v.site,'Select a boarded horse at another stable.')
    check(space(v.site,location,h.id),'Stable horse capacity reached')
    local ok,e=order(src,ticket,'transfer',C.transferPrice,{horse=h.id,stable=v.site,record=r});tell(src,ok and 'Horse transferred.' or e)
   else
    check(h.status=='stored' and h.stable==v.site and not assigned(h.id),'Horse must be boarded here and unassigned.');check(not location.private or location.work or r.rental and r.rental.home==v.site,'Stable access required')
    if op=='retrieve' then spawn(src,h);views[src]=nil;return
    elseif op=='rename' then check(R.name(d.name),'Invalid name');U('UPDATE frontier_horses SET name=? WHERE id=?',{d.name,h.id})
    elseif op=='equip' then local ok,e=equip(src,h,d.item);tell(src,ok and 'Equipment fitted.' or e)
    elseif op=='unequip' then
     local item=check(r.gear[d.slot],'No fitted equipment');check(C.equipment[item],'Invalid equipment')
     if d.slot=='bags' then check(tonumber(V('SELECT COUNT(*) FROM frontier_inventory_slots WHERE container_id=?',{'s_horse_'..h.id}))==0,'Empty the saddlebags first') end
     local basket=json.encode({{id=item,quantity=1}});local ok,e=inv:ShopBasket(cid(src),ticket,'previewGrant',basket);check(ok,e)
     r.gear[d.slot]=nil;local done,why=order(src,ticket,'unequip',0,{horse=h.id,stable=h.stable,record=r,basket=basket});tell(src,done and 'Equipment returned to satchel' or why)
    elseif op=='feed' then
     check(r.care<100,'Horse already cared for');local basket=json.encode({{id='farm_hay',quantity=1}});local ok,e=inv:ShopBasket(cid(src),ticket,'previewTake',basket);check(ok,'One hay is required')
     r.care=math.min(100,r.care+(r.gear.brush and 25 or 15));local done,why=order(src,ticket,'equip',0,{horse=h.id,stable=h.stable,record=r,basket=basket});tell(src,done and 'Horse fed and groomed' or why)
    elseif op=='care' or op=='heal' then
     local price=op=='care' and C.carePrice or (r.health<30 and math.floor((C.breeds[r.breed] and C.breeds[r.breed].price or 6500)*.35) or C.healPrice)
     if op=='care' then r.care=100 else r.health=100 end
     local ok,e=order(src,ticket,'care',price,{horse=h.id,stable=h.stable,record=r});tell(src,ok and 'Service complete.' or e)
    else error('Unknown stable action',0) end
   end
  end
  view(src,v.site)
 end)
end)
RegisterNetEvent(E..'call',function()
 local src=source;run(src,function()
  local m=check(active[src],'Retrieve a horse at a stable first')
  check(m.ped~=0 and DoesEntityExist(m.ped) and R.distance(pos(src),GetEntityCoords(m.ped))<=100,'Your horse is too far away.')
  TriggerClientEvent(E..'follow',src,NetworkGetNetworkIdFromEntity(m.ped))
 end)
end)
RegisterNetEvent(E..'care',function()
 local src=source;run(src,function()
  local m=check(active[src],'No active horse');local h=check(horse(m.id),'Horse unavailable')
  check(allowed(src,h) and not pending(h.id) and m.ped~=0 and DoesEntityExist(m.ped) and R.distance(pos(src),GetEntityCoords(m.ped))<=4,'Approach your horse')
  local r=rec(h);check(r.care<100,'Horse is already fully cared for')
  local id=uuid();local basket=json.encode({{id='farm_hay',quantity=1}})
  local ok,e=inv:ShopBasket(cid(src),id,'previewTake',basket);check(ok,'One hay is required')
  r.care=math.min(100,r.care+(r.gear.brush and 25 or 15))
  local done,why=order(src,id,'equip',0,{horse=h.id,stable=h.stable,record=r,basket=basket})
  if done then Entity(m.ped).state:set('frontierHorseHud',{name=h.name,health=r.health,care=r.care,training=r.training or 0},true) end
  tell(src,done and 'Horse fed and cared for.' or why)
 end)
end)
RegisterNetEvent(E..'bags',function()
 local src=source;run(src,function()
  local m=check(active[src],'No active horse');local h=check(horse(m.id),'Horse unavailable');check(allowed(src,h) and rec(h).gear.bags,'Fit saddlebags first')
  check(m.ped~=0 and DoesEntityExist(m.ped) and R.distance(pos(src),GetEntityCoords(m.ped))<=4,'Approach your horse')
  TriggerClientEvent(E..'close',src);local ok,e=inv:HorseStorage(src,'horse_'..h.id);check(ok,e)
 end)
end)
exports('CanAccessSaddlebags',function(src,id)
 if GetInvokingResource()~='frontier_inventory' or not ready then return false end
 local m=active[src];if not m or id~='horse_'..m.id or m.ped==0 or not DoesEntityExist(m.ped) or not (R.distance(pos(src),GetEntityCoords(m.ped))<=4) then return false end
 local h=horse(m.id);return allowed(src,h) and rec(h).gear.bags~=nil
end)
-- Called only by Farming after its atomic transfer removes the certificate from its enclosure.
exports('RanchRelease',function(src,id)
 if GetInvokingResource()~='frontier_farming' or not ready or busy then return false,'Stables unavailable' end
 busy=true;local ok,e=pcall(function()
  local h=check(horse(id),'Horse transfer not found');check(allowed(src,h),'No ownership')
  if not rec(h).gear.saddle then local done,why=equip(src,h,'horse_saddle');check(done,why);h=horse(id) end
  spawn(src,h)
 end);busy=false;return ok,ok and 'Horse released.' or tostring(e)
end)
exports('RanchDestination',function(src)
 if GetInvokingResource()~='frontier_farming' or not ready or busy or active[src] or leases[src] then return false,'Board your current horse or retry later.' end
 return true,nearest(pos(src))
end)
exports('ReturnRanch',function(src,facility,snapshot,capacity)
 if GetInvokingResource()~='frontier_farming' or not ready or busy then return false,'Horse system busy' end
 busy=true;local ok,e=pcall(function()
  local m=check(active[src],'Bring your active horse to the enclosure.')
  check(not leases[src] and m.ped~=0 and DoesEntityExist(m.ped) and R.recentAlive(m,GetGameTimer()) and R.distance(pos(src),GetEntityCoords(m.ped))<=12,'Approach your horse')
  local h=check(horse(m.id),'Horse unavailable');check(allowed(src,h) and h.status=='out' and not assigned(h.id) and not pending(h.id),'Horse unavailable')
  local f=check(S('SELECT * FROM ff_facilities WHERE id=?',{facility}),'Invalid enclosure')
  check(f.owner_type==h.owner_type and f.owner_id==h.owner_id and f.kind=='livestock','Horse and enclosure must have the same owner')
  local d=rec(h);check(not d.rental,'Rental horses cannot enter ranch breeding');check(d.breed~='legacy','Legacy horses need breed mapping before ranch breeding')
  local s=json.decode(snapshot);s.horses=s.horses or {}
  check(#s.horses<capacity,'Enclosure full')
  s.species='horse';s.horses[#s.horses+1]=d;s.female,s.male,s.young=0,0,0
  for _,v in ipairs(s.horses) do if v.age<C.adultAge then s.young=s.young+1 else s[v.sex]=(s[v.sex] or 0)+1 end end
  s.last=os.time()
  check(MySQL.transaction.await({{query='UPDATE ff_facilities SET state=? WHERE id=?',values={json.encode(s),facility}},{query='DELETE FROM frontier_horses WHERE id=?',values={h.id}}}),'Ranch transfer failed')
  delete(m.ped);active[src]=nil;TriggerClientEvent(E..'stored',src)
 end);busy=false;return ok,ok and 'Horse returned' or tostring(e)
end)
-- Draft assignments share the horse resource lock with retrieval/equipment/boarding.
exports('AssignDraftTeam',function(src,wagon,ids)
 if GetInvokingResource()~='frontier_logistics' or not ready or busy then return false,'Horse registry busy' end
 busy=true;local ok,e=pcall(function()
  local w=check(S("SELECT * FROM fl_wagons WHERE id=? AND state='stored'",{wagon}),'Store wagon first')
  check(allowed(src,w) and (not w.rental_id or w.rental_id=='') and not V("SELECT id FROM fl_transport_offers WHERE active_asset=? AND state IN ('open','payment')",{wagon}),'Wagon is rented, listed or not yours')
  check(type(ids)=='table' and #ids<=4,'Invalid team')
  local tx={{query='DELETE FROM fl_harnesses WHERE wagon_id=?',values={wagon}}};local seen={}
  for i,id in ipairs(ids) do
   id=tostring(id);local h=check(horse(id),'Unknown horse')
   check(not seen[id] and allowed(src,h) and h.owner_type==w.owner_type and h.owner_id==w.owner_id and h.status=='stored' and not pending(id) and (not assigned(id) or assigned(id)==wagon) and R.draft(rec(h),h.model),'Use healthy boarded Shires owned by the wagon owner')
   seen[id]=true
   tx[#tx+1]={query='INSERT INTO fl_harnesses(horse_id,wagon_id,slot_no,character_id,provider_id,model) VALUES(?,?,?,?,?,?)',values={id,wagon,i-1,cid(src),'frontier',h.model}}
  end
  check(MySQL.transaction.await(tx),'Assignment failed')
 end);busy=false;return ok,ok and 'Assigned' or tostring(e)
end)
-- Logistics has validated the live wagon, position, cargo and freight state.
-- Take the same horse lock used by boarding/transfer, then move the wagon and
-- all its registered draft horses in one transaction. No horse is duplicated.
exports('StoreDraftWagon',function(src,wid,yard,point,heading)
 if GetInvokingResource()~='frontier_logistics' or not ready or busy then return false,'Horse registry busy' end
 busy=true
 local ok,why=pcall(function()
  local w=check(S("SELECT * FROM fl_wagons WHERE id=? AND state='world'",{wid}),'Wagon unavailable')
  check(allowed(src,w) and w.owner_type~='employment','No wagon ownership')
  check(type(yard)=='string' and (C.sites[yard] or R.id(yard)),'Invalid stable')
  local site=C.sites[yard]
  if not site then
   for _,s in ipairs(exports.frontier_property:TransportStables(src)) do if s.id==yard then site=s;break end end
  end
  check(site,'Stable unavailable')
  local team=Q('SELECT horse_id FROM fl_harnesses WHERE wagon_id=? ORDER BY slot_no',{wid})
  local horses,new={},0
  for _,row in ipairs(team) do
   local h=check(horse(tostring(row.horse_id)),'Draft horse missing')
   check(h.status=='stored' and h.owner_type==w.owner_type and h.owner_id==w.owner_id and not pending(h.id),'Draft horse unavailable')
   if h.stable~=yard then new=new+1 end
   horses[#horses+1]=h
  end
  if site.private and new>0 then
   local occupied=tonumber(V("SELECT COUNT(*) FROM frontier_horses WHERE stable=? AND status IN ('stored','out')",{yard})) or site.horses
   local reserved=tonumber(V("SELECT COUNT(*) FROM frontier_horse_orders WHERE state IN ('payment','apply','refund') AND JSON_UNQUOTE(JSON_EXTRACT(payload,'$.stable'))=?",{yard})) or site.horses
   check(occupied+reserved+(draftReservations(yard,wid) or site.horses)+new<=site.horses,'Not enough horse spaces for the draft team')
  end
  local tx={{query="UPDATE fl_wagons SET state='stored',x=?,y=?,z=?,heading=?,updated_at=?,stable_id=? WHERE id=? AND state='world'",values={point.x,point.y,point.z,heading,os.time(),yard,wid}}}
  for _,h in ipairs(horses) do
   tx[#tx+1]={query='UPDATE frontier_horses SET stable=? WHERE id=? AND status=\'stored\'',values={yard,h.id}}
  end
  check(MySQL.transaction.await(tx),'Storage transaction pending')
 end)
 busy=false;return ok,ok and 'Wagon and draft team boarded' or tostring(why)
end)
exports('DraftCandidates',function(src)
 if GetInvokingResource()~='frontier_logistics' or not ready then return {} end
 local out={}
 for _,h in ipairs(Q("SELECT h.*,a.wagon_id,a.slot_no FROM frontier_horses h LEFT JOIN fl_harnesses a ON a.horse_id=h.id WHERE h.status='stored'")) do
  if allowed(src,h) and not pending(h.id) and R.draft(rec(h),h.model) then out[#out+1]={id=h.id,name=h.name,modelname=h.model,injured=0,wagon_id=h.wagon_id,slot_no=h.slot_no,owner_type=h.owner_type,owner_id=h.owner_id} end
 end
 return out
end)
exports('ValidateDraft',function(id,wagon,model)
 if GetInvokingResource()~='frontier_logistics' or not ready then return false end
 local h=horse(tostring(id));return h and h.status=='stored' and h.model:lower()==model:lower() and assigned(h.id)==wagon and not pending(h.id) and R.draft(rec(h),h.model) or false
end)
AddEventHandler('playerDropped',function()local src=source;views[src]=nil;CreateThread(function() while busy do Wait(100) end;run(nil,function()store(src)end)end)end)
AddEventHandler('frontier:playerUnloaded',function(p)local src=p.source;views[src]=nil;CreateThread(function()while busy do Wait(100) end;run(nil,function()store(src)end)end)end)
AddEventHandler('onResourceStop',function(n)if n==GetCurrentResourceName() then for _,m in pairs(active) do delete(m.ped) end end end)
RegisterCommand('stabledebug',function(src)
 if src~=0 and not IsPlayerAceAllowed(src,'frontier.horses.admin') then return end
 local detail=('ready=%s busy=%s stage=%s error=%s'):format(tostring(ready),tostring(busy),startupStage,tostring(startupError or 'none'))
 print('[frontier_horses] '..detail)
 for player,m in pairs(active)do print(('[frontier_horses] player=%s horse=%s entity=%s net=%s live=%s clientHP=%s serverHP=%s deadSamples=%s missing=%s'):format(player,m.id,m.ped,tostring(m.net),tostring(m.live),tostring(m.lastHealth),tostring(m.lastServerHealth),tostring(m.deadSamples),tostring(m.missingAt~=nil)))end
 if src~=0 then tell(src,detail) end
end,false)
MySQL.ready(function()
 -- A resource being started does not mean its asynchronous SQL initialization has completed.
 -- Retry like Farming and Inventory rather than permanently disabling the stable after one error.
 while not ready do
  local ok,e=pcall(function()
   startupStage='Checking horse SQL migration'
   Q('SELECT `id`,`record` FROM `frontier_horses` LIMIT 1')
   Q('SELECT `id` FROM `frontier_horse_orders` LIMIT 1');Q('SELECT id FROM fl_transport_offers LIMIT 1');Q('SELECT id FROM frontier_horse_stock LIMIT 1');Q('SELECT stable FROM frontier_horse_stock_clock LIMIT 1')
   startupStage='Checking harness SQL migration'
   local kind=V("SELECT LOWER(DATA_TYPE) FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='fl_harnesses' AND COLUMN_NAME='horse_id'")
   check(kind=='varchar','Apply frontier_horses/sql/001_horses.sql including ALTER TABLE fl_harnesses (found '..tostring(kind)..')')
   startupStage='Waiting for farming sale journal'
   Q('SELECT id FROM ff_public_horse_sales LIMIT 1')
   for id,d in pairs(C.equipment) do
    startupStage='Registering '..id
    local valid,why=inv:RegisterItem(id,{name=d.name,description=d.name,grams=d.grams,maxStack=10,category='Horse equipment'})
    check(valid,'Register '..id..': '..tostring(why)..(why=='forbidden' and ' (update and restart frontier_inventory)' or ''))
   end
   startupStage='Recovering boarded horse state'
   U("UPDATE frontier_horses SET status='stored' WHERE status='out'")
  end)
  if ok then
   ready=true;startupStage='Ready';startupError=nil
   print('[frontier_horses] Ready (v1.1 startup retry)')
  else
   startupError=tostring(e)
   local diagnostic=startupStage..': '..startupError
   if diagnostic~=lastStartupLog then
    print('[frontier_horses] Startup waiting: '..diagnostic..' (retry in 5 seconds)')
    lastStartupLog=diagnostic
   end
   Wait(5000)
  end
 end
 CreateThread(function()
  while true do Wait(5000);if not busy then run(nil,function()
   for _,o in ipairs((FrontierState and FrontierState.scan or Q)("SELECT * FROM frontier_horse_orders WHERE state IN ('payment','apply','refund') ORDER BY created LIMIT 30")) do finishOrder(o) end
   local nearbyPlayers=FrontierImpound.players()
   for src,m in pairs(active) do
    local l=leases[src]
    if l and l.untilTime<os.time() then store(src,nil,false,'spawn lease timeout')
    elseif cid(src)~=m.actor then store(src,nil,false,'character unloaded')
    elseif m.department and (GetResourceState('frontier_sheriff')~='started' or not exports.frontier_sheriff:CanUseDepartmentHorse(src,m.department)) then store(src,nil,false,'department duty ended')
    elseif m.ped~=0 and not DoesEntityExist(m.ped) then
     m.missingAt=m.missingAt or GetGameTimer()
     if GetGameTimer()-m.missingAt>=10000 then store(src,nil,false,'network entity lost') end
    elseif m.ped~=0 then
     m.missingAt=nil
     local hp=serverHealth(m.ped);m.lastServerHealth=hp
     if hp and hp>0 and R.recentAlive(m,GetGameTimer()) then m.serverBaseline=m.serverBaseline or hp end
     if NetworkGetEntityOwner(m.ped)==src and R.deathConfirmed(m,GetGameTimer(),hp) then
      store(src,nil,true,'confirmed death')
     else
      if not m.department and ((hp and hp>0) or R.recentAlive(m,GetGameTimer())) and GetEntityRoutingBucket(m.ped)==0 then
       local p=GetEntityCoords(m.ped);local action,zone
       m.impound,action,zone=FrontierImpound.observe(m.impound,p,GetEntitySpeed(m.ped),FrontierImpound.attended(p,nearbyPlayers),os.time())
       if action then
        local h=horse(m.id);local d=h and rec(h)
        if not h or not d or d.rental or assigned(m.id) or pending(m.id) then m.impound=nil
        else
         local site,id=FrontierImpound.nearest(p,C.sites)
         if action=='warn' then tell(src,'Your unattended horse will be impounded in 5 minutes. Recovery: '..site.name)
         elseif not FrontierImpound.attended(p,FrontierImpound.players()) and GetEntitySpeed(m.ped)<=.35 and store(src,id,false,'city impound') then tell(src,'Your horse was impounded. Recover it at '..site.name..'.') end
        end
       end
      else m.impound=nil end
     if active[src]==m and os.time()-m.last>=60 then
     local h=horse(m.id);if h then local d=rec(h)
      if R.distance(pos(src),GetEntityCoords(m.ped))<4 and GetEntitySpeed(m.ped)>2 then d.training=math.min(100,(d.training or 0)+(d.gear.stirrups and 1.2 or 1));d.care=math.max(0,d.care-.2);save(h,d);Entity(m.ped).state:set('frontierHorseHud',{name=h.name,health=d.health,care=d.care,training=d.training or 0},true) end
     end;m.last=os.time()
     end
     end
    end
   end
  end) end end
 end)
end)

-- Only unassigned, gear-free boarded company horses may be offered. Preserve
-- the sold record for audit, and change ownership and receipt atomically.
local function specialtyEligible(h,company)
 if not h or h.owner_type~='company' or h.owner_id~=company or h.status~='stored' or assigned(h.id) or pending(h.id) then return false end
 local d=rec(h)
 if next(d.gear or {}) or (tonumber(d.age) or 0)<C.adultAge then return false end
 local slots=V("SELECT COUNT(*) FROM frontier_inventory_slots WHERE container_id=?",{ 's_horse_'..h.id })
 return tonumber(slots)==0
end
exports('MarketSpecialtyHorse',function(company,id)
 if GetInvokingResource()~='frontier_market' or not ready or busy then return false,'busy' end
 busy=true
 local ok,r=pcall(function()
  local h=horse(id);if not specialtyEligible(h,company) then return nil end
  return {id=h.id,model=h.model,stable=h.stable,record=h.record,updated=tonumber(h.updated),name=h.name}
 end)
 busy=false
 if not ok then return false,'database_error' end
 return r~=nil,r or 'unavailable'
end)
exports('MarketSpecialtyHorseTake',function(id)
 if GetInvokingResource()~='frontier_market' or not ready or busy then return false,'busy' end
 busy=true
 local ran,ok,why=pcall(function()
  local j=S("SELECT * FROM frontier_market_specialty WHERE id=? AND category='horse' AND state IN ('goods','settle','done')",{id})
  if not j then return false,'invalid_request' end
  if tonumber(j.goods_taken)==1 then return true end
  local paid=V("SELECT id FROM frontier_economy_operations WHERE actor='market:commerce' AND request_key=? AND completed=1",{'market:retail:'..id..':specialty-pay'})
  if not paid then return false,'missing_payment' end
  local h=horse(j.asset_id)
  local region=h and (h.stable=='saintdenis' and 'saint_denis' or h.stable=='wapiti' and 'valentine' or h.stable)
  if not specialtyEligible(h,j.company) or region~=j.region or h.record~=j.asset_snapshot or tonumber(h.updated)~=tonumber(j.horse_updated) then return false,'unavailable' end
  local changed=U([[UPDATE frontier_horses h JOIN frontier_market_specialty j ON j.asset_id=h.id
   SET h.owner_type='market',h.owner_id=j.region,h.status='sold',j.goods_taken=1
   WHERE j.id=? AND j.state='goods' AND j.goods_taken=0 AND h.owner_type='company' AND h.owner_id=j.company
   AND h.status='stored' AND h.updated=j.horse_updated AND BINARY h.record=BINARY j.asset_snapshot]],{id})
  if changed and changed>0 then return true end
  return false,'conflict'
 end)
 busy=false
 if not ran then return false,'database_error' end
 return ok,why
end)

local function transportHorseDetails(src,id,site)
 local h=check(horse(id),'Horse not found');check(allowed(src,h) and h.status=='stored' and h.stable==site and not assigned(id) and not pending(id),'Board unassigned horse here first')
 check(tonumber(V('SELECT COUNT(*) FROM frontier_inventory_slots WHERE container_id=?',{'s_horse_'..h.id}))==0,'Empty saddlebags first')
 check(not V("SELECT id FROM frontier_market_specialty WHERE asset_id=? AND state IN ('open','pay','goods','settle','commission') LIMIT 1",{id}),'Cancel NPC specialty listing first')
 local d=rec(h);check(not d.rental,'Rental horses cannot be sold');return {name=h.name,model=h.model,ownerType=h.owner_type,ownerId=h.owner_id,genes=d.genes,health=d.health,age=d.age,training=d.training,gear=d.gear}
end
exports('TransportSaleDetails',function(src,id,site)
 if GetInvokingResource()~='frontier_logistics' or not ready or busy then return false,'Horse registry busy' end
 local ok,v=pcall(transportHorseDetails,src,id,site);return ok,v
end)
exports('TransportSaleCandidates',function(src,site)
 if GetInvokingResource()~='frontier_logistics' or not ready or busy then return {} end
 local out={}
 for _,h in ipairs(Q("SELECT * FROM frontier_horses WHERE stable=? AND status='stored' ORDER BY name,id",{site})) do
  local ok,d=pcall(transportHorseDetails,src,h.id,site);if ok then d.id=h.id;out[#out+1]=d end
 end
 return out
end)
exports('TransportListHorse',function(src,o)
 if GetInvokingResource()~='frontier_logistics' or not ready or busy then return false,'Horse registry busy' end
 busy=true;local ok,e=pcall(function()
  local d=transportHorseDetails(src,o.asset,o.stable)
  check(d.ownerType==o.ownerType and d.ownerId==o.ownerId,'Owner changed')
  check(U([[INSERT INTO fl_transport_offers(id,asset_id,active_asset,kind,mode,stable,seller_type,seller_id,seller_bank,target_id,price,deposit,state,details,created)
 VALUES(?,?,?,'horse','sale',?,?,?,?,?,?,0,'open',?,?)]],{o.id,o.asset,o.asset,o.stable,o.ownerType,o.ownerId,o.seller,o.target,o.price,json.encode(d),o.created})==1,'Listing unavailable')
 end);busy=false;return ok,ok and 'Listed' or tostring(e)
end)
exports('TransportTeamSaleCheck',function(src,wid,ids)
 if GetInvokingResource()~='frontier_logistics' or not ready or busy then return false,'Horse registry busy' end
 local ok,e=pcall(function()
  local w=check(S('SELECT * FROM fl_wagons WHERE id=?',{wid}),'Wagon missing')
  for _,id in ipairs(ids) do
   local h=check(horse(id),'Draft horse missing')
   check(allowed(src,h) and h.owner_type==w.owner_type and h.owner_id==w.owner_id and h.status=='stored' and assigned(id)==wid and not pending(id) and R.draft(rec(h),h.model),'Draft team unavailable')
   check(tonumber(V('SELECT COUNT(*) FROM frontier_inventory_slots WHERE container_id=?',{'s_horse_'..id}))==0,'Empty team saddlebags')
   check(not V("SELECT id FROM frontier_market_specialty WHERE asset_id=? AND state IN ('open','pay','goods','settle','commission') LIMIT 1",{id}),'Cancel NPC specialty listing')
  end
 end);return ok,ok and 'Team eligible' or tostring(e)
end)
exports('TransportFinishSale',function(id)
 if GetInvokingResource()~='frontier_logistics' or not ready or busy then return false,'Horse registry busy' end
 busy=true;local ok,e=pcall(function()
  local o=check(S("SELECT * FROM fl_transport_offers WHERE id=? AND state='payment' AND mode='sale'",{id}),'Sale unavailable')
  local d=json.decode(o.details);check(C.sites[d.destination],'Invalid destination')
  local tx={}
  if o.kind=='horse' then
   local h=check(horse(o.asset_id),'Horse missing')
   check(h.owner_type==o.seller_type and h.owner_id==o.seller_id and h.status=='stored' and not assigned(h.id),'Horse changed')
   tx[#tx+1]={query='UPDATE frontier_horses SET owner_type=?,owner_id=?,stable=? WHERE id=?',values={o.buyer_type,o.buyer_id,d.destination,h.id}}
  else
   local w=check(S("SELECT * FROM fl_wagons WHERE id=? AND state='stored' AND rental_id=''",{o.asset_id}),'Wagon missing')
   check(w.owner_type==o.seller_type and w.owner_id==o.seller_id,'Owner changed')
   tx[#tx+1]={query='UPDATE fl_wagons SET owner_type=?,owner_id=?,stable_id=?,locked=0 WHERE id=?',values={o.buyer_type,o.buyer_id,d.destination,w.id}}
   for _,hid in ipairs(d.team or {}) do
    local h=check(horse(hid),'Team horse missing');check(h.owner_type==o.seller_type and h.owner_id==o.seller_id and assigned(hid)==w.id and h.status=='stored','Draft team changed')
    tx[#tx+1]={query='UPDATE frontier_horses SET owner_type=?,owner_id=?,stable=? WHERE id=?',values={o.buyer_type,o.buyer_id,d.destination,hid}}
   end
   tx[#tx+1]={query='UPDATE fl_harnesses SET character_id=? WHERE wagon_id=?',values={o.buyer_type=='character' and o.buyer_id or '',w.id}}
  end
  tx[#tx+1]={query="UPDATE fl_transport_offers SET state='done',active_asset=NULL WHERE id=? AND state='payment'",values={id}}
  check(MySQL.transaction.await(tx),'Sale ownership settlement pending')
 end);busy=false;return ok,ok and 'Sale settled' or tostring(e)
end)
local function transferTeam(wid,site)
 local rows=Q("SELECT h.* FROM frontier_horses h JOIN fl_harnesses a ON a.horse_id=h.id WHERE a.wagon_id=?",{wid});local moving=0
 for _,h in ipairs(rows) do check(h.status=='stored' and not pending(h.id),'Draft horse unavailable');if h.stable~=site.id then moving=moving+1 end end
 if site.private then
  local occupied=tonumber(V("SELECT COUNT(*) FROM frontier_horses WHERE stable=? AND status IN ('stored','out')",{site.id})) or site.horses
  local reserved=tonumber(V("SELECT COUNT(*) FROM frontier_horse_orders WHERE state IN ('payment','apply','refund') AND JSON_UNQUOTE(JSON_EXTRACT(payload,'$.stable'))=?",{site.id})) or site.horses
  local draft=tonumber(V([[SELECT COUNT(*) FROM fl_harnesses a JOIN fl_jobs j ON j.wagon_id=a.wagon_id JOIN frontier_horses h ON h.id=a.horse_id WHERE j.kind='transfer' AND j.state='transport_service' AND JSON_UNQUOTE(JSON_EXTRACT(j.payload,'$.stable'))=? AND h.stable<>? AND j.wagon_id<>?]],{site.id,site.id,wid})) or site.horses
  check(occupied+reserved+draft+moving<=site.horses,'Not enough horse spaces for draft team')
 end
 return rows
end
exports('TransportQueueTransfer',function(src,wid,site,jid,price,bank)
 if GetInvokingResource()~='frontier_logistics' or not ready or busy then return false,'Horse registry busy' end
 busy=true;local ok,e=pcall(function()
  local location=C.sites[site]
  if not location then for _,s in ipairs(exports.frontier_property:TransportStables(src)) do if s.id==site and s.work then location=s;break end end end
  check(location,'Destination unavailable');location.id=site
  local w=check(S("SELECT * FROM fl_wagons WHERE id=? AND state='stored' AND rental_id=''",{wid}),'Wagon missing');check(allowed(src,w),'Wagon ownership required')
  transferTeam(wid,location)
  local payload=json.encode({ownerType=w.owner_type,ownerId=w.owner_id,bank=bank,price=price,stable=site})
  check(U("INSERT INTO fl_jobs(id,kind,actor,wagon_id,state,payload,created_at) VALUES(?,'transfer',?,?,'transport_service',?,?)",{jid,cid(src),wid,payload,os.time()})==1,'Transfer reservation pending')
 end);busy=false;return ok,ok and 'Transfer queued' or tostring(e)
end)
exports('TransportFinishTransfer',function(id)
 if GetInvokingResource()~='frontier_logistics' or not ready or busy then return false,'Horse registry busy' end
 busy=true;local ok,e=pcall(function()
  local j=check(S("SELECT * FROM fl_jobs WHERE id=? AND kind='transfer' AND state='transport_service'",{id}),'Transfer unavailable')
  local d=json.decode(j.payload);local w=check(S("SELECT * FROM fl_wagons WHERE id=? AND state='stored' AND rental_id=''",{j.wagon_id}),'Wagon missing')
  check(w.owner_type==d.ownerType and w.owner_id==d.ownerId,'Wagon owner changed')
  local rows=Q("SELECT h.* FROM frontier_horses h JOIN fl_harnesses a ON a.horse_id=h.id WHERE a.wagon_id=?",{w.id})
  local tx={{query='UPDATE fl_wagons SET stable_id=? WHERE id=?',values={d.stable,w.id}}}
  for _,h in ipairs(rows) do check(h.status=='stored' and h.owner_type==w.owner_type and h.owner_id==w.owner_id,'Team changed');tx[#tx+1]={query='UPDATE frontier_horses SET stable=? WHERE id=?',values={d.stable,h.id}} end
  tx[#tx+1]={query="UPDATE fl_jobs SET state='complete',issue='' WHERE id=? AND state='transport_service'",values={id}}
  check(MySQL.transaction.await(tx),'Transfer pending')
 end);busy=false;return ok,ok and 'Transfer complete' or tostring(e)
end)

exports('TransportPublicSite',function(src)
 if GetInvokingResource()~='frontier_logistics' or not ready then return nil end
 local id=nearest(pos(src),C.reach);local s=id and C.sites[id]
 if s then return {id=id,name=s.name,x=s.x,y=s.y,z=s.z,horseOnly=true} end
end)

-- Shared, persistent department horses use the same validated spawn lease and
-- health lifecycle as civilian mounts, without granting private ownership.
exports('DepartmentHorse',function(src,op,dept,station)
 if GetInvokingResource()~='frontier_sheriff' or not ready or busy then return false,'Horse registry busy' end
 if type(dept)~='string' or not dept:match('^[a-z_]+$') or #dept>24 or type(station)~='table' then return false,'Invalid department' end
 if not exports.frontier_sheriff:CanUseDepartmentHorse(src,dept) then return false,'Department duty required' end
 busy=true
 local ok,msg=pcall(function()
  local p=check(pos(src),'Position unavailable')
  check(R.distance(p,station)<=25,'Approach your department on clear ground')
  if op=='return' then
   local m=check(active[src],'No active horse')
   check(m.department==dept,'Not your department horse')
   check(m.ped~=0 and DoesEntityExist(m.ped) and GetEntitySpeed(m.ped)<=1 and R.distance(p,GetEntityCoords(m.ped))<=5,'Bring your stopped mount beside you')
   check(not exports.frontier_sheriff:HasDepartmentHorsePassenger(src),'Unload the prisoner first')
   if GetResourceState('frontier_events')=='started' then check(not exports.frontier_events:HasMountedPrisoner(src),'Unload the event prisoner first') end
   store(src,nil,false,'department returned');return 'Department horse boarded.'
  end
  check(op=='retrieve','Usage: /lawhorse [return]')
  check(not active[src] and not leases[src],'Board your current horse first')
  local rows=Q("SELECT * FROM frontier_horses WHERE owner_type='department' AND owner_id=? ORDER BY name,id",{dept})
  check(rows,'Department horse registry unavailable')
  local chosen
  for _,row in ipairs(rows)do
   if row.status=='stored' then
    local d=rec(row)
    if d.health<30 and tonumber(d.serviceInjuryUntil or math.huge)<=os.time() then d.health=100;d.care=100;d.serviceInjuryUntil=nil;save(row,d);row=horse(row.id);d=rec(row) end
    if R.ride(d) then chosen=row;break end
   end
  end
  if not chosen and #rows<C.service.perDepartment then
   local breed=C.breeds[C.service.breed];local id=(uuid():gsub('-',''))
   local name='Department Patrol '..(#rows+1)
   local d={id=id,name=name,breed=C.service.breed,model=breed.model,sex='male',age=C.adultAge,years=5,genes=breed.genes,tags={'Patrol','Service'},health=100,care=100,training=10,gear={saddle='horse_saddle',stirrups='horse_stirrups'}}
   check(U("INSERT INTO frontier_horses(id,owner_type,owner_id,stable,status,model,name,record,updated) VALUES(?,'department',?,?,'stored',?,?,?,?)",{id,dept,'law_'..dept,breed.model,name,json.encode(d),os.time()})==1,'Could not register department mount')
   chosen=horse(id)
  end
  check(chosen,'All department horses are deployed or recovering (20 minutes after injury)')
  spawn(src,chosen,dept);return 'Department patrol horse requested.'
 end)
 busy=false;return ok,tostring(msg)
end)
-- Sheriff may transport a restrained passenger only on the officer's own currently registered mount.
exports('SheriffTransportHorse',function(src)
 local caller=GetInvokingResource();if caller~='frontier_sheriff' and caller~='frontier_events' and caller~='frontier_medical' then return nil end
 local m=active[src]
 if not m or m.actor~=cid(src) or not m.ped or m.ped==0 or not DoesEntityExist(m.ped) then return nil end
 return m.ped
end)

exports('SheriffRegisteredHorse',function(entity)
 if GetInvokingResource()~='frontier_sheriff' then return true end
 for _,m in pairs(active)do if m.ped==entity then return true end end
 return false
end)

-- Crime ownership check: server-confirmed mount, registered entity and actual
-- character/company/rental authority. Network ownership is not legal ownership.
exports('CrimeUnauthorizedUse',function(src,entity)
 if GetInvokingResource()~='frontier_sheriff' or not ready or not cid(src) then return nil end
 for holder,m in pairs(active)do
  if m.ped==entity and DoesEntityExist(entity) then
   if holder==src and m.actor==cid(src) then return false end
   local h=horse(m.id);if not h then return nil end
   if m.department and exports.frontier_sheriff:CanUseDepartmentHorse(src,m.department) then return false end
   return not allowed(src,h),h.name
  end
 end
 return false,'unregistered'
end)

exports('ImpoundDraftWagon',function(wid,yard,point,heading)
 if GetInvokingResource()~='frontier_logistics' or not ready or busy or not C.sites[yard] then return false,'Horse registry unavailable' end
 busy=true
 local ok,why=pcall(function()
  local w=check(S("SELECT * FROM fl_wagons WHERE id=? AND state='world'",{wid}),'Wagon unavailable')
  check((w.owner_type=='character' or w.owner_type=='company') and (not w.rental_id or w.rental_id=='') and tonumber(w.stolen)==0,'Wagon excluded')
  check(not V("SELECT id FROM fl_contracts WHERE wagon_id=? AND state IN ('pickup','in_transit','deliver','wreck','steal','pay','xp') LIMIT 1",{wid}),'Freight pending')
  local tx={{query="UPDATE fl_wagons SET state='stored',x=?,y=?,z=?,heading=?,updated_at=?,stable_id=? WHERE id=? AND state='world'",values={point.x,point.y,point.z,heading,os.time(),yard,wid}}}
  for _,row in ipairs(Q('SELECT horse_id FROM fl_harnesses WHERE wagon_id=? ORDER BY slot_no',{wid}))do
   local h=check(horse(tostring(row.horse_id)),'Draft horse missing')
   check(h.status=='stored' and h.owner_type==w.owner_type and h.owner_id==w.owner_id and not pending(h.id),'Draft horse unavailable')
   tx[#tx+1]={query="UPDATE frontier_horses SET stable=? WHERE id=? AND status='stored'",values={yard,h.id}}
  end
  check(MySQL.transaction.await(tx),'Impound transaction failed')
 end)
 busy=false;return ok,ok and 'Wagon and draft team boarded' or tostring(why)
end)
