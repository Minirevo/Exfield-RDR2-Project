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

local extract={inputs={gather_herbs=2,water=1},quantity=1}
local stock={gather_herbs=120,water=0,prod_herbal_extract=12}
local n,cap=R.emergencyInput(stock.water,1)
assert(n==20 and cap==20)
n,cap=R.emergencyInput(stock.gather_herbs,2)
assert(n==0 and cap==0)
n,cap=R.emergencyInput(1,2)
assert(n==39 and cap==40)
n,cap=R.emergencyInput(0,8)
assert(n==100 and cap==100)
-- Total stock counts reserved materials too: never generate a replacement.
assert(R.emergencyInput(10,2)==0)
stock.water=20
local free=R.playerReserve(stock,extract,5)
assert(free.gather_herbs==110 and free.water==15 and free.prod_herbal_extract==12)
assert(stock.gather_herbs==120 and stock.water==20)
assert(R.batches(free,extract,100,100)==15)
local idle=R.playerReserve({gather_herbs=6,water=3},extract,3)
assert(R.batches(idle,extract,100,100)==0)
print('Industrial input fallback and employee reserve passed')
