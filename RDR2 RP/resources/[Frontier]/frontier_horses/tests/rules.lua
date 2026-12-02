dofile('config.lua');dofile('rules.lua')
local h={age=345600,health=100,gear={}}
assert(not HorseRules.ride(h));h.gear.saddle='horse_saddle';assert(HorseRules.ride(h));h.listed=100;assert(not HorseRules.ride(h));h.listed=nil
assert(HorseRules.draft(h,'a_c_horse_shire_darkbay'));assert(not HorseRules.draft(h,'a_c_horse_morgan_bay'));assert(HorseRules.id('1'));assert(not HorseRules.id('bad!'));print('Horse rules passed')

local R=HorseRules
for site in pairs(HorseConfig.market.regions) do
 for i=1,100 do local d=R.makeOffer(site);assert(d.price>0 and HorseConfig.appearance[d.model] and #d.tags==2 and d.age>=HorseConfig.adultAge and d.genes.speed<=88) end
end
assert(R.rentalQuote(35,300,4)==440 and not R.rentalQuote(35,300,3))
local refund,debt=R.rentalRefund({rate=35,deposit=300,fee=140,expires=14400,value=3000},3600,100)
assert(refund==405 and debt==0)
h.rental={};assert(not R.draft(h,'a_c_horse_shire_darkbay'))
print('Individual stock and horse rental rules passed')
