local C=OutlawConfig
local E='frontier_outlaw:'
local opened,ticket=false,nil
local raid,requested=nil,-10000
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
 if type(d)~='table' or not C.towns[d.town] then return end
 requested=GetGameTimer();TriggerServerEvent(E..'startRaid',d.town,d.major==true)
end)
RegisterNetEvent(E..'raidStart',function(d)
 if source~=65535 or type(d)~='table' then return end
 if opened then close()end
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
   for id,t in pairs(C.towns)do
    local live=GlobalState.frontierOutlawRaids or {}
    local aiming=type(IsPlayerFreeAiming)=='function' and IsPlayerFreeAiming(PlayerId())
    if not live[id] and (p.x-t.x)^2+(p.y-t.y)^2+(p.z-t.z)^2<=C.reach^2 then
     list[#list+1]={id='raid_1_minor_'..id,priority=aiming and 1 or -1,x=t.x,y=t.y,z=t.z,range=C.reach,label='Rob store',detail='Minor raid · no menu',icon='object',event='frontier_interaction:outlawRaid',data={town=id,major=false}}
     list[#list+1]={id='raid_2_major_'..id,priority=aiming and 0 or -2,x=t.x,y=t.y,z=t.z,range=C.reach,label='Major store raid',detail='Established gang · sheriff required',icon='object',event='frontier_interaction:outlawRaid',data={town=id,major=true}}
    end
    local c=t.contact;if (p.x-c.x)^2+(p.y-c.y)^2+(p.z-c.z)^2<=C.reach^2 then
    list[#list+1]={id=id,x=c.x,y=c.y,z=c.z,range=C.reach,label='Underworld contact',detail=t.name..' · black market',icon='person',event='frontier_interaction:outlawContact'}
   end end
  elseif opened and not LocalPlayer.state.IsInSession then close()end
  exports.frontier_interaction:Publish(list);Wait(300)
 end
end)
AddEventHandler('onClientResourceStop',function(n)if n==GetCurrentResourceName()then close()end end)
