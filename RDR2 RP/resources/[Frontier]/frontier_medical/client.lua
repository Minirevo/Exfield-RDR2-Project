local C,E=FrontierMedicalConfig,'frontier_medical:'
local state,received,ticket=nil,0,nil
local opened=false
local hospitalTicket,hospitalRequested=nil,nil
local function closeHospital()
 if hospitalTicket then TriggerServerEvent(E..'hospitalClose',hospitalTicket) end
 hospitalTicket=nil;hospitalRequested=nil;SetNuiFocus(false,false);SendNUIMessage({type='hospitalClose'})
end
local requestAt=0
local symptomVisible=false
local feedbackAt=-10000
local feedbackActive=false
local dispatchBlip,dispatchNumber=nil,nil
local patientDispatchVisible=false
local downFocus=false
local function downHud(active,dead)
 if active and not dead and not downFocus then downFocus=true;SetNuiFocus(true,true);SetNuiFocusKeepInput(false)
 elseif downFocus and (not active or dead) then downFocus=false;SetNuiFocus(false,false)end
 SendNUIMessage({type='downScreen',active=active==true,dead=dead==true})
end
RegisterNUICallback('downAlert',function(_,cb)if downFocus then ExecuteCommand('mediccall')end;cb({ok=downFocus})end)
RegisterNUICallback('downGiveUp',function(_,cb)if downFocus then ExecuteCommand('giveup')end;cb({ok=downFocus})end)
RegisterNetEvent(E..'downHud',function(d)if source==65535 and downFocus and type(d)=='table' then SendNUIMessage({type='downDetails',data=d})end end)
local function truth(v) return v==true or v==1 end
local function native(name,...)
 local fn=_G[name];if type(fn)~='function' then return nil end
 local ok,a,b=pcall(fn,...);if ok then return a,b end
end
local function playing() return LocalPlayer.state.IsInSession==true end
local transportNet,attachedHorse,attachedPed
local function clearTransport()
 if attachedPed and attachedHorse and truth(native('IsEntityAttachedToEntity',attachedPed,attachedHorse)) then native('DetachEntity',attachedPed,true,true) end
 transportNet=nil;attachedHorse=nil;attachedPed=nil
end
RegisterNetEvent(E..'transport',function(net)
 if source~=65535 then return end
 clearTransport();if type(net)=='number' and net>0 then transportNet=net end
end)
local function clearDispatchMarker(number)
 if number and dispatchNumber~=number then return end
 if dispatchBlip and dispatchBlip~=0 then pcall(RemoveBlip,dispatchBlip) end
 dispatchBlip=nil;dispatchNumber=nil
end
RegisterNetEvent(E..'dispatchMarker',function(number,pos)
 if source~=65535 or not playing() or type(number)~='number' or type(pos)~='table' or type(pos.x)~='number' or type(pos.y)~='number' or type(pos.z)~='number' then return end
 clearDispatchMarker()
 local ok,blip=pcall(BlipAddForCoords,1664425300,pos.x,pos.y,pos.z)
 if ok and blip and blip~=0 then
  dispatchBlip=blip;dispatchNumber=number
  pcall(SetBlipSprite,blip,joaat('blip_shop_doctor'),false)
  pcall(SetBlipName,blip,'Medizinischer Notfall #'..number)
 else
  TriggerEvent('chat:addMessage',{args={'Medical',('Map marker unavailable. Emergency coordinates: %.0f, %.0f'):format(pos.x,pos.y)}})
 end
end)
RegisterNetEvent(E..'dispatchClear',function(number)
 if source==65535 then clearDispatchMarker(number) end
end)
local function patientDispatch(active,message)
 if not active and not patientDispatchVisible then return end
 patientDispatchVisible=active==true
 SendNUIMessage({type='dispatchPatient',active=patientDispatchVisible,message=type(message)=='string' and message or ''})
end
RegisterNetEvent(E..'dispatchPatient',function(active,message)
 if source~=65535 or not playing() then return end
 if active==true and (not state or not state.down or state.dead) then return end
 patientDispatch(active==true,message)
end)
local function clearFeedback()
 if symptomVisible then SendNUIMessage({type='symptoms',symptoms={}});symptomVisible=false end
 if feedbackActive then SendNUIMessage({type='clearFeedback'});feedbackActive=false end
end
local function close()
 if ticket then TriggerServerEvent(E..'close',ticket) end
 ticket=nil;opened=false;SetNuiFocus(false,false);SendNUIMessage({type='close'})
end
RegisterNetEvent(E..'notice',function(msg)
 if source~=65535 or type(msg)~='string' then return end
 if opened or hospitalTicket then SendNUIMessage({type='notice',message=msg})
 elseif GetResourceState('frontier_hud')=='started' then TriggerEvent('frontier_hud:notify','Medical',msg)
 else TriggerEvent('chat:addMessage',{args={'Medical',msg}}) end
end)
RegisterNetEvent(E..'state',function(v)
 if source~=65535 or not playing() or type(v)~='table' then return end
 local previous=state
 state=v;received=GetGameTimer();FrontierMedicalAdapter.update(v)
 if v.down or v.dead then clearFeedback()
 else
  local symptoms=type(v.symptoms)=='table' and v.symptoms or {}
  if #symptoms>0 or symptomVisible then SendNUIMessage({type='symptoms',symptoms=symptoms}) end
  symptomVisible=#symptoms>0
  if symptomVisible then feedbackActive=true end
 end
 if previous and previous.life==v.life and previous.down~=v.down and not v.dead then
  local msg=v.down and 'You have lost consciousness.' or 'You have regained consciousness.'
  TriggerEvent('chat:addMessage',{args={'Medical',msg}})
 end
 if v.down and opened then close() end
 if v.down and hospitalTicket then closeHospital() end
 downHud(v.down or v.dead,v.dead)
 if not v.down or v.dead then patientDispatch(false)
 elseif not patientDispatchVisible then patientDispatch(true,'You are unconscious. Use /mediccall for help; /giveup after the waiting period.') end
end)
RegisterNetEvent(E..'injuryFeedback',function(token,message)
 if source~=65535 or not playing() or not state or state.token~=token or state.down or state.dead or type(message)~='string' then return end
 local now=GetGameTimer()
 if now-feedbackAt<1500 then return end
 feedbackAt=now;feedbackActive=true;SendNUIMessage({type='injuryFeedback',message=message})
end)
CreateThread(function()
 while true do
  Wait(1000)
  if not playing() or not state or GetGameTimer()-received>=C.stateTimeoutMs or truth(native('IsPlayerDead',PlayerId())) then
   if feedbackActive then clearFeedback() end
   clearDispatchMarker();patientDispatch(false)
   if not playing() or not state or GetGameTimer()-received>=C.stateTimeoutMs then downHud(false,false)end
   if hospitalTicket then closeHospital() end
  end
 end
end)
local sprint=joaat('INPUT_SPRINT')
local blocked={sprint,joaat('INPUT_MOVE_LR'),joaat('INPUT_MOVE_UD'),joaat('INPUT_ATTACK'),joaat('INPUT_AIM'),joaat('INPUT_JUMP'),joaat('INPUT_MELEE_ATTACK'),joaat('INPUT_ENTER'),joaat('INPUT_RELOAD')}
CreateThread(function()
 local ragPed,ragAt=nil,0
 while true do
  local p=PlayerPedId()
  if playing() and state and GetGameTimer()-received<C.stateTimeoutMs and p~=0 and not truth(IsEntityDead(p)) and not truth(native('IsPlayerDead',PlayerId())) then
   if state.down then
    for _,control in ipairs(blocked) do DisableControlAction(0,control,true) end
    DisablePlayerFiring(PlayerId(),true)
    if not state.dead and not truth(native('IsPedOnMount',p)) and not truth(native('IsPedInAnyVehicle',p,false)) and not truth(native('IsEntityAttachedToAnyPed',p)) then
     -- Keep the original collapse alive rather than periodically starting
     -- a fresh ragdoll task as the ped begins its get-up animation.
     local now=GetGameTimer()
     if not truth(native('IsPedRagdoll',p)) and (ragPed~=p or now-ragAt>=150) then
      native('SetPedToRagdoll',p,1000,1000,0,false,false,false)
      ragPed=p;ragAt=now
     end
     native('ResetPedRagdollTimer',p)
    else ragPed=nil end
    Wait(0)
   elseif C.effects.enabled and (state.legs or state.arms or state.weak) then
    ragPed=nil
    local onFoot=not truth(native('IsPedOnMount',p)) and not truth(native('IsPedInAnyVehicle',p,false)) and not truth(native('IsEntityAttachedToAnyPed',p))
    if onFoot and C.effects.sprint and (state.legs or state.weak) then DisableControlAction(0,sprint,true) end
    -- Frame-local only, no weapon damage/recoil/spread or persistent speed multiplier.
    if C.effects.blockFireBothArms and (state.armCount or 0)>=2 then DisablePlayerFiring(PlayerId(),true);DisableControlAction(0,joaat('INPUT_MELEE_ATTACK'),true) end
    Wait(0)
   else ragPed=nil;Wait(100) end
  else ragPed=nil;Wait(100) end
 end
end)
-- J opens the nearest facing player, otherwise your own chart.
local chartOther,chartTarget,chartSelf
local function aimedPatient()
 local ped=PlayerPedId();local p=GetEntityCoords(ped);local f=GetEntityForwardVector(ped)
 local candidate,best=nil,C.reach
 for _,player in ipairs(GetActivePlayers())do if player~=PlayerId() then
  local q=GetEntityCoords(GetPlayerPed(player));local dx,dy=q.x-p.x,q.y-p.y;local distance=#(q-p)
  if distance<best and dx*f.x+dy*f.y>distance*.35 then candidate=GetPlayerServerId(player);best=distance end
 end end
 return candidate
end
CreateThread(function()
 while true do
  if playing() and not opened and not hospitalTicket and not IsNuiFocused() and not (state and (state.down or state.dead)) then
   DisableControlAction(0,C.chartKey,true)
   if IsDisabledControlJustPressed(0,C.chartKey) then
    chartOther=aimedPatient();requestAt=GetGameTimer();TriggerServerEvent(E..'open',chartOther or GetPlayerServerId(PlayerId()))
   end
   Wait(0)
  else Wait(200)end
 end
end)
RegisterCommand('medical',function(_,args)
 if not playing() or opened or hospitalTicket or IsNuiFocused() or (state and state.down) then return end
 local target=tonumber(args[1]) or GetPlayerServerId(PlayerId())
 requestAt=GetGameTimer()
 TriggerServerEvent(E..'open',target)
end,false)
AddEventHandler('frontier_medical:eventPatient',function(d)
 if GetInvokingResource()~='frontier_events' or not playing() or opened or hospitalTicket or IsNuiFocused() or (state and state.down) or type(d)~='table' then return end
 requestAt=GetGameTimer();TriggerServerEvent(E..'openEventPatient',d.id,d.index,d.net)
end)
RegisterNetEvent(E..'view',function(data)
 if source~=65535 or not playing() or hospitalTicket or type(data)~='table' or type(data.ticket)~='string' then return end
 if opened and ticket~=data.ticket and (requestAt==0 or GetGameTimer()-requestAt>10000) then return end
 if not opened and (requestAt==0 or GetGameTimer()-requestAt>10000) then return end
 requestAt=0
 local first=not opened
 chartSelf=data.self;chartTarget=data.target;if not data.self and not data.npc then chartOther=data.target end
 ticket=data.ticket;opened=true;if first then SetNuiFocus(true,true) end;SendNUIMessage({type='view',data=data})
end)
RegisterNetEvent(E..'closeView',function(t)
 if source==65535 and ticket==t and opened then close() end
end)
RegisterNetEvent(E..'operationStage',function(t,d)
 if source==65535 and opened and ticket==t and type(d)=='table' then SendNUIMessage({type='operationStage',data=d}) end
end)
RegisterNetEvent(E..'operationEnd',function(key)
 if source==65535 and opened then SendNUIMessage({type='operationEnd',key=key}) end
end)
RegisterNUICallback('operationPress',function(d,cb)
 if opened and ticket and type(d)=='table' then TriggerServerEvent(E..'operationPress',d.key,d.stage) end
 cb({ok=true})
end)
RegisterNUICallback('close',function(_,cb) close();cb({ok=true}) end)
RegisterNUICallback('switchChart',function(_,cb)
 if not opened or not ticket then cb({ok=false});return end
 local self=GetPlayerServerId(PlayerId());local target=chartTarget==self and (aimedPatient() or chartOther) or self
 if not target then TriggerEvent('frontier_hud:notify','Medical','No other patient nearby');cb({ok=false});return end
 requestAt=GetGameTimer();TriggerServerEvent(E..'open',target);cb({ok=true})
end)
RegisterNUICallback('action',function(d,cb)
 if opened and ticket and type(d)=='table' then TriggerServerEvent(E..'action',ticket,d.action,d.region,d.item) end
 cb({ok=true})
end)
RegisterNetEvent('vorp:SelectedCharacter',function() if hospitalTicket then closeHospital() end; state=nil;received=0;requestAt=0;feedbackAt=-10000;clearFeedback();clearDispatchMarker();patientDispatch(false);downHud(false,false);FrontierMedicalAdapter.reset();if opened then close() end end)
AddEventHandler('onClientResourceStop',function(r) if r==GetCurrentResourceName() then downHud(false,false);clearDispatchMarker();if hospitalTicket then closeHospital() end;if opened then close() end end end)

-- Hospital screens share focus ownership with the existing examination chart.
local function hospitalOpen(mode,station)
 if not playing() or opened or hospitalTicket or IsNuiFocused() or (state and (state.down or state.dead)) then return end
 local now=GetGameTimer();if hospitalRequested and now-hospitalRequested<2000 then return end
 hospitalRequested=now
 TriggerServerEvent(E..'hospitalOpen',mode,station)
end
RegisterCommand('medicalbills',function() hospitalOpen('patient') end,false)
RegisterCommand('medicdesk',function() hospitalOpen('field') end,false)
RegisterCommand('medicalreports',function() hospitalOpen('police') end,false)
RegisterNetEvent(E..'hospitalView',function(d)
 if source~=65535 or not playing() or opened or not state or state.down or state.dead or type(d)~='table' or type(d.ticket)~='string' then return end
 if hospitalTicket and hospitalTicket~=d.ticket then return end
 if not hospitalTicket and (not hospitalRequested or GetGameTimer()-hospitalRequested>60000 or IsNuiFocused()) then
  TriggerServerEvent(E..'hospitalClose',d.ticket);return
 end
 local first=not hospitalTicket;hospitalTicket=d.ticket;hospitalRequested=nil
 if first then SetNuiFocus(true,true) end
 SendNUIMessage({type='hospitalView',data=d})
end)
RegisterNetEvent(E..'hospitalDetail',function(t,d)
 if source==65535 and t==hospitalTicket then SendNUIMessage({type='hospitalDetail',data=d}) end
end)
RegisterNetEvent(E..'billingView',function(t,d)
 if source==65535 and opened and t==ticket then SendNUIMessage({type='billingView',data=d}) end
end)
RegisterNetEvent(E..'hospitalCloseView',function(t)
 if source==65535 and t==hospitalTicket then closeHospital() end
end)
RegisterNUICallback('hospitalClose',function(_,cb) if hospitalTicket then closeHospital() end;cb({ok=true}) end)
RegisterNUICallback('hospitalAction',function(d,cb)
 if hospitalTicket and type(d)=='table' then TriggerServerEvent(E..'hospitalAction',hospitalTicket,d.action,d.id,d.count,d.search,d.before) end
 cb({ok=true})
end)
RegisterNUICallback('hospitalDispatch',function(d,cb)
 if hospitalTicket and type(d)=='table' then
  if d.action=='release' then TriggerServerEvent(E..'hospitalAction',hospitalTicket,'releaseCall')
  elseif d.action=='accept' and type(d.number)=='number' and d.number%1==0 and d.number>0 then TriggerServerEvent(E..'hospitalAction',hospitalTicket,'acceptCall',d.number) end
 end
 cb({ok=true})
end)
-- Station coordinates come from the retired VORP medical resource.
-- Local scenery peds; no client coordinates are trusted by the server.
local HC=FrontierHospitalConfig
-- Permanent hospital map markers; separate from moving emergency markers.
local hospitalBlips={}
local serviceMarkers=GetResourceKvpInt('frontierServiceMarkersHidden')~=1
AddEventHandler('frontier_character:markerPreference',function(key,on)
 if key~='medical' or type(on)~='boolean' then return end
 serviceMarkers=on;SetResourceKvpInt('frontierServiceMarkersHidden',on and 0 or 1)
end)

CreateThread(function()
 while true do
  if serviceMarkers and playing() then
   for id,st in pairs(HC.stations) do
    if not hospitalBlips[id] or not DoesBlipExist(hospitalBlips[id]) then
     local ok,b=pcall(BlipAddForCoords,1664425300,st.x,st.y,st.z)
     if ok and b and b~=0 then
      hospitalBlips[id]=b;pcall(SetBlipSprite,b,joaat('blip_shop_doctor'),false)
      pcall(SetBlipName,b,st.name)
     end
    end
   end
  else
   for id,b in pairs(hospitalBlips) do pcall(RemoveBlip,b);hospitalBlips[id]=nil end
  end
  Wait(2000)
 end
end)
AddEventHandler('onClientResourceStop',function(r)
 if r==GetCurrentResourceName() then for _,b in pairs(hospitalBlips) do pcall(RemoveBlip,b) end end
end)
RegisterCommand('hospital',function()
 if not playing() then return end
 local pos=GetEntityCoords(PlayerPedId())
 for id,st in pairs(HC.stations) do if (pos.x-st.x)^2+(pos.y-st.y)^2+(pos.z-st.z)^2<=HC.reach^2 then return hospitalOpen('station',id) end end
 TriggerEvent('chat:addMessage',{args={'Medical','Visit a hospital counter first.'}})
end,false)
local peds,attempts={},{}
local prompt,group
local function deleteClerk(id)
 local ped=peds[id];if ped and DoesEntityExist(ped) then DeleteEntity(ped) end;peds[id]=nil
end
local function spawnClerk(id,st)
 if peds[id] and DoesEntityExist(peds[id]) then return end
 peds[id]=nil;if attempts[id] and GetGameTimer()-attempts[id]<15000 then return end
 attempts[id]=GetGameTimer()
 local hash=joaat(st.model)
 RequestModel(hash)
 local deadline=GetGameTimer()+3000
 while not HasModelLoaded(hash) and GetGameTimer()<deadline do Wait(25) end
 if not HasModelLoaded(hash) then SetModelAsNoLongerNeeded(hash);return end
 if playing() then
  local z=st.clerkZ or st.z
  pcall(RequestCollisionAtCoord,st.x+0.0,st.y+0.0,z+0.0)
  local ped=CreatePed(hash,st.x+0.0,st.y+0.0,z+0.0,st.heading+0.0,false,false,false,false)
  if ped and ped~=0 and DoesEntityExist(ped) then
   SetEntityAsMissionEntity(ped,true,true)
   pcall(Citizen.InvokeNative,0x283978A15512B2FE,ped,true)
   pcall(FreezeEntityPosition,ped,true);pcall(SetEntityInvincible,ped,true)
   local deadline=GetGameTimer()+4000;local loaded=false
   repeat
    local ok,v=pcall(Citizen.InvokeNative,0xBEB1600952B9CF5C,ped,Citizen.ResultAsInteger())
    loaded=ok and truth(v);if not loaded then Wait(100)end
   until loaded or GetGameTimer()>=deadline
   if not loaded or not playing() or not DoesEntityExist(ped) then
    if DoesEntityExist(ped) then DeleteEntity(ped)end
   else
    exports.frontier_lib:GroundStaticPed(ped,st.x,st.y,z)
    pcall(TaskStandStill,ped,-1);FreezeEntityPosition(ped,true);SetEntityInvincible(ped,true);SetBlockingOfNonTemporaryEvents(ped,true)
    peds[id]=ped
   end
  end
 end
 SetModelAsNoLongerNeeded(hash)
end
AddEventHandler('frontier_interaction:hospital',function(d)
 if playing() and not opened and not hospitalTicket and d and HC.stations[d.id] and not (state and (state.down or state.dead)) then hospitalOpen('station',d.id) end
end)
CreateThread(function()
 while true do
  local list={}
  if playing() then
   local pos=GetEntityCoords(PlayerPedId())
   for id,st in pairs(HC.stations)do
    local distance=(pos.x-st.x)^2+(pos.y-st.y)^2+(pos.z-st.z)^2
    if distance<=HC.spawnDistance^2 then
     if distance<=HC.reach^2 and not opened and not hospitalTicket and not IsNuiFocused() and not (state and (state.down or state.dead)) then
      list[#list+1]={id=id,x=st.x,y=st.y,z=st.z,range=HC.reach,label=st.name,detail='Duty desk · equipment · records',icon='medical',event='frontier_interaction:hospital',data={id=id}}
     end
    end
   end
  end
  exports.frontier_interaction:Publish(list);Wait(250)
 end
end)
-- Clerk scenery is independent of the desk prompt. A native/model failure must not hide duty access.
CreateThread(function()
 while true do
  if playing() then
   local pos=GetEntityCoords(PlayerPedId())
   for id,st in pairs(HC.stations)do
    local distance=(pos.x-st.x)^2+(pos.y-st.y)^2+(pos.z-st.z)^2
    if distance<=HC.spawnDistance^2 then
     if not peds[id] or not DoesEntityExist(peds[id]) then
      local ok,err=pcall(spawnClerk,id,st)
      if not ok then print('[frontier_medical] Clerk spawn: '..tostring(err)) end
     end
    else deleteClerk(id) end
   end
  else for id in pairs(peds)do deleteClerk(id)end end
  Wait(1000)
 end
end)
AddEventHandler('onClientResourceStop',function(r)
 if r==GetCurrentResourceName() then
  for id in pairs(peds) do deleteClerk(id) end
  if prompt then UiPromptDelete(prompt) end
 end
end)

exports('LedgerCondition',function()
 if not playing() or not state or GetGameTimer()-received>10000 then return nil end
 return {down=state.down==true,dead=state.dead==true,injured=type(state.symptoms)=='table' and #state.symptoms>0}
end)

CreateThread(function()
 while true do
  if transportNet then
   local p=PlayerPedId();local horse=native('NetworkGetEntityFromNetworkId',transportNet)
   if not playing() or not state or not state.down or state.dead or GetGameTimer()-received>=C.stateTimeoutMs then clearTransport()
   elseif horse and horse~=0 and truth(native('DoesEntityExist',horse)) then
    if not truth(native('IsEntityAttachedToEntity',p,horse)) then
     native('AttachEntityToEntity',p,horse,0,0.0,-0.7,0.95,0.0,0.0,90.0,false,false,false,false,2,true,false,false)
    end
    attachedHorse=horse;attachedPed=p
   end
  end
  Wait(transportNet and 250 or 1000)
 end
end)
AddEventHandler('onClientResourceStop',function(r)if r==GetCurrentResourceName()then clearTransport()end end)
