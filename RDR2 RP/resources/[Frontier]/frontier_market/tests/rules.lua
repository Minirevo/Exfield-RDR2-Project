dofile('config.lua');dofile('rules.lua')
local C,R=MarketConfig,MarketRules
local a=R.project(C,nil,{},100)
assert(a.mode=='observation' and a.epoch==100)
local n,p,m=0,0,0
for _ in pairs(a.regions) do n=n+1 end
for _ in pairs(a.products) do p=p+1 end
for _ in pairs(a.merchants) do m=m+1 end
assert(n==7 and p==16 and m==17)
assert(R.epoch(900,C)==1)
local v=a.regions.valentine.items.bread
local b=R.project(C,a,{valentine={bread={offers=1000}}},9999)
local z=b.regions.valentine.items.bread
local c=R.project(C,a,{},101)
assert(z.shadowStock==c.regions.valentine.items.bread.shadowStock)
assert(z.offers==1000 and z.requests==0)
assert(z.reference<c.regions.valentine.items.bread.reference)
assert(math.abs(z.reference-v.reference)<=v.reference*C.priceStep+.001)
for i=1,100 do a=R.project(C,a,{},100+i) end
for _,r in pairs(a.regions) do for id,item in pairs(r.items) do
 assert(item.shadowStock>=0 and item.shadowStock<=item.target*2+.01)
 assert(item.reference>=C.products[id].base*C.priceFloor-.001 and item.reference<=C.products[id].base*C.priceCeiling+.001)
 assert(item.availability>=0 and item.availability<=100)
end end
print('Market observation rules passed')
