MarketFundingRules={}
local R=MarketFundingRules
local function int(n)return type(n)=='number' and n%1==0 and n>=0 end
function R.budget(pop,c)
 assert(int(pop) and int(c.hourlyPer100) and int(c.capHours) and c.capHours>=1,'Invalid budget policy')
 local hourly=math.floor(pop*c.hourlyPer100/100)
 local cap=hourly*c.capHours
 assert(hourly>0 and hourly<=100000 and cap<=400000,'Budget exceeds funding limits')
 return hourly,cap
end
function R.grant(balance,hourly,cap)
 assert(int(balance) and int(hourly) and int(cap),'Invalid funding amount')
 return math.min(hourly,math.max(0,cap-balance))
end
function R.key(typ,id,hour)
 if typ=='market_merchant' then return 'market:seed:'..id end
 assert(typ=='market_population' and int(hour),'Invalid funding key')
 return 'market:population:'..id..':'..math.floor(hour)
end
