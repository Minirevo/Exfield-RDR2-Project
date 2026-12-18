-- Deliver known Frontier chat notifications to the recipient's selected locale.
-- Preserve the existing chat payload and fall back if Frontier UI is stopped.
function FrontierChatTo(target,data)
 if GetResourceState('frontier_ui')=='started' then
  TriggerClientEvent('frontier_ui:serverChat',target,data)
 else
  TriggerClientEvent('chat:addMessage',target,data)
 end
end
