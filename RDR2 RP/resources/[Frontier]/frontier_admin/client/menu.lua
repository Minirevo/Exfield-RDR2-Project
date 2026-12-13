local E='frontier_admin:menu:'
local open,pending,seq=false,nil,0
local function close()
 open=false;pending=nil;SetNuiFocus(false,false);SendNUIMessage({type='close'})
end
local function request(mode)
 if pending then return end
 seq=seq%2147483646+1;pending=seq
 local id=seq;TriggerServerEvent(E..'request',id,mode)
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
RegisterNUICallback('refresh',function(d,cb)if open then request(type(d)=='table' and d.page=='performance' and 'performance' or nil)end;cb({ok=open})end)
RegisterNetEvent(E..'performance',function(id,data)
 if source~=65535 or not open or pending~=id then return end
 pending=nil;SendNUIMessage({type='performance',data=data})
end)
AddEventHandler('onResourceStop',function(name)if name==GetCurrentResourceName() and open then close() end end)

RegisterNUICallback('marketSpeed',function(d,cb)
 local rate=type(d)=='table' and d.rate
 if not open or (rate~=1 and rate~=10 and rate~=60) then cb({ok=false});return end
 TriggerServerEvent(E..'speed',rate);cb({ok=true})
end)
RegisterNetEvent(E..'speedResult',function(ok,message)
 if source~=65535 or not open then return end
 SendNUIMessage({type='speedResult',ok=ok==true,message=tostring(message)})
 SetTimeout(1200,function()if open then request() end end)
end)

RegisterNUICallback('testAction',function(d,cb)
 if not open or type(d)~='table' then cb({ok=false});return end
 if d.action=='marker' then
  local ok=FrontierAdminReadMarker()
  if ok then close() end
  cb({ok=ok});return
 end
 TriggerServerEvent(d.target and 'frontier_admin:test:targetAction' or 'frontier_admin:test:action',d.action,d)
 if d.action=='coords' and (not d.target or tonumber(d.target)==GetPlayerServerId(PlayerId()))then close()end
 cb({ok=true})
end)
RegisterNetEvent('frontier_admin:test:result',function(ok,msg)
 if source~=65535 then return end
 TriggerEvent('frontier_admin:client:notify',msg)
 if open then SendNUIMessage({type='testResult',ok=ok,message=msg});SetTimeout(1100,function()if open then request() end end) end
end)

if GetConvarInt('frontier_admin_f9',1)==1 and type(RegisterRawKeymap)=='function'then
 RegisterRawKeymap('frontier_admin_f9',nil,function()
  if GetResourceState('frontier_inventory')=='started' then local ok,key=pcall(function()return exports.frontier_inventory:OpenKey()end);if ok and key=='F9' then return end end
  if open then close()elseif not IsNuiFocused()then request()end
 end,0x78,true)
end
