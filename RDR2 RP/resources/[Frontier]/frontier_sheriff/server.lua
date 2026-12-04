local C,R=SheriffConfig,SheriffRules
local E='frontier_sheriff:'
local core,eco,inv=exports.frontier_core,exports.frontier_economy,exports.frontier_inventory
local Q,S,U,V=MySQL.query.await,MySQL.single.await,MySQL.update.await,MySQL.scalar.await
local ready,busy=false,false
local duty,views,custody,escort,accounts,reportAt={},{},{},{},{},{}
local loadouts={}
local quick,identRequests,quickAt={}, {}, {}
local fleet,spawnLeases,carried={},{},{}
local T=C.transport
local function dutyHint(src,on)if src and src>0 then TriggerClientEvent(E..'dutyHint',src,on==true)end end
local function check(x,msg)if not x then error(msg or 'Denied',0)end;return x end
local function uid()return check(V("SELECT REPLACE(LOWER(UUID()),'-','')"),'Database unavailable')end
local function cid(src)return core:GetPlayerCharacterId(src)end
local function name(src)local p=core:GetPlayer(src);return tostring(p and (p.name or p.characterData and p.characterData.name) or ('Character #'..src)):sub(1,100)end
local function notify(src,msg)if src and src>0 then TriggerClientEvent(E..'notice',src,tostring(msg))else print('[frontier_sheriff] '..tostring(msg))end end
local function pos(src)local p=GetPlayerPed(src);if p==0 or GetPlayerRoutingBucket(src)~=0 then return end;local v=GetEntityCoords(p);return {x=v.x,y=v.y,z=v.z}end
local function near(src,site)return C.stations[site] and R.distance(pos(src),C.stations[site])<=C.reach end
local function station(src)for k in pairs(C.stations)do if near(src,k) then return k end end end
local function online(id)for _,p in pairs(core:GetPlayers())do if p.frontierCharacterId==id then return p.source end end end
local function member(id)return id and S('SELECT * FROM fs_members WHERE character_id=? AND active=1',{id})end
local function officer(src)
 local d=duty[src];return d and d.id==cid(src) and d or nil
end
local function restrained(src)local id=cid(src);local c=id and custody[id];return c and (c.status=='jailed' or R.held(c.status) and tonumber(c.expires)>os.time()) or false end
exports('IsRestrained',restrained)
exports('IsLoadoutTransition',function(src)
 local who=cid(src);local j=who and loadouts[who];if not j then return false end
 return j.phase~='duty' or not officer(src)
end)
exports('CanUseServiceWeapon',function(src,dept)local d=officer(src);return d and d.department==dept and not restrained(src) or false end)
exports('IsOnDuty',function(src)local d=officer(src);return d~=nil,d and d.department end)
exports('OnDutyCount',function()local n=0;for src in pairs(duty)do if officer(src) then n=n+1 end end;return n end)
local function capable(src)return cid(src) and not restrained(src) and exports.frontier_medical:CanAct(src) end
local function guard(src,action)
 local d=check(officer(src),'Enter duty at your department first')
 check(capable(src) and (not action or R.can(d.rank,action)),'Not authorized')
 return d
end
local function audit(actor,dept,action,subject,detail)
 U('INSERT INTO fs_audit(actor,department,action,subject,detail,created) VALUES(?,?,?,?,?,?)',{actor,dept,action,tostring(subject),json.encode(detail or {}),os.time()})
end
local function run(src,fn)
 if not ready then return notify(src,'Sheriff registry is starting')end
 if busy then return notify(src,'Registry busy; retry shortly')end
 busy=true;local ok,e=pcall(fn);busy=false
 if not ok then notify(src,e);print('[frontier_sheriff] '..tostring(e))end
end
local function payment(id,kind,dept,who,debit,credit,amount)
 U("INSERT IGNORE INTO fs_payments(id,kind,department,character_id,debit_id,credit_id,amount,created) VALUES(?,?,?,?,?,?,?,?)",{id,kind,dept,who or '',debit,credit,amount,os.time()})
end
local function settle(id)
 local j=S('SELECT * FROM fs_payments WHERE id=?',{id});if not j then return false end
 if j.state=='paid' then return true end;if j.state=='failed' then return false,'insufficient_funds' end
 local ok,r=eco:SheriffPayment(id)
 if ok then U("UPDATE fs_payments SET state='paid',receipt=? WHERE id=? AND state='pending'",{r.operationId,id});return true end
 if r=='insufficient_funds' or r=='insufficient_balance' then U("UPDATE fs_payments SET state='failed' WHERE id=? AND state='pending'",{id}) end
 return false,r
end
local function financeTick()
 for _,j in ipairs(Q("SELECT id FROM fs_payments WHERE state='pending' ORDER BY created LIMIT 40"))do settle(j.id)end
 U([[UPDATE fs_supply_orders o JOIN fs_payments p ON p.id=CONCAT('supply:',o.id) SET o.state=IF(p.state='paid','paid','declined') WHERE o.state='pending' AND p.state IN ('paid','failed')]])
 U([[UPDATE fs_fines f JOIN fs_payments p ON p.id=f.payment_id SET f.status=IF(p.state='paid','paid','pending'),f.paid_at=IF(p.state='paid',UNIX_TIMESTAMP(),NULL) WHERE f.status='paying' AND p.state IN ('paid','failed')]])
 U([[UPDATE fs_evidence e JOIN frontier_inventory_receipts r ON r.request_key=CONCAT('lawev:',e.id) AND r.actor='resource:frontier_sheriff' AND r.completed=TRUE SET e.state='held' WHERE e.state='pending']])
end
local function funds(dept)
 local ok,b=eco:GetAccountBalance(accounts[dept]);return ok and tonumber(b.balance_minor) or 0
end
local function target(src,id)
 check(R.int(id,1,2147483647) and id~=src,'Choose a nearby character')
 local who=check(cid(id),'Character unavailable');check(R.distance(pos(src),pos(id))<=C.fieldReach,'Approach the character');return id,who
end
local function case(id)local c=type(id)=='string' and S('SELECT * FROM fs_cases WHERE id=?',{id});return check(c,'Case not found')end
local function suspectCase(id,who)local c=case(id);check(c.suspect==who and c.status=='open','Select an open case for this suspect');return c end
local function sendCustody(src,c,relocate)
 if not src then return end
 TriggerClientEvent(E..'custody',src,c and {status=c.status,remaining=tonumber(c.remaining),expires=tonumber(c.expires),escort=escort[c.suspect],transport=carried[c.suspect] and {net=carried[c.suspect].net,kind=carried[c.suspect].kind,slot=carried[c.suspect].slot} or false} or false,relocate or false)
end
local function saveCustody(who,c)
 if c then
  U([[INSERT INTO fs_custody(suspect,case_id,officer,department,status,remaining,expires,updated) VALUES(?,?,?,?,?,?,?,?) ON DUPLICATE KEY UPDATE case_id=VALUES(case_id),officer=VALUES(officer),department=VALUES(department),status=VALUES(status),remaining=VALUES(remaining),expires=VALUES(expires),updated=VALUES(updated)]],{who,c.case_id,c.officer,c.department,c.status,c.remaining or 0,c.expires or 0,os.time()})
  c.suspect=who;custody[who]=c
 else U('DELETE FROM fs_custody WHERE suspect=?',{who});custody[who]=nil;escort[who]=nil;carried[who]=nil end
end

local function entityPos(entity)
 if not entity or entity==0 or not DoesEntityExist(entity) then return nil end
 local v=GetEntityCoords(entity);return {x=v.x,y=v.y,z=v.z}
end
local function stationary(entity)
 local ok,speed=pcall(GetEntitySpeed,entity);return ok and type(speed)=='number' and speed<.8
end
local function officeArea(src,dept)
 return C.stations[dept] and R.distance(pos(src),C.stations[dept])<=T.officeRadius
end
local function ownHorse(src)
 if GetResourceState('frontier_horses')~='started' then return nil end
 local ok,p=pcall(function()return exports.frontier_horses:SheriffTransportHorse(src)end)
 return ok and p or nil
end
local function entityNet(entity)
 if not entityPos(entity) then return nil end
 local ok,n=pcall(NetworkGetNetworkIdFromEntity,entity);return ok and n and n>0 and n or nil
end
local function deleteFleet(src,wagonOnly)
 local a=fleet[src];fleet[src]=nil;spawnLeases[src]=nil
 for who,v in pairs(carried)do if v.officer==src and (not wagonOnly or v.kind=='wagon') then carried[who]=nil;sendCustody(online(who),custody[who])end end
 if a then
  for _,e in ipairs(a.team)do if entityPos(e)then pcall(DeleteEntity,e)end end
  if entityPos(a.entity)then pcall(DeleteEntity,a.entity)end
 end
 TriggerClientEvent(E..'fleetState',src,false)
end
local function transportAction(src,d,t,who,c,op)
 check(c and R.held(c.status) and tonumber(c.expires)>os.time(),'Detain the person first')
 if op=='unload' then
  local a=check(carried[who],'Person is not being transported');check(a.officer==src or d.rank==4,'Only the transporting officer or a sheriff can unload')
  local e=NetworkGetEntityFromNetworkId(a.net)
  check(entityPos(e) and stationary(e) and R.distance(pos(src),entityPos(e))<=T.reach,'Approach the stopped transport')
  carried[who]=nil;sendCustody(t,c);audit(d.id,d.department,'transport_unload',who);return
 end
 check(not carried[who] and (not escort[who] or escort[who]==src),'Person is already under another transport or escort')
 local kind=op=='loadWagon' and 'wagon' or 'horse'
 local a=fleet[src];local entity=kind=='wagon' and a and a.entity or kind=='horse' and ownHorse(src)
 local p=entityPos(entity);local net=entityNet(entity)
 check(p and net and R.transportAllowed(c.status,R.distance(pos(src),p),R.distance(pos(t),p),T.reach,stationary(entity)),'Bring your stopped department wagon or active horse beside the detained person')
 local used={}
 for _,v in pairs(carried)do if v.net==net then used[v.slot]=true end end
 local slot=check(R.freeSeat(used,kind=='wagon' and #T.wagonSlots or 1),'No prisoner space available')
 escort[who]=nil;carried[who]={officer=src,actor=d.id,entity=entity,net=net,kind=kind,slot=slot,loaded=os.time()}
 sendCustody(t,c);audit(d.id,d.department,'transport_load',who,{kind=kind,slot=slot})
 TriggerClientEvent(E..'lawAnimation',src,'load',t)
end
-- Cage bars may occlude the target; an explicit recovery command acts on the closest assigned passenger only.
RegisterCommand('unloadprisoner',function(src,args)
 if src<=0 then return end
 run(src,function()
  local d=guard(src);local chosen,dist;local wanted=tonumber(args[1])
  for who,a in pairs(carried)do
   local t=online(who);local p=entityPos(a.entity)
   local distance=R.distance(pos(src),p)
   if t and (a.officer==src or d.rank==4 and wanted==t) and (not wanted or wanted==t) and distance<=T.reach and R.distance(pos(t),p)<=T.reach and (not dist or distance<dist) then chosen={who=who,t=t};dist=distance end
  end
  check(chosen,'Approach your stopped prisoner transport')
  transportAction(src,d,chosen.t,chosen.who,custody[chosen.who],'unload')
  notify(src,'Prisoner unloaded; cuffs remain in place.')
 end)
end,false)
RegisterNetEvent(E..'fleetRequest',function(op)
 local src=source;run(src,function()
  local d=guard(src);check(officeArea(src,d.department),'Visit the area outside your department')
  if op=='return' then
   local a=check(fleet[src],'No assigned prison wagon');check(R.distance(pos(src),entityPos(a.entity))<=T.reach and stationary(a.entity),'Bring the stopped wagon to the department')
   for _,v in pairs(carried)do check(v.officer~=src or v.kind~='wagon','Unload prisoners first')end
   deleteFleet(src,true);notify(src,'Prison wagon returned');return
  end
  check(op=='spawn' and not fleet[src] and not spawnLeases[src],'One transport per officer; return your existing wagon')
  local point=check(pos(src),'Position unavailable');local heading=GetEntityHeading(GetPlayerPed(src))
  local a={id=uid(),actor=d.id,dept=d.department,expires=os.time()+T.leaseSeconds,point=point,heading=heading}
  spawnLeases[src]=a
  TriggerClientEvent(E..'fleetSpawn',src,{id=a.id,point=point,heading=heading,model=T.model,horse=T.horse})
 end)
end)
RegisterNetEvent(E..'fleetAck',function(id,net,nets)
 local src=source;run(src,function()
  local a=spawnLeases[src];local d=guard(src)
  check(a and a.id==id and a.actor==d.id and a.expires>=os.time() and officeArea(src,d.department),'Fleet lease expired')
  check(R.int(net,1,65535) and type(nets)=='table' and #nets==2 and R.int(nets[1],1,65535) and R.int(nets[2],1,65535) and nets[1]~=nets[2] and net~=nets[1] and net~=nets[2],'Invalid network team')
  local function valid(n,model,kind)
   local e=NetworkGetEntityFromNetworkId(n);local p=entityPos(e)
   check(p and GetEntityType(e)==kind and NetworkGetEntityOwner(e)==src and (GetEntityModel(e)&0xffffffff)==(GetHashKey(model)&0xffffffff) and R.distance(p,a.point)<=20,'Transport not replicated or wrong model')
   if type(GetEntityRoutingBucket)=='function' then check(GetEntityRoutingBucket(e)==0,'Wrong routing bucket')end
   return e
  end
  local vehicle=valid(net,T.model,2);local team={valid(nets[1],T.horse,1),valid(nets[2],T.horse,1)}
  for _,other in pairs(fleet)do check(other.entity~=vehicle and other.team[1]~=team[1] and other.team[1]~=team[2] and other.team[2]~=team[1] and other.team[2]~=team[2],'Transport entity already registered')end
  if GetResourceState('frontier_horses')=='started' then for _,horse in ipairs(team)do check(not exports.frontier_horses:SheriffRegisteredHorse(horse),'Cannot use a registered personal horse as fleet draft stock')end end
  fleet[src]={actor=d.id,entity=vehicle,net=net,team=team};spawnLeases[src]=nil
  TriggerClientEvent(E..'fleetAccepted',src,id,net);TriggerClientEvent(E..'fleetState',src,net);notify(src,'Department prison wagon ready.')
 end)
end)
RegisterNetEvent(E..'fleetCancel',function(id)
 local a=spawnLeases[source];if a and a.id==id then spawnLeases[source]=nil end
end)
local function fleetTick()
 local now=os.time()
 for src,a in pairs(spawnLeases)do if a.expires<now or not officer(src) then spawnLeases[src]=nil;TriggerClientEvent(E..'fleetRejected',src,a.id)end end
 for src,a in pairs(fleet)do
  local d=officer(src)
  if not d or d.id~=a.actor or not entityPos(a.entity) or not entityPos(a.team[1]) or not entityPos(a.team[2]) then deleteFleet(src,d~=nil and d.id==a.actor)end
 end
 for who,a in pairs(carried)do
  local src=online(who);local c=custody[who];local d=officer(a.officer);local entity=NetworkGetEntityFromNetworkId(a.net)
  local authorized=d and d.id==a.actor and entity==a.entity and entityPos(entity)
  if authorized and a.kind=='horse' then authorized=ownHorse(a.officer)==entity end
  if authorized and a.kind=='wagon' then authorized=fleet[a.officer] and fleet[a.officer].entity==entity end
  if not src or not c or not R.held(c.status) or not authorized or R.distance(pos(src),entityPos(entity))>20 and now-a.loaded>5 then
   carried[who]=nil;if src then sendCustody(src,c)end
  end
 end
end
local function queueSwap(who,dept,phase)
 local id=uid()
 if phase=='entering' then
  U([[INSERT INTO fs_duty_loadouts(character_id,department,phase,operation_id,first_swap,updated)
   VALUES(?,?,'entering',?,1,?) ON DUPLICATE KEY UPDATE operation_id=IF(phase='civilian',VALUES(operation_id),operation_id),department=IF(phase='civilian',VALUES(department),department),updated=IF(phase='civilian',VALUES(updated),updated),phase=IF(phase='civilian','entering',phase)]],{who,dept,id,os.time()})
 else
  U("UPDATE fs_duty_loadouts SET phase='leaving',operation_id=?,updated=? WHERE character_id=? AND phase='duty'",{id,os.time(),who})
 end
 local j=check(S('SELECT * FROM fs_duty_loadouts WHERE character_id=?',{who}),'Loadout journal unavailable')
 loadouts[who]=j.phase~='civilian' and j or nil
 check(j.phase==phase and j.operation_id==id,'Loadout transition already pending')
 return j
end
local function finishSwap(src,j)
 local ok,why=inv:SheriffInventory('dutySwap',src,j.department,'lawswap:'..j.operation_id,j.operation_id)
 if not ok then return false,why end
 local phase=j.phase=='entering' and 'duty' or 'civilian'
 local n=U("UPDATE fs_duty_loadouts SET phase=?,first_swap=0,updated=? WHERE character_id=? AND operation_id=? AND phase=?",{phase,os.time(),j.character_id,j.operation_id,j.phase})
 if n~=1 then return false,'Loadout journal settlement pending' end
 j.phase=phase;j.first_swap=0
 if phase=='civilian' then loadouts[j.character_id]=nil else loadouts[j.character_id]=j end
 return true
end
local function prepareSwap(src,dept)
 local ok,why=inv:SheriffInventory('dutyReady',src,dept,'lawready:'..uid())
 check(ok,why)
end
local function stopDuty(src)
 local d=officer(src);if not d then duty[src]=nil;return end
 for _,v in pairs(carried)do check(v.officer~=src,'Unload all prisoners before clocking out')end
 prepareSwap(src,d.department)
 local j=loadouts[d.id]
 if not j then
  -- Officers who were on duty before the migration have no saved civilian loadout.
  -- Safely secure issued gear using the legacy path; never swap an unknown stash.
  local m=check(S('SELECT * FROM fs_members WHERE character_id=?',{d.id}),'Membership missing')
  local ok,why=inv:SheriffInventory('return',src,d.department,'lawret:'..uid(),m.locker_id);check(ok,why)
 else
  check(j.phase=='duty','Loadout transition pending')
  j=queueSwap(d.id,d.department,'leaving');duty[src]=nil
  local ok,why=finishSwap(src,j);check(ok,why)
 end
 duty[src]=nil;quick[src]=nil;dutyHint(src,false);for who,s in pairs(escort)do if s==src then escort[who]=nil;sendCustody(online(who),custody[who])end end
 deleteFleet(src);audit(d.id,d.department,'duty_off',d.id);notify(src,'Off duty. Personal inventory restored; duty equipment secured.')
end
local function sendView(src,mode,site)
 local who=check(cid(src),'Character unavailable');local d=officer(src);local m=member(who)
 if mode=='office' then check(site and near(src,site),'Approach a sheriff office') end
 if mode=='field' then guard(src)end
 local v={actor=who,mode=mode,site=site,ticket=uid()};views[src]=v
 local former=not m and S('SELECT * FROM fs_members WHERE character_id=?',{who}) or nil
 local data={ticket=v.ticket,mode=mode,site=site,fleet=fleet[src]~=nil,loadoutPending=loadouts[who]~=nil and not d,former=former and former.department==site or false,name=site and C.stations[site].name or mode=='field' and 'Field operations' or 'Fines & wanted records',now=os.time(),member=m or false,duty=d or false,ranks=C.ranks,stations=C.stations}
 data.fines=Q('SELECT * FROM fs_fines WHERE suspect=? ORDER BY created DESC LIMIT 50',{who})
 data.wanted=Q("SELECT id,suspect_name,department,kind,reason,bounty,created FROM fs_warrants WHERE status='active' ORDER BY created DESC LIMIT 60")
 if mode~='bills' and (d or m and mode=='office' and m.department==site) then
  local dept=d and d.department or m.department
  data.department=dept;data.balance=funds(dept);data.ledger=Q("SELECT kind,character_id,amount,state,receipt,created FROM fs_payments WHERE department=? AND kind<>'salary' ORDER BY created DESC LIMIT 50",{dept});data.supplies=C.supplies;data.kits=C.kits
  local ok,counts=inv:SheriffInventory('count',src,dept,'lawcount:'..uid());data.owned=ok and counts or {}
  data.orders=Q('SELECT * FROM fs_supply_orders WHERE officer=? ORDER BY created DESC LIMIT 20',{who})
  data.staff=Q('SELECT character_id,name,rank_no,active FROM fs_members WHERE department=? ORDER BY rank_no DESC,name',{dept})
  if d then
   data.cases=Q("SELECT * FROM fs_cases ORDER BY created DESC LIMIT 80")
   data.notes=Q("SELECT n.* FROM fs_notes n JOIN fs_cases c ON c.id=n.case_id WHERE c.status='open' ORDER BY n.id DESC LIMIT 100")
   data.warrants=Q("SELECT * FROM fs_warrants ORDER BY created DESC LIMIT 80")
   data.evidence=Q("SELECT * FROM fs_evidence ORDER BY created DESC LIMIT 80")
   data.dispatch=Q("SELECT * FROM fs_dispatch WHERE status IN ('open','assigned') ORDER BY created DESC LIMIT 50")
   data.issuedFines=Q('SELECT * FROM fs_fines WHERE department=? ORDER BY created DESC LIMIT 60',{dept})
   data.custody=Q('SELECT * FROM fs_custody ORDER BY updated DESC LIMIT 60')
   data.stolen=Q("SELECT id,name,model,owner_type,owner_id,stable_id,x,y,z FROM fl_wagons WHERE stolen=1 AND state<>'destroyed' LIMIT 50")
   data.nearby={}
   for _,p in pairs(core:GetPlayers())do if p.source~=src and R.distance(pos(src),pos(p.source))<=C.fieldReach then data.nearby[#data.nearby+1]={source=p.source,name=name(p.source),id=p.frontierCharacterId}end end
  end
 end
 TriggerClientEvent(E..'view',src,data)
end
local function supply(src,v,d,req)
 check(v.mode=='office' and near(src,d.department) and v.site==d.department,'Use your department armoury')
 local m=check(member(d.id),'Membership missing')
 local pending=S("SELECT * FROM fs_supply_orders WHERE officer=? AND state IN ('pending','paid') ORDER BY created LIMIT 1",{d.id})
 if req.op=='collect' then
  check(pending,'No pending supply order');financeTick();pending=S('SELECT * FROM fs_supply_orders WHERE id=?',{pending.id});check(pending.state=='paid','Payment pending or declined')
  local ok,why=inv:SheriffInventory('issue',src,d.department,'lawissue:'..pending.id,pending.id);check(ok,why);U("UPDATE fs_supply_orders SET state='delivered' WHERE id=? AND state='paid'",{pending.id});return notify(src,'Equipment collected')
 end
 if req.op=='retrieveGear' then local ok,why=inv:SheriffInventory('retrieve',src,d.department,'lawtake:'..uid(),m.locker_id);check(ok,why);return end
 check(not pending,'Collect the previous order first')
 local ok,owned=inv:SheriffInventory('count',src,d.department,'lawcount:'..uid());check(ok,'Inventory unavailable')
 local rows,total=R.plan(d.rank,req.kind,req.id,req.count,owned);check(rows and total>0,'Invalid equipment or already supplied')
 local spent=tonumber(V("SELECT COALESCE(SUM(amount),0) FROM fs_supply_orders WHERE officer=? AND state IN ('pending','paid','delivered') AND created>=?",{d.id,os.time()-3600})) or 0
 check(spent+total<=C.ranks[d.rank].limit,'Hourly procurement allowance reached')
 local id=uid()
 check(MySQL.transaction.await({{query="INSERT INTO fs_supply_orders(id,officer,department,items,amount,created) VALUES(?,?,?,?,?,?)",values={id,d.id,d.department,json.encode(rows),total,os.time()}},{query="INSERT INTO fs_payments(id,kind,department,character_id,debit_id,credit_id,amount,created) VALUES(?,'supply',?,?,?,0,?,?)",values={'supply:'..id,d.department,d.id,accounts[d.department],total,os.time()}}}),'Order unavailable')
 financeTick();local order=S('SELECT * FROM fs_supply_orders WHERE id=?',{id})
 if order.state=='paid' then local granted,why=inv:SheriffInventory('issue',src,d.department,'lawissue:'..id,id);if granted then U("UPDATE fs_supply_orders SET state='delivered' WHERE id=?",{id});notify(src,'Department equipment issued')else notify(src,'Paid; collect after freeing inventory: '..tostring(why))end else notify(src,'Order '..order.state)end
end
local function payFine(src,id)
 local who=cid(src);local f=check(S("SELECT * FROM fs_fines WHERE id=? AND suspect=? AND status='pending'",{id,who}),'Fine unavailable')
 local ok,a=eco:GetCharacterAccounts(src);check(ok and a.characterId==who,'Bank unavailable')
 local k='fine:'..uid()
 check(MySQL.transaction.await({{query="UPDATE fs_fines SET status='paying',payment_id=? WHERE id=? AND suspect=? AND status='pending'",values={k,id,who}},{query="INSERT INTO fs_payments(id,kind,department,character_id,debit_id,credit_id,amount,created) SELECT ?,'fine',?,?,?,?,?,? FROM fs_fines WHERE id=? AND suspect=? AND status='paying' AND payment_id=?",values={k,f.department,who,a.bank.id,accounts[f.department],tonumber(f.amount),os.time(),id,who,k}}}),'Payment unavailable')
 financeTick();notify(src,'Fine payment processed; check its status.')
end
local function dispatch(category,description,p,reporter)
 check(p and type(p.x)=='number' and type(p.y)=='number' and type(p.z)=='number' and math.abs(p.x)<100000 and math.abs(p.y)<100000 and math.abs(p.z)<100000 and R.text(description,255),'Invalid report')
 local id=uid();U('INSERT INTO fs_dispatch(id,reporter,category,description,x,y,z,created) VALUES(?,?,?,?,?,?,?,?)',{id,reporter or '',category,description,p.x,p.y,p.z,os.time()})
 for src in pairs(duty)do if officer(src) then notify(src,'Dispatch: '..description);TriggerClientEvent(E..'dispatch',src,{id=id,description=description,x=p.x,y=p.y,z=p.z})end end
 return id
end
exports('ReportCrime',function(category,description,p)
 local caller=GetInvokingResource();if not ready or not ({frontier_outlaw=true,frontier_logistics=true,frontier_bank=true,frontier_medical=true})[caller] then return false,'unavailable' end
 local ok,res=pcall(dispatch,tostring(category):sub(1,32),description,p,'');return ok,res
end)
-- Stable event IDs make public event dispatch registration replay safe.
exports('WorldEventDispatch',function(id,description,p,close)
 if GetInvokingResource()~='frontier_events' or not ready or type(id)~='string' or #id~=32 or not id:match('^[a-f0-9]+local src=source;run(src,function()
 local who=check(cid(src),'Character required');check(not reportAt[who] or os.time()-reportAt[who]>=120,'Wait before another report')
 dispatch('civilian',description,pos(src),who);reportAt[who]=os.time();notify(src,'Report submitted')
end)end)
local function custodyAction(src,d,op,req)
   local t,who=target(src,req.target);local c=custody[who]
   check(not carried[who],'Unload the person from transport first')
   if R.held(c and c.status) and tonumber(c.expires)<=os.time() then saveCustody(who,nil);sendCustody(t,nil);c=nil end
   if op=='cuff' then
    check(not c,'Character already in custody');local file=suspectCase(req.case,who);local ok,n=inv:SheriffInventory('countActive',src,d.department,'lawcount:'..uid());check(ok and (n.law_cuffs or 0)>0,'Department handcuffs required')
    c={case_id=file.id,officer=d.id,department=d.department,status='cuffed',expires=os.time()+C.cuffSeconds,remaining=0};saveCustody(who,c);duty[t]=nil;quick[t]=nil;dutyHint(t,false);inv:SheriffInventory('reset',t,d.department,'lawreset:'..uid());sendCustody(t,c);TriggerClientEvent(E..'lawAnimation',src,'cuff',t);audit(d.id,d.department,'cuff',who,{case=file.id})
   elseif op=='uncuff' then check(c and R.held(c.status),'Not detained');saveCustody(who,nil);sendCustody(t,nil);TriggerClientEvent(E..'lawAnimation',src,'uncuff',t);audit(d.id,d.department,'uncuff',who)
   elseif op=='escort' then check(c and R.held(c.status),'Detain suspect first');if escort[who]==src then escort[who]=nil else for other,handler in pairs(escort)do check(handler~=src or other==who,'Release your current escort first')end;check(not escort[who],'Another officer is escorting this person');escort[who]=src end;sendCustody(t,c);audit(d.id,d.department,'escort',who)
   elseif op=='search' or op=='seize' then
    check(R.can(d.rank,op) and c and R.held(c.status),'Deputy and detained suspect required')
    if op=='search' then local ok,rows=inv:SheriffInventory('search',t,d.department,'lawsearch:'..uid());check(ok,rows);audit(d.id,d.department,'search',who,{case=c.case_id});TriggerClientEvent(E..'lawAnimation',src,'search',t);return rows,c.case_id end
    check(type(req.instance)=='nil' or type(req.instance)=='string' and #req.instance<=64,'Invalid instance');check(R.text(req.reason,255) and R.int(req.slot,1,200) and R.int(req.quantity,1,10000) and R.int(req.revision,0,9007199254740991) and ({p=true,b=true,e=true})[req.container] and type(req.item)=='string' and #req.item<=48,'Invalid seizure')
    local id=uid();U('INSERT INTO fs_evidence(id,case_id,officer,department,suspect,container_kind,slot_no,revision,item_id,instance_id,quantity,reason,created) VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?)',{id,c.case_id,d.id,d.department,who,req.container,req.slot,req.revision,req.item,req.instance or '',req.quantity,req.reason,os.time()})
    local ok,why=inv:SheriffInventory('seize',t,d.department,'lawev:'..id,id);U('UPDATE fs_evidence SET state=? WHERE id=?',{ok and 'held' or (why=='database_error' and 'pending' or 'rejected'),id});check(ok,why);audit(d.id,d.department,'seize',id)
   elseif op=='arrest' then
    check(R.can(d.rank,'cuff') and c and c.status=='cuffed' and R.text(req.reason,255),'Detain first and enter an arrest reason');c.status='arrested';c.expires=os.time()+C.arrestSeconds;saveCustody(who,c);U('INSERT INTO fs_notes(case_id,officer,body,created) VALUES(?,?,?,?)',{c.case_id,d.id,'Formal arrest: '..req.reason,os.time()});sendCustody(t,c);audit(d.id,d.department,'arrest',who,{case=c.case_id})
   else
    local office=station(src)
    check(R.can(d.rank,'jail') and c and c.status=='arrested' and office and near(t,office) and R.int(req.minutes,1,C.maxJailMinutes) and R.text(req.reason,255),'Bring detained suspect to a sheriff office; valid sentence required')
    c.status='jailed';c.remaining=req.minutes*60;c.expires=0;c.officer=d.id;c.department=d.department;escort[who]=nil;saveCustody(who,c)
    U("UPDATE fs_warrants SET status='served' WHERE case_id=? AND kind='arrest' AND status='active'",{c.case_id})
    U('INSERT INTO fs_notes(case_id,officer,body,created) VALUES(?,?,?,?)',{c.case_id,d.id,'Sentence: '..req.minutes..' minutes. '..req.reason,os.time()})
    sendCustody(t,c,C.jail);audit(d.id,d.department,'jail',who,{minutes=req.minutes,case=c.case_id})
   end
end
RegisterNetEvent(E..'open',function(mode)local src=source;run(src,function()
 if mode=='bills' then sendView(src,'bills')elseif mode=='field' then sendView(src,'field')else sendView(src,'office',check(station(src),'Approach a sheriff office'))end
end)end)
RegisterNetEvent(E..'close',function(ticket)local v=views[source];if v and v.ticket==ticket then views[source]=nil end end)
RegisterNetEvent(E..'action',function(ticket,req)
 local src=source;run(src,function()
  local v=views[src];check(v and v.ticket==ticket and v.actor==cid(src) and type(req)=='table','Session expired')
  check(v.mode~='office' or near(src,v.site),'Return to the office')
  check(v.mode~='field' or officer(src),'Off duty')
  local op=req.op
  if op=='refresh' then return sendView(src,v.mode,v.site) end
  if op=='pay' then payFine(src,req.id);return sendView(src,v.mode,v.site) end
  if op=='surrenderGear' then
   check(v.mode=='office' and capable(src),'Office required');local m=check(S('SELECT * FROM fs_members WHERE character_id=?',{v.actor}),'No service record');check(m.department==v.site and not officer(src) and not loadouts[v.actor],'Return to your former department off duty; wait for any loadout recovery');local ok,why=inv:SheriffInventory('return',src,m.department,'lawret:'..uid(),m.locker_id);check(ok,why);notify(src,'Service gear secured');return sendView(src,v.mode,v.site)
  end
  if op=='duty' then
   check(v.mode=='office' and capable(src),'Office required')
   if officer(src) then stopDuty(src)else
    local m=check(member(cid(src)),'Not a department member');check(m.department==v.site,'Visit your assigned department')
    check(not loadouts[m.character_id],'Previous duty inventory is being restored; refresh shortly')
    local ok,a=eco:GetCharacterAccounts(src);check(ok and a.characterId==cid(src),'Accounts unavailable')
    prepareSwap(src,m.department)
    local j=queueSwap(m.character_id,m.department,'entering')
    local swapped,why=finishSwap(src,j);check(swapped,why)
    check(cid(src)==m.character_id,'Character changed; personal inventory will be restored')
    duty[src]={id=m.character_id,department=m.department,rank=tonumber(m.rank_no),since=os.time(),nextPay=os.time()+C.salarySeconds,cash=a.cash.id,session=uid()}
    dutyHint(src,true);audit(m.character_id,m.department,'duty_on',m.character_id);notify(src,'On duty. Personal inventory secured; duty loadout ready.')
   end
   return sendView(src,v.mode,v.site)
  end
  check(v.mode~='bills','Field access required')
  local d=guard(src)
  if op=='supply' or op=='collect' or op=='retrieveGear' then supply(src,v,d,req)
  elseif op=='hire' or op=='dismiss' then
   check(R.can(d.rank,op) and v.mode=='office' and v.site==d.department,'Sheriff office required')
   if op=='hire' then
    local t,who=target(src,req.target);check(R.int(req.rank,1,3),'Invalid rank');local old=S('SELECT * FROM fs_members WHERE character_id=?',{who})
    check(not old or old.department==d.department and tonumber(old.rank_no)<4,'Character belongs to another department or is sheriff')
    check(not officer(t),'Officer must clock out first')
    U([[INSERT INTO fs_members(character_id,department,rank_no,name,appointed_by,locker_id,created) VALUES(?,?,?,?,?,?,?) ON DUPLICATE KEY UPDATE rank_no=VALUES(rank_no),active=1,name=VALUES(name),appointed_by=VALUES(appointed_by)]],{who,d.department,req.rank,name(t),d.id,uid(),os.time()});audit(d.id,d.department,'hire',who,{rank=req.rank});notify(t,'Appointed to '..C.stations[d.department].name)
   else local m=check(member(req.id),'Member unavailable');check(m.department==d.department and tonumber(m.rank_no)<4,'Cannot dismiss this member');local t=online(m.character_id);check(not t or not officer(t),'Officer must clock out first');U('UPDATE fs_members SET active=0 WHERE character_id=?',{m.character_id});audit(d.id,d.department,'dismiss',m.character_id)end
  elseif op=='case' then
   check(R.text(req.title,120) and R.text(req.description,1000),'Title and case description required')
   local who,suspectName='','';if req.target then local t; t,who=target(src,req.target);suspectName=name(t)end
   local id=uid();U('INSERT INTO fs_cases(id,department,officer,suspect,suspect_name,title,description,created) VALUES(?,?,?,?,?,?,?,?)',{id,d.department,d.id,who,suspectName,req.title,req.description,os.time()});audit(d.id,d.department,'case',id)
  elseif op=='assignSuspect' then local c=case(req.case);check(c.status=='open' and c.suspect=='','Case already has a suspect');local t,who=target(src,req.target);U("UPDATE fs_cases SET suspect=?,suspect_name=? WHERE id=? AND suspect=''",{who,name(t),c.id});audit(d.id,d.department,'assign_suspect',c.id,{suspect=who})
  elseif op=='note' then local c=case(req.case);check(R.text(req.description,1000),'Note required');U('INSERT INTO fs_notes(case_id,officer,body,created) VALUES(?,?,?,?)',{c.id,d.id,req.description,os.time()})
  elseif op=='closeCase' then local c=case(req.case);check(d.rank==4 and not V("SELECT id FROM fs_warrants WHERE case_id=? AND status='active' LIMIT 1",{c.id}) and not V("SELECT suspect FROM fs_custody WHERE case_id=? LIMIT 1",{c.id}),'Resolve warrants and custody first');U("UPDATE fs_cases SET status='closed' WHERE id=?",{c.id});audit(d.id,d.department,'close_case',c.id)
  elseif op=='warrant' then
   check(R.can(d.rank,'warrant'),'Sheriff required');local c=case(req.case);check(c.suspect~='' and c.status=='open' and R.text(req.reason,255) and (req.kind=='search' or req.kind=='arrest'),'Valid case and reason required')
   check(not V("SELECT id FROM fs_warrants WHERE case_id=? AND kind=? AND status='active' LIMIT 1",{c.id,req.kind}),'Warrant already active')
   local id=uid();local bounty=R.int(req.bounty,0,5000) and req.bounty or 0;U('INSERT INTO fs_warrants(id,case_id,suspect,suspect_name,officer,department,kind,reason,bounty,created) VALUES(?,?,?,?,?,?,?,?,?,?)',{id,c.id,c.suspect,c.suspect_name,d.id,d.department,req.kind,req.reason,bounty,os.time()});audit(d.id,d.department,'warrant',id)
  elseif op=='cancelWarrant' then check(d.rank==4,'Sheriff required');U("UPDATE fs_warrants SET status='cancelled' WHERE id=? AND status='active'",{req.id});audit(d.id,d.department,'cancel_warrant',req.id)
  elseif op=='fine' then
   check(R.can(d.rank,'fine') and R.int(req.amount,1,C.fineMax) and R.text(req.reason,255),'Invalid fine or rank')
   local c=case(req.case);check(c.status=='open' and c.suspect~='' and c.suspect~=d.id,'Case suspect required')
   local id=uid();U('INSERT INTO fs_fines(id,case_id,department,officer,officer_name,suspect,suspect_name,reason,amount,created,due_at) VALUES(?,?,?,?,?,?,?,?,?,?,?)',{id,c.id,d.department,d.id,name(src),c.suspect,c.suspect_name,req.reason,req.amount,os.time(),os.time()+C.fineDue});audit(d.id,d.department,'fine',id,{amount=req.amount});local t=online(c.suspect);if t then notify(t,'Fine received. Open your character ledger to review and pay.')end
  elseif op=='cancelFine' then check(d.rank==4,'Sheriff required');U("UPDATE fs_fines SET status='cancelled' WHERE id=? AND department=? AND status='pending'",{req.id,d.department});audit(d.id,d.department,'cancel_fine',req.id)
  elseif op=='cuff' or op=='uncuff' or op=='escort' or op=='search' or op=='seize' or op=='arrest' or op=='jail' then
   local rows,caseId=custodyAction(src,d,op,req)
   if op=='search' then TriggerClientEvent(E..'search',src,rows,req.target,caseId);return end
  elseif op=='pardon' then
   check(d.rank==4,'Sheriff required');local c=check(custody[req.id],'No custody record');saveCustody(req.id,nil);sendCustody(online(req.id),nil,c.status=='jailed' and C.release or nil);audit(d.id,d.department,'release',req.id)
  elseif op=='registry' then
   check(type(req.id)=='string' and #req.id<=64 and ({wagon=true,horse=true,weapon=true})[req.kind],'Invalid registration lookup')
   local row
   if req.kind=='wagon' then row=S('SELECT id,name,model,owner_type,owner_id,stable_id,state,stolen FROM fl_wagons WHERE id=?',{req.id})
   elseif req.kind=='horse' then row=S('SELECT id,name,model,owner_type,owner_id,stable,status FROM frontier_horses WHERE id=?',{req.id})
   else row=S("SELECT s.instance_id AS id,s.item_id,c.kind AS container_kind,IF(c.id LIKE 'p_%' OR c.id LIKE 'e_%',SUBSTRING(c.id,3),'') AS holder FROM frontier_inventory_slots s JOIN frontier_inventory_containers c ON c.id=s.container_id WHERE s.instance_id=? AND s.item_id LIKE 'weapon_%'",{req.id})end
   audit(d.id,d.department,'registry_lookup',req.id,{kind=req.kind});TriggerClientEvent(E..'registry',src,row or false);return
  elseif op=='dispatchAccept' then U("UPDATE fs_dispatch SET status='assigned',responder=? WHERE id=? AND status='open'",{d.id,req.id});local call=S('SELECT * FROM fs_dispatch WHERE id=? AND responder=?',{req.id,d.id});if call then TriggerClientEvent(E..'dispatch',src,call)end
  elseif op=='dispatchClose' then U("UPDATE fs_dispatch SET status='closed' WHERE id=? AND responder=? AND status='assigned'",{req.id,d.id})
  else error('Unknown action',0)end
  sendView(src,v.mode,v.site)
 end)
end)

-- Lightweight person-bound field desk; no full registry or inventory scans on open.
local function fieldCase(src,d,t,who,title,reason)
 check(R.text(reason,255),'Enter a valid reason')
 local id=uid()
 U('INSERT INTO fs_cases(id,department,officer,suspect,suspect_name,title,description,created) VALUES(?,?,?,?,?,?,?,?)',{id,d.department,d.id,who,name(t),title,reason,os.time()})
 audit(d.id,d.department,'case',id)
 return id
end
local function quickValid(src,v)
 if not v or v.actor~=cid(src) or not officer(src) then return false end
 local ok,can=pcall(capable,src);if not ok or not can then return false end
 return R.quickTarget(v.who,cid(v.target),R.distance(pos(src),pos(v.target)),C.fieldReach)
end
local function quickView(src,v,records)
 if not quickValid(src,v) then quick[src]=nil;TriggerClientEvent(E..'quickClose',src);return end
 local d=officer(src);local c=custody[v.who]
 local payload={ticket=v.ticket,revision=v.revision,target=v.target,identified=v.identified==true,identity=v.identified and name(v.target) or 'Unknown person',distance=R.distance(pos(src),pos(v.target)),rank=d.rank,status=c and c.status or 'free',escort=escort[v.who]==src,otherEscort=escort[v.who]~=nil and escort[v.who]~=src,transport=carried[v.who] and carried[v.who].kind or false,canUnload=carried[v.who] and (carried[v.who].officer==src or d.rank==4) or false,hasWagon=fleet[src]~=nil,atOffice=station(src)~=nil and near(v.target,station(src)) or false,case=c and c.case_id or false,fineMax=C.fineMax,maxJail=C.maxJailMinutes,idState=v.idState or ''}
 if v.identified and records then
  payload.warrants=Q("SELECT kind,reason,department FROM fs_warrants WHERE suspect=? AND status='active' ORDER BY created DESC LIMIT 20",{v.who})
  payload.fines=tonumber(V("SELECT COALESCE(SUM(amount),0) FROM fs_fines WHERE suspect=? AND status IN ('pending','paying')",{v.who})) or 0
 end
 if quick[src]==v and quickValid(src,v)then TriggerClientEvent(E..'quickView',src,payload)end
end
RegisterNetEvent(E..'quickOpen',function(id)
 local src=source;run(src,function()
  guard(src);local now=GetGameTimer();check(not quickAt[src] or now-quickAt[src]>=350,'Wait before opening another interaction');quickAt[src]=now
  local t,who=target(src,id)
  local v={actor=cid(src),target=t,who=who,ticket=uid(),identified=false,revision=1}
  quick[src]=v;quickView(src,v)
 end)
end)
RegisterNetEvent(E..'quickClose',function(ticket)
 local v=quick[source];if v and v.ticket==ticket then quick[source]=nil end
end)
RegisterNetEvent(E..'quickAction',function(ticket,req)
 local src=source;run(src,function()
  local v=quick[src];check(v and v.ticket==ticket and quickValid(src,v) and type(req)=='table' and type(req.op)=='string' and R.quickAction(req.op),'Field interaction expired')
  local now=GetGameTimer();check(not quickAt[src] or now-quickAt[src]>=350,'Please wait before repeating an action');quickAt[src]=now
  local d=guard(src);local op=req.op;local t,who=target(src,v.target);check(who==v.who,'Character changed');local c=custody[who]
  if op~='refresh' then check(req.revision==v.revision,'Action already used; refresh status');v.revision=v.revision+1 end
  req.target=t
  if op=='identify' then
   if v.identified then return quickView(src,v,true) end
   local prior=identRequests[t];check(not prior or prior.expires<=os.time(),'Identification request already pending')
   local id=uid();identRequests[t]={id=id,officer=src,actor=v.actor,who=who,ticket=v.ticket,expires=os.time()+C.identificationSeconds}
   v.idState='Requested';TriggerClientEvent(E..'idRequest',t,id);notify(t,'An officer requests your identification. Use /showid or /refuseid.')
  elseif op=='warrants' then check(v.identified,'Request identification first');return quickView(src,v,true)
  elseif op=='warning' then
   check(R.text(req.reason,255),'Enter a warning reason')
   local id=c and c.case_id or fieldCase(src,d,t,who,'Field warning',req.reason)
   U('INSERT INTO fs_notes(case_id,officer,body,created) VALUES(?,?,?,?)',{id,d.id,'Warning: '..req.reason,os.time()});audit(d.id,d.department,'warning',who,{case=id});notify(t,'Sheriff warning: '..req.reason)
  elseif op=='fine' then
   check(R.can(d.rank,'fine') and R.int(req.amount,1,C.fineMax) and R.text(req.reason,255),'Invalid fine or rank')
   local file=c and c.case_id or fieldCase(src,d,t,who,'Field citation',req.reason)
   local id=uid();U('INSERT INTO fs_fines(id,case_id,department,officer,officer_name,suspect,suspect_name,reason,amount,created,due_at) VALUES(?,?,?,?,?,?,?,?,?,?,?)',{id,file,d.department,d.id,name(src),who,name(t),req.reason,req.amount,os.time(),os.time()+C.fineDue});audit(d.id,d.department,'fine',id,{amount=req.amount});notify(t,'Fine received. Use /lawbills to review and pay.')
  elseif op=='cuff' then
   check(not c,'Character already in custody');check(R.can(d.rank,'cuff'),'Not authorized')
   local ok,n=inv:SheriffInventory('countActive',src,d.department,'lawcount:'..uid());check(ok and (n.law_cuffs or 0)>0,'Department handcuffs required')
   local reason=req.reason or 'Temporary detention; investigation pending';check(R.text(reason,255),'Enter a valid reason')
   local warrant=S("SELECT w.case_id FROM fs_warrants w JOIN fs_cases c ON c.id=w.case_id WHERE w.suspect=? AND w.kind='arrest' AND w.status='active' AND c.status='open' ORDER BY w.created DESC LIMIT 1",{who})
   req.case=warrant and warrant.case_id or fieldCase(src,d,t,who,'Field detention',reason)
   if warrant then U('INSERT INTO fs_notes(case_id,officer,body,created) VALUES(?,?,?,?)',{req.case,d.id,'Detention: '..reason,os.time()})end
   custodyAction(src,d,op,req)
  elseif op=='loadWagon' or op=='loadHorse' or op=='unload' then transportAction(src,d,t,who,c,op)
  elseif op~='refresh' then
   if op=='jail' then check(c and c.status=='arrested','Record a formal arrest before booking into prison')end
   local rows,caseId=custodyAction(src,d,op,req)
   if op=='search' then TriggerClientEvent(E..'quickSearch',src,v.ticket,rows,caseId,v.revision);return end
   if op=='jail' then quick[src]=nil;TriggerClientEvent(E..'quickClose',src);return end
  end
  quickView(src,v,false)
 end)
end)
local function respondID(src,accepted,id)
 run(src,function()
  local q=identRequests[src];check(q and q.expires>os.time() and q.who==cid(src) and (not id or id==q.id),'No active identification request')
  identRequests[src]=nil;TriggerClientEvent(E..'idClear',src)
  local v=quick[q.officer];check(v and v.ticket==q.ticket and v.target==src and v.actor==q.actor and quickValid(q.officer,v),'Officer no longer nearby')
  v.identified=accepted==true;v.idState=accepted and 'Verified' or 'Refused'
  local d=officer(q.officer);audit(d.id,d.department,'identification',v.who,{accepted=accepted==true})
  quickView(q.officer,v,accepted==true);notify(src,accepted and 'Identification shown.' or 'Identification refused.')
 end)
end
RegisterNetEvent(E..'idResponse',function(id,accepted)if type(id)=='string' and type(accepted)=='boolean' then respondID(source,accepted,id)end end)
RegisterCommand('showid',function(src)if src>0 then respondID(src,true)end end,false)
RegisterCommand('refuseid',function(src)if src>0 then respondID(src,false)end end,false)
CreateThread(function()
 while true do Wait(1000)
  if ready then
   for src,v in pairs(quick)do if not quickValid(src,v)then quick[src]=nil;TriggerClientEvent(E..'quickClose',src)end end
   for src,q in pairs(identRequests)do if q.expires<=os.time() or not quick[q.officer] or quick[q.officer].ticket~=q.ticket then identRequests[src]=nil;TriggerClientEvent(E..'idClear',src);local v=quick[q.officer];if v and v.ticket==q.ticket then v.idState='Expired';quickView(q.officer,v,false)end end end
  end
 end
end)
RegisterCommand('sheriffappoint',function(src,args)
 if src~=0 and not IsPlayerAceAllowed(src,C.adminAce) then return end
 run(src,function()
  local t=tonumber(args[1]);local dept=args[2];check(t and C.stations[dept],'Usage: /sheriffappoint serverID department');local who=check(cid(t),'Character unavailable')
  local prior=S('SELECT * FROM fs_members WHERE character_id=?',{who});check(not prior or prior.department==dept,'Transfer existing membership manually after returning all equipment')
  check(not V('SELECT character_id FROM fs_members WHERE department=? AND rank_no=4 AND active=1 AND character_id<>? LIMIT 1',{dept,who}),'Department already has a sheriff')
  U([[INSERT INTO fs_members(character_id,department,rank_no,name,appointed_by,locker_id,created) VALUES(?,?,4,?,?,?,?) ON DUPLICATE KEY UPDATE rank_no=4,active=1]],{who,dept,name(t),'admin',uid(),os.time()});notify(t,'Appointed sheriff of '..C.stations[dept].name);notify(src,'Sheriff appointed')
 end)
end,false)
RegisterCommand('sheriffrelease',function(src,args)if src~=0 and not IsPlayerAceAllowed(src,C.adminAce) then return end;run(src,function()local t=tonumber(args[1]);local who=check(t and cid(t),'Target required');local c=custody[who];saveCustody(who,nil);sendCustody(t,nil,c and c.status=='jailed' and C.release or nil);audit('admin','admin','release',who)end)end,false)
local function disconnect(src)
 local d=duty[src];duty[src]=nil;deleteFleet(src);local who=cid(src);if who then carried[who]=nil end;views[src]=nil;quick[src]=nil;quickAt[src]=nil;identRequests[src]=nil;dutyHint(src,false)
 for t,q in pairs(identRequests)do if q.officer==src then identRequests[t]=nil end end
 for officerId,q in pairs(quick)do if q.target==src then quick[officerId]=nil;TriggerClientEvent(E..'quickClose',officerId)end end
 for who,s in pairs(escort)do if s==src or online(who)==src then escort[who]=nil;sendCustody(online(who),custody[who])end end
 if d then print('[frontier_sheriff] '..d.id..' left duty; issued gear locked until duty resumes')end
end
AddEventHandler('playerDropped',function()disconnect(source)end)
AddEventHandler('frontier:playerUnloaded',function(p)disconnect(p.source);sendCustody(p.source,nil)end)
AddEventHandler('frontier:playerLoaded',function(p)if ready then local c=custody[p.frontierCharacterId];sendCustody(p.source,c,c and c.status=='jailed' and C.jail or nil)end end)
AddEventHandler('onResourceStop',function(n)if n==GetCurrentResourceName() then for src in pairs(fleet)do deleteFleet(src)end;for _,p in pairs(core:GetPlayers())do TriggerClientEvent(E..'custody',p.source,false,false)end end end)
MySQL.ready(function()
 while not ready do
  local ok,why=pcall(function()
   for dept in pairs(C.stations)do accounts[dept]=tonumber(check(V("SELECT id FROM frontier_economy_accounts WHERE owner_type='sheriff_service' AND owner_id=? AND account_type='treasury' AND currency='USD'",{dept}),'Apply Sheriff SQL migration'))end
   Q('SELECT id FROM fs_payments LIMIT 0');for _,c in ipairs(Q('SELECT * FROM fs_custody'))do custody[c.suspect]=c end
   for _,j in ipairs(Q("SELECT * FROM fs_duty_loadouts WHERE phase<>'civilian'"))do loadouts[j.character_id]=j end
   for _,item in ipairs({'law_cuffs','law_badge'})do local ok,e=inv:RegisterItem(item,{name=C.supplies[item].label,description='Department property',grams=item=='law_cuffs' and 300 or 50,maxStack=1,category='Law enforcement'});check(ok,e)end
   ready=true
  end)
  if not ok then print('[frontier_sheriff] Startup: '..tostring(why));Wait(5000)end
 end
 print('[frontier_sheriff] Ready')
 local last=os.time();local nextFunding=0
 while true do Wait(5000);if not busy then
  run(nil,function()
   local now=os.time();local elapsed=now-last;last=now
   if now>=nextFunding then
    nextFunding=now+60;local hour=math.floor(now/C.fundingSeconds)
    for dept,acc in pairs(accounts)do
     if not V('SELECT id FROM fs_payments WHERE id=?',{'fund:initial:'..dept}) then payment('fund:initial:'..dept,'fund',dept,'',0,acc,C.initialFunding)end
     local key='fund:'..dept..':'..hour
     if funds(dept)<C.treasuryCap and not V('SELECT id FROM fs_payments WHERE id=?',{key}) then payment(key,'fund',dept,'',0,acc,math.min(C.hourlyFunding,C.treasuryCap-funds(dept)))end
    end
   end
   for src,d in pairs(duty)do
    if cid(src)~=d.id then duty[src]=nil;quick[src]=nil;dutyHint(src,false)
    elseif now>=d.nextPay then
     if not restrained(src) then
       local key='salary:'..d.session..':'..d.nextPay
       payment(key,'salary',d.department,d.id,0,d.cash,C.ranks[d.rank].salary)
       local ok=settle(key)
       notify(src,ok and ('Duty salary paid: $%.2f'):format(C.ranks[d.rank].salary/100) or 'Salary journal queued')
      end
     d.nextPay=now+C.salarySeconds
    end
   end
   financeTick();fleetTick()
   -- A disconnected officer loses duty. Restore the exact civilian inventory
   -- on the next loaded session, including after a resource/server restart.
   for who,j in pairs(loadouts)do
    local src=online(who)
    if src and not officer(src) then
     local ok,why=pcall(function()
      if j.phase=='entering' then local done=finishSwap(src,j);if not done then return end end
      if j.phase=='duty' then j=queueSwap(who,j.department,'leaving') end
      if j.phase=='leaving' then
       local done=finishSwap(src,j)
       if done then notify(src,'Personal inventory restored after duty interruption.') end
      end
     end)
     if not ok then print('[frontier_sheriff] Loadout recovery: '..tostring(why))end
    end
   end
   for who,c in pairs(custody)do
    local src=online(who)
    if R.held(c.status) then
     if tonumber(c.expires)<=now then saveCustody(who,nil);sendCustody(src,nil)
     elseif src then local e=escort[who];if e and (not officer(e) or R.distance(pos(src),pos(e))>12)then escort[who]=nil end;sendCustody(src,c)end
    elseif c.status=='jailed' and src then
     local left=R.tick(tonumber(c.remaining),elapsed)
     if left<=0 then saveCustody(who,nil);sendCustody(src,nil,C.release);notify(src,'Sentence completed')
     else c.remaining=left;U('UPDATE fs_custody SET remaining=?,updated=? WHERE suspect=?',{left,now,who});sendCustody(src,c,R.distance(pos(src),C.jail)>C.jail.radius and C.jail or nil)end
    end
   end
  end)
 end end
end)
) then return false end
 if close then U("UPDATE fs_dispatch SET status='closed' WHERE id=? AND reporter='world_event'",{id});return true end
 if not p or not R.text(description,255) then return false end
 local n=U("INSERT IGNORE INTO fs_dispatch(id,reporter,category,description,x,y,z,created) VALUES(?,'world_event','event',?,?,?,?,?)",{id,description,p.x,p.y,p.z,os.time()})
 if n==1 then for src in pairs(duty)do if officer(src) then notify(src,'Dispatch: '..description);TriggerClientEvent(E..'dispatch',src,{id=id,description=description,x=p.x,y=p.y,z=p.z})end end end
 return true
end)
RegisterNetEvent(E..'report',function(description)local src=source;run(src,function()
 local who=check(cid(src),'Character required');check(not reportAt[who] or os.time()-reportAt[who]>=120,'Wait before another report')
 dispatch('civilian',description,pos(src),who);reportAt[who]=os.time();notify(src,'Report submitted')
end)end)
local function custodyAction(src,d,op,req)
   local t,who=target(src,req.target);local c=custody[who]
   check(not carried[who],'Unload the person from transport first')
   if R.held(c and c.status) and tonumber(c.expires)<=os.time() then saveCustody(who,nil);sendCustody(t,nil);c=nil end
   if op=='cuff' then
    check(not c,'Character already in custody');local file=suspectCase(req.case,who);local ok,n=inv:SheriffInventory('countActive',src,d.department,'lawcount:'..uid());check(ok and (n.law_cuffs or 0)>0,'Department handcuffs required')
    c={case_id=file.id,officer=d.id,department=d.department,status='cuffed',expires=os.time()+C.cuffSeconds,remaining=0};saveCustody(who,c);duty[t]=nil;quick[t]=nil;dutyHint(t,false);inv:SheriffInventory('reset',t,d.department,'lawreset:'..uid());sendCustody(t,c);TriggerClientEvent(E..'lawAnimation',src,'cuff',t);audit(d.id,d.department,'cuff',who,{case=file.id})
   elseif op=='uncuff' then check(c and R.held(c.status),'Not detained');saveCustody(who,nil);sendCustody(t,nil);TriggerClientEvent(E..'lawAnimation',src,'uncuff',t);audit(d.id,d.department,'uncuff',who)
   elseif op=='escort' then check(c and R.held(c.status),'Detain suspect first');if escort[who]==src then escort[who]=nil else for other,handler in pairs(escort)do check(handler~=src or other==who,'Release your current escort first')end;check(not escort[who],'Another officer is escorting this person');escort[who]=src end;sendCustody(t,c);audit(d.id,d.department,'escort',who)
   elseif op=='search' or op=='seize' then
    check(R.can(d.rank,op) and c and R.held(c.status),'Deputy and detained suspect required')
    if op=='search' then local ok,rows=inv:SheriffInventory('search',t,d.department,'lawsearch:'..uid());check(ok,rows);audit(d.id,d.department,'search',who,{case=c.case_id});TriggerClientEvent(E..'lawAnimation',src,'search',t);return rows,c.case_id end
    check(type(req.instance)=='nil' or type(req.instance)=='string' and #req.instance<=64,'Invalid instance');check(R.text(req.reason,255) and R.int(req.slot,1,200) and R.int(req.quantity,1,10000) and R.int(req.revision,0,9007199254740991) and ({p=true,b=true,e=true})[req.container] and type(req.item)=='string' and #req.item<=48,'Invalid seizure')
    local id=uid();U('INSERT INTO fs_evidence(id,case_id,officer,department,suspect,container_kind,slot_no,revision,item_id,instance_id,quantity,reason,created) VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?)',{id,c.case_id,d.id,d.department,who,req.container,req.slot,req.revision,req.item,req.instance or '',req.quantity,req.reason,os.time()})
    local ok,why=inv:SheriffInventory('seize',t,d.department,'lawev:'..id,id);U('UPDATE fs_evidence SET state=? WHERE id=?',{ok and 'held' or (why=='database_error' and 'pending' or 'rejected'),id});check(ok,why);audit(d.id,d.department,'seize',id)
   elseif op=='arrest' then
    check(R.can(d.rank,'cuff') and c and c.status=='cuffed' and R.text(req.reason,255),'Detain first and enter an arrest reason');c.status='arrested';c.expires=os.time()+C.arrestSeconds;saveCustody(who,c);U('INSERT INTO fs_notes(case_id,officer,body,created) VALUES(?,?,?,?)',{c.case_id,d.id,'Formal arrest: '..req.reason,os.time()});sendCustody(t,c);audit(d.id,d.department,'arrest',who,{case=c.case_id})
   else
    local office=station(src)
    check(R.can(d.rank,'jail') and c and c.status=='arrested' and office and near(t,office) and R.int(req.minutes,1,C.maxJailMinutes) and R.text(req.reason,255),'Bring detained suspect to a sheriff office; valid sentence required')
    c.status='jailed';c.remaining=req.minutes*60;c.expires=0;c.officer=d.id;c.department=d.department;escort[who]=nil;saveCustody(who,c)
    U("UPDATE fs_warrants SET status='served' WHERE case_id=? AND kind='arrest' AND status='active'",{c.case_id})
    U('INSERT INTO fs_notes(case_id,officer,body,created) VALUES(?,?,?,?)',{c.case_id,d.id,'Sentence: '..req.minutes..' minutes. '..req.reason,os.time()})
    sendCustody(t,c,C.jail);audit(d.id,d.department,'jail',who,{minutes=req.minutes,case=c.case_id})
   end
end
RegisterNetEvent(E..'open',function(mode)local src=source;run(src,function()
 if mode=='bills' then sendView(src,'bills')elseif mode=='field' then sendView(src,'field')else sendView(src,'office',check(station(src),'Approach a sheriff office'))end
end)end)
RegisterNetEvent(E..'close',function(ticket)local v=views[source];if v and v.ticket==ticket then views[source]=nil end end)
RegisterNetEvent(E..'action',function(ticket,req)
 local src=source;run(src,function()
  local v=views[src];check(v and v.ticket==ticket and v.actor==cid(src) and type(req)=='table','Session expired')
  check(v.mode~='office' or near(src,v.site),'Return to the office')
  check(v.mode~='field' or officer(src),'Off duty')
  local op=req.op
  if op=='refresh' then return sendView(src,v.mode,v.site) end
  if op=='pay' then payFine(src,req.id);return sendView(src,v.mode,v.site) end
  if op=='surrenderGear' then
   check(v.mode=='office' and capable(src),'Office required');local m=check(S('SELECT * FROM fs_members WHERE character_id=?',{v.actor}),'No service record');check(m.department==v.site and not officer(src) and not loadouts[v.actor],'Return to your former department off duty; wait for any loadout recovery');local ok,why=inv:SheriffInventory('return',src,m.department,'lawret:'..uid(),m.locker_id);check(ok,why);notify(src,'Service gear secured');return sendView(src,v.mode,v.site)
  end
  if op=='duty' then
   check(v.mode=='office' and capable(src),'Office required')
   if officer(src) then stopDuty(src)else
    local m=check(member(cid(src)),'Not a department member');check(m.department==v.site,'Visit your assigned department')
    check(not loadouts[m.character_id],'Previous duty inventory is being restored; refresh shortly')
    local ok,a=eco:GetCharacterAccounts(src);check(ok and a.characterId==cid(src),'Accounts unavailable')
    prepareSwap(src,m.department)
    local j=queueSwap(m.character_id,m.department,'entering')
    local swapped,why=finishSwap(src,j);check(swapped,why)
    check(cid(src)==m.character_id,'Character changed; personal inventory will be restored')
    duty[src]={id=m.character_id,department=m.department,rank=tonumber(m.rank_no),since=os.time(),nextPay=os.time()+C.salarySeconds,cash=a.cash.id,session=uid()}
    dutyHint(src,true);audit(m.character_id,m.department,'duty_on',m.character_id);notify(src,'On duty. Personal inventory secured; duty loadout ready.')
   end
   return sendView(src,v.mode,v.site)
  end
  check(v.mode~='bills','Field access required')
  local d=guard(src)
  if op=='supply' or op=='collect' or op=='retrieveGear' then supply(src,v,d,req)
  elseif op=='hire' or op=='dismiss' then
   check(R.can(d.rank,op) and v.mode=='office' and v.site==d.department,'Sheriff office required')
   if op=='hire' then
    local t,who=target(src,req.target);check(R.int(req.rank,1,3),'Invalid rank');local old=S('SELECT * FROM fs_members WHERE character_id=?',{who})
    check(not old or old.department==d.department and tonumber(old.rank_no)<4,'Character belongs to another department or is sheriff')
    check(not officer(t),'Officer must clock out first')
    U([[INSERT INTO fs_members(character_id,department,rank_no,name,appointed_by,locker_id,created) VALUES(?,?,?,?,?,?,?) ON DUPLICATE KEY UPDATE rank_no=VALUES(rank_no),active=1,name=VALUES(name),appointed_by=VALUES(appointed_by)]],{who,d.department,req.rank,name(t),d.id,uid(),os.time()});audit(d.id,d.department,'hire',who,{rank=req.rank});notify(t,'Appointed to '..C.stations[d.department].name)
   else local m=check(member(req.id),'Member unavailable');check(m.department==d.department and tonumber(m.rank_no)<4,'Cannot dismiss this member');local t=online(m.character_id);check(not t or not officer(t),'Officer must clock out first');U('UPDATE fs_members SET active=0 WHERE character_id=?',{m.character_id});audit(d.id,d.department,'dismiss',m.character_id)end
  elseif op=='case' then
   check(R.text(req.title,120) and R.text(req.description,1000),'Title and case description required')
   local who,suspectName='','';if req.target then local t; t,who=target(src,req.target);suspectName=name(t)end
   local id=uid();U('INSERT INTO fs_cases(id,department,officer,suspect,suspect_name,title,description,created) VALUES(?,?,?,?,?,?,?,?)',{id,d.department,d.id,who,suspectName,req.title,req.description,os.time()});audit(d.id,d.department,'case',id)
  elseif op=='assignSuspect' then local c=case(req.case);check(c.status=='open' and c.suspect=='','Case already has a suspect');local t,who=target(src,req.target);U("UPDATE fs_cases SET suspect=?,suspect_name=? WHERE id=? AND suspect=''",{who,name(t),c.id});audit(d.id,d.department,'assign_suspect',c.id,{suspect=who})
  elseif op=='note' then local c=case(req.case);check(R.text(req.description,1000),'Note required');U('INSERT INTO fs_notes(case_id,officer,body,created) VALUES(?,?,?,?)',{c.id,d.id,req.description,os.time()})
  elseif op=='closeCase' then local c=case(req.case);check(d.rank==4 and not V("SELECT id FROM fs_warrants WHERE case_id=? AND status='active' LIMIT 1",{c.id}) and not V("SELECT suspect FROM fs_custody WHERE case_id=? LIMIT 1",{c.id}),'Resolve warrants and custody first');U("UPDATE fs_cases SET status='closed' WHERE id=?",{c.id});audit(d.id,d.department,'close_case',c.id)
  elseif op=='warrant' then
   check(R.can(d.rank,'warrant'),'Sheriff required');local c=case(req.case);check(c.suspect~='' and c.status=='open' and R.text(req.reason,255) and (req.kind=='search' or req.kind=='arrest'),'Valid case and reason required')
   check(not V("SELECT id FROM fs_warrants WHERE case_id=? AND kind=? AND status='active' LIMIT 1",{c.id,req.kind}),'Warrant already active')
   local id=uid();local bounty=R.int(req.bounty,0,5000) and req.bounty or 0;U('INSERT INTO fs_warrants(id,case_id,suspect,suspect_name,officer,department,kind,reason,bounty,created) VALUES(?,?,?,?,?,?,?,?,?,?)',{id,c.id,c.suspect,c.suspect_name,d.id,d.department,req.kind,req.reason,bounty,os.time()});audit(d.id,d.department,'warrant',id)
  elseif op=='cancelWarrant' then check(d.rank==4,'Sheriff required');U("UPDATE fs_warrants SET status='cancelled' WHERE id=? AND status='active'",{req.id});audit(d.id,d.department,'cancel_warrant',req.id)
  elseif op=='fine' then
   check(R.can(d.rank,'fine') and R.int(req.amount,1,C.fineMax) and R.text(req.reason,255),'Invalid fine or rank')
   local c=case(req.case);check(c.status=='open' and c.suspect~='' and c.suspect~=d.id,'Case suspect required')
   local id=uid();U('INSERT INTO fs_fines(id,case_id,department,officer,officer_name,suspect,suspect_name,reason,amount,created,due_at) VALUES(?,?,?,?,?,?,?,?,?,?,?)',{id,c.id,d.department,d.id,name(src),c.suspect,c.suspect_name,req.reason,req.amount,os.time(),os.time()+C.fineDue});audit(d.id,d.department,'fine',id,{amount=req.amount});local t=online(c.suspect);if t then notify(t,'Fine received. Open your character ledger to review and pay.')end
  elseif op=='cancelFine' then check(d.rank==4,'Sheriff required');U("UPDATE fs_fines SET status='cancelled' WHERE id=? AND department=? AND status='pending'",{req.id,d.department});audit(d.id,d.department,'cancel_fine',req.id)
  elseif op=='cuff' or op=='uncuff' or op=='escort' or op=='search' or op=='seize' or op=='arrest' or op=='jail' then
   local rows,caseId=custodyAction(src,d,op,req)
   if op=='search' then TriggerClientEvent(E..'search',src,rows,req.target,caseId);return end
  elseif op=='pardon' then
   check(d.rank==4,'Sheriff required');local c=check(custody[req.id],'No custody record');saveCustody(req.id,nil);sendCustody(online(req.id),nil,c.status=='jailed' and C.release or nil);audit(d.id,d.department,'release',req.id)
  elseif op=='registry' then
   check(type(req.id)=='string' and #req.id<=64 and ({wagon=true,horse=true,weapon=true})[req.kind],'Invalid registration lookup')
   local row
   if req.kind=='wagon' then row=S('SELECT id,name,model,owner_type,owner_id,stable_id,state,stolen FROM fl_wagons WHERE id=?',{req.id})
   elseif req.kind=='horse' then row=S('SELECT id,name,model,owner_type,owner_id,stable,status FROM frontier_horses WHERE id=?',{req.id})
   else row=S("SELECT s.instance_id AS id,s.item_id,c.kind AS container_kind,IF(c.id LIKE 'p_%' OR c.id LIKE 'e_%',SUBSTRING(c.id,3),'') AS holder FROM frontier_inventory_slots s JOIN frontier_inventory_containers c ON c.id=s.container_id WHERE s.instance_id=? AND s.item_id LIKE 'weapon_%'",{req.id})end
   audit(d.id,d.department,'registry_lookup',req.id,{kind=req.kind});TriggerClientEvent(E..'registry',src,row or false);return
  elseif op=='dispatchAccept' then U("UPDATE fs_dispatch SET status='assigned',responder=? WHERE id=? AND status='open'",{d.id,req.id});local call=S('SELECT * FROM fs_dispatch WHERE id=? AND responder=?',{req.id,d.id});if call then TriggerClientEvent(E..'dispatch',src,call)end
  elseif op=='dispatchClose' then U("UPDATE fs_dispatch SET status='closed' WHERE id=? AND responder=? AND status='assigned'",{req.id,d.id})
  else error('Unknown action',0)end
  sendView(src,v.mode,v.site)
 end)
end)

-- Lightweight person-bound field desk; no full registry or inventory scans on open.
local function fieldCase(src,d,t,who,title,reason)
 check(R.text(reason,255),'Enter a valid reason')
 local id=uid()
 U('INSERT INTO fs_cases(id,department,officer,suspect,suspect_name,title,description,created) VALUES(?,?,?,?,?,?,?,?)',{id,d.department,d.id,who,name(t),title,reason,os.time()})
 audit(d.id,d.department,'case',id)
 return id
end
local function quickValid(src,v)
 if not v or v.actor~=cid(src) or not officer(src) then return false end
 local ok,can=pcall(capable,src);if not ok or not can then return false end
 return R.quickTarget(v.who,cid(v.target),R.distance(pos(src),pos(v.target)),C.fieldReach)
end
local function quickView(src,v,records)
 if not quickValid(src,v) then quick[src]=nil;TriggerClientEvent(E..'quickClose',src);return end
 local d=officer(src);local c=custody[v.who]
 local payload={ticket=v.ticket,revision=v.revision,target=v.target,identified=v.identified==true,identity=v.identified and name(v.target) or 'Unknown person',distance=R.distance(pos(src),pos(v.target)),rank=d.rank,status=c and c.status or 'free',escort=escort[v.who]==src,otherEscort=escort[v.who]~=nil and escort[v.who]~=src,transport=carried[v.who] and carried[v.who].kind or false,canUnload=carried[v.who] and (carried[v.who].officer==src or d.rank==4) or false,hasWagon=fleet[src]~=nil,atOffice=station(src)~=nil and near(v.target,station(src)) or false,case=c and c.case_id or false,fineMax=C.fineMax,maxJail=C.maxJailMinutes,idState=v.idState or ''}
 if v.identified and records then
  payload.warrants=Q("SELECT kind,reason,department FROM fs_warrants WHERE suspect=? AND status='active' ORDER BY created DESC LIMIT 20",{v.who})
  payload.fines=tonumber(V("SELECT COALESCE(SUM(amount),0) FROM fs_fines WHERE suspect=? AND status IN ('pending','paying')",{v.who})) or 0
 end
 if quick[src]==v and quickValid(src,v)then TriggerClientEvent(E..'quickView',src,payload)end
end
RegisterNetEvent(E..'quickOpen',function(id)
 local src=source;run(src,function()
  guard(src);local now=GetGameTimer();check(not quickAt[src] or now-quickAt[src]>=350,'Wait before opening another interaction');quickAt[src]=now
  local t,who=target(src,id)
  local v={actor=cid(src),target=t,who=who,ticket=uid(),identified=false,revision=1}
  quick[src]=v;quickView(src,v)
 end)
end)
RegisterNetEvent(E..'quickClose',function(ticket)
 local v=quick[source];if v and v.ticket==ticket then quick[source]=nil end
end)
RegisterNetEvent(E..'quickAction',function(ticket,req)
 local src=source;run(src,function()
  local v=quick[src];check(v and v.ticket==ticket and quickValid(src,v) and type(req)=='table' and type(req.op)=='string' and R.quickAction(req.op),'Field interaction expired')
  local now=GetGameTimer();check(not quickAt[src] or now-quickAt[src]>=350,'Please wait before repeating an action');quickAt[src]=now
  local d=guard(src);local op=req.op;local t,who=target(src,v.target);check(who==v.who,'Character changed');local c=custody[who]
  if op~='refresh' then check(req.revision==v.revision,'Action already used; refresh status');v.revision=v.revision+1 end
  req.target=t
  if op=='identify' then
   if v.identified then return quickView(src,v,true) end
   local prior=identRequests[t];check(not prior or prior.expires<=os.time(),'Identification request already pending')
   local id=uid();identRequests[t]={id=id,officer=src,actor=v.actor,who=who,ticket=v.ticket,expires=os.time()+C.identificationSeconds}
   v.idState='Requested';TriggerClientEvent(E..'idRequest',t,id);notify(t,'An officer requests your identification. Use /showid or /refuseid.')
  elseif op=='warrants' then check(v.identified,'Request identification first');return quickView(src,v,true)
  elseif op=='warning' then
   check(R.text(req.reason,255),'Enter a warning reason')
   local id=c and c.case_id or fieldCase(src,d,t,who,'Field warning',req.reason)
   U('INSERT INTO fs_notes(case_id,officer,body,created) VALUES(?,?,?,?)',{id,d.id,'Warning: '..req.reason,os.time()});audit(d.id,d.department,'warning',who,{case=id});notify(t,'Sheriff warning: '..req.reason)
  elseif op=='fine' then
   check(R.can(d.rank,'fine') and R.int(req.amount,1,C.fineMax) and R.text(req.reason,255),'Invalid fine or rank')
   local file=c and c.case_id or fieldCase(src,d,t,who,'Field citation',req.reason)
   local id=uid();U('INSERT INTO fs_fines(id,case_id,department,officer,officer_name,suspect,suspect_name,reason,amount,created,due_at) VALUES(?,?,?,?,?,?,?,?,?,?,?)',{id,file,d.department,d.id,name(src),who,name(t),req.reason,req.amount,os.time(),os.time()+C.fineDue});audit(d.id,d.department,'fine',id,{amount=req.amount});notify(t,'Fine received. Use /lawbills to review and pay.')
  elseif op=='cuff' then
   check(not c,'Character already in custody');check(R.can(d.rank,'cuff'),'Not authorized')
   local ok,n=inv:SheriffInventory('countActive',src,d.department,'lawcount:'..uid());check(ok and (n.law_cuffs or 0)>0,'Department handcuffs required')
   local reason=req.reason or 'Temporary detention; investigation pending';check(R.text(reason,255),'Enter a valid reason')
   local warrant=S("SELECT w.case_id FROM fs_warrants w JOIN fs_cases c ON c.id=w.case_id WHERE w.suspect=? AND w.kind='arrest' AND w.status='active' AND c.status='open' ORDER BY w.created DESC LIMIT 1",{who})
   req.case=warrant and warrant.case_id or fieldCase(src,d,t,who,'Field detention',reason)
   if warrant then U('INSERT INTO fs_notes(case_id,officer,body,created) VALUES(?,?,?,?)',{req.case,d.id,'Detention: '..reason,os.time()})end
   custodyAction(src,d,op,req)
  elseif op=='loadWagon' or op=='loadHorse' or op=='unload' then transportAction(src,d,t,who,c,op)
  elseif op~='refresh' then
   if op=='jail' then check(c and c.status=='arrested','Record a formal arrest before booking into prison')end
   local rows,caseId=custodyAction(src,d,op,req)
   if op=='search' then TriggerClientEvent(E..'quickSearch',src,v.ticket,rows,caseId,v.revision);return end
   if op=='jail' then quick[src]=nil;TriggerClientEvent(E..'quickClose',src);return end
  end
  quickView(src,v,false)
 end)
end)
local function respondID(src,accepted,id)
 run(src,function()
  local q=identRequests[src];check(q and q.expires>os.time() and q.who==cid(src) and (not id or id==q.id),'No active identification request')
  identRequests[src]=nil;TriggerClientEvent(E..'idClear',src)
  local v=quick[q.officer];check(v and v.ticket==q.ticket and v.target==src and v.actor==q.actor and quickValid(q.officer,v),'Officer no longer nearby')
  v.identified=accepted==true;v.idState=accepted and 'Verified' or 'Refused'
  local d=officer(q.officer);audit(d.id,d.department,'identification',v.who,{accepted=accepted==true})
  quickView(q.officer,v,accepted==true);notify(src,accepted and 'Identification shown.' or 'Identification refused.')
 end)
end
RegisterNetEvent(E..'idResponse',function(id,accepted)if type(id)=='string' and type(accepted)=='boolean' then respondID(source,accepted,id)end end)
RegisterCommand('showid',function(src)if src>0 then respondID(src,true)end end,false)
RegisterCommand('refuseid',function(src)if src>0 then respondID(src,false)end end,false)
CreateThread(function()
 while true do Wait(1000)
  if ready then
   for src,v in pairs(quick)do if not quickValid(src,v)then quick[src]=nil;TriggerClientEvent(E..'quickClose',src)end end
   for src,q in pairs(identRequests)do if q.expires<=os.time() or not quick[q.officer] or quick[q.officer].ticket~=q.ticket then identRequests[src]=nil;TriggerClientEvent(E..'idClear',src);local v=quick[q.officer];if v and v.ticket==q.ticket then v.idState='Expired';quickView(q.officer,v,false)end end end
  end
 end
end)
RegisterCommand('sheriffappoint',function(src,args)
 if src~=0 and not IsPlayerAceAllowed(src,C.adminAce) then return end
 run(src,function()
  local t=tonumber(args[1]);local dept=args[2];check(t and C.stations[dept],'Usage: /sheriffappoint serverID department');local who=check(cid(t),'Character unavailable')
  local prior=S('SELECT * FROM fs_members WHERE character_id=?',{who});check(not prior or prior.department==dept,'Transfer existing membership manually after returning all equipment')
  check(not V('SELECT character_id FROM fs_members WHERE department=? AND rank_no=4 AND active=1 AND character_id<>? LIMIT 1',{dept,who}),'Department already has a sheriff')
  U([[INSERT INTO fs_members(character_id,department,rank_no,name,appointed_by,locker_id,created) VALUES(?,?,4,?,?,?,?) ON DUPLICATE KEY UPDATE rank_no=4,active=1]],{who,dept,name(t),'admin',uid(),os.time()});notify(t,'Appointed sheriff of '..C.stations[dept].name);notify(src,'Sheriff appointed')
 end)
end,false)
RegisterCommand('sheriffrelease',function(src,args)if src~=0 and not IsPlayerAceAllowed(src,C.adminAce) then return end;run(src,function()local t=tonumber(args[1]);local who=check(t and cid(t),'Target required');local c=custody[who];saveCustody(who,nil);sendCustody(t,nil,c and c.status=='jailed' and C.release or nil);audit('admin','admin','release',who)end)end,false)
local function disconnect(src)
 local d=duty[src];duty[src]=nil;deleteFleet(src);local who=cid(src);if who then carried[who]=nil end;views[src]=nil;quick[src]=nil;quickAt[src]=nil;identRequests[src]=nil;dutyHint(src,false)
 for t,q in pairs(identRequests)do if q.officer==src then identRequests[t]=nil end end
 for officerId,q in pairs(quick)do if q.target==src then quick[officerId]=nil;TriggerClientEvent(E..'quickClose',officerId)end end
 for who,s in pairs(escort)do if s==src or online(who)==src then escort[who]=nil;sendCustody(online(who),custody[who])end end
 if d then print('[frontier_sheriff] '..d.id..' left duty; issued gear locked until duty resumes')end
end
AddEventHandler('playerDropped',function()disconnect(source)end)
AddEventHandler('frontier:playerUnloaded',function(p)disconnect(p.source);sendCustody(p.source,nil)end)
AddEventHandler('frontier:playerLoaded',function(p)if ready then local c=custody[p.frontierCharacterId];sendCustody(p.source,c,c and c.status=='jailed' and C.jail or nil)end end)
AddEventHandler('onResourceStop',function(n)if n==GetCurrentResourceName() then for src in pairs(fleet)do deleteFleet(src)end;for _,p in pairs(core:GetPlayers())do TriggerClientEvent(E..'custody',p.source,false,false)end end end)
MySQL.ready(function()
 while not ready do
  local ok,why=pcall(function()
   for dept in pairs(C.stations)do accounts[dept]=tonumber(check(V("SELECT id FROM frontier_economy_accounts WHERE owner_type='sheriff_service' AND owner_id=? AND account_type='treasury' AND currency='USD'",{dept}),'Apply Sheriff SQL migration'))end
   Q('SELECT id FROM fs_payments LIMIT 0');for _,c in ipairs(Q('SELECT * FROM fs_custody'))do custody[c.suspect]=c end
   for _,j in ipairs(Q("SELECT * FROM fs_duty_loadouts WHERE phase<>'civilian'"))do loadouts[j.character_id]=j end
   for _,item in ipairs({'law_cuffs','law_badge'})do local ok,e=inv:RegisterItem(item,{name=C.supplies[item].label,description='Department property',grams=item=='law_cuffs' and 300 or 50,maxStack=1,category='Law enforcement'});check(ok,e)end
   ready=true
  end)
  if not ok then print('[frontier_sheriff] Startup: '..tostring(why));Wait(5000)end
 end
 print('[frontier_sheriff] Ready')
 local last=os.time();local nextFunding=0
 while true do Wait(5000);if not busy then
  run(nil,function()
   local now=os.time();local elapsed=now-last;last=now
   if now>=nextFunding then
    nextFunding=now+60;local hour=math.floor(now/C.fundingSeconds)
    for dept,acc in pairs(accounts)do
     if not V('SELECT id FROM fs_payments WHERE id=?',{'fund:initial:'..dept}) then payment('fund:initial:'..dept,'fund',dept,'',0,acc,C.initialFunding)end
     local key='fund:'..dept..':'..hour
     if funds(dept)<C.treasuryCap and not V('SELECT id FROM fs_payments WHERE id=?',{key}) then payment(key,'fund',dept,'',0,acc,math.min(C.hourlyFunding,C.treasuryCap-funds(dept)))end
    end
   end
   for src,d in pairs(duty)do
    if cid(src)~=d.id then duty[src]=nil;quick[src]=nil;dutyHint(src,false)
    elseif now>=d.nextPay then
     if not restrained(src) then
       local key='salary:'..d.session..':'..d.nextPay
       payment(key,'salary',d.department,d.id,0,d.cash,C.ranks[d.rank].salary)
       local ok=settle(key)
       notify(src,ok and ('Duty salary paid: $%.2f'):format(C.ranks[d.rank].salary/100) or 'Salary journal queued')
      end
     d.nextPay=now+C.salarySeconds
    end
   end
   financeTick();fleetTick()
   -- A disconnected officer loses duty. Restore the exact civilian inventory
   -- on the next loaded session, including after a resource/server restart.
   for who,j in pairs(loadouts)do
    local src=online(who)
    if src and not officer(src) then
     local ok,why=pcall(function()
      if j.phase=='entering' then local done=finishSwap(src,j);if not done then return end end
      if j.phase=='duty' then j=queueSwap(who,j.department,'leaving') end
      if j.phase=='leaving' then
       local done=finishSwap(src,j)
       if done then notify(src,'Personal inventory restored after duty interruption.') end
      end
     end)
     if not ok then print('[frontier_sheriff] Loadout recovery: '..tostring(why))end
    end
   end
   for who,c in pairs(custody)do
    local src=online(who)
    if R.held(c.status) then
     if tonumber(c.expires)<=now then saveCustody(who,nil);sendCustody(src,nil)
     elseif src then local e=escort[who];if e and (not officer(e) or R.distance(pos(src),pos(e))>12)then escort[who]=nil end;sendCustody(src,c)end
    elseif c.status=='jailed' and src then
     local left=R.tick(tonumber(c.remaining),elapsed)
     if left<=0 then saveCustody(who,nil);sendCustody(src,nil,C.release);notify(src,'Sentence completed')
     else c.remaining=left;U('UPDATE fs_custody SET remaining=?,updated=? WHERE suspect=?',{left,now,who});sendCustody(src,c,R.distance(pos(src),C.jail)>C.jail.radius and C.jail or nil)end
    end
   end
  end)
 end end
end)
