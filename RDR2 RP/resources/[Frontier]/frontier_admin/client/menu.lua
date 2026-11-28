local E='frontier_admin:menu:'
local open,pending,seq=false,nil,0
local function close()
 open=false;pending=nil;SetNuiFocus(false,false);SendNUIMessage({type='close'})
end
local function request()
 if pending then return end
 seq=seq%2147483646+1;pending=seq
 local id=seq;TriggerServerEvent(E..'request',id)
 SetTimeout(6000,function()
  if pending~=id then return end
  pending=nil
  if open then SendNUIMessage({type='issue',message='Request timed out. Refresh to retry.'})
  else TriggerEvent('frontier_admin:client:notify','Admin menu request timed out.') end
 end)
end
RegisterCommand(FrontierAdminConfig.MenuCommand,function()
 if open then close();return end
 if IsNuiFocused() then return end
 request()
end,false)
RegisterNetEvent(E..'data',function(id,data)
 if source~=65535 or id~=pending or type(data)~='table' then return end
 pending=nil
 if not open then
  if IsNuiFocused() then return end
  open=true;SetNuiFocus(true,true)
 end
 SendNUIMessage({type='overview',data=data})
end)
RegisterNetEvent(E..'denied',function(id)
 if source~=65535 or id~=pending then return end
 if open then close() else pending=nil end
 TriggerEvent('frontier_admin:client:notify','You do not have permission to access the admin menu.')
end)
RegisterNUICallback('close',function(_,cb)if open then close() end;cb({ok=true})end)
RegisterNUICallback('refresh',function(_,cb)if open then request() end;cb({ok=open})end)
AddEventHandler('onResourceStop',function(name)if name==GetCurrentResourceName() and open then close() end end)
