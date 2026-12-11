dofile('config.lua');dofile('rules.lua');dofile('crime_config.lua');dofile('crime_rules.lua')
local now,events,threads,spawn,task=0,{}, {}, {}, {}
local here=SheriffConfig.stations.valentine
local players={{source=2},{source=3},{source=4}}
local ped={}
for _,p in ipairs(players)do ped[p.source]={x=here.x,y=here.y,z=here.z,owner=p.source,model=1}end
function joaat(s)local h=0;for i=1,#s do h=(h*31+s:byte(i))&0xffffffff end;return h end
function GetGameTimer()return now end
function RegisterNetEvent(n,fn)events[n]=fn end
function AddEventHandler()end
function CreateThread(fn)threads[#threads+1]=coroutine.create(fn)end
function Wait()coroutine.yield()end
function TriggerClientEvent(e,src,d)if e:sub(-6)==':spawn'then spawn[#spawn+1]={src=src,d=d} elseif e:sub(-5)==':task'then task[d.net]=d end end
function GetAllPeds()local r={};for k in pairs(ped)do r[#r+1]=k end;return r end
function GetPlayerPed(s)return s end
function DoesEntityExist(p)return ped[p]~=nil end
function GetEntityCoords(p)return ped[p]end
function GetEntityType()return 1 end
function GetEntityModel(p)return ped[p].model end
function NetworkGetEntityFromNetworkId(n)return ped[n] and n or 0 end
function NetworkGetEntityOwner(p)return ped[p].owner end
function GetEntityRoutingBucket()return 0 end
function GetPlayerRoutingBucket()return 0 end
function DeleteEntity(p)ped[p]=nil end
GlobalState={}
exports={frontier_core={GetPlayers=function()return players end},frontier_inventory={HasIntimidationWeapon=function(_,s)return s==4 end}}
dofile('npc_law_server.lua')
local N=SheriffNpcLaw
local arrested,guns=0,0
SheriffCrime={gun=function(s)assert(s==4);guns=guns+1;N.update(s,{stars=1});return true end,npcBook=function(s,t,seconds)assert(s==2 and t=='valentine' and seconds==300);arrested=arrested+1;N.update(s,nil);return true end}
N.init({cid=function(s)return ped[s] and 'char'..s end,pos=function(s)return ped[s]end,officer=function()return false end,restrained=function(s)return s==2 and arrested>0 end,alive=function()return true end,ready=function()return true end,run=function(_,fn)fn()end,notify=function()end})
local function tick(t)now=t;local ok,e=coroutine.resume(threads[1]);assert(ok,e)end
local E='frontier_sheriff:npcLaw:'
local function register(i,n)
 local x=spawn[i];local q=x.d.point
 ped[n]={x=q.x+23,y=q.y,z=q.z,owner=x.src,model=joaat(x.d.model)}
 source=x.src;events[E..'register'](x.d.id,n)
 assert(GlobalState.frontierNpcLaw[x.d.id].net==n)
end
tick(0);assert(#spawn==2,'shared city patrol count')
tick(2000);assert(#spawn==2,'duplicate patrol lease')
register(1,101);register(2,102);assert(N.near(here))
N.update(2,{stars=3});N.update(3,{stars=5});tick(4000)
assert(#spawn==6 and guns==1,'one capture, three armed responses, one gun offence')
local capture
for i=3,6 do register(i,100+i);local t=task[100+i];assert(t);if t.target==2 then assert(t.mode=='capture');capture=100+i else assert(t.target==3 and t.mode=='lethal')end end
assert(capture)
ped[capture].x=here.x+1;ped[capture].y=here.y;ped[capture].z=here.z
tick(6000);tick(8000)
source=ped[capture].owner;local id=task[capture].id;events[E..'presence'](id,capture,true)
tick(10000);assert(arrested==1 and not ped[capture],'nonlethal capture and cleanup')
assert(guns==1,'gun offence not repeated')
print('Shared patrol lease, wanted response sizes, gun offence and capture lifecycle passed')
