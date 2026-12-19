-- Actual client handlers, no RedM native calls. Validate map + objective behavior.
local path='resources/[Frontier]/frontier_outlaw/'
dofile(path..'config.lua')
local events,handlers,commands,callbacks,server,nui,natives,targets={},{},{},{},{},{},{},{}
local player={x=-308.02,y=773.82,z=116.7}
LocalPlayer={state={IsInSession=true}};GlobalState={}
function GetGameTimer()return 1000 end
function GetEntityCoords()return player end
function PlayerPedId()return 1 end
function IsNuiFocused()return false end
function SetNuiFocus()end
function SetNuiFocusKeepInput()end
function GetResourceState()return 'started'end
function DoesEntityExist()return false end
function RemoveBlip()end
function joaat(v)return #v end
function FrontierText(v)return v end
function TriggerEvent()end
function TriggerServerEvent(...)server[#server+1]={...}end
function SendNUIMessage(d)nui[#nui+1]=d end
function RegisterNetEvent(e,fn)events[e]=fn end
function AddEventHandler(e,fn)handlers[e]=fn end
function RegisterCommand(e,fn)commands[e]=fn end
function RegisterNUICallback(e,fn)callbacks[e]=fn end
function CreateThread(fn) end
local exposed={}
exports=setmetatable({frontier_interaction={Publish=function(_,v)targets=v end}},{__call=function(_,name,fn)exposed[name]=fn end})
Citizen={ResultAsInteger=function()return 0 end,InvokeNative=function(hash,...)
 natives[#natives+1]={hash,...};if hash==0x554D9D53F696D002 then return 123 end
end}
dofile(path..'client.lua')
assert(exposed.NearestContact().name=='Valentine underworld contact')
local function sent(event,data)source=65535;events[event](data);source=nil end
local function seenNative(hash)for _,e in ipairs(natives)do if e[1]==hash then return true end end end
sent('frontier_outlaw:view',{ticket='t'})
local rail=OutlawConfig.underworld.rail.rail_emerald
local marked
callbacks.mark({id='rail_emerald',x=0,y=0,z=0,name='forged name'},function(r)marked=r end)
assert(marked.ok and seenNative(0x64C59DD6834FA942) and seenNative(0x554D9D53F696D002))
assert(nui[#nui].type=='track' and nui[#nui].name==rail.name and nui[#nui].freight)
local gps=natives[#natives-1];assert(gps[1]==0x64C59DD6834FA942 and gps[2]==rail.x,'known depot must override client coords')
local bank=OutlawConfig.targets.bank_valentine
sent('frontier_outlaw:operation',{id='op',name=bank.name,phase='work',remaining=12,point={x=bank.x,y=bank.y,z=bank.z,reach=7}})
assert(nui[#nui].type=='operation')
local receiver=OutlawConfig.underworld.receivers.valentine
sent('frontier_outlaw:operation',{id='op',name=bank.name,phase='escape',remaining=480,destination=receiver.name,point={x=receiver.x,y=receiver.y,z=receiver.z,reach=12}})
assert(nui[#nui].data.destination==receiver.name and seenNative(0x4426D65E029A4DC0))
commands.underworldready();assert(server[#server][1]=='frontier_outlaw:underworldAction' and server[#server][2]=='step')
source=65535;events['frontier_outlaw:operationEnd']('op',true);source=nil;assert(nui[#nui].type=='operationEnd')
-- Active objective outranks even a directly aimed, closer ordinary prompt.
dofile('resources/[Frontier]/frontier_interaction/rules.lua')
local r=FrontierInteractionRules.rank({{key='ordinary',x=0,y=1,z=0,range=5,priority=1},{key='objective',x=0,y=-4,z=0,range=6,priority=2}},{x=0,y=0,z=0},{x=0,y=0,z=0},{x=0,y=1,z=0})
assert(r[1].target.key=='objective')
print('0.9.5.1 navigation: known depot GPS, automatic objective route, explicit delivery and priority PASS')
