local E='frontier_admin:menu:'
local last={}
RegisterNetEvent(E..'request',function(id,mode)
 local src=source
 if type(id)~='number' or id%1~=0 or id<1 or id>2147483646 then return end
 local now=GetGameTimer()
 if last[src] and now-last[src]<1000 then return end
 last[src]=now
 if not IsPlayerAceAllowed(src,FrontierAdminConfig.MenuAce) then TriggerClientEvent(E..'denied',src,id);return end
 if mode=='performance'then
  local ok,data=pcall(function()return exports.frontier_lib:PerformanceSnapshot()end)
  if IsPlayerAceAllowed(src,FrontierAdminConfig.MenuAce)then TriggerClientEvent(E..'performance',src,id,ok and data or false)end
  return
 end
 local data
 if GetResourceState('frontier_market')=='started' then
  local called,ok,result=pcall(function()return exports.frontier_market:GetAdminOverview() end)
  if called and ok and type(result)=='table' then data=result end
 end
 if not IsPlayerAceAllowed(src,FrontierAdminConfig.MenuAce) then TriggerClientEvent(E..'denied',src,id);return end
 data=data or {mode='observation',ready=false,marketIssue='Frontier Market is unavailable',ledgerIssue='Frontier Market is unavailable'}
 data.testing=FrontierAdminTesting.overview(src)
 if not IsPlayerAceAllowed(src,FrontierAdminConfig.MenuAce) then TriggerClientEvent(E..'denied',src,id);return end
 TriggerClientEvent(E..'data',src,id,data)
end)
AddEventHandler('playerDropped',function()last[source]=nil end)

-- Global server-side clock control, separate from data requests.
local lastSpeed={}
RegisterNetEvent(E..'speed',function(rate)
 local src=source
 if not IsPlayerAceAllowed(src,FrontierAdminConfig.MenuAce) then return end
 if rate~=1 and rate~=10 and rate~=60 then return end
 local now=GetGameTimer()
 if lastSpeed[src] and now-lastSpeed[src]<1500 then return end
 lastSpeed[src]=now
 if GetResourceState('frontier_market')~='started' then
  TriggerClientEvent(E..'speedResult',src,false,'Market unavailable');return
 end
 local called,ok,msg=pcall(function()return exports.frontier_market:SetTestSpeed(rate) end)
 if not IsPlayerAceAllowed(src,FrontierAdminConfig.MenuAce) then return end
 if called and ok then
  print(('[frontier_admin] %s set market speed to %sx'):format(GetPlayerName(src) or tostring(src),rate))
 end
 TriggerClientEvent(E..'speedResult',src,called and ok==true,called and (msg or ('Market speed: '..rate..'x')) or 'Clock request failed')
end)
AddEventHandler('playerDropped',function()lastSpeed[source]=nil end)
