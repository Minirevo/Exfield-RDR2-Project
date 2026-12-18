-- Only display boundaries are localized. Never use these helpers for IDs,
-- permission keys, event names, inventory quantities or transaction payloads.
function FrontierText(text)
 if type(text)~='string' or GetResourceState('frontier_ui')~='started' then return text end
 local ok,value=pcall(function()return exports.frontier_ui:Translate(text)end)
 return ok and type(value)=='string' and value or text
end

function FrontierChat(data)
 if type(data)=='table' and type(data.args)=='table' then
  local out={}
  for k,v in pairs(data) do out[k]=v end
  out.args={}
  for k,v in pairs(data.args) do out.args[k]=FrontierText(v) end
  data=out
 end
 TriggerEvent('chat:addMessage',data)
end

local blipLabels={}
function FrontierBlipName(blip,label)
 if type(label)=='string' then blipLabels[blip]=label end
 return SetBlipName(blip,FrontierText(label))
end
AddEventHandler('frontier_ui:languageChanged',function()
 for blip,label in pairs(blipLabels) do
  if DoesBlipExist(blip) then pcall(SetBlipName,blip,FrontierText(label)) else blipLabels[blip]=nil end
 end
end)

function FrontierVarString(flags,kind,value,...)
 if kind=='LITERAL_STRING' then value=FrontierText(value) end
 return CreateVarString(flags,kind,value,...)
end
