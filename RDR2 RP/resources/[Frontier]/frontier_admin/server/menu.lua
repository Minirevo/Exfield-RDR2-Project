local E='frontier_admin:menu:'
local last={}
RegisterNetEvent(E..'request',function(id)
 local src=source
 if type(id)~='number' or id%1~=0 or id<1 or id>2147483646 then return end
 local now=GetGameTimer()
 if last[src] and now-last[src]<1000 then return end
 last[src]=now
 if not IsPlayerAceAllowed(src,FrontierAdminConfig.MenuAce) then TriggerClientEvent(E..'denied',src,id);return end
 local data
 if GetResourceState('frontier_market')=='started' then
  local called,ok,result=pcall(function()return exports.frontier_market:GetAdminOverview() end)
  if called and ok and type(result)=='table' then data=result end
 end
 if not IsPlayerAceAllowed(src,FrontierAdminConfig.MenuAce) then TriggerClientEvent(E..'denied',src,id);return end
 TriggerClientEvent(E..'data',src,id,data or {mode='observation',ready=false,marketIssue='Frontier Market is unavailable',ledgerIssue='Frontier Market is unavailable'})
end)
AddEventHandler('playerDropped',function()last[source]=nil end)
