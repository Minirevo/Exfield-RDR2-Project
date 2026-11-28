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
