-- Use Frontier's device-local language, without changing character data.
function FrontierCharacterLanguage()
 local ok,value=pcall(function()return exports.frontier_ui:Language()end)
 return Translation.Langs[ok and value=='en' and 'English' or 'German'] or Translation.Langs[Lang]
end
AddEventHandler('frontier_ui:languageChanged',function()
 T=FrontierCharacterLanguage()
end)
