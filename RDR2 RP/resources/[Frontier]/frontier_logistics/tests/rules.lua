dofile('config.lua')
dofile('shared/rules.lua')
local C,R=LogisticsConfig,LogisticsRules
assert(R.recoverQuantity(100)==90)
assert(R.recoverQuantity(1,function()return 1 end)==1)
local kept,lost=R.recoverQuantity(1,function()return 100 end)
assert(kept==0 and lost==1)
for n=1,10000 do
    local a,b=R.recoverQuantity(n,function()return 1 end)
    assert(a+b==n and a>=0 and b>=0)
end
assert(R.loadingSeconds(0,0,1)==0)
assert(R.loadingSeconds(400000,500,1)==34)
assert(R.loadingSeconds(400000,500,100)<34)
assert(R.fillCount(0,650000,5)==0)
assert(R.fillCount(650000,650000,5)==5)
assert(R.assemblyQuality({{quality=50,quantity=1},{quality=80,quantity=2}})==70)
assert(C.Models.crate==C.Models.recoveryCrate and not C.Models.timber)
for _,v in pairs(C.Wagons) do assert(v.horses>=1 and v.horses<=4 and v.grams>0 and v.slots>0) end
print('Logistics rules passed')

assert(R.repairQuote(100)==nil and R.repairQuote(0).logistics_axle==1)
assert(R.repairQuote(80).logistics_fittings==1 and not R.repairQuote(80).logistics_wheel)
assert(R.repairQuote(79).logistics_wheel==1)
assert(R.repairQuote(40).logistics_fittings==1)
assert(R.repairQuote(39).logistics_axle==1 and R.repairQuote(39).logistics_wheel==2)

local ranked=R.dispatchRank({{id='far',point={x=100,y=0,z=0},deadline=200},{id='near',point={x=5,y=0,z=0},deadline=300},{id='near-urgent',point={x=5,y=0,z=0},deadline=220},{id='expired',point={x=0,y=0,z=0},deadline=100}}, {x=0,y=0,z=0},100)
assert(#ranked==3 and ranked[1].id=='near-urgent' and ranked[2].id=='near' and ranked[3].id=='far')
print('Market dispatch distance/deadline ranking passed')

assert(not R.employmentTravelTime(1000,1));assert(not R.employmentTravelTime(1000,33));assert(R.employmentTravelTime(1000,34));assert(R.employmentTravelTime(0,5));assert(not R.employmentTravelTime(0,4));assert(not R.employmentTravelTime(100,7201));assert(not R.employmentTravelTime(-1,20));assert(not R.employmentTravelTime(math.huge,7200))
print('Company freight minimum travel and maximum transit duration passed')

local first=R.courierOffers(C.Depots[1],nil,1);assert(#first==3 and first[1].origin.id=='valentine');local nxt=R.courierOffers(first[1].destination,{origin=first[1].origin.id,destination=first[1].destination.id},2);assert(nxt[1].origin.id==first[1].destination.id and nxt[1].destination.id~='valentine');assert(first[3].bonus>=first[1].bonus)
