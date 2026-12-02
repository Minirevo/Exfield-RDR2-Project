dofile('config.lua');dofile('shared/rules.lua')
local R=LogisticsRules
assert(R.rentalQuote(250,1500,4)==2500)
assert(not R.rentalQuote(250,1500,3))
assert(not R.rentalQuote(-1,1500,4))
local r={rate=250,deposit=1500,fee=1000,expires=14400,initial_condition=100,value_minor=10500}
local refund,debt,revenue=R.rentalSettlement(r,3600,100)
assert(refund==2250 and debt==0 and revenue==250)
refund,debt,revenue=R.rentalSettlement(r,18000,90)
assert(refund==200 and debt==0 and revenue==2300)
refund,debt,revenue=R.rentalSettlement(r,18000,0)
assert(refund==0 and debt==9250 and revenue==11750)
print('Transport rental quote, early return, overdue and damage rules passed')
