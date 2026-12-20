local root='resources/[Frontier]/frontier_property/'
dofile(root..'config.lua');dofile(root..'shared/rules.lua')
local C,R=PropertyConfig,PropertyRules
local net,commands,entities,requests={}, {},{},{};local seq=0
function RegisterCommand(n,f)commands[n]=f end
function RegisterNetEvent(n,f)net[n]=f end
function RegisterNUICallback()end
function AddEventHandler()end
function CreateThread()end
function Wait()end
function GetGameTimer()return 1000 end
function GetHashKey(s)return s end
function joaat(s)return s end
function IsModelValid()return true end
function RequestModel()end
function HasModelLoaded()return true end
function SetModelAsNoLongerNeeded()end
function GetResourceState()return 'stopped'end
function FrontierChat()end
function FrontierText(s)return s end
function SendNUIMessage()end
function TriggerServerEvent(...)requests[#requests+1]={...}end
function PlayerPedId()return 999 end
function GetEntityCoords(h)return h==999 and {x=0,y=0,z=10} or entities[h] end
function GetOffsetFromEntityInWorldCoords()return {x=0,y=3,z=10}end
function GetEntityHeading()return 0 end
function CreateObject(h)seq=seq+1;entities[seq]={model=h};return seq end
function DoesEntityExist(h)return entities[h]~=nil end
function SetEntityAsMissionEntity()end
function SetEntityCoordsNoOffset(h,x,y,z)entities[h].x=x;entities[h].y=y;entities[h].z=z end
function SetEntityRotation(h,a,b,c)entities[h].pitch=a;entities[h].roll=b;entities[h].heading=c end
function FreezeEntityPosition()end
function SetEntityCollision()end
function SetEntityAlpha()end
function DeleteEntity(h)entities[h]=nil end
function RequestCollisionAtCoord()end
local missingTerrain=false
function GetGroundZFor_3dCoord(x,y,z)return not missingTerrain,(x>0 and 12 or 10)+(.12*y) end
function GetModelDimensions(h)
 if h=='p_wallnbd01x'then return {x=-.75,y=-.15,z=-.3},{x=.75,y=.15,z=.8}end
 return {x=-2,y=-2,z=0},{x=2,y=2,z=3}
end
function GetEntityModel(h)return entities[h].model end
function IsDisabledControlPressed()return false end
dofile(root..'client/main.lua')
local e=C.Exteriors.workers_pair
source=65535;net['frontier_property:preview']({model=e.model,parts=R.parts(e,C),mode='build',terrainBuilding=true,claim={x=-40,y=0,z=10,radius=100},blockers={},radius=e.radius});source=nil
assert(math.abs(entities[3].z-entities[1].z-2)<.0001)
assert(math.abs(entities[4].z-entities[3].z-.05)<.0001)
local z1,z3=entities[1].z,entities[3].z
commands.property_raise();commands.property_confirm()
local packet=requests[#requests];assert(packet[2]=='place' and math.abs(packet[3].z-z1-.05)<.001 and math.abs(packet[3].partHeights['2']-2)<.001)
source=65535;net['frontier_property:preview']({model=e.model,parts=R.parts(e,C),mode='build',terrainBuilding=true,claim={x=-40,y=0,z=10,radius=100},blockers={},radius=e.radius});source=nil
commands.propertygroup();commands.propertygroup();commands.property_raise();commands.property_confirm()
packet=requests[#requests];assert(packet[2]=='place' and math.abs(packet[3].z-z1)<.001 and math.abs(packet[3].partHeights['2']-2.05)<.001)
source=65535;net['frontier_property:preview']({model=e.model,parts=R.parts(e,C),mode='build',terrainBuilding=true,claim={x=-40,y=0,z=10,radius=100},blockers={},radius=e.radius});source=nil
commands.propertyfoundation();commands.property_raise();commands.property_confirm()
packet=requests[#requests];assert(packet[2]=='place' and packet[3].supports==nil)
assert(math.abs(packet[3].z-z1-.05)<.001,'retired foundation command cannot move the building')
source=65535;net['frontier_property:preview']({model=e.model,parts=R.parts(e,C),mode='build',terrainBuilding=true,claim={x=-40,y=0,z=10,radius=100},blockers={},radius=e.radius});source=nil
commands.propertyalign(nil,{'slope'});commands.property_confirm()
packet=requests[#requests];assert(packet[2]=='place' and packet[3].partTilts['1'].pitch>0 and math.abs(packet[3].partTilts['1'].pitch-5)<.001)
assert(R.placementTilts(e,C,packet[3].partTilts))
-- Free placement works without terrain and manual lift updates actual ghost immediately.
missingTerrain=true
source=65535;net['frontier_property:preview']({model=e.model,parts=R.parts(e,C),mode='build',terrainBuilding=true,claim={x=-40,y=0,z=10,radius=100},blockers={},radius=e.radius});source=nil
commands.propertyalign(nil,{'free'});commands.property_raise();commands.propertytilt(nil,{'2','3'});commands.property_confirm()
packet=requests[#requests];assert(packet[2]=='place' and packet[3].partTilts['1'].pitch==2 and packet[3].partTilts['2'].roll==3 and math.abs(packet[3].z-10.05)<.001)
-- Furniture uses the same free/tilt path, not a forced ground snap.
source=65535;net['frontier_property:preview']({model='p_wallnbd01x',mode='furniture',furniture=true,furnitureItem='property_wall_stone',claim={x=-40,y=0,z=10,radius=100}});source=nil
commands.propertyalign(nil,{'free'});commands.property_raise();commands.propertytilt(nil,{'0','-4'});commands.property_confirm()
packet=requests[#requests];assert(packet[2]=='place' and packet[3].roll==-4 and math.abs(packet[3].z-10.05)<.001)
print('PASS: compound level alignment, immediate manual height, retired foundation, capped slope, free placement and tilted furniture with missing terrain')
