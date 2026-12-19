local root='resources/[Frontier]/'
dofile(root..'frontier_bank/config.lua');dofile(root..'frontier_bank/rules.lua')
local B=FrontierBankConfig;local R=FrontierBankRules
for _,t in pairs(B.loans)do
 local rating,factor=R.credit(0,0,0,t.max)
 assert(rating=='New customer' and t.max*factor>=25000)
 local bad,blocked=R.credit(3,1,t.max,t.max)
 assert(bad=='Restricted' and blocked==0)
 assert(t.max<=B.maxTransfer)
end
dofile(root..'frontier_property/config.lua')
local F=PropertyConfig.Furniture
assert(F.property_door_wood.model=='p_door04x' and F.property_door_wood.door)
assert(F.property_door_saloon.model=='p_doorsaloon02x' and F.property_door_saloon.door)
assert(F.property_station_stove.model=='p_stove09x' and F.property_station_stove.station=='stove')
assert(F.property_bottle_shelf.model=='p_sal_shelfset04x')
local n,withFallback=0,0
for id,f in pairs(F)do
 n=n+1;assert(type(f.model)=='string' and #f.model>0 and type(f.modelAlternatives)=='table',id)
 if #f.modelAlternatives>0 then withFallback=withFallback+1 end
 for _,m in ipairs(f.modelAlternatives)do assert(type(m)=='string' and #m>0,id)end
end
print(('0.9.5.2 loan and furniture catalogue: %d item definitions reviewed, %d have alternate models (native availability requires RedM) PASS'):format(n,withFallback))
