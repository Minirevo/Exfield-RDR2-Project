dofile('retail_rules.lua')
local R=MarketRetailRules
local p={items={bread={retail=30},water={retail=20}}}
assert(R.total(p,{{id='bread',quantity=2},{id='water',quantity=3}})==120)
assert(not R.total(p,{{id='bread',quantity=0}}))
assert(not R.total(p,{{id='bread',quantity=1},{id='bread',quantity=1}}))
assert(not R.total(p,{{id='unknown',quantity=1}}))
assert(R.consume(4,8,100,30)==3)
assert(R.consume(0,8,100,30)==0)
assert(R.consume(10,8,20,30)==0)
assert(R.procure(8,24,300,80,22)==10)
assert(R.procure(8,24,100,100,22)==0)
assert(R.procure(30,24,1000,0,22)==0)
print('Market retail rules passed')
