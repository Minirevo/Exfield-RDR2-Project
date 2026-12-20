dofile('resources/[Frontier]/frontier_business/server/hospitality_rules.lua')
local R=FrontierHospitalityRules
local function low(a,b)return a end
local function high(a,b)return b end
local p=R.choose(0,0,low,true);assert(p.id=='casual')
assert(R.choose(99,99,low,true).id=='vip')
assert(R.choose(99,99,low,false).id=='casual')
local s=R.new();local b={remaining=R.dailyCap,premium=R.premiumCap}
assert(not R.buy(s,b,'a','table',p,300,0),'unfunded reserve must reject')
s.cash=3000
assert(R.buy(s,b,'a','table',p,300,0))
assert(s.cash==3300 and s.liability==300 and R.free(s)==3000 and b.remaining==R.dailyCap-300)
assert(R.stepHouse(s,'a',25,low));assert(s.guests.a.chips==345 and s.liability==345 and R.free(s)==2955)
assert(R.service(s,'a',100) and s.guests.a.expires==165 and not R.service(s,'a',101))
assert(R.stepHouse(s,'a',45,function()return 80 end));assert(s.guests.a.chips==300)
assert(R.stepHouse(s,'a',65,high));assert(s.guests.a.chips==300 and R.valid(s))
local h=R.cashOut(s,'a','dismissed');assert(h.net==0 and s.cash==3000 and s.liability==0)
-- Wins cost real reserves; insufficient free funds cannot be promised.
s.cash=10;assert(R.buy(s,b,'a','table',p,100,0));R.stepHouse(s,'a',25,low)
assert(s.liability==110 and R.free(s)==0);R.stepHouse(s,'a',45,low)
assert(not s.guests.a and s.cash==0 and s.realized==-10 and R.valid(s))
-- Poker wagers transfer between NPCs, with only the stated rake remaining.
s=R.new();s.cash=500;s.tables.poker={open=true,min=10,max=200,game='poker'}
assert(R.buy(s,b,'a','poker',p,250,0));assert(R.buy(s,b,'b','poker',p,250,5))
assert(not R.stepPoker(s,{'a','b'},25,low));assert(s.guests.a and s.guests.b)
assert(R.stepPoker(s,{'a','b'},30,low));assert(s.liability==496 and R.free(s)==504)
R.cashOut(s,'a','restart');R.cashOut(s,'b','restart');assert(s.cash==504 and s.realized==4 and R.valid(s))
R.rollDay(s,123);assert(s.cash==504 and s.sales==0 and s.realized==0)
-- Many bounded randomized games: cash, liability, cap, and profit invariants.
math.randomseed(1001)
local wins,losses=0,0
for i=1,1000 do
 local v=R.new();v.cash=5000;local budget={remaining=R.dailyCap,premium=R.premiumCap}
 local profile=R.choose(99,99,math.random,true);local amt=profile.minimum
 assert(R.buy(v,budget,'a','table',profile,amt,0))
 for t=25,260,5 do R.stepHouse(v,'a',t,math.random);assert(R.valid(v));if not v.guests.a then break end end
 R.cashOut(v,'a','end');assert(v.liability==0 and v.cash==5000+v.realized and v.cash>=0)
 if v.realized>0 then wins=wins+1 elseif v.realized<0 then losses=losses+1 end
end
assert(wins>200 and losses>200)
print('PASS: funded chip buy-in, positive and negative results, limited reserve, drinks, 5% poker rake, daily reset, 1,000 randomized conservation checks')
