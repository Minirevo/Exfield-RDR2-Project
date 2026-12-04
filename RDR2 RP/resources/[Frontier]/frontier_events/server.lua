local C,F=FrontierEvents,FrontierFugitiveServer
local Q,S,U,V=MySQL.query.await,MySQL.single.await,MySQL.update.await,MySQL.scalar.await
local core,eco,inv=exports.frontier_core,exports.frontier_economy,exports.frontier_inventory
local E='frontier_events:'
local templates,active,nextAt,last,work={},{},{},{},{}
local ready,busy=false,false
for _,t in ipairs(C.templates)do templates[t.id]=t end
local function started(r)return GetResourceState(r)=='started'end
local function notify(src,msg)TriggerClientEvent(E..'notice',src,msg)end
local function cid(src)return core:GetPlayerCharacterId(src)end
local function near(src,p,r)
 local ped=GetPlayerPed(src);if ped==0 or GetPlayerRoutingBucket(src)~=0 then return false end
 local v=GetEntityCoords(ped);return (v.x-p.x)^2+(v.y-p.y)^2<=r*r and math.abs(v.z-p.z)<=20
end
local function serviceCheck(resource,method,src)
 if not started(resource) then return false end
 local ok,value=pcall(function()return exports[resource][method](exports[resource],src)end)
 return ok and value==true
end
local function eligible(src,kind)
 local who=cid(src);if not who then return false end
 if started('frontier_medical') and not serviceCheck('frontier_medical','CanAct',src) then return false end
 if kind=='medical' then return serviceCheck('frontier_medical','IsEventMedic',src) end
 if kind=='law' then return serviceCheck('frontier_sheriff','IsOnDuty',src) end
 if kind=='criminal' then return serviceCheck('frontier_outlaw','CanTakeWorldEvent',src) end
 return false
end
local function physical(t)return t.steps~=nil end
local function scene(e)
 local town=tonumber(e.step)==2 and e.destination~='' and e.destination or e.town
 return C.scenes[town] or C.towns[town]
end
local dispatchRegistered={}
local function dispatchEvent(e,close)
 local t=templates[e.template]
 if t.kind=='law' and started('frontier_sheriff') then
  if not close and dispatchRegistered[e.id] then return true end
  local called,ok=pcall(function()return exports.frontier_sheriff:WorldEventDispatch(e.id,t.title..' · '..C.towns[e.town].name,scene(e),close==true)end)
  if called and ok then dispatchRegistered[e.id]=not close or nil;return true end
  return false
 end
end
local function assignLawDispatch(e,who)
 if templates[e.template].kind~='law' then return end
 if dispatchEvent(e,false) then
  U("UPDATE fs_dispatch SET status='assigned',responder=? WHERE id=? AND reporter='world_event' AND status IN ('open','assigned')",{who,e.id})
 end
end
local function cargoMetadata(e)return json.encode({event=e.id})end
local function cargo(src,e,add)
 local key='event-cargo:'..e.id..(add and ':take' or ':deliver')
 if add then return inv:AddItem(src,'world_event_parcel',1,cargoMetadata(e),key) end
 return inv:RemoveItem(src,'world_event_parcel',1,cargoMetadata(e),key)
end
local function sendList(src,request)
 local list={};local who=cid(src);local now=os.time();local roles={}
 if who then
  for id,e in pairs(active)do
   local t=templates[e.template]
   if t and physical(t) and e.expires>now and (e.actor=='' or e.actor==who) then
    if roles[t.kind]==nil then roles[t.kind]=eligible(src,t.kind) end
    if roles[t.kind] then
     local step=tonumber(e.step) or 1
     local point=t.id=='fugitive' and F.point(e) or scene(e)
     if point and t.steps[step] then list[#list+1]={id=id,title=t.title,body=t.body,kind=t.kind,template=t.id,stage=step,step=t.steps[step],point=point,claimed=e.actor~='',expires=e.expires}end
    end
   end
  end
 end
 TriggerClientEvent(E..'list',src,list,request)
end
local function publish()
 local modifiers={}
 for _,e in pairs(active)do local t=templates[e.template];if t and t.item and e.expires>os.time() then modifiers[t.item]={ask=t.ask,bid=t.bid,rate=t.rate,region=t.kind=='town' and e.town or '',demand=t.demand or 1,localRate=t.localRate or 1,expires=e.expires}end end
 GlobalState.frontierEventMarket=modifiers
 for _,p in pairs(core:GetPlayers())do sendList(p.source)end
end
local function claim(src,e)
 local who=cid(src);local t=e and templates[e.template]
 if not who or not t or not physical(t) or e.expires<=os.time() or not eligible(src,t.kind) then return false,'Event is no longer available or you are not on duty.' end
 if e.actor~='' and e.actor~=who then return false,'Another responder has this event.' end
 if e.actor=='' then
  for _,other in pairs(active)do if other.actor==who then return false,'Finish your current event first.' end end
  if U("UPDATE frontier_world_events SET actor=? WHERE id=? AND actor='' AND state='open' AND expires>?",{who,e.id,os.time()})~=1 then return false,'Event has already been claimed.' end
  e.actor=who
 end
 assignLawDispatch(e,who)
 return true
end
local function news(e,t)
 if physical(t) then return end
 local body=t.body..(' Commodity: %s. Import ask %+.0f%%; export bid %+.0f%%; incoming supply %+.0f%%.'):format(t.item,(t.ask-1)*100,(t.bid-1)*100,(t.rate-1)*100)
 local ok=exports.frontier_character:PublishNews({key='world:'..e.id,region=t.kind=='market' and 'global' or e.town,category=t.kind=='market' and 'trade' or 'town',headline=t.title,body=body,expires=e.expires})
 if ok then U('UPDATE frontier_world_events SET announced=1 WHERE id=?',{e.id});e.announced=1 end
end
local function spawn(kind,forced,forcedTown)
 local candidates={}
 for _,t in ipairs(C.templates)do if t.kind==kind and (not forced or t.id==forced) then
  local duplicate=false;for _,e in pairs(active)do local old=templates[e.template];if old and (old.id==t.id or t.item and old.item==t.item) then duplicate=true end end
  if not duplicate then candidates[#candidates+1]=t end
 end end
 if #candidates==0 then return end
 local t=candidates[math.random(#candidates)]
 local townIds={};for id in pairs(C.towns)do townIds[#townIds+1]=id end
 local town=t.town or forcedTown or townIds[math.random(#townIds)]
 local dest=''
 if kind=='criminal' then repeat dest=townIds[math.random(#townIds)] until dest~=town end
 local id=V("SELECT REPLACE(LOWER(UUID()),'-','')");local now=os.time()
 local e={id=id,template=t.id,town=town,destination=dest,actor='',step=1,expires=now+t.duration,announced=0}
 U('INSERT INTO frontier_world_events(id,template,town,destination,expires) VALUES(?,?,?,?,?)',{id,t.id,town,dest,e.expires});active[id]=e
 if physical(t) then
  dispatchEvent(e,false)
  for _,p in pairs(core:GetPlayers())do if eligible(p.source,kind) then notify(p.source,t.title..' · '..C.towns[town].name..' — /events to review')end end
 else news(e,t)end
 return e
end
local function locked(fn)
 if not ready or busy then return end
 busy=true;local ok,err=pcall(fn);busy=false;if not ok then print('[frontier_events] '..tostring(err))end
end
exports('ClaimLawEvent',function(src,id)
 if GetInvokingResource()~='frontier_sheriff' or not ready or busy then return false,'Event registry busy or unavailable.' end
 local e=type(id)=='string' and active[id]
 if not e or templates[e.template].kind~='law' then return false,'This world event has expired.' end
 busy=true
 local called,ok,why=pcall(function()
  local assigned,reason=claim(src,e)
  if not assigned then return false,reason end
  publish()
  TriggerClientEvent(E..'track',src,id)
  return true
 end)
 busy=false
 if not called then print('[frontier_events] ClaimLawEvent: '..tostring(ok));return false,'Could not confirm event assignment; retry.' end
 return ok,why
end)
local function recover()
 for _,e in ipairs(Q("SELECT id,account_id,reward FROM frontier_world_events WHERE state='paying' LIMIT 20"))do
  local ok,why=eco:CreditAccount(tonumber(e.account_id),tonumber(e.reward),{key='world-event:'..e.id,reason='World event reward'})
  if ok then U("UPDATE frontier_world_events SET state='done' WHERE id=? AND state='paying'",{e.id})else print('[frontier_events] Reward pending '..e.id..': '..tostring(why))end
 end
end
F.init({
 active=function(id)return active[id]end, scene=scene, cid=cid, eligible=eligible, claim=claim, notice=notify, publish=publish, lock=locked,
 cuffs=function(src)return serviceCheck('frontier_sheriff','HasEventCuffs',src)end,
 armed=function(src)return serviceCheck('frontier_inventory','HasIntimidationWeapon',src)end,
 office=function(e)
  local ok,p=pcall(function()return exports.frontier_sheriff:GetEventOffice(e.town)end)
  return ok and p or nil
 end,
 advance=function(e,step)
  if U("UPDATE frontier_world_events SET step=? WHERE id=? AND state='open' AND step=?",{step,e.id,e.step})~=1 then return false end
  e.step=step;return true
 end,
 fail=function(e)
  if U("UPDATE frontier_world_events SET state='failed' WHERE id=? AND actor=? AND state='open'",{e.id,e.actor})~=1 then return false end
  active[e.id]=nil;dispatchEvent(e,true);return true
 end,
 complete=function(src,e)
  local ok,a=eco:GetCharacterAccounts(src)
  if not ok or type(a)~='table' or a.characterId~=e.actor or not a.cash then notify(src,'Reward account unavailable. Retry handover.');return false end
  local t=templates[e.template]
  if U("UPDATE frontier_world_events SET state='paying',account_id=?,reward=? WHERE id=? AND state='open' AND actor=? AND step=3",{a.cash.id,t.reward,e.id,e.actor})~=1 then notify(src,'Handover could not be saved. Retry.');return false end
  active[e.id]=nil;dispatchEvent(e,true);recover();notify(src,'Prisoner delivered. Reward submitted: $'..string.format('%.2f',t.reward/100));return true
 end
})
RegisterNetEvent(E..'refresh',function(request)
 local src=source
 if type(request)~='number' or request%1~=0 or request<1 or request>2147483646 then return end
 if last[src] and GetGameTimer()-last[src]<750 then TriggerClientEvent(E..'refreshError',src,request,'Please retry in a moment.');return end
 last[src]=GetGameTimer()
 if not ready or busy or not cid(src) then TriggerClientEvent(E..'refreshError',src,request,not ready and 'Event registry is starting.' or busy and 'Event registry is busy; try again.' or 'Load a character first.');return end
 local ok,err=pcall(sendList,src,request)
 if not ok then print('[frontier_events] Refresh: '..tostring(err));TriggerClientEvent(E..'refreshError',src,request,'Event registry unavailable.')end
end)
RegisterNetEvent(E..'begin',function(id)
 local src=source;locked(function()
  if type(id)~='string' or not active[id] or work[src] then return end
  local e=active[id];local t=templates[e.template];local who=cid(src)
  if not physical(t) or e.expires<=os.time() or not eligible(src,t.kind) or (e.actor~='' and e.actor~=who) then return end
  if t.id=='fugitive' then F.begin(src,e);return end
  local point=scene(e)
  if not near(src,point,C.reach+3) then notify(src,'Approach the incident location.');return end
  local claimed,why=claim(src,e)
  if not claimed then notify(src,why);return end
  local seconds=8
  work[src]={id=id,actor=who,step=e.step,ends=GetGameTimer()+seconds*1000}
  TriggerClientEvent(E..'progress',src,t.steps[e.step],seconds,id,false);publish()
 end)
end)
local function finishWork(src,w)
 local e=active[w.id];local t=e and templates[e.template]
 if not e or e.expires<=os.time() or cid(src)~=w.actor or e.actor~=w.actor or e.step~=w.step or not eligible(src,t.kind) then work[src]=nil;notify(src,'Event interrupted: assignment expired or duty/medical status changed.');TriggerClientEvent(E..'interrupted',src,w.id);return end
 local point=scene(e)
 local radius=C.reach+3
 if not near(src,point,radius) then work[src]=nil;notify(src,'Event interrupted: moved away from the incident.');TriggerClientEvent(E..'interrupted',src,w.id);return end
 if GetGameTimer()<w.ends then return end
 if t.kind=='medical' then
  local ok,result=exports.frontier_medical:EventPatient(src,t.id,e.id,e.step==2)
  if not ok then work[src]=nil;notify(src,tostring(result));return end
  if e.step==1 then notify(src,'Examination: '..result.description..' ('..result.region..'). Required supply: '..result.item)end
 elseif t.kind=='criminal' then
  local ok,why=cargo(src,e,e.step==1)
  if not ok then work[src]=nil;notify(src,'Parcel operation unavailable: '..tostring(why));return end
 end
 if e.step<#t.steps then
  if U("UPDATE frontier_world_events SET step=step+1 WHERE id=? AND state='open' AND step=?",{e.id,e.step})==1 then e.step=e.step+1;notify(src,'Objective complete. Continue: '..t.steps[e.step])end
 else
  local ok,a=eco:GetCharacterAccounts(src)
  if not ok or type(a)~='table' or a.characterId~=w.actor or not a.cash then work[src]=nil;notify(src,'Could not access reward account: '..tostring(ok and 'character changed' or a));TriggerClientEvent(E..'interrupted',src,w.id);return end
  if U("UPDATE frontier_world_events SET state='paying',account_id=?,reward=? WHERE id=? AND state='open' AND actor=? AND step=?",{a.cash.id,t.reward,e.id,w.actor,e.step})==1 then active[e.id]=nil;dispatchEvent(e,true);recover();notify(src,'Event complete. Reward submitted: $'..string.format('%.2f',t.reward/100))else notify(src,'Could not save event completion. Try again.')end
 end
 work[src]=nil;publish()
end
RegisterCommand('eventspawn',function(src,args)
 if src~=0 then local allowed=IsPlayerAceAllowed(src,'frontier.events.admin');if allowed~=true and allowed~=1 then return end end
 local t=templates[args[1] or ''];if not t then if src>0 then notify(src,'Usage: /eventspawn template_id')else print('Usage: eventspawn template_id')end;return end
 locked(function()
  local n=0;for _,e in pairs(active)do if physical(templates[e.template])==physical(t) then n=n+1 end end
  if n>=(physical(t) and C.maxPhysical or C.maxEconomic) then if src>0 then notify(src,'Event limit reached')end;return end
  local town=args[2] and args[2]:lower() or nil
  if town and (not C.towns[town] or t.town and t.town~=town) then if src>0 then notify(src,'Invalid town for this event.')else print('Invalid town for this event.')end;return end
  local e=spawn(t.kind,t.id,town);publish()
  if src>0 then notify(src,e and 'Event generated: '..t.title or 'Event already active')end
 end)
end,false)
-- Expired bound parcels can be discarded without a payout.
RegisterCommand('eventdiscard',function(src)
 if src==0 then return end
 locked(function()
  local who=cid(src);if not who then return end
  for _,e in ipairs(Q("SELECT id FROM frontier_world_events WHERE actor=? AND state='expired' AND template IN ('contraband','rival_contact','stolen_cargo') ORDER BY expires DESC LIMIT 50",{who}))do
   local ok=cargo(src,e,false);if ok then U("UPDATE frontier_world_events SET state='discarded' WHERE id=? AND state='expired'",{e.id})end
  end
  notify(src,'Expired assignment parcel cleanup complete.')
 end)
end,false)
AddEventHandler('playerDropped',function()work[source]=nil;last[source]=nil end)
AddEventHandler('frontier:playerUnloaded',function(p)if p then work[p.source]=nil;last[p.source]=nil end end)
AddEventHandler('onResourceStop',function(r)if r==GetCurrentResourceName() then GlobalState.frontierEventMarket={} end end)
MySQL.ready(function()
 Q([[CREATE TABLE IF NOT EXISTS frontier_world_events (id CHAR(32) PRIMARY KEY,template VARCHAR(32) NOT NULL,town VARCHAR(24) NOT NULL,destination VARCHAR(24) NOT NULL DEFAULT '',actor VARCHAR(64) NOT NULL DEFAULT '',step INT NOT NULL DEFAULT 1,expires BIGINT UNSIGNED NOT NULL,announced TINYINT NOT NULL DEFAULT 0,state VARCHAR(16) NOT NULL DEFAULT 'open',account_id BIGINT UNSIGNED NOT NULL DEFAULT 0,reward INT NOT NULL DEFAULT 0,KEY event_state(state,expires)) ENGINE=InnoDB]])
 -- An interrupted escort resumes at surrender rather than pretending the NPC survived a restart.
 U("UPDATE frontier_world_events SET step=2 WHERE state='open' AND template='fugitive' AND step=3")
 for _,e in ipairs(Q("SELECT * FROM frontier_world_events WHERE state='open' AND expires>?",{os.time()}))do if templates[e.template] and C.towns[e.town] then e.step=tonumber(e.step);e.expires=tonumber(e.expires);active[e.id]=e end end
 for k,v in pairs(C.intervals)do nextAt[k]=os.time()+math.random(v[1],v[2])end
 local registered,why
 repeat
 registered,why=inv:RegisterItem('world_event_parcel',{name='Sealed assignment parcel',description='Bound to a specific underworld assignment.',category='Contraband',grams=750,maxStack=1,metadata='{}',usable=false,store=false,transfer=false,drop=false})
 if not registered then print('[frontier_events] Parcel registration pending: '..tostring(why));Wait(5000)end
 until registered
 ready=true;locked(function()
  -- Repoint existing open dispatches after upgrading scene anchors.
  if started('frontier_sheriff') then
   for _,e in pairs(active)do if templates[e.template].kind=='law' then local p=scene(e);U("UPDATE fs_dispatch SET x=?,y=?,z=? WHERE id=? AND reporter='world_event'",{p.x,p.y,p.z,e.id})end end
  end
  recover();publish()
 end)
 CreateThread(function()while true do Wait(1000);locked(function()for src,w in pairs(work)do finishWork(src,w)end;F.tick()end)end end)
 while true do
  Wait(C.checkSeconds*1000);locked(function()
   local now=os.time()
   U("UPDATE frontier_world_events SET state='expired' WHERE state='open' AND expires<=?",{now})
   if started('frontier_sheriff') then U([[UPDATE fs_dispatch d JOIN frontier_world_events e ON e.id=d.id SET d.status='closed' WHERE d.reporter='world_event' AND d.status IN ('open','assigned') AND (e.state<>'open' OR e.expires<=?)]],{now})end
   local pn,en=0,0
   for id,e in pairs(active)do
    if e.expires<=now then dispatchEvent(e,true);active[id]=nil
    else local t=templates[e.template];if physical(t) then pn=pn+1;dispatchEvent(e,false) else en=en+1;if tonumber(e.announced)==0 then news(e,t)end end end
   end
   recover()
   for k,v in pairs(C.intervals)do if now>=nextAt[k] then
    local isPhysical=k~='market' and k~='town';local allowed=not isPhysical
    if isPhysical then for _,p in pairs(core:GetPlayers())do if eligible(p.source,k) then allowed=true;break end end end
    if allowed and (isPhysical and pn<C.maxPhysical or not isPhysical and en<C.maxEconomic) then spawn(k);if isPhysical then pn=pn+1 else en=en+1 end end
    nextAt[k]=now+math.random(v[1],v[2])
   end end
   publish()
  end)
 end
end)
