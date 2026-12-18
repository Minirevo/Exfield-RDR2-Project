-- Employer fleet: distinct ownership, no personal horses, one wagon per shift.
local L,C=LogisticsRuntime,LogisticsConfig
L.employmentReady=false
local nextRecovery=0
local offers={}
local function route(a)
 if type(a.courier_route)=='table' then return a.courier_route end -- deterministic test adapters
 if type(a.courier_route)=='string' and #a.courier_route>2 then local ok,d=pcall(json.decode,a.courier_route);if ok and type(d)=='table' and d.origin and d.stops then return d end end
 local p=C.Employment[a.employer];return {origin=C.Depots[p.yard],stops={p.courier},kind='Company documents',bonus=150}
end
local function destination(a,d)return d.stops[tonumber(a.courier_stop) or 1]end
local function assignment(src)
 if not L.employmentReady or GetResourceState('frontier_jobs')~='started' then return nil,'Apply employment migration 006 and start Frontier Jobs' end
 local ok,a=exports.frontier_jobs:LogisticsAssignment(src)
 if not ok then return nil,a end
 return a
end
function L.employmentLease(id)
 if not L.employmentReady or type(id)~='string' or #id~=36 then return nil end
 return L.S([[SELECT l.*,s.bank_id,s.hourly,s.budget,s.bonus,s.work_seconds,c.kind,c.quota,c.units AS contract_units
 FROM fl_employment_leases l JOIN frontier_employment_shifts s ON s.id=l.shift_id AND s.worker=l.worker AND s.employer=l.employer
 JOIN frontier_employment_contracts c ON c.id=s.contract_id
 WHERE l.shift_id=? AND l.returned_at=0 AND s.state='active' AND c.profession='transportation']],{id})
end
function L.employmentAuthorized(src,id,wagon)
 local a=L.employmentLease(id)
 if not a or L.cid(src)~=a.worker or (wagon and a.wagon_id~=wagon) then return nil end
 local live=assignment(src)
 if not live or live.id~=id then return nil end
 return a
end
function L.employmentTeam(wid)
 if not L.employmentReady then return nil end
 local a=L.S("SELECT shift_id FROM fl_employment_leases WHERE wagon_id=? AND returned_at=0",{wid})
 if not a then return nil end
 return {{horse_id='fleet:'..wid:sub(1,24)..':0',slot_no=0,model=C.HorseModel},{horse_id='fleet:'..wid:sub(1,24)..':1',slot_no=1,model=C.HorseModel}}
end
local function profile(a)return C.Employment[a.employer]end
local function yard(a)return C.Depots[profile(a).yard]end
local function atYard(src,a)
 local y=yard(a);return L.near(src,y,C.DepotDistance) or (y.spawn and L.near(src,y.spawn,C.DepotDistance))
end
local function currentFreight(a)
 return L.S([[SELECT * FROM fl_contracts WHERE carrier_type='employment' AND carrier_id=? AND wagon_id=?
 AND state IN ('pickup','in_transit','deliver','pay','xp') ORDER BY created_at LIMIT 1]],{a.shift_id,a.wagon_id})
end
local function budgetOK(a)
 if a.kind=='temporary' then return tonumber(a.contract_units)<tonumber(a.quota) end
 return math.floor(tonumber(a.work_seconds)*tonumber(a.hourly)/3600)+tonumber(a.bonus)<tonumber(a.budget)
end
function L.employmentCanDispatch(src,id)
 local a=L.employmentAuthorized(src,id)
 return a and budgetOK(a) and a.courier_phase=='none' and not currentFreight(a)
end
local function nearWagon(src,w,p)
 local at=w and L.point(w)
 return w and w.state=='world' and at and L.stationary(w) and L.near(src,at,p and C.EmploymentReach or C.InteractionDistance)
  and (not p or (L.near(src,p,C.EmploymentReach) and L.dist(at,p)<=C.LoadDistance))
end
function L.employmentTransitValid(c)
 local d=json.decode(c.payload)
 return tonumber(c.employment_picked)>0 and L.R.employmentTravelTime(L.dist(d.origin,d.destination),L.now()-tonumber(c.employment_picked))
end
local function settle(id,shift,kind)
 local rows=L.Q('CALL frontier_employment_transport_finish(?,?,?)',{id,shift,kind})
 L.check(rows and rows[1] and rows[1][1] and rows[1][1].code=='ok',rows and rows[1] and rows[1][1] and rows[1][1].code or 'Delivery settlement pending')
end
function L.finishEmploymentFreight(c) settle(c.id,c.carrier_id,'freight') end
local function checkout(src,s)
 L.check(atYard(src,s),'Visit your employer freight yard')
 local a=L.employmentLease(s.id)
 if not a then
  L.check(not L.V('SELECT shift_id FROM fl_employment_leases WHERE shift_id=?',{s.id}),'This shift wagon has already been returned')
  -- Reuse an empty employer-owned wagon where possible. Keep historical leases for auditing.
  local pooled=L.S("SELECT id FROM fl_wagons WHERE owner_type='employment' AND owner_id=? AND state='stored' ORDER BY id LIMIT 1",{s.employer})
  local wid=pooled and pooled.id or s.id:gsub('-','');local def=C.Wagons.supplywagon
  L.check(L.id(wid) and L.I:LogisticsEnsure(L.route(wid),def.slots,def.grams),'Could not provision company cargo container')
  local found,box=L.I:LogisticsRead(L.route(wid));L.check(found and #box.slots==0,'Company wagon cargo needs administrator recovery')
  local tx
  if pooled then
   if L.entities[wid] or L.leases[wid] then L.retireEmploymentWagon(wid) end
   tx={
    {query="INSERT INTO fl_employment_leases(shift_id,wagon_id,worker,employer) SELECT ?,id,?,? FROM fl_wagons WHERE id=? AND owner_type='employment' AND owner_id=? AND state='stored'",values={s.id,s.worker,s.employer,wid,s.employer}},
    {query="UPDATE fl_wagons w JOIN fl_employment_leases l ON l.wagon_id=w.id AND l.shift_id=? AND l.returned_at=0 SET w.owner_id=?,w.locked=1,w.condition_value=100 WHERE w.id=? AND w.owner_type='employment' AND w.owner_id=? AND w.state='stored'",values={s.id,s.id,wid,s.employer}}
   }
  else
   tx={
    {query="INSERT INTO fl_employment_leases(shift_id,wagon_id,worker,employer) VALUES(?,?,?,?)",values={s.id,wid,s.worker,s.employer}},
    {query="INSERT INTO fl_wagons(id,owner_type,owner_id,name,model,state,locked,quality,condition_value,updated_at) VALUES(?,'employment',?,?,'supplywagon','stored',1,75,100,?)",values={wid,s.id,profile(s).name..' wagon',L.now()}}
   }
  end
  L.check(MySQL.transaction.await(tx),'Could not provision company wagon')
  a=L.employmentLease(s.id)
 end
 L.check(a and a.worker==s.worker,'Company lease unavailable')
 local w=L.wagon(a.wagon_id);L.check(w and w.owner_type=='employment' and w.owner_id==s.id,'Company wagon unavailable or no longer leased')
 if w.state=='stored' then L.deploy(src,w);return 'Company wagon deployment requested. Wait for registration.' end
 return 'Company wagon already deployed. Mark its location or retry spawn.'
end
function L.employmentView(src)
 local s,why=assignment(src)
 L.check(s,why)
 local a=L.employmentLease(s.id)
 local p=profile(s);L.check(p,'Unknown freight employer')
 local y=yard(s)
 local w=a and L.wagon(a.wagon_id)
 local c=a and currentFreight(a)
 local task
 if c then
  local d=json.decode(c.payload)
  task={id=c.id,kind='freight',phase=c.state,origin=d.origin,destination=d.destination,item=d.item,units=d.units,grams=d.grams,reward=c.reward}
 elseif a and a.courier_phase~='none' then
  local d=route(a);task={id=a.courier_id,kind='courier',phase=a.courier_phase,origin=d.origin,destination=destination(a,d),label=d.kind,cargo=d.cargo,bonus=d.bonus,stops=#d.stops,stop=tonumber(a.courier_stop) or 1}
 end
 TriggerClientEvent(L.E..'jobMarker',src,{mode='employment',task=task})
 return {mode='employment',offers=not task and offers[s.id] or nil,name=p.name,yard=y,wagon=w,wagonPoint=w and (L.point(w) or {x=w.x,y=w.y,z=w.z}) or nil,spawned=w and L.entities[w.id]~=nil or false,
  spawnStatus=w and L.spawnStatus and L.spawnStatus[w.id],task=task,canCheckout=atYard(src,s) and (not w or w.state=='stored'),
  canDispatch=a and budgetOK(a) and not task and nearWagon(src,w) or false,
  budgetReached=a and not budgetOK(a) or false,
  canPickup=task and task.phase=='pickup' and nearWagon(src,w,task.origin) or false,
  canDeliver=task and (task.phase=='transit' or task.phase=='in_transit') and nearWagon(src,w,task.destination) and (c and tonumber(c.deadline)>L.now() and L.employmentTransitValid(c) or (not c and L.R.employmentTravelTime(L.dist((route(a).stops[(tonumber(a.courier_stop) or 1)-1] or route(a).origin),task.destination),L.now()-tonumber(a.courier_picked)))) or false,
  canRetry=w and w.state=='world' and not L.entities[w.id] and L.near(src,w,C.StreamDistance) or false,
  canRecover=w and w.state=='world' and atYard(src,s) and not task and not L.entities[w.id] and not L.leases[w.id] or false,
  shift={kind=s.kind,hourly=s.hourly,bonus=s.bonus,seconds=s.work_seconds,units=s.units,quota=s.quota,contractUnits=s.contract_units,budget=s.budget}}
end
function L.employmentAction(src,action,data)
 local s,why=assignment(src);L.check(s,why)
 if action=='checkout' then return checkout(src,s) end
 local a=L.employmentAuthorized(src,s.id);L.check(a,'Collect your company wagon first')
 local w=L.wagon(a.wagon_id);L.check(w and w.owner_type=='employment' and w.owner_id==s.id,'Company wagon unavailable or no longer leased')
 local c=currentFreight(a)
 if action=='retryCompany' then return L.retrySpawn(src,w) end
 if action=='recoverCompany' then
  L.check(atYard(src,s) and w.state=='world' and not c and a.courier_phase=='none' and not L.entities[w.id] and not L.leases[w.id],'Only an unregistered, empty company wagon can be recovered at the yard')
  L.U("UPDATE fl_wagons SET state='stored' WHERE id=? AND state='world'",{w.id});return checkout(src,s)
 end
 if action=='nextEmployment' or action=='chooseCourier' then
  L.check(nearWagon(src,w) and L.employmentCanDispatch(src,s.id),'Approach your stationary company wagon; finish current work or end duty')
  if action=='nextEmployment' then
   local ok,msg=pcall(L.dispatchNext,src,w)
   if ok then offers[s.id]=nil;return msg end
   if tostring(msg)~='No suitable market freight currently available' then error(msg,0) end
   local previous=route(a);local last=previous.origin.id and {origin=previous.origin.id,destination=previous.stops[#previous.stops].id}
   local ok,got,skill=pcall(function()return L.K:GetSkill(src,'transportation')end)
   offers[s.id]=L.R.courierOffers(L.point(w),last,L.now(),ok and got and skill.level or 0)
   return 'No market freight available. Choose an internal company delivery.'
  end
  local i=tonumber(data and data.index);local choices=offers[s.id]
  local d=L.check(i and i%1==0 and choices and choices[i],'Request delivery choices first')
  L.check(L.dist(L.point(w),d.origin)<5000,'Request new assignments at your current location')
  L.check(L.U("UPDATE fl_employment_leases SET courier_id=?,courier_phase='pickup',courier_started=?,courier_picked=0,courier_delivered=0,courier_route=?,courier_stop=1,courier_bonus=? WHERE shift_id=? AND returned_at=0 AND courier_phase='none'",{L.uuid(true),L.now(),json.encode(d),d.bonus,s.id})==1,'Assignment changed')
  offers[s.id]=nil
  L.U("UPDATE frontier_employment_shifts SET last_action=? WHERE id=? AND state='active'",{L.now(),s.id})
  return 'Company delivery assigned. Collect parcels at the marked pickup.'
 end
 if c then
  if action=='employmentPickup' then L.contractAction(src,w,c.id,'pickup');return 'Freight loaded. Mark destination.'
  elseif action=='employmentDeliver' then L.contractAction(src,w,c.id,'deliver');return 'Delivery queued; wages credited after settlement.'
  elseif action=='employmentCancel' then
   L.check(c.state=='pickup' or c.state=='in_transit','Delivery settlement pending')
   L.U("UPDATE fl_contracts SET state='fallback',issue='Employee cancelled; NPC fallback' WHERE id=? AND state IN ('pickup','in_transit')",{c.id});L.broadcastWagon(w);return 'Assignment cancelled; no bonus.'
  end
 elseif a.courier_phase~='none' then
  if action=='employmentCancel' then
   L.check(a.courier_phase~='settling','Delivery settlement pending')
   L.U("UPDATE fl_employment_leases SET courier_id=NULL,courier_phase='none' WHERE shift_id=? AND courier_phase IN ('pickup','transit')",{s.id});return 'Courier assignment cancelled.'
  elseif action=='employmentPickup' then
   L.check(a.courier_phase=='pickup' and nearWagon(src,w,route(a).origin),'Bring the stationary company wagon to the pickup')
   L.check(L.U("UPDATE fl_employment_leases SET courier_phase='transit',courier_picked=? WHERE shift_id=? AND courier_phase='pickup'",{L.now(),s.id})==1,'Assignment changed')
   L.U("UPDATE frontier_employment_shifts SET last_action=? WHERE id=? AND state='active'",{L.now(),s.id})
   return 'Documents collected. Mark destination.'
  elseif action=='employmentDeliver' then
   local d=route(a);local i=tonumber(a.courier_stop) or 1;local target=destination(a,d)
   L.check(a.courier_phase=='transit' and target and nearWagon(src,w,target) and L.R.employmentTravelTime(L.dist(d.stops[i-1] or d.origin,target),L.now()-tonumber(a.courier_picked)),'Travel to the destination with the company wagon')
   if i<#d.stops then
    L.check(L.U("UPDATE fl_employment_leases SET courier_stop=courier_stop+1,courier_picked=? WHERE shift_id=? AND courier_phase='transit' AND courier_stop=?",{L.now(),s.id,i})==1,'Assignment changed')
    return 'Stop completed. Continue to the next destination.'
   end
   L.check(L.U("UPDATE fl_employment_leases SET courier_phase='settling',courier_delivered=? WHERE shift_id=? AND courier_phase='transit'",{L.now(),s.id})==1,'Assignment changed')
   settle(a.courier_id,s.id,'courier');return 'Courier delivery complete. Request next assignment.'
  end
 end
 error('No matching employment action',0)
end
-- Called by Jobs before its wage escrow transitions out of active, including offline recovery.
exports('CloseEmploymentShift',function(id,worker)
 if GetInvokingResource()~='frontier_jobs' or not L.ready or not L.employmentReady then return false,'Logistics unavailable' end
 if L.busy then return false,'Logistics busy; retry ending duty' end
 L.busy=true
 local ok,result,msg=pcall(function()
  local a=L.S('SELECT * FROM fl_employment_leases WHERE shift_id=? AND worker=?',{id,worker})
  if not a then return true end
  if tonumber(a.returned_at)>0 then
   local w=L.wagon(a.wagon_id)
   if w and w.owner_type=='employment' and w.owner_id==a.employer and w.state=='stored' and (L.entities[w.id] or L.leases[w.id]) then L.retireEmploymentWagon(w.id) end
   return true
  end
  local c=currentFreight(a)
  if c and (c.state=='deliver' or c.state=='pay' or c.state=='xp') then return false,'Delivery settlement pending; retry in a moment' end
  if a.courier_phase=='settling' then settle(a.courier_id,id,'courier') end
  local found,box=L.I:LogisticsRead(L.route(a.wagon_id));if not found or #box.slots~=0 then return false,'Company cargo needs administrator recovery before return' end
  L.check(MySQL.transaction.await({
   {query="UPDATE fl_contracts SET state='fallback',issue='Company duty ended; NPC fallback' WHERE carrier_type='employment' AND carrier_id=? AND state IN ('pickup','in_transit')",values={id}},
   {query="UPDATE fl_wagons SET state='stored',owner_id=?,locked=1,stolen=0,condition_value=100,updated_at=? WHERE id=? AND owner_type='employment' AND owner_id=?",values={a.employer,L.now(),a.wagon_id,id}},
   {query="UPDATE fl_employment_leases SET returned_at=?,courier_phase='none',courier_id=NULL WHERE shift_id=? AND returned_at=0",values={L.now(),id}}
  }),'Fleet return failed')
  offers[id]=nil
  L.retireEmploymentWagon(a.wagon_id)
  for _,player in pairs(L.Core:GetPlayers())do
   local v=L.views[player.source];if player.frontierCharacterId==worker then TriggerClientEvent(L.E..'jobMarker',player.source,{mode='employment'})end
   if v and v.mode=='employment' and v.actor==worker then L.views[player.source]=nil;TriggerClientEvent(L.E..'close',player.source) end
  end
  return true
 end)
 L.busy=false
 if not ok then return false,tostring(result) end
 return result,msg
end)
function L.employmentTick()
 if not L.employmentReady or L.now()<nextRecovery then return end
 nextRecovery=L.now()+15
 for _,a in ipairs(L.Scan("SELECT shift_id,courier_id FROM fl_employment_leases WHERE returned_at=0 AND courier_phase='settling' LIMIT 10") or {})do
  local ok,e=pcall(settle,a.courier_id,a.shift_id,'courier');if not ok then L.tell(nil,e) end
 end
 for _,r in ipairs(L.Scan("SELECT id,worker FROM fl_employment_credits WHERE xp_applied=0 ORDER BY created LIMIT 20") or {})do
  if L.K:GrantXP(r.worker,'transportation',20,r.id) then L.U('UPDATE fl_employment_credits SET xp_applied=1 WHERE id=?',{r.id}) end
 end
end
MySQL.ready(function()
 local ok,n=pcall(L.V,[[SELECT COUNT(*) FROM information_schema.ROUTINES WHERE ROUTINE_SCHEMA=DATABASE() AND ROUTINE_NAME='frontier_employment_transport_finish']])
 L.employmentReady=ok and tonumber(n)==1
 if not L.employmentReady then L.tell(nil,'Apply frontier_jobs/sql/006_logistics_employment.sql for employer fleet') end
end)
