local language=GetResourceKvpString('frontierLanguage')=='en' and 'en' or 'de'
exports('Language',function()return language end)
exports('SetLanguage',function(value)
 if GetInvokingResource()~='frontier_character' or (value~='de' and value~='en') then return false end
 language=value;SetResourceKvp('frontierLanguage',value)
 TriggerEvent('frontier_ui:languageChanged',value)
 return true
end)
