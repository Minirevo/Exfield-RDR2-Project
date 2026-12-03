local C=OutlawConfig
local E='frontier_outlaw:'
local opened,ticket=false,nil
local function close()
 if ticket then TriggerServerEvent(E..'close',ticket)end
 opened=false;ticket=nil;SetNuiFocus(false,false);SetNuiFocusKeepInput(false);SendNUIMessage({type='close'})
end
local function open()if not opened and not IsNuiFocused() and LocalPlayer.state.IsInSession then TriggerServerEvent(E..'open')end end
RegisterCommand('outlaw',open,false)
AddEventHandler('frontier_interaction:outlawContact',open)
RegisterNetEvent(E..'view',function(data)
 if source~=65535 then return end
 if not opened and IsNuiFocused() then TriggerServerEvent(E..'close',data.ticket);return end
 opened=true;ticket=data.ticket;SetNuiFocus(true,true);SendNUIMessage({type='view',data=data})
end)
RegisterNetEvent(E..'notice',function(msg)
 if source~=65535 then return end
 if opened then SendNUIMessage({type='notice',message=msg})else TriggerEvent('chat:addMessage',{args={'Underworld',tostring(msg)}})end
end)
RegisterNetEvent(E..'close',function()if source==65535 then close()end end)
RegisterNUICallback('close',function(_,cb)close();cb({ok=true})end)
RegisterNUICallback('action',function(d,cb)
 if not opened or not ticket or type(d)~='table' then cb({ok=false});return end
 TriggerServerEvent(E..'action',ticket,d);cb({ok=true})
end)
CreateThread(function()
 while true do
  local list={};local p=GetEntityCoords(PlayerPedId())
  if not opened and not IsNuiFocused() and LocalPlayer.state.IsInSession then
   for id,t in pairs(C.towns)do local c=t.contact;if (p.x-c.x)^2+(p.y-c.y)^2+(p.z-c.z)^2<=C.reach^2 then
    list[#list+1]={id=id,x=c.x,y=c.y,z=c.z,range=C.reach,label='Underworld contact',detail=t.name..' · black market',icon='person',event='frontier_interaction:outlawContact'}
   end end
  elseif opened and not LocalPlayer.state.IsInSession then close()end
  exports.frontier_interaction:Publish(list);Wait(300)
 end
end)
AddEventHandler('onClientResourceStop',function(n)if n==GetCurrentResourceName()then close()end end)
