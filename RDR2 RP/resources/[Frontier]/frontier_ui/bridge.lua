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

-- Read-only client guidance. The journal owns progression and preferences.
RegisterNUICallback('frontierQuestGuide',function(_,cb)
 local ok,g=pcall(function()return exports.frontier_character:QuestMenuGuide()end)
 cb({ok=true,guide=ok and g or false})
end)
local guidance={frontier_character=true,frontier_bank=true,frontier_jobs=true,frontier_property=true,frontier_horses=true,frontier_business=true,frontier_logistics=true,frontier_trade=true,frontier_production=true,frontier_outlaw=true,frontier_inventory=true}
AddEventHandler('frontier_ui:questGuideChanged',function(g,overview)
 if not guidance[resource] then return end
 SendNUIMessage({type='frontierQuestGuide',guide=g or false,overview=overview or false})
end)
AddEventHandler('onClientResourceStop',function(name)
 if name=='frontier_character' then SendNUIMessage({type='frontierQuestGuide',guide=false,overview=false})end
end)
