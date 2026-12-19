-- Invoke the actual server lease and inventory receipt handlers.
local root='resources/[Frontier]/frontier_needs/'
dofile(root..'config.lua');dofile(root..'model.lua')
local reg,net,handlers,events={},{},{},{}
local players={{source=1},{source=2},{source=3},{source=4}}
local positions={[1]={x=0,y=0,z=0},[2]={x=10,y=0,z=0},[3]={x=100,y=0,z=0},[4]={x=1,y=0,z=0}}
local now,caller=1000,'frontier_inventory'
exports=setmetatable({frontier_core={GetPlayerCharacterId=function(_,s)return 'c'..s end,GetPlayers=function()return players end}},
 {__call=function(_,name,fn)reg[name]=fn end})
function GetInvokingResource()return caller end
function GetResourceState()return 'stopped'end
function GetPlayerPed(s)return s end
function DoesEntityExist()return true end
function GetEntityCoords(p)return positions[p]end
function GetPlayerRoutingBucket(s)return s==4 and 1 or 0 end
function RegisterNetEvent(e,fn)net[e]=fn end
function AddEventHandler(e,fn)handlers[e]=fn end
function TriggerClientEvent(e,s,...)events[#events+1]={e,s,...}end
function TriggerEvent(e,...)if handlers[e]then handlers[e](...)end end
function GetGameTimer()return now end
function RegisterCommand()end
function CreateThread()end
dofile(root..'server.lua')
local function sent(e,src,...)source=src;net[e](...);source=nil end
local function count(name)local n=0;for _,e in ipairs(events)do if e[1]==name then n=n+1 end end;return n end
local begin='frontier_needs:consumptionVisual';local visual='frontier_needs:observedConsumption';local ended='frontier_needs:observedConsumptionEnd'
sent(begin,1,'begin',1);assert(count(visual)==0)
assert(reg.QueueConsumption(1,'c1','water','k','player:c1','fp'))
handlers['frontier:inventoryItemUsed'](1,'c1','water','k')
local e=events[#events];assert(e[1]=='frontier_needs:consumed' and e[2]==1 and e[3]=='water')
local token=e[4];assert(type(token)=='number')
sent(begin,2,'begin',token);assert(count(visual)==0)
sent(begin,1,'begin',token+1);assert(count(visual)==0)
sent(begin,1,'begin',token);assert(count(visual)==1)
e=events[#events];assert(e[1]==visual and e[2]==2 and e[3]==1 and e[4]=='water' and e[5]==token)
sent(begin,1,'begin',token);assert(count(visual)==1,'begin replay')
sent(begin,1,'end',token);assert(count(ended)==1 and events[#events][2]==2)
sent(begin,1,'begin',token);assert(count(visual)==1,'expired lease replay')
handlers['frontier:inventoryItemUsed'](1,'c1','water','k');assert(count('frontier_needs:consumed')==1,'receipt replay')
now=5000
assert(reg.QueueConsumption(1,'c1','water','k2','player:c1','fp2'))
handlers['frontier:inventoryItemUsed'](1,'c1','water','k2')
local second=events[#events][4];now=14000;sent(begin,1,'begin',second);assert(count(visual)==1,'lease too old')
print('0.9.5.2 consumption visuals: authenticated committed receipt, owner-only begin, nearby same-bucket observer, replay and end/expiry PASS')
