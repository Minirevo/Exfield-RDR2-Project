
local C,R=FrontierAdminConfig,FrontierAdminTestRules
local E='frontier_admin:test:'
local god,busy,last={},{},{}
local godGrant={}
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
 local grant=godGrant[src];local authorized=grant and ace(grant.src,C.TestAce) and GetPlayerIdentifierByType(grant.src,'license')==grant.license or not grant and ace(src,C.TestAce)
 return g~=nil and authorized and id~=nil and g==id and character(src)==id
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
 godGrant[src]=nil;god[src]=want and id or nil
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
 v.self=src;v.players={}
 for _,id in ipairs(GetPlayers())do local target=tonumber(id);local who=target and character(target);if who then v.players[#v.players+1]={id=target,character=who,name=GetPlayerName(target) or tostring(target),god=isGod(target,who)==true}end end
 table.sort(v.players,function(a,b)return a.id<b.id end)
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
 if god[src] then god[src]=nil;godGrant[src]=nil;TriggerClientEvent(E..'god',src,false) end
end
AddEventHandler('frontier:playerUnloaded',function(p)if type(p)=='table' then clear(p.source) end end)
AddEventHandler('playerDropped',function()god[source]=nil;godGrant[source]=nil;busy[source]=nil;last[source]=nil end)
CreateThread(function()
 while true do
  for src,id in pairs(god) do
   if isGod(src,id) then TriggerClientEvent(E..'god',src,true) else clear(src) end
  end
  Wait(3000)
 end
end)

RegisterNetEvent(E..'targetAction',function(action,d)
 local src=source
 if not ace(src,C.TestAce) or type(d)~='table' or type(action)~='string' or busy[src] then return end
 local now=GetGameTimer();if last[src] and now-last[src]<500 then return end;last[src]=now
 local t=tonumber(d.target);local expected=d.character
 if not t or t%1~=0 or type(expected)~='string' or character(t)~=expected then return result(src,false,'Selected character changed')end
 local identity=GetPlayerIdentifierByType(src,'license');if not identity then return end
 busy[src]=identity
 local ran,ok,msg=pcall(function()
  if action=='money' then
   local amount=R.money(d.amount,C.MaxMoneyMinor);if not amount then return false,'Invalid amount' end
   return exports.frontier_economy:AdminPlayerMoney(src,t,expected,d.kind,d.account,amount)
  elseif action=='item' then
   local n=R.item(d.item,d.quantity,C.MaxItemQuantity);if not n then return false,'Invalid item or amount' end
   return exports.frontier_inventory:AdminPlayerItem(src,t,expected,d.item,n,d.remove~=true)
  elseif action=='god' then
   if type(d.enabled)~='boolean' then return false,'Invalid god mode state' end
   god[t]=d.enabled and expected or nil;godGrant[t]=d.enabled and {src=src,license=identity} or nil
   TriggerClientEvent(E..'god',t,d.enabled);return true,'God mode updated'
  elseif action=='coords' or action=='goto' or action=='bring' then
   if not ace(src,C.TeleportAce)then return false,'Teleport permission required' end
   local p,dest
   if action=='coords' then p=R.coords(d.x,d.y,d.z,C.CoordinateLimits,false);dest=t
   else
    if GetPlayerRoutingBucket(src)~=GetPlayerRoutingBucket(t)then return false,'Players must be in the same instance' end
    dest=action=='goto' and src or t;local anchor=action=='goto' and t or src
    local ped=GetPlayerPed(anchor);if ped==0 then return false,'Player entity unavailable' end
    local v=GetEntityCoords(ped);p=R.coords(v.x,v.y,v.z,C.CoordinateLimits,false)
   end
   if not p then return false,'Invalid coordinates' end
   TriggerClientEvent('frontier_admin:client:teleport',dest,p.x,p.y,p.z);return true,'Teleport authorised'
  elseif action=='license' then return exports.frontier_business:AdminLicense(src,t,expected,d.category,d.enabled,d.company)
  elseif action=='medical' then return exports.frontier_medical:AdminMedicalAction(src,t,expected,d.mode,d.region,d.kind,d.raw)
  elseif action=='law' then return exports.frontier_sheriff:AdminLawAction(src,t,expected,d.mode,d)
  end
  return false,'Unknown action'
 end)
 if busy[src]==identity then busy[src]=nil end
 local params={};for _,k in ipairs({'kind','account','amount','item','quantity','remove','category','company','enabled','mode','region','raw','department','rank','level','x','y','z'})do local v=d[k];if type(v)=='string' then params[k]=v:sub(1,80)elseif type(v)=='number' or type(v)=='boolean' then params[k]=v end end
 print('[frontier_admin] parameters '..json.encode(params))
 print(('[frontier_admin] actor=%s target=%s character=%s action=%s mode=%s success=%s details=%s'):format(src,t,expected,action,tostring(d.mode or d.kind),tostring(ran and ok==true),tostring(ran and (type(msg)=='table' and msg.operationId or msg) or ok)))
 if GetPlayerIdentifierByType(src,'license')==identity then result(src,ran and ok==true,ran and (type(msg)=='table' and ('Completed · receipt '..tostring(msg.operationId or msg.id)) or msg) or 'Resource failure; check console')end
end)
