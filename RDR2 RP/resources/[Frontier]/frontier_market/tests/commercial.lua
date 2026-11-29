dofile('config.lua');dofile('exchange_rules.lua')
local C,R=MarketConfig,MarketExchangeRules
for item,d in pairs(C.harbour.items) do
 assert(R.ask(d.ask,0,d.cap,d.bid)>d.bid,item..' import spread at zero stock')
 assert(R.ask(d.ask,d.cap,d.cap,d.bid)>d.bid,item..' import spread at full stock')
end
for _,p in pairs(C.primary) do for item,d in pairs(p.items) do
 assert(R.ask(d.ask,d.cap,d.cap,nil)<C.harbour.items[item].bid,item..' export margin')
end end
assert(C.commercial.freightWait>0 and C.commercial.freightPickup>C.commercial.freightWait)
assert(C.wholesaleManufacturers.valentine_baker.ask<C.harbour.items.bread.bid)
print('Commercial price hierarchy and route policy passed')
