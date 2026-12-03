-- Exercise the actual inventory session gate without requiring RedM or a database.
local state='stopped'
function GetResourceState(name)assert(name=='frontier_sheriff');return state end
function GetPlayerPed()return 1 end
function DoesEntityExist()return true end
function GetEntityCoords()return {x=0,y=0,z=0} end
function GetEntityHealth()return 100 end
function GetPlayerRoutingBucket()return 0 end
InventoryConfig={RestrictDead=false,IncapacitatedHealth=0}
Inventory={ready=true,Int=function(v)return type(v)=='number' end,Id=function(v)return type(v)=='string' end}
exports={frontier_core={GetPlayerCharacterId=function()return 'test_character' end}}
dofile('../frontier_inventory/server/service.lua')
assert(Inventory.Session(1)=='test_character','stopped sheriff must not block inventory')
state='started'
exports.frontier_sheriff=setmetatable({},{__index=function()error('No such export IsRestrained in resource frontier_sheriff')end})
assert(Inventory.Session(1)=='test_character','missing export must not crash inventory or gathering')
assert(not Inventory.SheriffCheck('CanUseServiceWeapon',1,'valentine'),'service weapons fail closed')
exports.frontier_sheriff={IsRestrained=function()return true end}
local id,reason=Inventory.Session(1);assert(id==nil and reason=='restricted','active custody still restricts inventory')
exports.frontier_sheriff.IsRestrained=function()return false end
assert(Inventory.Session(1)=='test_character','released character must regain inventory')
exports.frontier_sheriff.IsLoadoutTransition=function()return true end
local id,reason=Inventory.Session(1);assert(id==nil and reason=='restricted','pending loadout must prevent inventory access')
exports.frontier_sheriff.IsLoadoutTransition=function()return false end
assert(Inventory.Session(1)=='test_character')
print('Optional sheriff integration passed (stopped, missing export, active custody, released, loadout transition)')
