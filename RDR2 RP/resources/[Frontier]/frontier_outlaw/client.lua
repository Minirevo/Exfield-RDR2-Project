local C=OutlawConfig
local E='frontier_outlaw:'
local opened,ticket=false,nil
local raid,requested=nil,-10000
local fear=nil
local fearSignature=''
local function setFear(value)
 fear=value
 local sig=value and value.stage or ''
 -- Bank clerks may now comply with the validated major raid interaction.
 local target=value and C.targets[value.town];local signature=(value and value.town or '')..':'..sig
 if signature~=fearSignature then fearSignature=signature;SendNUIMessage({type='fearStage',stage=sig,kind=target and target.kind or 'general'})end
end
local function close()
 if ticket then TriggerServerEvent(E..'close',ticket)end
 opened=false;ticket=nil;SetNuiFocus(false,false);SetNuiFocusKeepInput(false);SendNUIMessage({type='close'})
end
local function open()if not raid and not opened and not IsNuiFocused() and LocalPlayer.state.IsInSession then TriggerServerEvent(E..'open')end end
RegisterCommand('outlaw',open,false)
AddEventHandler('frontier_interaction:outlawContact',open)
RegisterNetEvent(E..'view',function(data)
 if source~=65535 then return end
 if raid then TriggerServerEvent(E..'close',data.ticket);return end
 if not opened and IsNuiFocused() then TriggerServerEvent(E..'close',data.ticket);return end
 opened=true;ticket=data.ticket;SetNuiFocus(true,true);SendNUIMessage({type='view',data=data})
end)
RegisterNetEvent(E..'notice',function(msg)
 if source~=65535 then return end
 if opened then SendNUIMessage({type='notice',message=msg})elseif GetResourceState('frontier_hud')=='started' then TriggerEvent('frontier_hud:notify','Underworld',tostring(msg)) else TriggerEvent('chat:addMessage',{args={'Underworld',tostring(msg)}})end
end)
RegisterNetEvent(E..'close',function()if source==65535 then close()end end)
RegisterNUICallback('close',function(_,cb)close();cb({ok=true})end)
RegisterNUICallback('action',function(d,cb)
 if not opened or not ticket or type(d)~='table' then cb({ok=false});return end
 TriggerServerEvent(E..'action',ticket,d);cb({ok=true})
end)
AddEventHandler('frontier_interaction:outlawRaid',function(d)
 if raid or opened or IsNuiFocused() or not LocalPlayer.state.IsInSession or GetGameTimer()-requested<1500 then return end
 if type(d)~='table' or not C.targets[d.town] or not C.targets[d.town].robbery or not fear or fear.town~=d.town or fear.stage~='complying' then return end
 requested=GetGameTimer();TriggerServerEvent(E..'startRaid',d.town,d.major==true)
end)
RegisterNetEvent(E..'fear',function(d)
 if source~=65535 or type(d)~='table' then return end
 if not raid and not opened and not IsNuiFocused() then setFear(d.fear>0 and d or nil)end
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
  if not raid and not opened and not IsNuiFocused() and LocalPlayer.state.IsInSession then
   for id,t in pairs(C.targets)do
    local live=GlobalState.frontierOutlawRaids or {}
    if t.robbery and not live[id] and fear and fear.town==id and fear.stage=='complying' and (p.x-t.x)^2+(p.y-t.y)^2+(p.z-t.z)^2<=t.reach^2 then
     if t.kind~='bank' then list[#list+1]={id='raid_1_minor_'..id,priority=1,x=t.x,y=t.y,z=t.z,range=t.reach,label='Demand money',detail='Shopkeeper is complying',icon='object',event='frontier_interaction:outlawRaid',data={town=id,major=false}}end
     list[#list+1]={id='raid_2_major_'..id,priority=-1,x=t.x,y=t.y,z=t.z,range=t.reach,label=t.kind=='bank' and 'Rob bank' or 'Demand larger payout',detail='Established gang · sheriff required',icon='object',event='frontier_interaction:outlawRaid',data={town=id,major=true}}
    end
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
  if raid or opened or IsNuiFocused() or not LocalPlayer.state.IsInSession then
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
