-- Imported after the host client. Client-only navigation; no authority or data.
local resource=GetCurrentResourceName()
local activeToken
AddEventHandler('frontier_ui:handoff',function(target,token,closeRoute)
 if target~=resource or type(token)~='number' then return end
 activeToken=token
 SendNUIMessage({type='frontierLedgerHandoff',token=token,closeRoute=closeRoute})
end)
AddEventHandler('frontier_ui:cancelHandoff',function(token)
 if activeToken==token then activeToken=nil;SendNUIMessage({type='frontierLedgerCancel',token=token}) end
end)
RegisterNUICallback('frontierLedgerReturn',function(d,cb)
 if type(d)~='table' or d.token~=activeToken then cb({ok=false});return end
 local token=activeToken;activeToken=nil
 SendNUIMessage({type='frontierLedgerCancel',token=token})
 TriggerEvent('frontier_character:return',resource,token)
 cb({ok=true})
end)

RegisterNUICallback('frontierLedgerDismiss',function(d,cb)
 if type(d)=='table' and d.token==activeToken then local t=activeToken;activeToken=nil;TriggerEvent('frontier_character:dismiss',resource,t)end
 cb({ok=true})
end)

-- Device-local, shared language; no server or character data is modified.
RegisterNUICallback('frontierLanguage',function(d,cb)
 if type(d)=='table' and d.language~=nil then
  if resource~='frontier_character' or not exports.frontier_ui:SetLanguage(d.language) then cb({ok=false});return end
 end
 cb({ok=true,language=exports.frontier_ui:Language()})
end)
AddEventHandler('frontier_ui:languageChanged',function(value)
 if value=='de' or value=='en' then SendNUIMessage({type='frontierLanguage',language=value})end
end)

-- Manual recovery for a stuck NUI. No server-side transaction is cancelled.
AddEventHandler('frontier_ui:forceClose',function()
 activeToken=nil;SendNUIMessage({type='frontierEmergencyClose'})
end)
