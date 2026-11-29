
local C,R=FrontierAdminConfig,FrontierAdminTestRules
local E='frontier_admin:test:'
local god,busy,last={},{},{}
local function ace(src,p)return type(src)=='number' and src>0 and IsPlayerAceAllowed(src,p) end
local function character(src)
 if GetResourceState('frontier_core')=='started' then return exports.frontier_core:GetPlayerCharacterId(src) end
end
local function result(src,ok,message)
 TriggerClientEvent(E..'result',src,ok==true,tostring(message))
 print(('[frontier_admin/test] %s %s: %s'):format(src,ok and 'OK' or 'DENIED',tostring(message)))
end
local function isGod(src,id)
 local g=god[src]
 return g~=nil and ace(src,C.TestAce) and id~=nil and g==id and character(src)==id
end
exports('IsTestImmortal',function(src,id)
 if GetInvokingResource()~='frontier_medical' then return false end
 return isGod(src,id)
end)
local function setGod(src,want)
 if not ace(src,C.TestAce) then return result(src,false,'Missing '..C.TestAce) end
 local id=character(src)
 if not id then return result(src,false,'Character not loaded') end
 if want==nil then want=not isGod(src,id) end
 god[src]=want and id or nil
 TriggerClientEvent(E..'god',src,want==true)
 result(src,true,want and 'God mode enabled (existing injuries preserved)' or 'God mode disabled')
end
RegisterCommand(C.GodCommand,function(src,args)
 if src==0 then return end
 local a=args[1]
 if a and a~='on' and a~='off' then return result(src,false,'Usage: /'..C.GodCommand..' [on|off]') end
 local want;if a then want=a=='on' end
 setGod(src,want)
end,false)
RegisterCommand(C.MarkerCommand,function(src)
 if not ace(src,C.TeleportAce) then return result(src,false,'Teleport permission required') end
 TriggerClientEvent(E..'readMarker',src)
end,false)
FrontierAdminTesting={}
function FrontierAdminTesting.overview(src)
 local v={allowed=ace(src,C.TestAce),teleport=ace(src,C.TeleportAce),god=isGod(src,character(src))}
 if not v.allowed then return v end
 if GetResourceState('frontier_economy')=='started' then
  local ran,ok,a=pcall(function()return exports.frontier_economy:AdminSelfBalances(src) end)
  if ran and ok then v.balances=a end
 end
 if GetResourceState('frontier_inventory')=='started' then
  local ran,ok,items=pcall(function()return exports.frontier_inventory:AdminSelfItemCatalog(src) end)
  if ran and ok then v.items=items end
 end
 return v
end
RegisterNetEvent(E..'action',function(action,d)
 local src=source
 if type(action)~='string' or type(d)~='table' or busy[src] then return end
 local now=GetGameTimer();if last[src] and now-last[src]<500 then return end;last[src]=now
 if action=='coords' or action=='marker' then
  if not ace(src,C.TeleportAce) then return result(src,false,'Teleport permission required') end
  local p=R.coords(d.x,d.y,d.z,C.CoordinateLimits,action=='marker')
  if not p then return result(src,false,'Invalid coordinates') end
  if action=='marker' then TriggerClientEvent(E..'teleportMarker',src,p.x,p.y)
  else TriggerClientEvent('frontier_admin:client:teleport',src,p.x,p.y,p.z) end
  return result(src,true,'Teleport authorised')
 end
 if not ace(src,C.TestAce) then return result(src,false,'Missing '..C.TestAce) end
 if action=='god' then if type(d.enabled)=='boolean' then setGod(src,d.enabled) end;return end
 local id=character(src);if not id then return result(src,false,'Character not loaded') end
 local identity=GetPlayerIdentifierByType(src,'license')
 if not identity then return result(src,false,'Identity unavailable') end
 busy[src]=identity
 local ran,ok,value=pcall(function()
  if action=='money' then
   local amount=R.money(d.amount,C.MaxMoneyMinor)
   if not amount or (d.kind~='credit' and d.kind~='debit') or (d.account~='cash' and d.account~='bank') then return false,'Invalid dollar amount or account' end
   return exports.frontier_economy:AdminSelfMoney(src,d.kind,d.account,amount)
  elseif action=='item' then
   local n=R.item(d.item,d.quantity,C.MaxItemQuantity)
   if not n then return false,'Invalid item ID or quantity' end
   return exports.frontier_inventory:AdminSelfItem(src,d.item,n)
  end
  return false,'Unknown action'
 end)
 if busy[src]==identity then busy[src]=nil end
 if GetPlayerIdentifierByType(src,'license')~=identity or character(src)~=id then return end
 if not ran then return result(src,false,'Resource unavailable; check server console') end
 local message=ok and (action=='money' and ('Money adjustment recorded · receipt '..tostring(value.operationId)) or ('Item granted · receipt '..tostring(value))) or tostring(value)
 result(src,ok,message)
end)
local function clear(src)
 if god[src] then god[src]=nil;TriggerClientEvent(E..'god',src,false) end
end
AddEventHandler('frontier:playerUnloaded',function(p)if type(p)=='table' then clear(p.source) end end)
AddEventHandler('playerDropped',function()god[source]=nil;busy[source]=nil;last[source]=nil end)
CreateThread(function()
 while true do
  for src,id in pairs(god) do
   if isGod(src,id) then TriggerClientEvent(E..'god',src,true) else clear(src) end
  end
  Wait(3000)
 end
end)
