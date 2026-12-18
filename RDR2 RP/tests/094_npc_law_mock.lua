local root='resources/[Frontier]/frontier_sheriff/'
local ms=1000;GetGameTimer=function()return ms end
function joaat(s)local h=0;for i=1,#s do h=(h*31+s:byte(i))&0xffffffff end;return h end
function DoesEntityExist()return false end
function GetPlayerPed()return 100 end
function GetAllPeds()return {}end
function NetworkGetEntityFromNetworkId()return 0 end
local threads,handlers,events={},{},{}
function CreateThread(fn)threads[#threads+1]=coroutine.create(fn)end
function Wait()coroutine.yield()end
function RegisterNetEvent(name,fn)handlers[name]=fn end
function AddEventHandler()end
function TriggerClientEvent(e,src,d)events[#events+1]={event=e,data=d}end
local exposed={};GlobalState={};exports=setmetatable({frontier_core={GetPlayers=function()return {{source=1}}end}},{__call=function(_,name,fn)exposed[name]=fn end});function GetInvokingResource()return 'frontier_outlaw' end
SheriffConfig={stations={valentine={x=0,y=0,z=0}}}
SheriffRules={distance=function(a,b)if not a or not b then return math.huge end;return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2)end}
dofile(root..'crime_config.lua');dofile(root..'crime_rules.lua');dofile(root..'npc_law_server.lua')
SheriffNpcLaw.init({cid=function()return 'alice'end,pos=function()return {x=0,y=0,z=0}end,officer=function()return false end,restrained=function()return false end,alive=function()return true end,ready=function()return true end,notify=function()end})
SheriffNpcLaw.update(1,{stars=5,expires=0})
source=1;handlers['frontier_sheriff:npcLaw:sighted']({visible=true,population=4,model=joaat('a_m_m_valtownfolk_01'),p={x=5,y=0,z=0},net=0})
local function tick()
 ms=ms+2000;local ok,e=coroutine.resume(threads[1]);assert(ok,e)
end
local function count(name)local n=0;for _,e in ipairs(events)do if e.event=='frontier_sheriff:npcLaw:'..name then n=n+1 end end;return n end
tick();assert(count('spawn')==5 and SheriffNpcLaw.pursued(1))
SheriffNpcLaw.update(1,{stars=2,expires=0});tick();assert(count('cleanup')==2 and SheriffNpcLaw.pursued(1))
SheriffNpcLaw.update(1,{stars=0,expires=0});tick();assert(count('cleanup')==3 and not SheriffNpcLaw.pursued(1))
ms=ms+70000;assert(exposed.UnderworldWarrantResponse(1));SheriffNpcLaw.update(1,{stars=2,expires=0});tick();assert(SheriffNpcLaw.pursued(1));SheriffNpcLaw.update(1,{stars=0,expires=0});tick();assert(not SheriffNpcLaw.pursued(1))
print('0.9.4 NPC law: 5-star three-officer response, shrink to one, cleanup on zero-star PASS')
