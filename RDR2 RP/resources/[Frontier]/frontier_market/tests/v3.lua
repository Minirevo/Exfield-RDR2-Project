-- Run from frontier_market with Lua 5.4.
dofile('v3_rules.lua')
local R=MarketV3Rules
assert(R.nextDue(100,60,0)==120)
assert(R.nextDue(100,60,15)==135)
local total=0
for i=0,19 do total=total+R.demand(100,.25,1,900,i) end
assert(total==5)
local offers={{id='cheap',price=20,stock=300,maxBatch=300,reputation=50},{id='expensive',price=40,stock=300,maxBatch=300,reputation=50}}
local lines,sold,budget=R.allocate(offers,100,10000,1)
assert(sold==100 and budget>=0)
local n={};for _,line in ipairs(lines) do n[line.offer.id]=line.quantity end
assert(n.cheap>n.expensive)
-- Simulate one thousand competing businesses; supply and money never overrun.
local large={}
for i=1,1000 do large[i]={id=tostring(i),price=5+i%80,stock=i%150,maxBatch=60,reputation=i%100} end
for seed=1,100 do
 local result,count,left=R.allocate(large,2000,10000,seed)
 local cost,quantity=0,0
 for _,line in ipairs(result) do assert(line.quantity<=line.offer.stock and line.quantity<=60 and line.quantity>0);cost=cost+line.quantity*line.offer.price;quantity=quantity+line.quantity end
 assert(count==quantity and count<=2000 and cost+left==10000 and left>=0)
end
print('Economy V3: allocation, demand and deadline tests passed')
