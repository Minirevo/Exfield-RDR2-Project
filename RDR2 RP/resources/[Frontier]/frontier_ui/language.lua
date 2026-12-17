local language=GetResourceKvpString('frontierLanguage')=='en' and 'en' or 'de'
exports('Language',function()return language end)
exports('SetLanguage',function(value)
 if GetInvokingResource()~='frontier_character' or (value~='de' and value~='en') then return false end
 language=value;SetResourceKvp('frontierLanguage',value)
 TriggerEvent('frontier_ui:languageChanged',value)
 return true
end)

RegisterCommand('frontieruireset',function()
 TriggerEvent('frontier_ui:forceClose')
 SetNuiFocus(false,false);SetNuiFocusKeepInput(false)
 print('[Frontier] Interface focus released. Reopen the relevant menu to check pending actions.')
end,false)
CreateThread(function()
 while true do
  Wait(1000)
  if LocalPlayer.state.IsInSession then
   Citizen.InvokeNative(0xA63FCAD3A6FEC6D2,PlayerId(),false) -- Eagle Eye
   Citizen.InvokeNative(0x95EE1DEE1DCD9070,PlayerId(),false) -- Dead Eye
  end
 end
end)
