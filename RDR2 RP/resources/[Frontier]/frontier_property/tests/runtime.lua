dofile('config.lua');dofile('shared/rules.lua')
exports=setmetatable({frontier_core={},frontier_inventory={},frontier_economy={},frontier_business={ConstructionAccess=function(_,company,id) return company=='builder' and id=='employee' end}},{__call=function() end})
function RegisterNetEvent() end
function GetResourceState() return 'started' end
function GetPlayerPed() return 1 end
function DoesEntityExist() return true end
function GetEntityCoords() return {x=0,y=0,z=0} end
function GetPlayerRoutingBucket() return 0 end
function TriggerClientEvent() end
dofile('server/bootstrap.lua');dofile('server/runtime.lua');dofile('server/permissions.lua');dofile('server/construction.lua')
local P=PropertyRuntime
local s={status='active',owners={owner=true},members={worker={work=true}},buildings={}}
assert(P.allowed(s,'owner','sell'))
assert(P.allowed(s,'worker','work'))
assert(not P.allowed(s,'worker','sell'))
assert(not P.allowed(s,'visitor','enter'))
s.status='abandoned';assert(not P.allowed(s,'owner','work'))
local e=PropertyConfig.Exteriors.cabin;local i=PropertyConfig.Interiors.watson
local stages=P.buildingStages(e,i)
assert(#stages==3)
for item,n in pairs(e.materials) do assert((stages[1].materials[item] or 0)+(stages[2].materials[item] or 0)==n) end
assert(stages[3].materials.wooden_planks==i.materials.wooden_planks)
assert(PropertyRules.capacity(e,i)==45)
assert(P.close(1,{x=0,y=0,z=0},5,0))
assert(not P.close(1,{x=0,y=0,z=0},5,1500000001))
print('Runtime contract checks passed')

s.status='active';s.members={}
local b={complete=false,contract={state='active',company='builder',expires=os.time()+100}}
assert(P.siteRight(s,b,'employee','work'))
assert(not P.allowed(s,'employee','storage'))
assert(not P.siteRight(s,b,'owner','work'))
assert(P.siteRight(s,b,'owner','deliver'))
assert(not P.siteRight(s,b,'visitor','work'))
assert(P.contractLocked(b))
b.contract.expires=os.time()-1
assert(not P.siteRight(s,b,'employee','work'))
local nextPoint=PropertyRules.fenceNext({x=0,y=0,z=1,heading=90},4)
assert(math.abs(nextPoint.x)<.001 and math.abs(nextPoint.y-4)<.001)
assert(PropertyRules.snapFence({x=.1,y=4.1,z=1},{{x=0,y=0,z=1,heading=90}},4,.3))
print('Construction scope and fence placement checks passed')
