local Core = Frontier.Core

MySQL.ready(function()
    while not Core.Ready do
        local ok = pcall(MySQL.query.await, [[
            SELECT i.id FROM frontier_character_identities i
            LEFT JOIN frontier_character_data d ON d.character_id = i.id LIMIT 0
        ]])
        if ok then
            Core.Ready = true
            Core.SyncOnline(Core.Provider)
        else
            FrontierLib.Log('ERROR', GetCurrentResourceName(), 'Character schema unavailable')
            Wait(FrontierConfig.SessionRetryMs)
        end
    end
end)

exports('GetPlayer', Frontier.GetPlayer)
exports('GetPlayers', Frontier.GetPlayers)
exports('IsPlayerLoaded', Frontier.IsPlayerLoaded)
exports('GetPlayerCharacterId', Frontier.GetPlayerCharacterId)
exports('GetCharacterData', Frontier.GetCharacterData)
exports('HasPermission', Frontier.HasPermission)
exports('GetStatus', Frontier.GetStatus)
exports('RegisterCallback', Frontier.RegisterCallback)
exports('TriggerCallback', Frontier.TriggerCallback)
exports('UpdateCharacterData', function(id, expectedVersion, patch)
    local caller = GetInvokingResource()
    if not caller or FrontierConfig.CharacterWriters[caller] ~= true then
        return false, 'forbidden'
    end
    return Frontier.UpdateCharacterData(id, expectedVersion, patch)
end)

-- End-to-end driver probe, independent of any gameplay table or transaction.
local probing=false
RegisterCommand('frontierdbprobe',function(src,args)
 if src~=0 or probing then return end
 local n=math.max(1,math.min(10,tonumber(args[1]) or 5));probing=true
 CreateThread(function()
  for i=1,n do
   local start=GetGameTimer()
   local ok,v=pcall(MySQL.scalar.await,'SELECT 1')
   print(('[frontierdbprobe] %d/%d SELECT 1: %d ms (%s)'):format(i,n,GetGameTimer()-start,ok and tostring(v) or 'error'))
   Wait(1000)
  end
  probing=false
 end)
end,false)
