local language=GetResourceKvpString('frontierLanguage')=='en' and 'en' or 'de'
exports('Language',function()return language end)
-- Same catalogue as the browser UI; only native display text is translated here.
local reverse,folded={},{}
for en,de in pairs(FrontierLocaleDictionary or {}) do
 if en~=de and not reverse[de] then reverse[de]=en end
 folded[en:lower()]=folded[en:lower()] or de
end
local function translate(value,depth)
 if type(value)~='string' or (depth or 0)>3 then return value end
 local lead,key,tail=value:match('^(%s*)(.-)(%s*)$')
 if not key or key=='' then return value end
 local dict=FrontierLocaleDictionary or {}
 local exact
 if language=='de' then exact=dict[key] or folded[key:lower()] else exact=dict[key] and key or reverse[key] end
 if exact then return lead..exact..tail end
 -- Compound generated labels, e.g. "Valentine · Wholesale".
 for _,sep in ipairs({' · ',' — ',' | ',' / '})do
  local i,j=key:find(sep,1,true)
  if i then
   local left,right=key:sub(1,i-1),key:sub(j+1)
   local a,b=translate(left,(depth or 0)+1),translate(right,(depth or 0)+1)
   if a~=left or b~=right then return lead..a..sep..b..tail end
  end
 end
 local first,rest=key:match('^([^:]+:)%s+(.+)$')
 if first then
  local x=translate(first,(depth or 0)+1)
  if x~=first then return lead..x..' '..translate(rest,(depth or 0)+1)..tail end
 end
 local n,unit=key:match('^(%d+)%s+(.+)$')
 if n then
  local x=translate(unit,(depth or 0)+1)
  if x~=unit then return lead..n..' '..x..tail end
 end
 return value
end
exports('Translate',translate)

RegisterNetEvent('frontier_ui:serverChat',function(data)
 if source~=65535 or type(data)~='table' then return end
 if type(data.args)=='table' then
  local args={}
  for k,v in pairs(data.args)do args[k]=translate(v)end
  data.args=args
 end
 TriggerEvent('chat:addMessage',data)
end)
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
