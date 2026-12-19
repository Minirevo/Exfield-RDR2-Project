local root='resources/[Frontier]/frontier_property/'
dofile(root..'config.lua');dofile(root..'shared/rules.lua')
local C=PropertyConfig
local commands,threads,net,models,entities,attempts,notices,logs,server,deleted,invalid={},{},{},{},{},{},{},{},{},{},{}
local oldPrint=print
local rejectAll,now=false,0
function RegisterCommand(n,f)commands[n]=f end
function RegisterNetEvent(n,f)net[n]=f end
function AddEventHandler()end
function RegisterNUICallback()end
function CreateThread(f)threads[#threads+1]=f end
function GetHashKey(s)return s end
function IsModelValid(s)return not invalid[s]end
function RequestModel(s)models[s]=true end
function HasModelLoaded(s)return models[s]==true and not invalid[s]end
function SetModelAsNoLongerNeeded(s)models[s]=nil end
function Wait()now=now+1 end
function GetGameTimer()return now end
function GetResourceState()return 'stopped'end
function FrontierChat(d)notices[#notices+1]=d.args[2]end
function SendNUIMessage()end
function TriggerServerEvent(...)server[#server+1]={...}end
function PlayerPedId()return 999 end
function GetOffsetFromEntityInWorldCoords()return {x=2,y=3,z=10}end
function GetEntityCoords(h)return entities[h] and entities[h].pos or {x=0,y=0,z=10}end
function GetEntityHeading()return 0 end
local function create(api,h,x,y,z,network,host,dynamic,p7,p8)
 assert(network==false and host==false,'all trials must stay local')
 assert(models[h],'native called without a loaded model')
 attempts[#attempts+1]={api=api,model=h,dynamic=dynamic,p7=p7,p8=p8}
 if rejectAll then return 0 end
 local succeeds=
    (h=='p_doorsaloon02x' and api=='no-offset' and not dynamic and not p7)
 or (h=='p_door_barn_3m' and api=='object' and not dynamic and not p7 and p8==true)
 or (h=='p_door_nbx_dctr01xr_static' and api=='object' and not dynamic and not p7 and not p8)
 or (h=='p_woodenchair01x' and api=='object' and not dynamic and not p7 and not p8)
 if not succeeds then
    -- A nonzero invalid handle must not count as a successful spawn.
    if h=='p_door04x' then return 9998 end
    return 0
 end
 local id=#attempts
 entities[id]={model=h,pos={x=x,y=y,z=z}}
 return id
end
function CreateObject(...)return create('object',...)end
function CreateObjectNoOffset(...)return create('no-offset',...)end
function DoesEntityExist(h)return entities[h]~=nil end
function SetEntityAsMissionEntity(h)assert(entities[h])end
function SetEntityCoordsNoOffset(h,x,y,z)entities[h].pos={x=x,y=y,z=z}end
function SetEntityRotation(h,x,y,z)entities[h].heading=z end
function FreezeEntityPosition(h,on)entities[h].frozen=on end
function SetEntityCollision(h,on)entities[h].collision=on end
function SetEntityAlpha(h,a)if entities[h]then entities[h].alpha=a end end
function DeleteEntity(h)deleted[h]=true;entities[h]=nil end
function RequestCollisionAtCoord()end
function RequestCollisionForModel()end
function HasCollisionForModelLoaded()return true end
function GetGroundZFor_3dCoord()return true,10 end
function GetModelDimensions()return {x=0,y=0,z=0},{x=1,y=1,z=1}end
function GetEntityModel(h)return entities[h].model end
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
local spawn=findUpvalue('spawn')
local function data(id)
 return {model=C.Furniture[id].model,furnitureItem=id,x=1,y=2,z=10,heading=20}
end
-- Catalog loading alone must not create anything or cache an unspawnable primary.
commands.propertymodels(0,{});threads[#threads]()
local furnitureCount=0;for _ in pairs(C.Furniture)do furnitureCount=furnitureCount+1 end
assert(#attempts==0 and notices[#notices]:find(furnitureCount..' loadable, 0 unavailable',1,true))
local wood='property_door_wood'
local door,reason,name,method=spawn(data(wood),true)
assert(door and not reason and name=='p_door_nbx_dctr01xr_static' and method=='object')
assert(entities[door].collision==false and entities[door].frozen)
local before=#attempts
local placed,_,chosen=spawn(data(wood),false)
assert(placed and chosen==name and #attempts==before+1,'placement should reuse the successful preview model/mode')
assert(entities[placed].collision and entities[placed].frozen and entities[placed].heading==20)
DeleteEntity(door);DeleteEntity(placed)
local saloon,_,sn,sm=spawn(data('property_door_saloon'),true)
assert(saloon and sn=='p_doorsaloon02x' and sm=='no-offset')
DeleteEntity(saloon)
local barn,_,bn,bm=spawn(data('property_door_barn'),true)
assert(barn and bn=='p_door_barn_3m' and bm=='object/p8')
DeleteEntity(barn)
before=#attempts
local chair=spawn(data('property_chair'),false)
assert(chair and #attempts==before+1 and attempts[#attempts].api=='object')
DeleteEntity(chair)
-- The live probe creates, validates and removes ghosts without a server action. The mock only supports the three calibrated legacy doors.
local logStart=#logs
commands.propertymodels(0,{'doors'});threads[#threads]()
local doors=0;for _,f in pairs(C.Furniture)do if f.door then doors=doors+1 end end
local good,bad,legacy=0,0,{};for i=logStart+1,#logs do local line=logs[i];if line:find('SPAWN OK',1,true)then good=good+1;legacy[line:match('property_door_[%w_]+') or 'other']=true elseif line:find('SPAWN FAILED',1,true)then bad=bad+1 end end
assert(good+bad==doors and bad>0 and legacy.property_door_wood and legacy.property_door_saloon and legacy.property_door_barn)
assert(notices[#notices]:find(good..' spawned, '..bad..' failed',1,true))
assert(next(entities)==nil and #server==0)
-- The actual preview error must distinguish a known loaded model from a native rejection.
rejectAll=true
local function preview(id)
 local d=data(id);d.mode='furniture';d.furniture=true;d.claim={x=0,y=0,z=10,radius=100}
 source=65535;net['frontier_property:preview'](d);source=nil
end
preview(wood)
assert(notices[#notices]:find('Model loaded, but object creation failed',1,true))
assert(server[#server][2]=='cancelPreview' and next(entities)==nil)
for _,n in ipairs({C.Furniture[wood].model,table.unpack(C.Furniture[wood].modelAlternatives)})do invalid[n]=true end
preview(wood)
assert(notices[#notices]:find('Model unavailable',1,true))
assert(next(entities)==nil)
for _,n in ipairs({C.Furniture[wood].model,table.unpack(C.Furniture[wood].modelAlternatives)})do invalid[n]=nil end
rejectAll=false
preview(wood)
assert(next(entities) and notices[#notices]:find('Placement:',1,true))
local _,e=next(entities);assert(e.frozen and e.collision==false)
commands.property_cancel()
local original=spawn(data('property_chair'),false)
local objects=findUpvalue('objects')
objects.chair={handle=original,data=data('property_chair')}
local p=data('property_chair');p.mode='moveFurniture';p.fid='chair';p.furniture=true;p.claim={x=0,y=0,z=10,radius=100};p.origin={x=1,y=2,z=13,heading=20}
source=65535;net['frontier_property:preview'](p);source=nil
assert(entities[original].alpha==90 and entities[original].collision)
local previewEntity;for h,e in pairs(entities)do if h~=original then previewEntity=e end end
assert(previewEntity and previewEntity.pos.z==13,'moving must not snap the original transform to ground')
commands.property_cancel()
assert(entities[original].alpha==255 and entities[original].collision and server[#server][2]=='cancelPreview')
DeleteEntity(original);objects.chair=nil
assert(next(entities)==nil)
print=oldPrint
print('0.9.5.4 actual door entity creation: local compatibility modes, load-only scan, fallback/cache, ghost cleanup and distinct native failure PASS')
