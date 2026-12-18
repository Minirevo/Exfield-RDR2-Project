local C,R=SheriffConfig,SheriffRules
local E='frontier_sheriff:'
local opened,ticket,view=false,nil,nil
local custody,escorted,dispatchBlip=nil,false,nil
local dispatchRouteId,propertyRoute,openInvestigations
local following,followAt,transportEntity,transportMode,transportTry=nil,0,nil,nil,0
local fleetNet,pendingFleet=nil,nil
local surrenderUntil=0
local quickTicket,quickTarget,quickRequested=nil,nil,nil
local onDuty=false
local idRequest,idUntil=nil,0
local function closeQuick()
 if quickTicket then TriggerServerEvent(E..'quickClose',quickTicket)end
 local wasOpen=quickTicket~=nil
 quickTicket=nil;quickTarget=nil;quickRequested=nil
 if wasOpen then SetNuiFocus(false,false);SetNuiFocusKeepInput(false);SendNUIMessage({type='quickClose'})end
end
local function notice(msg)
 if GetResourceState('frontier_hud')=='started' then TriggerEvent('frontier_hud:notify','Sheriff',tostring(msg)) else FrontierChat({args={'Sheriff',tostring(msg)}})end
end
local function close()
 if ticket then TriggerServerEvent(E..'close',ticket)end
 opened=false;ticket=nil;view=nil;SetNuiFocus(false,false);SetNuiFocusKeepInput(false);SendNUIMessage({type='close'})
end
local function nearest()
 local p=GetEntityCoords(PlayerPedId())
 for k,s in pairs(C.stations)do if R.distance(p,s)<=C.reach then return k end end
end
local function open(mode)
 if not opened and not quickTicket and not IsNuiFocused() and LocalPlayer.state.IsInSession then TriggerServerEvent(E..'open',mode)end
end
RegisterCommand('sheriff',function()open(nearest() and 'office' or 'field')end,false)
AddEventHandler('frontier_sheriff:openInvestigations',function()
 if opened or quickTicket or IsNuiFocused() or not LocalPlayer.state.IsInSession then return end
 openInvestigations=true;open(nearest() and 'office' or 'field')
end)
RegisterCommand('lawbills',function()open('bills')end,false)
RegisterCommand('callpolice',function(_,args)TriggerServerEvent(E..'report',#args>0 and table.concat(args,' ') or 'Civilian requests sheriff assistance')end,false)
AddEventHandler('frontier_interaction:sheriffOffice',function()open('office')end)
AddEventHandler('frontier_interaction:payWanted',function()ExecuteCommand('paybounty')end)
AddEventHandler('frontier_interaction:surrenderWanted',function()ExecuteCommand('surrenderlaw')end)
RegisterNetEvent(E..'view',function(data)
 if source~=65535 then return end
 if not opened and IsNuiFocused() then TriggerServerEvent(E..'close',data.ticket);return end
 onDuty=data.duty and true or false
 if openInvestigations or propertyRoute then data.initialTab='properties';openInvestigations=nil end
 opened=true;ticket=data.ticket;view=data;SetNuiFocus(true,true);SendNUIMessage({type='view',data=data})
end)
RegisterNetEvent(E..'notice',function(msg)if source~=65535 then return end;if quickTicket then SendNUIMessage({type='quickNotice',message=msg})elseif opened then SendNUIMessage({type='notice',message=msg})else notice(msg)end end)
RegisterNetEvent(E..'registry',function(row)if source==65535 and opened then SendNUIMessage({type='registry',row=row})end end)
RegisterNetEvent(E..'search',function(rows,target,caseId)
 if source~=65535 or not opened then return end
 SendNUIMessage({type='search',rows=rows,target=target,caseId=caseId})
end)
RegisterNUICallback('close',function(_,cb)close();cb({ok=true})end)
RegisterNUICallback('action',function(d,cb)
 if not opened or not ticket or type(d)~='table' then cb({ok=false});return end
 TriggerServerEvent(E..'action',ticket,d);cb({ok=true})
end)
RegisterNUICallback('report',function(d,cb)
 if opened and type(d.description)=='string' then TriggerServerEvent(E..'report',d.description);cb({ok=true})else cb({ok=false})end
end)
local function clearDispatchRoute()
 propertyRoute=nil
 if dispatchBlip then pcall(RemoveBlip,dispatchBlip);dispatchBlip=nil end
 if dispatchRouteId then pcall(Citizen.InvokeNative,0x4426D65E029A4DC0,false);pcall(Citizen.InvokeNative,0x9E0AB9AAEE87CE28);dispatchRouteId=nil end
end
RegisterNetEvent(E..'dispatchClear',function(id)if source==65535 and dispatchRouteId==id then clearDispatchRoute()end end)
RegisterNetEvent(E..'dispatch',function(d)
 if source~=65535 or type(d)~='table' then return end
 if d.track~=true then notice(d.description or 'Dispatch received');return end
 local x,y,z=tonumber(d.x),tonumber(d.y),tonumber(d.z)
 if not x or not y or not z then notice('Invalid dispatch coordinates');return end
 clearDispatchRoute()
 local ok,b=pcall(Citizen.InvokeNative,0x554D9D53F696D002,joaat('BLIP_STYLE_CHALLENGE_OBJECTIVE'),x+0.0,y+0.0,z+0.0,Citizen.ResultAsInteger())
 if ok and b and b~=0 then dispatchBlip=b;pcall(Citizen.InvokeNative,0x9CB1A1623062F402,b,d.name or 'Sheriff dispatch')end
 local routed,err=pcall(function()
  Citizen.InvokeNative(0x9E0AB9AAEE87CE28)
  Citizen.InvokeNative(0x3D3D15AF7BCAAF83,joaat('COLOR_RED'),true,true)
  Citizen.InvokeNative(0x64C59DD6834FA942,x+0.0,y+0.0,z+0.0,false)
  Citizen.InvokeNative(0x4426D65E029A4DC0,true)
 end)
 if not routed then print('[frontier_sheriff] Dispatch GPS: '..tostring(err))end
 if routed or dispatchBlip then dispatchRouteId=d.id;notice('Marked: '..tostring(d.description))else notice('Could not mark dispatch.')end
 if d.propertyCase then
  propertyRoute={x=x,y=y,z=z,id=d.id};dispatchRouteId=d.id
  if opened then close()end
 end
end)
CreateThread(function()
 while true do
  if propertyRoute and onDuty and LocalPlayer.state.IsInSession then
   local p=GetEntityCoords(PlayerPedId());local q=propertyRoute
   if (p.x-q.x)^2+(p.y-q.y)^2+(p.z-q.z)^2<3600 then
    pcall(Citizen.InvokeNative,0x2A32FAA57B937173,joaat('MARKER_TYPE_CYLINDER'),q.x+0.0,q.y+0.0,q.z-.8,0.0,0.0,0.0,0.0,0.0,0.0,2.4,2.4,1.3,209,171,94,160,false,false,2,false,nil,nil,false);Wait(0)
   else Wait(200)end
  else if propertyRoute then clearDispatchRoute()end;Wait(500)end
 end
end)
local function detach()
 local p=PlayerPedId()
 if escorted then DetachEntity(p,true,true);escorted=false end
 if following then pcall(ClearPedTasks,p);following=nil end
end
local function releaseTransport()
 local p=PlayerPedId()
 if transportMode=='mounted' or transportMode=='mounting' then
  pcall(Citizen.InvokeNative,0x48E92D3DDE23C23A,p,0,0,0,0,0)
 elseif transportMode=='attached' then
  pcall(DetachEntity,p,true,true)
  if transportEntity and DoesEntityExist(transportEntity) and GetEntitySpeed(transportEntity)<.8 then
   local q=GetOffsetFromEntityInWorldCoords(transportEntity,1.65,-1.1,0.0)
   pcall(SetEntityCoords,p,q.x,q.y,q.z,false,false,false,false)
  end
 end
 transportEntity=nil;transportMode=nil;transportTry=0
end
local function mountOf(p)
 if type(GetMount)=='function' then local ok,e=pcall(GetMount,p);if ok then return e end end
 local ok,e=pcall(Citizen.InvokeNative,0xE7E11B8DCBED1058,p,Citizen.ResultAsInteger());return ok and e or 0
end
local function syncTransport(p,a)
 local e=NetworkGetEntityFromNetworkId(a.net)
 if not e or e==0 or not DoesEntityExist(e) then if transportEntity then releaseTransport()end;return end
 if transportEntity and transportEntity~=e then releaseTransport()end
 transportEntity=e
 if a.kind=='horse' then
  if mountOf(p)==e then transportMode='mounted';return end
  if not transportMode then
   -- Rear passenger seat, never the driver's seat. Give the game's mount animation time.
   transportMode='mounting';transportTry=GetGameTimer()+3500
   pcall(Citizen.InvokeNative,0x92DB0739813C5186,p,e,3000,0,1.0,1,0,0)
   return
  elseif transportMode=='mounting' and GetGameTimer()<transportTry then return
  elseif transportMode=='mounting' then pcall(ClearPedTasks,p)end
 end
 local attached=false;if type(IsEntityAttachedToEntity)=='function' then local ok,result=pcall(IsEntityAttachedToEntity,p,e);attached=ok and (result==true or result==1) elseif transportMode=='attached' then attached=true end
 if transportMode~='attached' or not attached then
  local q=a.kind=='wagon' and C.transport.wagonSlots[a.slot] or C.transport.horseOffset
  if not q then return end
  pcall(AttachEntityToEntity,p,e,0,q.x,q.y,q.z,0.0,0.0,q.heading,false,false,false,false,2,true,false,false)
  transportMode='attached'
 end
end
local surrenderDict='script_proc@robberies@homestead@lonnies_shack@deception'
local surrenderClip='hands_up_loop'
local surrenderLoading=false
local function stopSurrender()
 surrenderUntil=0
 StopAnimTask(PlayerPedId(),surrenderDict,surrenderClip,4.0)
 RemoveAnimDict(surrenderDict)
end
local function handsUp(p,ms)
 RequestAnimDict(surrenderDict)
 local deadline=GetGameTimer()+2500
 while not HasAnimDictLoaded(surrenderDict) and GetGameTimer()<deadline do Wait(20)end
 if not HasAnimDictLoaded(surrenderDict) then return false end
 if custody or p~=PlayerPedId() or not LocalPlayer.state.IsInSession or IsEntityDead(p) then return false end
 TaskPlayAnim(p,surrenderDict,surrenderClip,4.0,4.0,ms,25,0.0,false,false,false,'',false)
 local verify=GetGameTimer()+750
 while not IsEntityPlayingAnim(p,surrenderDict,surrenderClip,3) and GetGameTimer()<verify and not custody do Wait(20)end
 return not custody and IsEntityPlayingAnim(p,surrenderDict,surrenderClip,3)
end
RegisterNetEvent(E..'custody',function(data,relocate)
 if source~=65535 then return end
 local prior=custody
 custody=type(data)=='table' and data or nil
 if not custody or not custody.escort or prior and prior.escort~=custody.escort then detach()end
 if not custody or not custody.transport or prior and prior.transport and prior.transport.net~=custody.transport.net then releaseTransport()end
 if relocate and type(relocate)=='table' then
  detach();local p=PlayerPedId();RequestCollisionAtCoord(relocate.x,relocate.y,relocate.z);SetEntityCoords(p,relocate.x,relocate.y,relocate.z,false,false,false,false);SetEntityHeading(p,relocate.heading or 0)
 end
 if custody and not prior then
  local p=PlayerPedId();local ok,tied=pcall(Citizen.InvokeNative,0x3AA24CCC0D451379,p,Citizen.ResultAsInteger())
  if ok and (tied==true or tied==1)then pcall(Citizen.InvokeNative,0x79559BAD83CCD038,p,0,0,'','',0.0)end
 end
 if custody and not prior then if surrenderUntil>0 or surrenderLoading then stopSurrender()end;closeQuick();if opened then close()end;notice(custody.status=='jailed' and 'You are imprisoned' or 'You have been detained')end
 if (not prior and custody) or (prior and not custody) then if type(SetEnableHandcuffs)=='function' then pcall(SetEnableHandcuffs,PlayerPedId(),custody~=nil)end end
 if prior and custody and prior.status~=custody.status and custody.status=='arrested' then notice('You are under arrest')end
 if prior and not custody then notice('Custody released')end
end)
-- No client-originated custody, teleport or escort requests are accepted.
CreateThread(function()
 while true do
  if custody and not LocalPlayer.state.IsInSession then custody=nil;detach();releaseTransport();if type(SetEnableHandcuffs)=='function' then pcall(SetEnableHandcuffs,PlayerPedId(),false)end end
  if custody then
   local p=PlayerPedId()
   if custody.transport then
    syncTransport(p,custody.transport)
    -- Transport stays under server custody. Prevent native exit/dismount and movement inputs.
    for _,control in ipairs({0xE30CD707,0x4CC0E2FE,0xCEFD9220,0xCBDB82A8,0xD9D0E1C0,0x8FD015D8,0xD27782E3,0x7065027D,0xB4E465B4,joaat('INPUT_VEH_EXIT'),joaat('INPUT_HORSE_MOVE_LR'),joaat('INPUT_HORSE_MOVE_UD'),joaat('INPUT_VEH_MOVE_LR'),joaat('INPUT_VEH_MOVE_UD')})do DisableControlAction(0,control,true)end
   elseif custody.escort then
    local player=GetPlayerFromServerId(custody.escort)
    local officer=player~=-1 and GetPlayerPed(player) or 0
    if officer~=0 and DoesEntityExist(officer) and R.distance(GetEntityCoords(p),GetEntityCoords(officer))<=10 then
     local now=GetGameTimer();local distance=R.distance(GetEntityCoords(p),GetEntityCoords(officer))
     if not following and not escorted then
      local ok=pcall(Citizen.InvokeNative,0x304AE42E357B8C7E,p,officer,.55,-.85,0.0,1.0,-1,1.0,true,false,true,false,false,false)
      if ok then following=officer;followAt=now end
     end
     -- If the native walk task stalls, keep the already tested attachment fallback.
     if not escorted and (not following or distance>4.5 and now-followAt>1800) then
      pcall(ClearPedTasks,p);following=nil
      local ok=pcall(AttachEntityToEntity,p,officer,0,0.0,-0.75,0.0,0.0,0.0,0.0,false,false,false,false,2,true,false,false)
      escorted=ok
     end
     for _,control in ipairs({0x8FD015D8,0xD27782E3,0x7065027D,0xB4E465B4,0xD9D0E1C0})do DisableControlAction(0,control,true)end
    else detach()end
   end
   -- Keep movement, chat, voice and medical interaction available; block combat and weapon selection.
   DisablePlayerFiring(PlayerId(),true)
   for _,control in ipairs({0x07CE1E61,0xF84FA74F,0xB2F377E8,0xCEE12B50,0xD51B784F,0x8FFC75D6,0xE30CD707,0x4CC0E2FE})do DisableControlAction(0,control,true)end
   Wait(0)
  else Wait(250)end
 end
end)
local blips={}
local serviceMarkers=GetResourceKvpInt('frontierServiceMarkersHidden')~=1
AddEventHandler('frontier_character:markerPreference',function(key,on)
 if key~='sheriff' or type(on)~='boolean' then return end
 serviceMarkers=on;SetResourceKvpInt('frontierServiceMarkersHidden',on and 0 or 1)
end)

CreateThread(function()
 while true do
  if serviceMarkers and LocalPlayer.state.IsInSession then
   for id,s in pairs(C.stations)do if not blips[id] or not DoesBlipExist(blips[id]) then
    local ok,b=pcall(BlipAddForCoords,1664425300,s.x,s.y,s.z)
    if ok and b and b~=0 then blips[id]=b;pcall(SetBlipSprite,b,joaat('blip_mp_bounty_hunter_introduction'),false);pcall(FrontierBlipName,b,s.name)end
   end end
  else for id,b in pairs(blips)do pcall(RemoveBlip,b);blips[id]=nil end end
  Wait(1500)
 end
end)
CreateThread(function()
 while true do
  if opened and (not LocalPlayer.state.IsInSession or view.mode=='office' and nearest()~=view.site) then close()end
  local list={};local site=nearest()
  if site and not opened and not custody and not IsNuiFocused() and LocalPlayer.state.IsInSession then local s=C.stations[site];list[1]={id=site,x=s.x,y=s.y,z=s.z,range=C.reach,label=s.name,detail='Department desk · public records',icon='person',event='frontier_interaction:sheriffOffice'}end
  if not onDuty and not custody and not opened and not IsNuiFocused() and LocalPlayer.state.IsInSession then SheriffCrimeClient.append(list)end
  exports.frontier_interaction:Publish(list);Wait(200)
 end
end)
AddEventHandler('onClientResourceStop',function(n)if n==GetCurrentResourceName()then close();detach();releaseTransport();clearDispatchRoute();for _,b in pairs(blips)do RemoveBlip(b)end end end)

-- H is the ordinary whistle control: suppress it only while a valid nearby target is selected.
-- Camera selection is UI-only; the server binds actions to the stable character and distance.
local function lookedAt()
 local me=PlayerPedId();local p=GetEntityCoords(me);local cam=GetGameplayCamCoord();local rot=GetGameplayCamRot(2)
 local z,x=math.rad(rot.z),math.rad(rot.x);local dx,dy,dz=-math.sin(z)*math.abs(math.cos(x)),math.cos(z)*math.abs(math.cos(x)),math.sin(x)
 local best,score
 for _,player in ipairs(GetActivePlayers())do
  if player~=PlayerId() then
   local ped=GetPlayerPed(player)
   if ped~=0 and DoesEntityExist(ped) then
    local q=GetEntityCoords(ped);local range=R.distance(p,q)
    if range<=C.fieldReach then
     local a,b,c=q.x-cam.x,q.y-cam.y,q.z+.65-cam.z
     local length=math.sqrt(a*a+b*b+c*c)
     local dot=length>.001 and (a*dx+b*dy+c*dz)/length or 0
     local v=R.lookScore(dot,range,C.fieldReach)
     local visible=true
     if type(HasEntityClearLosToEntity)=='function' then local ok,result=pcall(HasEntityClearLosToEntity,me,ped,17);if ok then visible=result==true or result==1 end end
     if v and visible and (not score or v>score) then best=GetPlayerServerId(player);score=v end
    end
   end
  end
 end
 return best
end
local function requestQuick(id)
 if quickTicket then closeQuick();return end
 if not onDuty or custody or opened or IsNuiFocused() or not LocalPlayer.state.IsInSession then return end
 if quickRequested and GetGameTimer()-quickRequested<2000 then return end
 id=id or lookedAt();if not id then return notice('Look at a nearby person first.')end
 quickRequested=GetGameTimer();quickTarget=id;TriggerServerEvent(E..'quickOpen',id)
end
RegisterCommand('sherifffield',function()requestQuick()end,false)
RegisterNetEvent(E..'dutyHint',function(on)
 if source~=65535 then return end
 onDuty=on==true;if not onDuty then closeQuick();clearDispatchRoute()end
end)
RegisterNetEvent(E..'quickView',function(d)
 if source~=65535 or type(d)~='table' or type(d.ticket)~='string' or not onDuty or custody or opened or not LocalPlayer.state.IsInSession then return end
 if quickTicket and quickTicket~=d.ticket then return end
 if not quickTicket and (not quickRequested or GetGameTimer()-quickRequested>5000 or quickTarget~=d.target or IsNuiFocused()) then TriggerServerEvent(E..'quickClose',d.ticket);return end
 quickTicket=d.ticket;quickTarget=d.target;quickRequested=nil;SetNuiFocus(true,true);SendNUIMessage({type='quickView',data=d})
end)
RegisterNetEvent(E..'quickSearch',function(t,rows,caseId,revision)
 if source==65535 and quickTicket==t then SendNUIMessage({type='quickSearch',rows=rows,caseId=caseId,revision=revision})end
end)
RegisterNetEvent(E..'quickClose',function()if source==65535 then closeQuick()end end)
RegisterNUICallback('quickClose',function(_,cb)closeQuick();cb({ok=true})end)
RegisterNUICallback('quickAction',function(d,cb)
 if not quickTicket or type(d)~='table' then cb({ok=false});return end
 TriggerServerEvent(E..'quickAction',quickTicket,d);cb({ok=true})
end)
RegisterNetEvent(E..'idRequest',function(id)
 if source~=65535 or type(id)~='string' then return end
 idRequest=id;idUntil=GetGameTimer()+C.identificationSeconds*1000
 SendNUIMessage({type='idRequest',active=true})
end)
RegisterNetEvent(E..'idClear',function()
 if source~=65535 then return end
 idRequest=nil;SendNUIMessage({type='idRequest',active=false})
end)
local function answerID(yes)
 if not idRequest then return end
 TriggerServerEvent(E..'idResponse',idRequest,yes);idRequest=nil;SendNUIMessage({type='idRequest',active=false})
end
RegisterCommand('surrender',function()
 if custody or not LocalPlayer.state.IsInSession or IsNuiFocused() then return end
 local ped=PlayerPedId()
 if surrenderLoading then return end
 if GetGameTimer()<surrenderUntil then stopSurrender();return end
 surrenderLoading=true
 local ok,playing=pcall(handsUp,ped,30000)
 surrenderLoading=false
 if ok and playing and not custody then surrenderUntil=GetGameTimer()+30000
 else stopSurrender();notice('Unable to play surrender animation')end
end,false)
CreateThread(function()
 while true do
  if surrenderUntil>0 then
   local p=PlayerPedId()
   if custody or not LocalPlayer.state.IsInSession or IsEntityDead(p) or GetGameTimer()>=surrenderUntil or not IsEntityPlayingAnim(p,surrenderDict,surrenderClip,3) then
    stopSurrender()
   else
    DisablePlayerFiring(PlayerId(),true)
    for _,control in ipairs({0x07CE1E61,0xF84FA74F,0xB2F377E8,0xCEE12B50,0xD51B784F,0x8FFC75D6})do DisableControlAction(0,control,true)end
   end
   Wait(0)
  else Wait(100)end
 end
end)
CreateThread(function()
 local candidate,lastScan=nil,0
 while true do
  if not LocalPlayer.state.IsInSession then onDuty=false;closeQuick();if idRequest then idRequest=nil;SendNUIMessage({type='idRequest',active=false})end end
  if quickTicket then
   local player=GetPlayerFromServerId(quickTarget);local ped=player~=-1 and GetPlayerPed(player) or 0
   if custody or not onDuty or ped==0 or R.distance(GetEntityCoords(PlayerPedId()),GetEntityCoords(ped))>C.fieldReach+.15 then closeQuick()end
  end
  if idRequest then
   if GetGameTimer()>idUntil then idRequest=nil;SendNUIMessage({type='idRequest',active=false})
   elseif not IsNuiFocused() then
    if IsControlJustPressed(0,0xC7B5340A) then answerID(true)
    elseif IsControlJustPressed(0,0x156F7119) then answerID(false)end
   end
  end
  if onDuty and not custody and not opened and not quickTicket and not IsNuiFocused() and LocalPlayer.state.IsInSession then
   local now=GetGameTimer();if now-lastScan>=150 then candidate=lookedAt();lastScan=now end
   local overview=IsControlPressed(0,0x8FFC75D6)
   if candidate or overview then
    DisableControlAction(0,C.fieldKey,true)
    if IsDisabledControlJustPressed(0,C.fieldKey) then
     if overview then open(nearest() and 'office' or 'field') else requestQuick(candidate) end
    end
   end
   Wait(0)
  elseif idRequest then Wait(0)else candidate=nil;Wait(150)end
 end
end)
AddEventHandler('onClientResourceStop',function(n)if n==GetCurrentResourceName()then closeQuick();if type(SetEnableHandcuffs)=='function' then pcall(SetEnableHandcuffs,PlayerPedId(),false)end end end)

-- Native officer movements are visual only; all legal effects already passed the server's checks.
local function gesture(dict,clip,ms)
 if type(DoesAnimDictExist)=='function' and not DoesAnimDictExist(dict) then return end
 RequestAnimDict(dict);local untilAt=GetGameTimer()+2500
 while not HasAnimDictLoaded(dict) and GetGameTimer()<untilAt do Wait(20)end
 if HasAnimDictLoaded(dict) then
  pcall(TaskPlayAnim,PlayerPedId(),dict,clip,2.0,-2.0,ms,48,0.0,false,false,false)
  RemoveAnimDict(dict)
 end
end
RegisterNetEvent(E..'lawAnimation',function(op,target)
 if source~=65535 or not onDuty then return end
 local player=GetPlayerFromServerId(target);local ped=player~=-1 and GetPlayerPed(player) or 0
 if ped==0 then return end
 CreateThread(function()
  pcall(TaskTurnPedToFaceEntity,PlayerPedId(),ped,500);Wait(350)
  if op=='search' or op=='cuff' or op=='uncuff' then gesture('script_re@mech_patdown','loot_success_attacker',op=='search' and 1700 or 1000)
  elseif op=='load' then pcall(TaskTurnPedToFaceEntity,PlayerPedId(),ped,900)end
 end)
end)
-- Local-first draft attachment, then network registration and server lease acknowledgement.
local function removePending(a)
 if not a or a.accepted then return end
 for _,ped in ipairs(a.team or {})do if DoesEntityExist(ped)then DeleteEntity(ped)end end
 if a.vehicle and DoesEntityExist(a.vehicle)then DeleteEntity(a.vehicle)end
end
local function loadModel(name)
 local hash=joaat(name);RequestModel(hash);local untilAt=GetGameTimer()+5000
 while not HasModelLoaded(hash) and GetGameTimer()<untilAt do Wait(25)end
 assert(HasModelLoaded(hash),'Model unavailable: '..name);return hash
end
local function registerEntity(entity)
 if not NetworkGetEntityIsNetworked(entity)then Citizen.InvokeNative(0x06FAACD625D80CAA,entity)end
 local deadline=GetGameTimer()+5000
 repeat
  if DoesEntityExist(entity) and NetworkGetEntityIsNetworked(entity)then
   local net=NetworkGetNetworkIdFromEntity(entity)
   if net and net~=0 then if type(SetNetworkIdCanMigrate)=='function' then pcall(SetNetworkIdCanMigrate,net,true)end;return net end
  end
  Wait(100)
 until GetGameTimer()>deadline
 error('Transport network registration failed',0)
end
RegisterNetEvent(E..'fleetSpawn',function(d)
 if source~=65535 or pendingFleet or not onDuty or type(d)~='table' then return end
 local a={id=d.id,team={}};pendingFleet=a
 CreateThread(function()
  local ok,why=pcall(function()
   local h=loadModel(d.model);d.heading=d.heading+0.0;local theta=math.rad(d.heading);local x=d.point.x-5*math.sin(theta);local y=d.point.y+5*math.cos(theta);local z=d.point.z+0.0
   RequestCollisionAtCoord(x,y,z);a.vehicle=CreateVehicle(h,x,y,z,d.heading,false,false,true,false);SetModelAsNoLongerNeeded(h)
   local v=a.vehicle;assert(v and v~=0 and DoesEntityExist(v),'Prison wagon creation failed')
   SetEntityAsMissionEntity(v,true,true);FreezeEntityPosition(v,true);SetEntityCoordsNoOffset(v,x,y,z,false,false,false);SetEntityHeading(v,d.heading)
   Wait(350)
   local function harness(slot)return Citizen.InvokeNative(0xA8BA0BAE0173457B,v,slot,Citizen.ResultAsInteger())end
   for slot=0,1 do
    local hh=loadModel(d.horse);local q=GetOffsetFromEntityInWorldCoords(v,slot==0 and -1.0 or 1.0,3.0,0.0)
    local ped=CreatePed(hh,q.x,q.y,q.z,d.heading,false,false,false,false);SetModelAsNoLongerNeeded(hh)
    assert(ped and ped~=0 and DoesEntityExist(ped),'Draft horse creation failed');a.team[#a.team+1]=ped
    SetEntityAsMissionEntity(ped,true,true);pcall(Citizen.InvokeNative,0x283978A15512B2FE,ped,true);Wait(250)
    for i=1,4 do Citizen.InvokeNative(0x316CDB5B6E8F4110,ped,v,slot,Citizen.ResultAsInteger());Wait(250);if harness(slot)==ped then break end end
    assert(harness(slot)==ped,'Prison wagon harness rejected')
   end
   local net=registerEntity(v);local nets={registerEntity(a.team[1]),registerEntity(a.team[2])}
   Wait(600);assert(harness(0)==a.team[1] and harness(1)==a.team[2],'Prison wagon harness detached')
   assert(pendingFleet==a and onDuty,'Fleet lease ended');a.net=net
   TriggerServerEvent(E..'fleetAck',a.id,net,nets)
   local deadline=GetGameTimer()+12000
   while pendingFleet==a and not a.accepted and GetGameTimer()<deadline do Wait(100)end
   assert(a.accepted,'Prison wagon registration not confirmed')
  end)
  if not ok then removePending(a);TriggerServerEvent(E..'fleetCancel',a.id);notice(tostring(why))end
  if pendingFleet==a then pendingFleet=nil end
 end)
end)
RegisterNetEvent(E..'fleetAccepted',function(id,net)
 if source~=65535 or not pendingFleet or pendingFleet.id~=id or pendingFleet.net~=net then return end
 local a=pendingFleet;a.accepted=true;fleetNet=net
 if a.vehicle and DoesEntityExist(a.vehicle)then FreezeEntityPosition(a.vehicle,false)end
end)
RegisterNetEvent(E..'fleetRejected',function(id)
 if source==65535 and pendingFleet and pendingFleet.id==id then removePending(pendingFleet);pendingFleet=nil end
end)
RegisterNetEvent(E..'fleetState',function(net)
 if source~=65535 then return end
 fleetNet=net or nil
 if opened and ticket then TriggerServerEvent(E..'action',ticket,{op='refresh'})end
end)
local function fleetRequest(op)
 if not onDuty or custody or not LocalPlayer.state.IsInSession or pendingFleet then return end
 if opened then close()end
 if IsNuiFocused() then return end
 TriggerServerEvent(E..'fleetRequest',op)
end
RegisterCommand('prisonwagon',function(_,args)fleetRequest(args[1]=='return' and 'return' or fleetNet and 'return' or 'spawn')end,false)
RegisterNUICallback('fleet',function(d,cb)
 if opened and type(d)=='table' and (d.op=='spawn' or d.op=='return') then fleetRequest(d.op);cb({ok=true})else cb({ok=false})end
end)
AddEventHandler('onClientResourceStop',function(n)if n==GetCurrentResourceName()then removePending(pendingFleet);releaseTransport();if surrenderUntil>0 or surrenderLoading then stopSurrender()end end end)
