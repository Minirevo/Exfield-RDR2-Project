dofile('supply_rules.lua')
local R=MarketSupplyRules
local bake={inputs={flour=2,water=1},quantity=2}
assert(R.batches({flour=6,water=4},bake,10,3)==3)
assert(R.batches({flour=6,water=0},bake,10,3)==0)
assert(R.batches({flour=6,water=4},bake,0,3)==0)
assert(R.batches({flour=6,water=4},bake,1,3)==1)
local c={localTicks=8,rawImportTicks=16,finishedImportTicks=24}
local p={baker={output='bread'},mill={output='flour'}}
assert(not R.eligible(7,c,'local','bread',p))
assert(R.eligible(8,c,'local','bread',p))
assert(not R.eligible(15,c,'import','water',p))
assert(R.eligible(16,c,'import','water',p))
assert(not R.eligible(23,c,'import','bread',p))
assert(R.eligible(24,c,'import','bread',p))
print('Market supply rules passed')

local recipe={seconds=300,quantity=2,inputs={flour=2,water=1}}
local producer={lines=2,maxBatches=6,reserve=48,target=144}
assert(R.capacity(900,recipe,producer)==6)
assert(R.capacity(900,{seconds=300},{lines=1,maxBatches=6})==3)
assert(R.outputTarget(0,producer)==48)
assert(R.outputTarget(500,producer)==144)
assert(R.batches({flour=12,water=6},recipe,48,R.capacity(900,recipe,producer))==6)
print('Parallel production and reserves passed')
