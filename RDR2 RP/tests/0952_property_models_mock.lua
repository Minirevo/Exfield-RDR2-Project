local root='resources/[Frontier]/frontier_property/'
dofile(root..'config.lua');dofile(root..'shared/rules.lua')
local net,commands,threads,spawned,requested={},{},{},{},{}
local invalid={p_door04x=true,p_sal_shelfset04x=true,p_door_barn_3m=true,p_door_barn_1x2_static=true}
function RegisterCommand(n,f)commands[n]=f end
function RegisterNetEvent(n,f)net[n]=f end
function AddEventHandler()end
function RegisterNUICallback()end
function CreateThread(f)threads[#threads+1]=f end
function GetHashKey(s)return s end
function IsModelValid(s)return not invalid[s]end
function RequestModel(s)requested[#requested+1]=s end
function HasModelLoaded(s)return not invalid[s]end
function SetModelAsNoLongerNeeded()end
function Wait()end
function GetGameTimer()return 1000 end
function GetResourceState()return 'stopped'end
function FrontierChat()end
function SendNUIMessage()end
function TriggerServerEvent()end
function PlayerPedId()return 999 end
function GetOffsetFromEntityInWorldCoords()return {x=0,y=3,z=10}end
function GetEntityHeading()return 0 end
function CreateObject(h)spawned[#spawned+1]=h;return #spawned end
function DoesEntityExist(h)return h>0 end
function SetEntityAsMissionEntity()end
function SetEntityCoordsNoOffset()end
function SetEntityRotation()end
function FreezeEntityPosition()end
function SetEntityCollision()end
function SetEntityAlpha()end
function DeleteEntity()end
function RequestCollisionAtCoord()end
function GetGroundZFor_3dCoord()return true,10 end
function GetModelDimensions()return {x=0,y=0,z=0},{x=1,y=1,z=1}end
function GetEntityModel(h)return spawned[h]end
dofile(root..'client/main.lua')
local function preview(id)
 local f=PropertyConfig.Furniture[id];source=65535;net['frontier_property:preview']({model=f.model,mode='furniture',furniture=true,furnitureItem=id,claim={x=0,y=0,z=10,radius=100}});source=nil
end
preview('property_door_wood');assert(spawned[#spawned]=='p_doornbd32x')
preview('property_bottle_shelf');assert(spawned[#spawned]=='p_shelfwall02x')
preview('property_station_stove');assert(spawned[#spawned]=='p_stove09x')
local old=#spawned;preview('property_door_barn');assert(#spawned==old,'invalid primary + alternatives should not place placeholder')
local logs={};local oldPrint=print;print=function(s)logs[#logs+1]=s end
commands.propertymodels();threads[#threads]()
print=oldPrint
local all=table.concat(logs,'\n')
assert(all:find('property_door_wood: p_doornbd32x',1,true))
assert(all:find('property_door_barn: UNAVAILABLE',1,true))
assert(all:find('property_bottle_shelf: p_shelfwall02x',1,true))
print('0.9.5.2 property model loader: preview fallback, valid primary, safe rejection and catalogue scan PASS')
