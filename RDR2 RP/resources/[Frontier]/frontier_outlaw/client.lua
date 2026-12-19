local C=OutlawConfig
local E='frontier_outlaw:'
local opened,ticket=false,nil
local raid,requested=nil,-10000
local operation,opBlip,bag,bagPed,bagRetry
local navigation,routeOwned
exports('NearestContact',function()
 local p=GetEntityCoords(PlayerPedId());local nearest,best
 for _,t in pairs(C.towns)do
  local c=t.contact;local d=(p.x-c.x)^2+(p.y-c.y)^2+(p.z-c.z)^2
  if not best or d<best then best=d;nearest={x=c.x,y=c.y,z=c.z,name=t.name..' underworld contact'}end
 end
 return nearest
end)
local sceneId,scenePed,sceneProp,sceneRetry,scenePoint
local fear=nil
local fearSignature=''
local function setFear(value)
 fear=value
 local sig=value and value.stage or ''
 -- Bank clerks may now comply with the validated major raid interaction.
 local target=value and C.targets[value.town];local signature=(value and value.town or '')..':'..sig
 if signature~=fearSignature then fearSignature=signature;SendNUIMessage({type='fearStage',stage=sig,kind=target and target.kind or 'general'})end
end
local function notice(msg)
 if GetResourceState('frontier_hud')=='started' then TriggerEvent('frontier_hud:notify','Underworld',FrontierText(msg))else FrontierChat({args={'Underworld',msg}})end
end
local function clearRoute()
 if opBlip then pcall(RemoveBlip,opBlip);opBlip=nil end
 if routeOwned then
  pcall(Citizen.InvokeNative,0x4426D65E029A4DC0,false)
  pcall(Citizen.InvokeNative,0x9E0AB9AAEE87CE28)
 end
 routeOwned=nil
end
local function setRoute(p,label,gps)
 clearRoute()
 local ok,b=pcall(function()
  return Citizen.InvokeNative(0x554D9D53F696D002,joaat('BLIP_STYLE_CHALLENGE_OBJECTIVE'),p.x+0.0,p.y+0.0,p.z+0.0,Citizen.ResultAsInteger())
 end)
 if ok and b and b~=0 then
  opBlip=b;pcall(Citizen.InvokeNative,0x9CB1A1623062F402,b,FrontierText(label))
 end
 if gps then
  local routed=pcall(function()
   Citizen.InvokeNative(0x9E0AB9AAEE87CE28)
   Citizen.InvokeNative(0x3D3D15AF7BCAAF83,joaat('COLOR_RED'),true,true)
   Citizen.InvokeNative(0x64C59DD6834FA942,p.x+0.0,p.y+0.0,p.z+0.0,false)
   Citizen.InvokeNative(0x4426D65E029A4DC0,true)
  end)
  routeOwned=routed and true or nil
 end
 return opBlip~=nil or routeOwned==true
end
local function distance(p)
 local q=GetEntityCoords(PlayerPedId())
 return math.sqrt((p.x-q.x)^2+(p.y-q.y)^2+(p.z-q.z)^2)
end
local function close()
 if ticket then TriggerServerEvent(E..'close',ticket)end
 opened=false;ticket=nil;SetNuiFocus(false,false);SetNuiFocusKeepInput(false);SendNUIMessage({type='close'})
end
local function open()if not raid and not operation and not opened and not IsNuiFocused() and LocalPlayer.state.IsInSession then TriggerServerEvent(E..'open')end end
RegisterCommand('outlaw',open,false)
AddEventHandler('frontier_interaction:outlawContact',open)
RegisterNetEvent(E..'view',function(data)
 if source~=65535 then return end
 if raid or operation then TriggerServerEvent(E..'close',data.ticket);return end
 if not opened and IsNuiFocused() then TriggerServerEvent(E..'close',data.ticket);return end
 opened=true;ticket=data.ticket;SetNuiFocus(true,true);SendNUIMessage({type='view',data=data})
end)
RegisterNetEvent(E..'notice',function(msg)
 if source~=65535 then return end
 if opened then SendNUIMessage({type='notice',message=msg})elseif GetResourceState('frontier_hud')=='started' then TriggerEvent('frontier_hud:notify','Underworld',tostring(msg)) else FrontierChat({args={'Underworld',tostring(msg)}})end
end)
RegisterNetEvent(E..'close',function()if source==65535 then close()end end)
RegisterNUICallback('close',function(_,cb)close();cb({ok=true})end)
RegisterNUICallback('action',function(d,cb)
 if not opened or not ticket or type(d)~='table' then cb({ok=false});return end
 TriggerServerEvent(E..'action',ticket,d);cb({ok=true})
end)
AddEventHandler('frontier_interaction:outlawRaid',function(d)
 if raid or operation or opened or IsNuiFocused() or not LocalPlayer.state.IsInSession or GetGameTimer()-requested<1500 then return end
 if type(d)~='table' or not C.targets[d.town] or not C.targets[d.town].robbery or not fear or fear.town~=d.town or fear.stage~='complying' then return end
 requested=GetGameTimer();TriggerServerEvent(E..'startRaid',d.town,d.major==true)
end)
RegisterNetEvent(E..'fear',function(d)
 if source~=65535 or type(d)~='table' then return end
 if not raid and not operation and not opened and not IsNuiFocused() then setFear(d.fear>0 and d or nil)end
end)
RegisterNetEvent(E..'raidStart',function(d)
 if source~=65535 or type(d)~='table' then return end
 if opened then close()end
 setFear(nil)
 raid={id=d.id,ends=GetGameTimer()+d.duration*1000,duration=d.duration,name=d.name,major=d.major}
 SendNUIMessage({type='raidStart',data=d})
end)
RegisterNetEvent(E..'raidEnd',function(id,success)
 if source~=65535 or not raid or raid.id~=id then return end
 raid=nil;SendNUIMessage({type='raidEnd',success=success});exports.frontier_interaction:Block(false)
end)
CreateThread(function()
 while true do
  if raid then
   exports.frontier_interaction:Block(true)
   local seconds=math.max(0,math.ceil((raid.ends-GetGameTimer())/1000))
   SendNUIMessage({type='raidProgress',remaining=seconds,duration=raid.duration})
   if not LocalPlayer.state.IsInSession or GetGameTimer()>raid.ends+120000 then raid=nil;SendNUIMessage({type='raidEnd',success=false});exports.frontier_interaction:Block(false)end
   Wait(200)
  else Wait(300)end
 end
end)
RegisterCommand('frontiercancelraid',function()if raid then TriggerServerEvent(E..'cancelRaid',raid.id)end end,false)
CreateThread(function()
 while true do
  if raid then if IsControlJustPressed(0,0x156F7119) then TriggerServerEvent(E..'cancelRaid',raid.id)end;Wait(0)else Wait(200)end
 end
end)
CreateThread(function()
 while true do
  local list={};local p=GetEntityCoords(PlayerPedId())
  if operation and not opened and not IsNuiFocused() and LocalPlayer.state.IsInSession then
   local q=operation.point
   if q and (operation.phase=='escape' and GetGameTimer()>=operation.unlockAt or operation.phase=='lobby' and operation.leader and operation.count>=2) then
    list[#list+1]={id='underworld_step',x=q.x,y=q.y,z=q.z,range=q.reach,priority=2,label=operation.phase=='lobby' and 'Begin major raid' or 'Deliver stolen cargo',detail=operation.phase=='lobby' and 'Crew must be ready' or (operation.destination or 'Entire crew must arrive'),icon='object',event='frontier_interaction:underworldAction',data={op='step',id=operation.id}}
   end
  elseif not raid and not opened and not IsNuiFocused() and LocalPlayer.state.IsInSession then
   local lobbies=GlobalState.frontierUnderworldLobbies or {};local live=GlobalState.frontierOutlawRaids or {}
   for id,t in pairs(C.underworld.rail)do
    if not live[id] then
     if lobbies[id] then list[#list+1]={id='join_'..id,x=t.x,y=t.y,z=t.z,range=t.reach,label='Join gang crew',detail=t.name,icon='object',event='frontier_interaction:underworldAction',data={op='join',id=id}}
     else for _,major in ipairs({false,true})do list[#list+1]={id='rail_'..id..tostring(major),x=t.x,y=t.y,z=t.z,range=t.reach,priority=major and -1 or 1,label=major and 'Major freight raid' or 'Raid freight cargo',detail=t.name,icon='object',event='frontier_interaction:underworldAction',data={op='rail',id=id,major=major}}end end
    end
   end
   for id,t in pairs(C.targets)do
    local live=GlobalState.frontierOutlawRaids or {}
    if t.kind=='bank' and lobbies[id] then
     list[#list+1]={id='join_'..id,x=t.x,y=t.y,z=t.z,range=t.reach,label='Join gang crew',detail=t.name,icon='object',event='frontier_interaction:underworldAction',data={op='join',id=id}}
    elseif t.robbery and not live[id] and fear and fear.town==id and fear.stage=='complying' and (p.x-t.x)^2+(p.y-t.y)^2+(p.z-t.z)^2<=t.reach^2 then
     if t.kind=='bank' then list[#list+1]={id='raid_1_minor_'..id,priority=1,x=t.x,y=t.y,z=t.z,range=t.reach,label='Small bank raid',detail='Solo or gang crew · escape required',icon='object',event='frontier_interaction:outlawRaid',data={town=id,major=false}} else list[#list+1]={id='raid_1_minor_'..id,priority=1,x=t.x,y=t.y,z=t.z,range=t.reach,label='Demand money',detail='Shopkeeper is complying',icon='object',event='frontier_interaction:outlawRaid',data={town=id,major=false}}end
     list[#list+1]={id='raid_2_major_'..id,priority=-1,x=t.x,y=t.y,z=t.z,range=t.reach,label=t.kind=='bank' and 'Major bank raid' or 'Demand larger payout',detail='Established gang · sheriff required',icon='object',event='frontier_interaction:outlawRaid',data={town=id,major=true}}
    end
   end
   if sceneId and scenePed and DoesEntityExist(scenePed) and scenePoint then
    local c=C.underworld.camps[sceneId]
    if c then list[#list+1]={id='camp_'..sceneId,x=scenePoint.x,y=scenePoint.y,z=scenePoint.z,range=C.reach,label='Gang camp contact',detail=c.name,icon='person',event='frontier_interaction:outlawContact'}end
   end
   for id,t in pairs(C.towns)do
    local c=t.contact;if (p.x-c.x)^2+(p.y-c.y)^2+(p.z-c.z)^2<=C.reach^2 then
    list[#list+1]={id=id,x=c.x,y=c.y,z=c.z,range=C.reach,label='Underworld contact',detail=t.name..' · black market',icon='person',event='frontier_interaction:outlawContact'}
   end end
  elseif opened and not LocalPlayer.state.IsInSession then close()end
  exports.frontier_interaction:Publish(list);Wait(300)
 end
end)
-- Keep native polling local and only at a streamed managed shop NPC.
local function aimingAt(ped)
 if type(IsPlayerFreeAimingAtEntity)=='function' then
  local ok,res=pcall(IsPlayerFreeAimingAtEntity,PlayerId(),ped)
  if ok then return res==true or res==1 end
 end
 local ok,res=pcall(Citizen.InvokeNative,0x8C67C11C68713D25,PlayerId(),ped,Citizen.ResultAsInteger())
 return ok and (res==true or res==1)
end
local function nearestStore()
 local pos=GetEntityCoords(PlayerPedId());local best,dist
 for id,t in pairs(C.targets)do
  local n=(pos.x-t.x)^2+(pos.y-t.y)^2+(pos.z-t.z)^2
  if n<=t.reach^2 and (not dist or n<dist) and GetResourceState(t.resource)=='started' then best=id;dist=n end
 end
 return best
end
CreateThread(function()
 local town,ped,lastFind,lastSent,shot,wasShooting=nil,nil,-10000,-10000,false,false
 while true do
  local now=GetGameTimer()
  if raid or operation or opened or IsNuiFocused() or not LocalPlayer.state.IsInSession then
   town=nil;ped=nil;shot=false;wasShooting=false;setFear(nil);Wait(250)
  else
   if now-lastFind>=250 then
    lastFind=now
    local nextTown=nearestStore()
    if nextTown~=town then setFear(nil);shot=false;wasShooting=false;town=nextTown end
    ped=nil
    if town then local ok,target=pcall(function()return exports[C.targets[town].resource]:GetIntimidationTarget(town)end);if ok then ped=target end end
   end
   if town and ped and DoesEntityExist(ped) then
    local aiming=aimingAt(ped)
    local rawShooting=type(IsPedShooting)=='function' and IsPedShooting(PlayerPedId())
    local shooting=rawShooting==true or rawShooting==1
    if shooting and not wasShooting then shot=true end;wasShooting=shooting
    if now-lastSent>=C.intimidation.sampleMs and (aiming or shot or fear) then
     lastSent=now;TriggerServerEvent(E..'intimidate',town,aiming,shot);shot=false
    end
    Wait(0)
   else setFear(nil);shot=false;wasShooting=false;Wait(150)end
  end
 end
end)
AddEventHandler('onClientResourceStop',function(n)if n==GetCurrentResourceName()then close()end end)

local function clearOperation()
 operation=nil;navigation=nil;clearRoute()
 SendNUIMessage({type='trackEnd'})
 if bag and DoesEntityExist(bag) then DeleteEntity(bag)end;bag=nil;bagPed=nil;bagRetry=nil
 SendNUIMessage({type='operationEnd'})
end
AddEventHandler('frontier_interaction:underworldAction',function(d)
 if raid or opened or IsNuiFocused() or not LocalPlayer.state.IsInSession or type(d)~='table' then return end
 TriggerServerEvent(E..'underworldAction',d.op,d.id,d.major==true)
end)
RegisterNetEvent(E..'operation',function(d)
 if source~=65535 or type(d)~='table' or type(d.point)~='table' then return end
 if opened then close()end
 setFear(nil)
 local previous=operation
 navigation=nil;SendNUIMessage({type='trackEnd'})
 operation=d;operation.untilAt=GetGameTimer()+d.remaining*1000;operation.unlockAt=GetGameTimer()+(d.unlockIn or 0)*1000
 if not previous or previous.id~=d.id or previous.phase~=d.phase then
  setRoute(d.point,d.phase=='escape' and (d.destination or 'Stolen cargo receiver') or d.name,d.phase=='escape')
 end
 SendNUIMessage({type='operation',data=d})
end)
RegisterNetEvent(E..'operationEnd',function(id,success)
 if source~=65535 or not operation or operation.id~=id then return end
 clearOperation()
 TriggerEvent('frontier_hud:notify','Underworld',FrontierText(success and 'Cargo delivered. Reward processing.' or 'Operation failed. Cargo lost.'))
end)
CreateThread(function()
 while true do
  if operation then
   local now=GetGameTimer()
   if not LocalPlayer.state.IsInSession or now>operation.untilAt+30000 then clearOperation()
   else
    local metres=distance(operation.point)
    SendNUIMessage({type='operationTimer',remaining=math.max(0,math.ceil((operation.untilAt-now)/1000)),distance=math.floor(metres),near=metres<=operation.point.reach,unlockIn=math.max(0,math.ceil((operation.unlockAt-now)/1000))})
    -- The sack is cosmetic only; the server controls cargo ownership and settlement.
    local ped=PlayerPedId()
    if operation.cargo and (not bag or not DoesEntityExist(bag) or bagPed~=ped) and (not bagRetry or now>=bagRetry) then
     bagRetry=now+5000
     if bag and DoesEntityExist(bag) then DeleteEntity(bag)end;bag=nil
     local model=joaat('p_cs_sandbag01x');RequestModel(model)
     local expire=GetGameTimer()+1500
     while operation and operation.cargo and not HasModelLoaded(model) and GetGameTimer()<expire do Wait(30)end
     if operation and operation.cargo and HasModelLoaded(model) then
      local p=GetEntityCoords(ped)
      local ok,obj=pcall(CreateObject,model,p.x,p.y,p.z,false,false,false,false,false)
      if ok and obj and obj~=0 and DoesEntityExist(obj) then
       bag=obj;bagPed=ped;SetEntityCollision(obj,false,false)
       local bone=GetEntityBoneIndexByName(ped,'SKEL_Spine3')
       if not bone or bone<=0 then bone=GetEntityBoneIndexByName(ped,'skel_spine2')end
       if bone and bone>0 then
        pcall(AttachEntityToEntity,obj,ped,bone,0.0,-.25,.04,0.0,90.0,0.0,false,false,false,false,2,true,false,false)
       else DeleteEntity(obj);bag=nil end
      end
     end
     SetModelAsNoLongerNeeded(model)
    end
   end
   Wait(250)
  else Wait(500)end
 end
end)
CreateThread(function()
 while true do
  if operation then
   if IsControlJustPressed(0,0x156F7119) and not IsNuiFocused() then TriggerServerEvent(E..'underworldAction','cancel',operation.id,false)end
   Wait(0)
  else Wait(250)end
 end
end)
AddEventHandler('onClientResourceStop',function(n)if n==GetCurrentResourceName()then clearOperation()end end)
RegisterNUICallback('mark',function(d,cb)
 if not opened or type(d)~='table' or type(d.x)~='number' or type(d.y)~='number' or type(d.z)~='number' or math.abs(d.x)>10000 or math.abs(d.y)>10000 or math.abs(d.z)>2000 then cb({ok=false});return end
 local p={x=d.x,y=d.y,z=d.z,reach=10}
 local name=type(d.name)=='string' and d.name:sub(1,100) or 'Underworld contact'
 local t=type(d.id)=='string' and C.underworld.rail[d.id] or nil
 if t then p={x=t.x,y=t.y,z=t.z,reach=t.reach};name=t.name end
 local ok=setRoute(p,name,true)
 navigation={point=p,name=name,site=t and d.id or nil,expires=GetGameTimer()+900000}
 close();SendNUIMessage({type='track',name=name,freight=t~=nil})
 if not ok then notice('GPS unavailable. The destination marker and distance will still be displayed.')end
 cb({ok=true,routed=ok})
end)
RegisterNUICallback('openSheriff',function(_,cb)
 if not opened then cb({ok=false});return end
 close();TriggerEvent('frontier_sheriff:openInvestigations');cb({ok=true})
end)
RegisterCommand('reportworkshop',function()
 if LocalPlayer.state.IsInSession then TriggerServerEvent(E..'reportWorkshop')end
end,false)
RegisterCommand('underworldready',function()
 if operation and (operation.phase=='lobby' and operation.leader or operation.phase=='escape') and not IsNuiFocused() then
  TriggerServerEvent(E..'underworldAction','step',operation.id,false)
 end
end,false)
RegisterCommand('underworlduntrack',function()
 if not operation then navigation=nil;clearRoute();SendNUIMessage({type='trackEnd'})end
end,false)
-- The marker is a world-space cylinder, not merely a map pin.
CreateThread(function()
 local nextHud=0
 while true do
  local active=operation or navigation
  if active and LocalPlayer.state.IsInSession then
   if navigation and GetGameTimer()>navigation.expires then navigation=nil;clearRoute();SendNUIMessage({type='trackEnd'});Wait(200)
   else
    local q=active.point;local metres=distance(q)
    if navigation and GetGameTimer()>=nextHud then nextHud=GetGameTimer()+300;SendNUIMessage({type='trackDistance',distance=math.floor(metres),near=metres<=q.reach})end
    if metres<65 and (not operation or operation.phase~='work') then
     pcall(Citizen.InvokeNative,0x2A32FAA57B937173,joaat('MARKER_TYPE_CYLINDER'),q.x+0.0,q.y+0.0,q.z-.8,0.0,0.0,0.0,0.0,0.0,0.0,2.4,2.4,1.3,209,171,94,160,false,false,2,false,nil,nil,false)
     Wait(0)
    else Wait(200)end
   end
  else
   if navigation then navigation=nil;clearRoute();SendNUIMessage({type='trackEnd'})end
   Wait(350)
  end
 end
end)

local function removeScene()
 if scenePed and DoesEntityExist(scenePed)then DeleteEntity(scenePed)end
 if sceneProp and DoesEntityExist(sceneProp)then DeleteEntity(sceneProp)end
 sceneId,scenePed,sceneProp,scenePoint=nil,nil,nil,nil
end
local function campFloor(q)
 local deadline=GetGameTimer()+2500
 repeat
  RequestCollisionAtCoord(q.x,q.y,q.z)
  -- A high probe can see the terrain even when the provisional anchor is underground or airborne.
  local ok,found,z=pcall(GetGroundZFor_3dCoord,q.x+0.0,q.y+0.0,q.z+C.campGroundTolerance,false)
  if ok and (found==true or found==1) and type(z)=='number' and math.abs(z-q.z)<C.campGroundTolerance then return z end
  Wait(100)
 until GetGameTimer()>=deadline
end
local function loadModel(model)
 local hash=joaat(model);RequestModel(hash,false);local deadline=GetGameTimer()+2000
 while not HasModelLoaded(hash) and GetGameTimer()<deadline do Wait(30)end
 if HasModelLoaded(hash) then return hash end
end
CreateThread(function()
 while true do
  local p=GetEntityCoords(PlayerPedId());local best,dist,kind
  if LocalPlayer.state.IsInSession then
   for _,spec in ipairs({{kind='camp',pool=C.underworld.camps},{kind='rail',pool=C.underworld.rail}})do
    for id,q in pairs(spec.pool)do
     local dz=spec.kind=='camp' and 0 or (p.z-q.z)^2
     local d=(p.x-q.x)^2+(p.y-q.y)^2+dz
     if d<1600 and (not dist or d<dist) then best,dist,kind={id=id,q=q},d,spec.kind end
    end
   end
  end
  if not best or sceneId~=best.id then removeScene()end
  if best and not sceneId and (not sceneRetry or GetGameTimer()>=sceneRetry) then
   sceneRetry=GetGameTimer()+10000
   local q=best.q
   if kind=='camp' then
    local floor=campFloor(q)
    local h=floor and loadModel('A_M_M_VALTOWNFOLK_01')
    if h then
     local ok,ped=pcall(CreatePed,h,q.x,q.y,floor,0.0,false,false,false,false)
     if ok and ped and DoesEntityExist(ped)then
      sceneId,scenePed=best.id,ped
      pcall(SetEntityAsMissionEntity,ped,true,true);pcall(Citizen.InvokeNative,0x283978A15512B2FE,ped,true)
      SetEntityInvincible(ped,true);SetBlockingOfNonTemporaryEvents(ped,true)
      local grounded=exports.frontier_lib:GroundStaticPed(ped,q.x,q.y,floor)
      local actual=GetEntityCoords(ped)
      if not grounded or math.abs(actual.z-floor)>1.5 then removeScene()
      else scenePoint={x=actual.x,y=actual.y,z=actual.z};FreezeEntityPosition(ped,true)end
     end
     SetModelAsNoLongerNeeded(h)
    end
   else
    local h=loadModel('p_crate02x')
    if h then
     local ok,obj=pcall(CreateObject,h,q.x,q.y,q.z,false,false,false,false,false)
     if ok and obj and DoesEntityExist(obj) then
      sceneId,sceneProp=best.id,obj
      pcall(PlaceObjectOnGroundProperly,obj);SetEntityCollision(obj,false,false);FreezeEntityPosition(obj,true)
     end
     SetModelAsNoLongerNeeded(h)
    end
   end
  end
  Wait(1500)
 end
end)
AddEventHandler('onClientResourceStop',function(n)if n==GetCurrentResourceName()then removeScene()end end)
