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

local c={targetTicks=40,reorderTicks=28,playerBuffer=1.25,minOrderTicks=4,maxOpenOrders=4}
assert(R.demand(450,1.2)==5 and R.demand(450,1.5)==6)
local target,minimum,minOrder=R.stockPolicy(5,c)
assert(target==250 and minimum==175 and minOrder==20)
assert(R.orderQuantity(150,50,1,10000,0,27,target,minimum,minOrder,4,20)==0)
assert(R.orderQuantity(100,60,1,10000,0,27,target,minimum,minOrder,4,20)==90)
assert(R.orderQuantity(100,60,4,10000,0,27,target,minimum,minOrder,4,20)==0)
assert(R.orderQuantity(100,0,0,100,0,27,target,minimum,minOrder,4,20)==0)
assert(R.orderQuantity(10,0,0,100,0,27,target,minimum,minOrder,4,20)==3)
assert(R.orderQuantity(10,0,0,100,100,27,target,minimum,minOrder,4,20)==0)
print('Retail stock policy tests passed')

-- Player shock: 105 on hand, 45 on order, then a sale of 30.
assert(R.orderQuantity(75,45,1,10000,0,27,150,105,12,4,12,true)==30)
assert(R.orderQuantity(75,75,2,10000,0,27,150,105,12,4,12,true)==0)
assert(R.orderQuantity(74,75,2,10000,0,27,150,105,12,4,12,true)==0)
local risk={criticalTicks=8,emergencyTargetTicks=12,maxOpenOrders=4}
assert(R.urgentNeed(75,0,3,risk)==0)
assert(R.urgentNeed(20,0,3,risk)==16)
assert(R.urgentNeed(20,16,3,risk)==0)
assert(R.extraEmergency(20,0,3,risk,4,0,0,10000,0,27)==16)
assert(R.extraEmergency(20,0,3,risk,4,1,0,10000,0,27)==0)
assert(R.extraEmergency(20,0,3,risk,5,0,1,10000,0,27)==0)
assert(R.extraEmergency(20,0,3,risk,4,0,0,0,0,27)==0)
print('Player shock and emergency stock rules passed')

local pc={normalRatio=.70,retailFloor=.85,retailCeiling=1.40,wholesaleFloor=.85,wholesaleCeiling=1.25,step=.05,minMargin=2}
local bread={retail=30,wholesale=22}
local function converge(stock)
 local v={}
 for _=1,50 do v=R.prices(bread,stock,150,v,pc,1.2);assert(v.retail>=v.cap+2) end
 return v
end
local scarce=converge(0);local full=converge(200);local normal=converge(105)
assert(scarce.retail==42 and scarce.wholesale==28 and scarce.cap==34)
assert(full.retail==26 and full.wholesale==19 and full.cap==23)
assert(normal.retail==30 and normal.wholesale==22)
local first=R.prices(bread,0,150,{},pc,1.2)
assert(first.retail==32 and first.wholesale==23)
local raw=R.prices({wholesale=6},0,600,{},pc,1.2)
assert(raw.retail==nil and raw.wholesale==7 and raw.cap==9)
assert(R.total(p,{{id='bread',quantity=2,unitMinor=32},{id='water',quantity=3,unitMinor=21}},pc)==127)
assert(R.total(p,{{id='bread',quantity=2}},pc)==60)
assert(not R.total(p,{{id='bread',quantity=1,unitMinor=1}},pc))
assert(not R.total(p,{{id='bread',quantity=1,unitMinor=99}},pc))
assert(not R.total(p,{{id='bread',quantity=1,unitMinor=30},{id='water',quantity=1}},pc))
print('Dynamic price bounds, smoothing and frozen baskets passed')
