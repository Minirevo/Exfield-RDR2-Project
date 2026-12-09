local C,F,R=FrontierEvents,FrontierFugitiveServer,FrontierRegionalEvents
local Q,S,U,V=MySQL.query.await,MySQL.single.await,MySQL.update.await,MySQL.scalar.await
local core,eco,inv=exports.frontier_core,exports.frontier_economy,exports.frontier_inventory
local E='frontier_events:'
local templates,active,nextAt,last={},{},{},{}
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
-- NPC emergency missions follow the nearest populated service town, not the duty office.
local function regional(kind)return kind=='medical' or kind=='law' end
local function serviceTown(src)
 local ped=GetPlayerPed(src);if ped==0 or GetPlayerRoutingBucket(src)~=0 then return end
 local v=GetEntityCoords(ped);local best,score
 for id,t in pairs(C.towns)do
  local d=(v.x-t.x)^2+(v.y-t.y)^2
  if d<=C.serviceTownRadius^2 and (not score or d<score or d==score and id<best) then best,score=id,d end
 end
 return best
end
local function localEvent(src,e,kind,who)
 if not regional(kind) then return true end
 if e.actor~='' then return e.actor==who end
 return serviceTown(src)==e.town
end
exports('IsLawEventLocal',function(src,id)
 if GetInvokingResource()~='frontier_sheriff' then return false end
 local e=active[id];local who=cid(src)
 return who~=nil and e~=nil and templates[e.template].kind=='law' and e.expires>os.time() and localEvent(src,e,'law',who)
end)
local function physical(t)return t.steps~=nil end
local function scene(e)
 return C.sceneFor(e)
end
local function shopReservations()
 local out={}
 for _,e in pairs(active)do if e.template=='robbery_report' and e.expires>os.time() then local p=scene(e);if p and C.shopId(p) then out[C.shopId(p)]=true end end end
 GlobalState.frontierEventShopReservations=out
end
local function availableRobbery(town)
 local reserved=GlobalState.frontierEventShopReservations or {}
 local result={}
 for index,p in ipairs(C.locations[town].shop or {})do
  local id=C.shopId(p)
  if id and not reserved[id] and (GetResourceKvpInt('robbery:next:'..id) or 0)<=os.time() then
   if started('frontier_outlaw') then
    local ok,available=pcall(function()return exports.frontier_outlaw:CanStartEventRobbery(id)end)
    if ok and available then result[#result+1]=index end
   end
  end
 end
 return result
end
local dispatchRegistered={}
local function dispatchEvent(e,close)
 local t=templates[e.template]
 if close and t.kind=='medical' and started('frontier_medical') then exports.frontier_medical:ForgetEventPatients(e.id) end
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
local goods={contraband='world_event_contraband',rival_contact='world_event_intelligence',stolen_cargo='world_event_cargo'}
local function cargo(src,e,add)
 local item=goods[e.template] or 'world_event_parcel'
 local key='event-goods:'..e.id..(add and ':take' or ':deliver')
 if add then return inv:AddItem(src,item,1,cargoMetadata(e),key) end
 local ok,why=inv:RemoveItem(src,item,1,cargoMetadata(e),key)
 if ok then return ok,why end
 -- Compatibility for parcels collected before V3.
 return inv:RemoveItem(src,'world_event_parcel',1,cargoMetadata(e),'event-cargo:'..e.id..':deliver')
end
local function sendList(src,request)
 local list={};local who=cid(src);local now=os.time();local roles={}
 if who then
  for id,e in pairs(active)do
   local t=templates[e.template]
   if t and physical(t) and e.expires>now and (e.actor=='' or e.actor==who) then
    if roles[t.kind]==nil then roles[t.kind]=eligible(src,t.kind) end
    if roles[t.kind] and localEvent(src,e,t.kind,who) then
     local step=tonumber(e.step) or 1
     local point=F.point(e)
     if point and t.steps[step] then list[#list+1]={id=id,title=t.title,body=t.body,kind=t.kind,template=t.id,stage=step,step=t.steps[step],point=point,claimed=e.actor~='',expires=e.expires}end
    end
   end
  end
 end
 TriggerClientEvent(E..'list',src,list,request)
end
local function affected(e,t)
 if not t.item then return {} end
 if tonumber(e.format_version or 1)<3 then return {t.item}end
 if t.bundle then return t.bundle end
 if t.commodities then return {t.commodities[FrontierSceneRules.seed(e.id,19)%#t.commodities+1]}end
 return {t.item}
end
local marketSignature
local function publish()
 shopReservations()
 local modifiers,ids={},{}
 local now=os.time();local phases={}
 for id,e in pairs(active)do if e.expires>now and templates[e.template].item then local phase=R.phase(e,templates[e.template],now);phases[id]=phase;ids[#ids+1]=id end end
 table.sort(ids)
 local keys={};for _,id in ipairs(ids)do keys[#keys+1]=id..':'..phases[id] end
 local signature=table.concat(keys,':')
 if signature~=marketSignature then
  for _,id in ipairs(ids)do
   local e=active[id];local t=templates[e.template]
   local _,strength=R.phase(e,t,now)
   if strength>0 then for _,item in ipairs(affected(e,t))do
    modifiers[item]=modifiers[item] or {}
    local function f(v)return R.scale(e,v,strength)end
    modifiers[item][#modifiers[item]+1]={ask=f(t.ask),bid=f(t.bid),rate=f(t.rate),region=t.kind=='town' and (e.town=='saintdenis' and 'saint_denis' or e.town) or '',demand=f(t.demand),localRate=f(t.localRate),expires=e.expires}
   end end
  end
  marketSignature=signature;GlobalState.frontierEventMarket=modifiers
 end
 for _,p in pairs(core:GetPlayers())do sendList(p.source)end
end
local function claim(src,e)
 local who=cid(src);local t=e and templates[e.template]
 if not who or not t or not physical(t) or e.expires<=os.time() or not eligible(src,t.kind) then return false,'Event is no longer available or you are not on duty.' end
 if e.actor~='' and e.actor~=who then return false,'Another responder has this event.' end
 if e.actor=='' then
  if not localEvent(src,e,t.kind,who) then return false,'This incident is outside your current service area.' end
  for _,other in pairs(active)do if other.actor==who then return false,'Finish your current event first.' end end
  if e.durable and U("UPDATE frontier_world_events SET actor=? WHERE id=? AND actor='' AND state='open' AND expires>?",{who,e.id,os.time()})~=1 then return false,'Event has already been claimed.' end
  e.actor=who
 end
 assignLawDispatch(e,who)
 return true
end
local function news(e,t)
 if physical(t) then return true end
 local phase=R.phase(e,t,os.time())
 if tonumber(e.step or 0)>=phase then return true end
 local article=R.article(e,t,phase,affected(e,t),C.towns[e.town].name)
 local ok=exports.frontier_character:PublishNews(article)
 if not ok then return false end
 if e.durable then
  U("UPDATE frontier_world_events SET step=?,announced=1 WHERE id=? AND state='open'",{phase,e.id})
 end
 e.step=phase;e.announced=1
 return true
end
local function spawn(kind,forced,forcedTown,immediate,shopChoice)
 local candidates,townIds={},{}
 for id in pairs(C.towns)do townIds[#townIds+1]=id end
 local serviced={}
 if regional(kind) and not forced then
  for _,player in pairs(core:GetPlayers())do
   if eligible(player.source,kind) then local id=serviceTown(player.source);if id then serviced[id]=true end end
  end
 end
 for _,t in ipairs(C.templates)do if t.kind==kind and (not forced or t.id==forced) then
  if regional(kind) then
   for _,town in ipairs(townIds)do
    if (forcedTown and town==forcedTown) or (not forcedTown and (forced or serviced[town])) then
     local duplicate=false
     for _,e in pairs(active)do if e.template==t.id and e.town==town and e.expires>os.time() then duplicate=true;break end end
     if t.id=='robbery_report' then
      for _,index in ipairs(availableRobbery(town))do
       local p=C.locations[town].shop[index];local site=C.shopId(p)
       if not shopChoice or shopChoice==site or shopChoice=='general' and p.name:find('General Store',1,true) then candidates[#candidates+1]={template=t,town=town,shopIndex=index}end
      end
     elseif not duplicate then candidates[#candidates+1]={template=t,town=town} end
    end
   end
  else
   local duplicate=false;for _,e in pairs(active)do local old=templates[e.template];if old and (old.id==t.id or t.item and old.item==t.item) then duplicate=true end end
   if not duplicate then candidates[#candidates+1]={template=t,town=t.town or forcedTown} end
  end
 end end
 if #candidates==0 then return end
 local chosen=candidates[math.random(#candidates)];local t=chosen.template
 local town=chosen.town or townIds[math.random(#townIds)]
 local dest=''
 if kind=='criminal' then repeat dest=townIds[math.random(#townIds)] until dest~=town end
 local economic=not physical(t)
 local durable=kind=='criminal' or economic or t.id=='robbery_report'
 local id=durable and V("SELECT REPLACE(LOWER(UUID()),'-','')") or ('%08x%08x%08x%08x'):format(os.time(),math.random(0,0x7fffffff),math.random(0,0x7fffffff),math.random(0,0x7fffffff))
 if type(id)~='string' or #id~=32 or active[id] then return end
 local now=os.time()
 local e={id=id,template=t.id,town=town,destination=dest,actor='',step=economic and 0 or 1,expires=now+t.duration,announced=0,format_version=economic and 4 or 3,durable=durable}
 if economic then local duration=R.duration(e,t);e.expires=now+(immediate and math.floor(duration*.79) or duration) end
 if durable then
  if U('INSERT INTO frontier_world_events(id,template,town,destination,expires,format_version,step) VALUES(?,?,?,?,?,?,?)',{id,t.id,town,dest,e.expires,e.format_version,e.step})~=1 then return end
 end
 e.shopIndex=chosen.shopIndex
 active[id]=e
 if t.id=='robbery_report' then local site=C.shopId(scene(e));SetResourceKvpInt('robbery:next:'..site,e.expires+math.random(1800,5400));shopReservations()end
 if physical(t) then
  dispatchEvent(e,false)
  for _,p in pairs(core:GetPlayers())do if eligible(p.source,kind) and localEvent(p.source,e,kind,cid(p.source)) then notify(p.source,t.title..' · '..C.towns[town].name..' — /events to review')end end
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
 for _,e in ipairs(FrontierState.scan("SELECT id,account_id,reward,template FROM frontier_world_events WHERE state='paying' LIMIT 20"))do
  local ok,why
  if tonumber(e.account_id)==0 and templates[e.template] and templates[e.template].kind=='medical' then
   if started('frontier_medical') then ok,why=exports.frontier_medical:PayEventDepartment(e.id,tonumber(e.reward))end
  else ok,why=eco:CreditAccount(tonumber(e.account_id),tonumber(e.reward),{key='world-event:'..e.id,reason='World event reward'})end
  if ok and templates[e.template] and templates[e.template].kind=='criminal' then
   if started('frontier_outlaw') then ok,why=exports.frontier_outlaw:EventGangOutcome(e.id)else ok=false;why='outlaw unavailable' end
  end
  if ok then U("UPDATE frontier_world_events SET state='done' WHERE id=? AND state='paying'",{e.id})else print('[frontier_events] Reward pending '..e.id..': '..tostring(why))end
 end
end
F.init({
 active=function(id)return active[id]end, scene=scene, cid=cid, eligible=eligible, claim=claim, notice=notify, publish=publish, lock=locked,
 kind=function(e)local t=templates[e.template];return t and physical(t) and t.kind or nil end,
 cargo=cargo,
 patientRegister=function(e,i)return exports.frontier_medical:RegisterEventPatient(e.id,i,e.template)end,
 patientStatus=function(e,i,tick)return exports.frontier_medical:TickEventPatient(e.id,i,tick)end,
 fear=function(value,aim,shot)
  if started('frontier_outlaw') then return exports.frontier_outlaw:EventFearStep(value,aim,shot)end
  return nil
 end,
 shop=function(e,p)
  return C.shopId(p)
 end,
 shopLoot=function(e,site)
  if started('frontier_outlaw') then return exports.frontier_outlaw:EventRobberyLoot(e.id,site)end
 end,
 cuffs=function(src)return serviceCheck('frontier_sheriff','HasEventCuffs',src)end,
 armed=function(src)return serviceCheck('frontier_inventory','HasIntimidationWeapon',src)end,
 office=function(e)
  local ok,p=pcall(function()return exports.frontier_sheriff:GetEventOffice(e.town)end)
  return ok and p or nil
 end,
 advance=function(e,step)
  if e.durable and U("UPDATE frontier_world_events SET step=? WHERE id=? AND state='open' AND step=?",{step,e.id,e.step})~=1 then return false end
  e.step=step;return true
 end,
 fail=function(e)
  if e.durable and U("UPDATE frontier_world_events SET state='failed' WHERE id=? AND actor=? AND state='open'",{e.id,e.actor})~=1 then return false end
  active[e.id]=nil;dispatchEvent(e,true);return true
 end,
 complete=function(src,e,mult,message)
  local t=templates[e.template];local account=0
  if t.kind~='medical' then
   local ok,a=eco:GetCharacterAccounts(src)
   if not ok or type(a)~='table' or a.characterId~=e.actor or not a.cash then notify(src,'Reward account unavailable. Retry completion.');return false end
   account=a.cash.id
  end
  local reward=math.max(1,math.floor(t.reward*math.max(0,math.min(1,mult or 1))+.5))
  local saved
  if e.durable then
   saved=U("UPDATE frontier_world_events SET state='paying',account_id=?,reward=? WHERE id=? AND state='open' AND actor=? AND step=?",{account,reward,e.id,e.actor,e.step})
  else
   saved=U([[INSERT IGNORE INTO frontier_world_events(id,template,town,destination,actor,step,expires,announced,state,account_id,reward,format_version)
    VALUES(?,?,?,?,?,?,?,0,'paying',?,?,3)]],{e.id,e.template,e.town,e.destination,e.actor,e.step,e.expires,account,reward})
   if saved==0 then
    local old=S("SELECT actor,account_id,reward,state FROM frontier_world_events WHERE id=?",{e.id})
    if old and old.actor==e.actor and tonumber(old.account_id)==account and tonumber(old.reward)==reward and (old.state=='paying' or old.state=='done') then saved=1 end
   end
  end
  if saved~=1 then notify(src,'Completion could not be saved. Retry.');return false end
  active[e.id]=nil;dispatchEvent(e,true);recover();notify(src,(message or 'Event complete')..': $'..string.format('%.2f',reward/100));return true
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
RegisterNetEvent(E..'begin',function(id,index,action)
 local src=source;locked(function()
  if type(id)~='string' or not active[id] then return end
  local e=active[id];local t=templates[e.template]
  if not physical(t) or e.expires<=os.time() or not eligible(src,t.kind) or e.actor~=cid(src) then return end
  F.begin(src,e,index,action)
 end)
end)
RegisterCommand('eventdebug',function(src)
 if src~=0 then local allowed=IsPlayerAceAllowed(src,'frontier.events.admin');if allowed~=true and allowed~=1 then return end end
 local n=0
 for id,e in pairs(active)do if physical(templates[e.template]) then n=n+1;local p=scene(e);print(('[frontier_events] %s %s at %s actor=%s step=%s | %s'):format(id,e.template,p.name,tostring(e.actor),tostring(e.step),F.debug(id)))end end
 if n==0 then print('[frontier_events] No active physical events')end
 if src>0 then notify(src,'Event diagnostics written to server console.')end
end,false)
RegisterCommand('eventspawn',function(src,args)
 if src~=0 then local allowed=IsPlayerAceAllowed(src,'frontier.events.admin');if allowed~=true and allowed~=1 then return end end
 local t=templates[args[1] or ''];if not t then if src>0 then notify(src,'Usage: /eventspawn template_id')else print('Usage: eventspawn template_id')end;return end
 locked(function()
  local n=0;for _,e in pairs(active)do if physical(templates[e.template])==physical(t) then n=n+1 end end
  if n>=(physical(t) and C.maxPhysical or C.maxEconomic) then if src>0 then notify(src,'Event limit reached')end;return end
  local town=args[2] and args[2]:lower() or nil
  if town and (not C.towns[town] or t.town and t.town~=town) then if src>0 then notify(src,'Invalid town for this event.')else print('Invalid town for this event.')end;return end
  local e=spawn(t.kind,t.id,town,args[3]=='now',t.id=='robbery_report' and args[3] or nil);publish()
  if src==0 then print(e and ('Event generated: '..t.title..' · '..scene(e).name) or 'No eligible event/site (active reservation, cooldown, or unavailable reserve).') end
  if src>0 then notify(src,e and 'Event generated: '..t.title or 'Event already active')end
 end)
end,false)
-- Admin-only recovery for repeated testing; never grants a reward.
RegisterCommand('eventreset',function(src,args)
 if src~=0 then local allowed=IsPlayerAceAllowed(src,'frontier.events.admin');if allowed~=true and allowed~=1 then return end end
 local template=args[1];if not templates[template] then if src>0 then notify(src,'Usage: /eventreset template_id')else print('Usage: eventreset template_id')end;return end
 locked(function()
  for id,e in pairs(active)do
   if e.template==template and (not e.durable or U("UPDATE frontier_world_events SET state='expired' WHERE id=? AND state='open'",{id})==1) then
    if e.template=='robbery_report' then local site=C.shopId(scene(e));if site then DeleteResourceKvp('robbery:next:'..site) end end
    dispatchEvent(e,true);active[id]=nil
   end
  end
  F.tick();publish();if src>0 then notify(src,'Open events reset: '..template)else print('Open events reset: '..template)end
 end)
end,false)
-- Expired bound parcels can be discarded without a payout.
RegisterCommand('eventdiscard',function(src)
 if src==0 then return end
 locked(function()
  local who=cid(src);if not who then return end
  for _,e in ipairs(Q("SELECT id,template FROM frontier_world_events WHERE actor=? AND state='expired' AND template IN ('contraband','rival_contact','stolen_cargo') ORDER BY expires DESC LIMIT 50",{who}))do
   local ok=cargo(src,e,false);if ok then U("UPDATE frontier_world_events SET state='discarded' WHERE id=? AND state='expired'",{e.id})end
  end
  notify(src,'Expired assignment parcel cleanup complete.')
 end)
end,false)
AddEventHandler('playerDropped',function()last[source]=nil end)
AddEventHandler('frontier:playerUnloaded',function(p)if p then last[p.source]=nil end end)
AddEventHandler('onResourceStop',function(r)if r==GetCurrentResourceName() then GlobalState.frontierEventMarket={};GlobalState.frontierEventShopRaids={};GlobalState.frontierEventShopReservations={} end end)
MySQL.ready(function()
 Q([[CREATE TABLE IF NOT EXISTS frontier_world_events (id CHAR(32) PRIMARY KEY,template VARCHAR(32) NOT NULL,town VARCHAR(24) NOT NULL,destination VARCHAR(24) NOT NULL DEFAULT '',actor VARCHAR(64) NOT NULL DEFAULT '',step INT NOT NULL DEFAULT 1,expires BIGINT UNSIGNED NOT NULL,announced TINYINT NOT NULL DEFAULT 0,state VARCHAR(16) NOT NULL DEFAULT 'open',account_id BIGINT UNSIGNED NOT NULL DEFAULT 0,reward INT NOT NULL DEFAULT 0,KEY event_state(state,expires)) ENGINE=InnoDB]])
 Q("ALTER TABLE frontier_world_events ADD COLUMN IF NOT EXISTS format_version TINYINT UNSIGNED NOT NULL DEFAULT 1")
 -- Active events reset at resource startup; preserve paying rewards and cargo cleanup.
 U("UPDATE frontier_world_events SET state='expired' WHERE state='open' AND format_version<4")
 if started('frontier_sheriff') then U([[UPDATE fs_dispatch d LEFT JOIN frontier_world_events e ON e.id=d.id SET d.status='closed' WHERE d.reporter='world_event' AND d.status IN ('open','assigned') AND (e.id IS NULL OR e.state<>'open')]])end
 for _,e in ipairs(Q("SELECT * FROM frontier_world_events WHERE state='open' AND format_version>=4"))do if templates[e.template] and not physical(templates[e.template]) and C.towns[e.town] then e.step=tonumber(e.step);e.expires=tonumber(e.expires);e.durable=true;active[e.id]=e end end
 for k,v in pairs(C.intervals)do nextAt[k]=os.time()+math.random(v[1],v[2])end
 local items={world_event_parcel={'Sealed assignment parcel',750},world_event_contraband={'Sealed contraband consignment',1500},world_event_intelligence={'Rival gang documents',150},world_event_cargo={'Recovered cargo crate',3000}}
 for item,v in pairs(items)do
  local registered,why
  repeat
   registered,why=inv:RegisterItem(item,{name=v[1],description='Bound to a specific underworld assignment.',category='Contraband',grams=v[2],maxStack=1,metadata='{}',usable=false,store=false,transfer=false,drop=false})
   if not registered then print('[frontier_events] Item registration pending: '..tostring(why));Wait(5000)end
  until registered
 end
 ready=true;locked(function()
  -- Repoint existing open dispatches after upgrading scene anchors.
  if started('frontier_sheriff') then
   for _,e in pairs(active)do if templates[e.template].kind=='law' then local p=scene(e);U("UPDATE fs_dispatch SET x=?,y=?,z=? WHERE id=? AND reporter='world_event'",{p.x,p.y,p.z,e.id})end end
  end
  recover();for _,e in pairs(active)do if not physical(templates[e.template]) then news(e,templates[e.template])end end;publish()
 end)
 CreateThread(function()while true do Wait(1000);locked(function()F.tick()end)end end)
 while true do
  Wait(C.checkSeconds*1000);locked(function()
   local now=os.time()
   -- Only issue expiration writes when an actual event has expired.
   local expired=false;for _,e in pairs(active)do if e.durable and physical(templates[e.template]) and e.expires<=now then expired=true;break end end
   if expired then
    U("UPDATE frontier_world_events SET state='expired' WHERE state='open' AND format_version<4 AND expires<=?",{now})
    if started('frontier_sheriff') then U([[UPDATE fs_dispatch d JOIN frontier_world_events e ON e.id=d.id SET d.status='closed' WHERE d.reporter='world_event' AND d.status IN ('open','assigned') AND (e.state<>'open' OR e.expires<=?)]],{now})end
   end
   local pn,en=0,0
   for id,e in pairs(active)do
    local t=templates[e.template]
    if physical(t) then
     if e.expires<=now then dispatchEvent(e,true);active[id]=nil else pn=pn+1;dispatchEvent(e,false)end
    elseif e.expires<=now then
     if news(e,t) then U("UPDATE frontier_world_events SET state='expired' WHERE id=? AND state='open'",{id});active[id]=nil end
    else en=en+1;news(e,t) end
   end
   recover()
   for k,v in pairs(C.intervals)do if now>=nextAt[k] then
    local isPhysical=k~='market' and k~='town';local allowed=not isPhysical
    if isPhysical then for _,p in pairs(core:GetPlayers())do if eligible(p.source,k) then allowed=true;break end end end
    if allowed and (isPhysical and pn<C.maxPhysical or not isPhysical and en<C.maxEconomic) then local created=spawn(k);if created then if isPhysical then pn=pn+1 else en=en+1 end end end
    nextAt[k]=now+math.random(v[1],v[2])
   end end
   publish()
  end)
 end
end)
