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
