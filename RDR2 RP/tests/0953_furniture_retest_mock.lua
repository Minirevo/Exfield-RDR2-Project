local root='resources/[Frontier]/frontier_property/'
dofile(root..'config.lua');dofile(root..'shared/rules.lua')
local C=PropertyConfig
local commands,threads,spawned,requested,loaded,invalid,coords={},{},{},{},{},{},{}
local logs,notices,collisions={},{},{}
local oldPrint=print
local now,waits,collisionRequests=0,0,0
function RegisterCommand(n,f)commands[n]=f end
function RegisterNetEvent()end
function AddEventHandler()end
function RegisterNUICallback()end
function CreateThread(f)threads[#threads+1]=f end
function GetHashKey(s)return s end
function IsModelValid(s)return not invalid[s]end
function RequestModel(s,legacy)assert(legacy==false);requested[#requested+1]=s end
function HasModelLoaded(s)return not invalid[s]end
function SetModelAsNoLongerNeeded()end
function Wait()waits=waits+1 end
function GetGameTimer()return now end
function GetResourceState()return 'stopped'end
function FrontierChat(d)notices[#notices+1]=d.args[2] end
function SendNUIMessage()end
function TriggerServerEvent()end
function PlayerPedId()return 999 end
function GetEntityCoords(h)return coords[h] or {x=0,y=0,z=10}end
function GetEntityHeading()return 0 end
function CreateObject(h,x,y,z)spawned[#spawned+1]=h;coords[#spawned]={x=x,y=y,z=z};return #spawned end
function DoesEntityExist(h)return h>0 end
function SetEntityAsMissionEntity()end
function SetEntityCoordsNoOffset()end
function SetEntityRotation()end
function FreezeEntityPosition()end
function SetEntityCollision(h,enabled)collisions[h]=enabled end
function SetEntityAlpha()end
function DeleteEntity()end
function RequestCollisionAtCoord()end
function RequestCollisionForModel()collisionRequests=collisionRequests+1 end
function HasCollisionForModelLoaded(h)return loaded[h] or false end
function GetEntityModel(h)return spawned[h]end
print=function(s)logs[#logs+1]=s end
dofile(root..'client/main.lua')
local function findUpvalue(key)
 for _,f in ipairs(threads)do
  local i=1
  while true do
   local n,v=debug.getupvalue(f,i);if not n then break end
   if n==key then return v end
   i=i+1
  end
 end
 error('Missing stream helper '..key)
end
local spawn,refresh,objects=findUpvalue('spawn'),findUpvalue('refreshObjectCollision'),findUpvalue('objects')
local new={
 property_bench='p_bench03x',property_saloon_bench='p_bench15x',property_piano='p_piano02x',
 property_rug='p_ambfloorrug04x',property_wall_clock='p_clock06x'
}
local count=0
for id,primary in pairs(new)do
 local f=C.Furniture[id];assert(f.model==primary and #f.modelAlternatives>=2)
 invalid[primary]=true;count=count+1
end
assert(count==#C.FurnitureModelRetest)
-- Quick scan sees only five entries, picks suitable alternative and never creates objects.
commands.propertymodels(0,{'retry'});threads[#threads]()
local scans=0
for _,line in ipairs(logs)do if line:find(']:',1,true) then error(line)end
 if line:match('^%[frontier_property%] property_%w+[_%w]*: ')then scans=scans+1;assert(not line:find('UNAVAILABLE',1,true)) end
end
assert(scans==5 and #spawned==0)
assert(notices[#notices]:find('5 loadable, 0 unavailable',1,true))
-- A stale saved primary resolves to the current primary even without a cached scan.
local f=C.Furniture.property_bench
invalid[f.model]=nil
invalid.p_bench01x=true
local d={model='p_bench01x',furnitureItem='property_bench',x=0,y=0,z=10,heading=0}
-- Invalidate the cached fallback first, then test the current primary.
invalid[f.modelAlternatives[1]]=true
local h,reason,name=spawn(d,false)
assert(h and not reason and name==f.model and collisions[h]==true)
local o={handle=h,data=d,actual=coords[h],modelName=name}
objects['bench']=o
local n=#logs;local r=collisionRequests;local w=waits
assert(r==1,'spawn requests collision without waiting')
refresh(o,true,0);assert(collisionRequests==r+1 and #logs==n)
refresh(o,true,500);assert(collisionRequests==r+1 and #logs==n)
refresh(o,true,1000);assert(collisionRequests==r+2 and #logs==n)
refresh(o,true,7999);assert(#logs==n)
refresh(o,true,8000);assert(#logs==n+1 and logs[#logs]:find(name,1,true))
refresh(o,true,9000);assert(#logs==n+1,'one warning per model')
loaded[name]=true
refresh(o,true,10000);assert(#logs==n+2 and logs[#logs]:find('confirmed:',1,true))
assert(collisions[h]==true and waits==w,'streaming must not block placement')
local far=collisionRequests;refresh(o,false,20000);assert(collisionRequests==far)
local countSpawned=#spawned
commands.propertymodels(0,{'collision'})
assert(logs[#logs]:find('COLLISION NATIVE READY',1,true) and #spawned==countSpawned)
loaded[name]=false
commands.propertymodels(0,{'collision'})
assert(logs[#logs]:find('COLLISION UNCONFIRMED',1,true) and #spawned==countSpawned)
print=oldPrint
print('0.9.5.3 five-item retest, saved furniture fallback, nonblocking collision requests, timeout/recovery and read-only collision diagnostics PASS')
