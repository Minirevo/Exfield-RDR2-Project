dofile('config.lua');dofile('funding_rules.lua')
local C,R=MarketConfig,MarketFundingRules
local hourly,cap=R.budget(300,C.funding)
assert(hourly==600 and cap==2400)
assert(R.grant(0,hourly,cap)==600)
assert(R.grant(2200,hourly,cap)==200)
assert(R.grant(2400,hourly,cap)==0)
assert(R.grant(3000,hourly,cap)==0)
assert(R.key('market_population','valentine',10)=='market:population:valentine:10')
assert(R.key('market_merchant','valentine_store',0)=='market:seed:valentine_store')
local sum=0
for _,r in pairs(C.regions) do local h=R.budget(r.population,C.funding);sum=sum+h end
assert(sum==5260)
local balance=0
for i=1,100 do balance=balance+R.grant(balance,hourly,cap) end
assert(balance==cap)
print('Market funding rules passed')
