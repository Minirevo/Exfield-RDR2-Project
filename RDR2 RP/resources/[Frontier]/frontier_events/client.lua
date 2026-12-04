local C=FrontierEvents
local E='frontier_events:'
local events,peds,attempts,spawnWarnings={},{},{},{}
local progressUntil=0
local actionId,actionStage
local combat,deadReported={},{}
local routeId,routePoint,routeBlip
local pending,seq=nil,0
local function playAnim(ped,dict,clip,ms,flag)
 RequestAnimDict(dict);local untilAt=GetGameTimer()+2000
 while not HasAnimDictLoaded(dict) and GetGameTimer()<untilAt do Wait(20)end
 if not HasAnimDictLoaded(dict) then return end
 pcall(TaskPlayAnim,ped,dict,clip,4.0,4.0,ms,flag,0.0,false,false,false,'',false)
 RemoveAnimDict(dict)
end
local function react(ped,e)
 if e.template~='fugitive' or not DoesEntityExist(ped) or IsEntityDead(ped) then return end
 combat[e.id]=nil
 pcall(ClearPedTasks,ped)
 pcall(SetEntityInvincible,ped,true);pcall(SetEntityCanBeDamaged,ped,false)
 pcall(SetBlockingOfNonTemporaryEvents,ped,true)
 if e.stage==2 then
  pcall(FreezeEntityPosition,ped,false)
  pcall(TaskStandStill,ped,-1)
  playAnim(ped,'script_proc@robberies@homestead@lonnies_shack@deception','hands_up_loop',-1,25)
 else
  pcall(FreezeEntityPosition,ped,false)
  pcall(TaskStandStill,ped,-1)
 end
end
local function notice(msg)if GetResourceState('frontier_hud')=='started' then TriggerEvent('frontier_hud:notify','World events',msg)else TriggerEvent('chat:addMessage',{args={'World events',msg}})end end
local function remove(id)
 local p=peds[id];if p and DoesEntityExist(p) then pcall(DeleteEntity,p)end
 peds[id]=nil;attempts[id]=nil;spawnWarnings[id]=nil;combat[id]=nil;deadReported[id]=nil
end
local function horizontal(a,b)return (a.x-b.x)^2+(a.y-b.y)^2 end
local function ground(p)
 pcall(RequestCollisionAtCoord,p.x+0.0,p.y+0.0,p.z+0.0)
 if type(GetGroundZFor_3dCoord)=='function' then
  local untilAt=GetGameTimer()+2000
  repeat
   local ok,found,z=pcall(GetGroundZFor_3dCoord,p.x+0.0,p.y+0.0,p.z+30.0,false)
   if ok and (found==true or found==1) and type(z)=='number' and math.abs(z-p.z)<=25 then return z end
   Wait(100)
  until GetGameTimer()>=untilAt
 end
 local v=GetEntityCoords(PlayerPedId())
 -- Only approximate with the player's height when they are already at the scene.
 if horizontal(v,p)<=100 then return v.z end
end
local function spawn(id,e)
 if peds[id] and DoesEntityExist(peds[id]) then return end
 if attempts[id] and GetGameTimer()-attempts[id]<10000 then return end
 attempts[id]=GetGameTimer()
 local p=e.point;local z=ground(p)
 if not z then attempts[id]=GetGameTimer()-8000;return end
 for _,model in ipairs({'A_M_M_VALTOWNFOLK_01','S_M_M_UNIBUTCHERS_01','U_M_M_NbxGeneralStoreOwner_01','u_m_m_sdtrapper_01'})do
  local hash=joaat(model);RequestModel(hash,false);local deadline=GetGameTimer()+5000
  while not HasModelLoaded(hash) and GetGameTimer()<deadline do Wait(50)end
  if HasModelLoaded(hash) then
   pcall(RequestCollisionAtCoord,p.x+0.0,p.y+0.0,p.z+0.0)
   local ped=CreatePed(hash,p.x+0.0,p.y+0.0,z+0.0,0.0,false,false,false,false)
   local untilAt=GetGameTimer()+3000
   while ped and ped~=0 and not DoesEntityExist(ped) and GetGameTimer()<untilAt do Wait(50)end
   if ped and ped~=0 and DoesEntityExist(ped) then
    if not events[id] or events[id].stage~=e.stage or horizontal(GetEntityCoords(PlayerPedId()),p)>C.stream^2 then DeleteEntity(ped);SetModelAsNoLongerNeeded(hash);return end
    peds[id]=ped
    pcall(SetEntityAsMissionEntity,ped,true,true)
    pcall(Citizen.InvokeNative,0x283978A15512B2FE,ped,true)
    pcall(SetEntityVisible,ped,true)
    pcall(FreezeEntityPosition,ped,false)
    local collisionUntil=GetGameTimer()+1500
    if type(HasCollisionLoadedAroundEntity)=='function' then
     while not HasCollisionLoadedAroundEntity(ped) and GetGameTimer()<collisionUntil do Wait(50)end
    end
    pcall(PlaceEntityOnGroundProperly,ped,true);Wait(350)
    if not events[id] or events[id].stage~=e.stage then remove(id);SetModelAsNoLongerNeeded(hash);return end
    pcall(SetEntityCanBeDamaged,ped,false);pcall(SetEntityInvincible,ped,true);pcall(SetBlockingOfNonTemporaryEvents,ped,true)
    pcall(TaskStandStill,ped,-1)
    if e.template~='fugitive' then pcall(FreezeEntityPosition,ped,true)end
    SetModelAsNoLongerNeeded(hash)
    local q=GetEntityCoords(ped)
    print(('[frontier_events] Spawned %s (%s) at %.2f %.2f %.2f'):format(e.template,model,q.x,q.y,q.z))
    react(ped,e);return
   end
  end
  SetModelAsNoLongerNeeded(hash)
 end
 if not spawnWarnings[id] then spawnWarnings[id]=true;notice('Event contact could not spawn. Retrying nearby.');print('[frontier_events] All contact models failed for '..e.template..' at '..p.name)end
end
RegisterNetEvent(E..'notice',function(msg)if source==65535 then notice(msg)end end)
local function clearRoute()
 if routeBlip then pcall(RemoveBlip,routeBlip)end
 if routeId then
  pcall(Citizen.InvokeNative,0x4426D65E029A4DC0,false)
  pcall(Citizen.InvokeNative,0x9E0AB9AAEE87CE28)
 end
 routeId,routePoint,routeBlip=nil,nil,nil
end
local function mark(e)
 clearRoute()
 local p=e.point
 local ok,err=pcall(function()
  Citizen.InvokeNative(0x9E0AB9AAEE87CE28)
  Citizen.InvokeNative(0x3D3D15AF7BCAAF83,joaat('COLOR_RED'),true,true)
  Citizen.InvokeNative(0x64C59DD6834FA942,p.x+0.0,p.y+0.0,p.z+0.0,false)
  Citizen.InvokeNative(0x4426D65E029A4DC0,true)
 end)
 routeId=e.id;routePoint=p
 local added,b=pcall(Citizen.InvokeNative,0x554D9D53F696D002,joaat('BLIP_STYLE_CHALLENGE_OBJECTIVE'),p.x+0.0,p.y+0.0,p.z+0.0,Citizen.ResultAsInteger())
 if added and b and b~=0 then routeBlip=b;pcall(Citizen.InvokeNative,0x9CB1A1623062F402,b,e.title)end
 if not ok then print('[frontier_events] GPS: '..tostring(err))end
 if ok or routeBlip then notice('Marked '..e.title..' · '..p.name)else clearRoute();notice('Could not create event route.')end
end
local function choose(wanted)
 local p=GetEntityCoords(PlayerPedId());local best,score
 for _,e in pairs(events)do
  if wanted=='' or e.id==wanted or e.title:lower():find(wanted,1,true) or e.template:lower():find(wanted,1,true) or e.point.name:lower():find(wanted,1,true) then
   local v=e.point;local d=(p.x-v.x)^2+(p.y-v.y)^2+(p.z-v.z)^2
   if e.claimed then d=d-1e12 end
   if not score or d<score then best,score=e,d end
  end
 end
 if best then mark(best)else notice(next(events) and 'No matching event.' or 'No eligible events. Enter duty or join a gang, then check /events.')end
end
local function refresh(action,wanted)
 seq=seq%2147483646+1;local id=seq;pending={id=id,action=action,wanted=wanted}
 TriggerServerEvent(E..'refresh',id)
 SetTimeout(8000,function()if pending and pending.id==id then pending=nil;notice('Event registry did not respond. Try again.')end end)
end
RegisterNetEvent(E..'refreshError',function(id,msg)
 if source~=65535 or not pending or pending.id~=id then return end
 pending=nil;notice(msg)
end)
RegisterNetEvent(E..'list',function(list,request)
 if source~=65535 then return end
 local nextEvents={};for _,e in ipairs(list)do nextEvents[e.id]=e end
 local changed={}
 for id,p in pairs(peds)do
  local old,new=events[id],nextEvents[id]
  if not new or not old or old.point.x~=new.point.x or old.point.y~=new.point.y then remove(id)
  elseif old.stage~=new.stage then
   if new.template=='fugitive' then changed[#changed+1]=id else remove(id)end
  end
 end
 events=nextEvents
 for _,id in ipairs(changed)do
  local e,ped=events[id],peds[id]
  if e and ped then CreateThread(function()react(ped,e)end)end
 end
 if actionId and (not events[actionId] or events[actionId].stage~=actionStage) then progressUntil=0;actionId=nil;actionStage=nil end
 if routeId then
  local e=events[routeId]
  if not e then clearRoute()
  elseif routePoint and (e.point.x~=routePoint.x or e.point.y~=routePoint.y or e.point.z~=routePoint.z) then mark(e)end
 end
 if request and pending and pending.id==request then
  local p=pending;pending=nil
  if p.action=='mark' then choose(p.wanted)
  elseif not next(events) then notice('No eligible events currently available.')
  else for _,e in pairs(events)do notice(e.title..' · '..e.point.name..' · '..e.step)end end
 end
end)
RegisterNetEvent(E..'track',function(id)
 if source~=65535 or type(id)~='string' then return end
 local e=events[id]
 if e then mark(e)else refresh('mark',id)end
end)
RegisterNetEvent(E..'interrupted',function(id)
 if source~=65535 then return end
 if actionId==id then progressUntil=0;actionId=nil;actionStage=nil end
 local e,ped=events[id],peds[id]
 if e and ped then CreateThread(function()react(ped,e)end)end
end)
RegisterNetEvent(E..'progress',function(label,seconds,id,resists)
 if source~=65535 then return end
 progressUntil=GetGameTimer()+seconds*1000;actionId=id
 local e,ped=events[id],peds[id];actionStage=e and e.stage
 if e and ped and e.template=='fugitive' and DoesEntityExist(ped) then
  if e.stage==1 and resists then
   combat[id]=true
   pcall(FreezeEntityPosition,ped,false);pcall(ClearPedTasks,ped)
   pcall(SetBlockingOfNonTemporaryEvents,ped,false);pcall(SetEntityInvincible,ped,false);pcall(SetEntityCanBeDamaged,ped,true)
   pcall(SetPedFleeAttributes,ped,0,false);pcall(SetPedCombatAttributes,ped,5,true);pcall(SetPedCombatAttributes,ped,46,true)
   local ok,err=pcall(TaskCombatPed,ped,PlayerPedId(),0,16)
   if not ok then print('[frontier_events] Fugitive combat native: '..tostring(err))end
   notice('Suspect is resisting! Stay near the incident and defend yourself until he gives up.')
  elseif e.stage==1 then
   notice('Suspect is surrendering.')
  else
   CreateThread(function()
    pcall(TaskTurnPedToFaceEntity,PlayerPedId(),ped,500);Wait(350)
    playAnim(PlayerPedId(),'script_re@mech_patdown','loot_success_attacker',1800,48)
   end)
   notice('Applying handcuffs.')
  end
 else notice(label..' — remain nearby for '..seconds..' seconds')end
end)
RegisterCommand('events',function()refresh('list')end,false)
RegisterCommand('eventwaypoint',function(_,args)refresh('mark',table.concat(args,' '):lower())end,false)
RegisterCommand('cleareventroute',function()clearRoute();notice('Event route cleared.')end,false)
AddEventHandler('frontier_interaction:worldEvent',function(d)if type(d)=='table' and events[d.id] and GetGameTimer()>=progressUntil then TriggerServerEvent(E..'begin',d.id)end end)
-- Stream scenery independently of the interaction prompt.
CreateThread(function()
 while true do
  if LocalPlayer.state.IsInSession then
   local pos=GetEntityCoords(PlayerPedId())
   for id,e in pairs(events)do
    if horizontal(pos,e.point)<=C.stream^2 then
     if e.template=='fugitive' and peds[id] and DoesEntityExist(peds[id]) and IsEntityDead(peds[id]) and e.claimed and not deadReported[id] then
      deadReported[id]=true;TriggerServerEvent(E..'suspectDead',id);notice('Suspect is dead. Live arrest failed.')
     end
     if not peds[id] or not DoesEntityExist(peds[id]) then
      local ok,err=pcall(spawn,id,e)
      if not ok then print('[frontier_events] Contact spawn: '..tostring(err));if not spawnWarnings[id] then spawnWarnings[id]=true;notice('Contact spawn error; see F8 console.')end end
     end
    elseif peds[id] or attempts[id] then remove(id)end
   end
  else for id in pairs(peds)do remove(id)end;clearRoute();events={}end
  Wait(500)
 end
end)
CreateThread(function()
 while true do
  local list={}
  if LocalPlayer.state.IsInSession and not IsNuiFocused() and GetGameTimer()>=progressUntil then
   local pos=GetEntityCoords(PlayerPedId())
   for id,e in pairs(events)do
    local ped=peds[id]
    if ped and DoesEntityExist(ped) and not IsEntityDead(ped) and not combat[id] then
     local q=GetEntityCoords(ped)
     local reach=e.template=='fugitive' and e.stage==2 and C.fugitive.cuffReach or C.reach
     local radius=e.template=='fugitive' and e.stage==2 and C.fugitive.encounterRadius or C.reach+3
     if horizontal(pos,e.point)<=radius^2 and math.abs(pos.z-e.point.z)<=20 then
      list[#list+1]={id='event_'..id,x=q.x,y=q.y,z=q.z,range=reach,label=e.step,detail=e.title,icon='person',priority=1,event='frontier_interaction:worldEvent',data={id=id}}
     end
    end
   end
  end
  exports.frontier_interaction:Publish(list);Wait(200)
 end
end)
AddEventHandler('onClientResourceStop',function(r)if r==GetCurrentResourceName() then clearRoute();for id in pairs(peds)do remove(id)end end end)
