dofile('config.lua');dofile('model.lua');dofile('professional.lua');dofile('rescue_rules.lua')
local C=FrontierMedicalConfig.rescue
local now=0;local threads,events,signals={}, {}, {}
local patient={x=0,y=0,z=0};local npc={x=40,y=0,z=0}
local peds={[10]=patient}
local call={source=2,patient='p2',life=7,bucket=0,pos=patient}
local board={calls={[2]=call},duty={}}
local state=FrontierMedicalModel.new(7);state.down=true;state.blood=200
local billed,treated,deleted=0,0,0
function GetGameTimer()return now end
function CreateThread(fn)threads[#threads+1]=coroutine.create(fn)end
function Wait()coroutine.yield()end
function RegisterNetEvent(name,fn)events[name]=fn end
function AddEventHandler()end
function TriggerClientEvent(name,src,...)signals[#signals+1]={name=name,src=src,args={...}}end
function GetPlayerRoutingBucket()return 0 end
function GetPlayerPed()return 10 end
function GetAllPeds()return {10}end
function DoesEntityExist(p)return peds[p]~=nil end
function GetEntityCoords(p)return peds[p]end
function NetworkGetEntityFromNetworkId(net)return net==20 and peds[20] and 20 or 0 end
function GetEntityType()return 1 end
function NetworkGetEntityOwner()return 2 end
function GetEntityRoutingBucket()return 0 end
function GetEntityModel()return 42 end
function joaat()return 42 end
function DeleteEntity(p)peds[p]=nil;deleted=deleted+1 end
function Entity()return {state={set=function()end}}end
exports={frontier_core={GetPlayers=function()return {{source=2}}end}}
dofile('rescue_server.lua')
local N=FrontierMedicalRescue
N.init({board=board,cid=function(s)return s==2 and 'p2' or nil end,position=function()return patient end,down=function()return state.down and {id='p2',state=state} or nil end,ready=function()return true end,responderReady=function()return false end,notify=function()end,busy=function()return false end,uid=function()return 'test-rescue' end,treat=function(j)
 treated=treated+1;assert(FrontierMedicalRescueRules.stabilize(state,0));board.calls[2]=nil;N.close(2,j.call);return true
end,bill=function()billed=billed+1;return true end})
local function tick(t)
 now=t
 for _,co in ipairs(threads)do local ok,err=coroutine.resume(co);assert(ok,err)end
end
local E='frontier_medical:rescue:'
local function seen(name)for _,e in ipairs(signals)do if e.name==E..name then return true end end end
tick(0);tick(C.noMedicMs-1);assert(not seen('spawn'));tick(C.noMedicMs);assert(seen('spawn'))
source=2;peds[20]=npc;events[E..'register']('test-rescue',20);assert(seen('accepted'))
events[E..'presence']('test-rescue',20,true);npc.x=1;tick(C.noMedicMs+1000);assert(N.treating(2))
for t=C.noMedicMs+2000,C.noMedicMs+C.treatMs+1000,1000 do now=t;events[E..'presence']('test-rescue',20,true);tick(t)end
assert(treated==1 and billed==1 and not state.down and deleted==0)
npc.x=40;tick(now+1000);assert(deleted==1 and seen('cleanup'));tick(now+1000);assert(billed==1)
print('Rescue spawn, approach, treatment, invoice and departure lifecycle passed')
