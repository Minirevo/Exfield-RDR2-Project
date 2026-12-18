-- Real crime server native-unavailable path. Mock synchronized horse and rider.
local root='resources/[Frontier]/frontier_sheriff/'
local clock=1000;local ms=1000;os.time=function()return clock end
function GetGameTimer()return ms end
function joaat(s)local h=0;for i=1,#s do h=(h*31+s:byte(i))&0xffffffff end;return h end
local entity={[101]={model=111,owner=1,x=0},[102]={model=222,owner=2,x=0},[201]={model=joaat('a_m_m_valtownfolk_01'),owner=1,x=1},[301]={model=12345678,owner=1,x=1},[302]={model=12345679,owner=1,x=0}}
function GetPlayerPed(s)return s+100 end
function DoesEntityExist(p)return entity[p]~=nil end
function GetEntityModel(p)return entity[p].model end
function GetEntityCoords(p)return {x=entity[p].x,y=0,z=0}end
function NetworkGetEntityFromNetworkId(n)return n end
function NetworkGetEntityOwner(p)return entity[p].owner end
function GetEntityType()return 1 end
function GetEntityRoutingBucket()return 0 end
function GetPlayerRoutingBucket()return 0 end
function GetEntityPopulationType()return 4 end
function IsPedHuman(p)return p==201 end
function GetEntityHealth()return 100 end
function GetResourceState(r)return r=='frontier_horses' and 'started' or 'stopped'end
local reports={}
MySQL={query={await=function()return {}end},single={await=function()return nil end},scalar={await=function()return nil end},update={await=function()end},transaction={await=function(stmts)for _,s in ipairs(stmts)do if s.query:find('INSERT INTO fs_crime_reports',1,true)then reports[#reports+1]=s.values end end;return true end}}
local core={GetPlayers=function()return {{source=1},{source=2}}end}
local horse={CrimeUnauthorizedUse=function()return false,'unregistered'end}
exports=setmetatable({frontier_core=core,frontier_horses=horse},{__call=function()end})
local handlers={};function RegisterNetEvent(name,fn)handlers[name]=fn end;function AddEventHandler(name,fn)handlers[name]=fn end
function TriggerClientEvent()end
SheriffConfig={stations={valentine={x=0,y=0,z=0}}}
SheriffRules={distance=function(a,b)if not a or not b then return math.huge end;return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2)end}
local names={[1]='alice',[2]='bob'};local id=0
local adapter={cid=function(src)return names[src]end,online=function(who)for s,c in pairs(names)do if c==who then return s end end end,npcAlive=function()return true end,officer=function()return false end,capable=function()return true end,pos=function(src)return GetEntityCoords(GetPlayerPed(src))end,ready=function()return true end,uid=function()id=id+1;return tostring(id)end,name=function(src)return names[src]end,notify=function()end,check=function(x,msg)assert(x,msg);return x end}
dofile(root..'crime_config.lua');dofile(root..'crime_rules.lua');dofile(root..'crime_server.lua');SheriffCrime.install(adapter)
local function sample(src,mount,rows)
 source=src;ms=ms+2500;clock=clock+3;handlers['frontier_sheriff:crime:mountObservation'](mount,rows or {});SheriffCrime.tick(clock)
end
-- First ride a wild/unobserved horse. No report.
sample(1,302);entity[101].x=8;entity[302].x=8;sample(1,302);SheriffCrime.tick(clock);assert(#reports==0)
-- Observe synchronized ambient rider while on foot; future evidence is bound to this character.
entity[101].x=0;sample(1,0,{{rider=201,mount=301,model=entity[201].model,population=4}})
-- Another player mounts the same horse but did not observe it and has no server mount proof.
entity[301].owner=2;sample(2,301);entity[102].x=9;entity[301].x=9;sample(2,301);SheriffCrime.tick(clock);assert(#reports==0)
-- Alice then mounts the previously seen NPC horse; move beyond the 7m threshold.
entity[301].owner=1;entity[301].x=1;sample(1,301);entity[101].x=10;entity[301].x=10;sample(1,301);SheriffCrime.tick(clock)
assert(#reports==1 and reports[1][4]=='horse_theft')
print('0.9.4 NPC mount fallback: wild horse excluded, other character cannot be reported, own observed horse theft recorded PASS')
