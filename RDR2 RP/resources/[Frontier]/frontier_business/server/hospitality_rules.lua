-- Pure game rules: all amounts are fictional cents/chips, never real money.
FrontierHospitalityRules={}
local R=FrontierHospitalityRules
local function int(n,lo,hi)return type(n)=='number' and n==n and n%1==0 and n>=lo and n<=hi end
R.int=int
-- The G action uses a live ticket scan, not a client-provided item or count.
function R.pickupPlan(orders,stock,carried,limit,otherBags)
 local result,byItem,total={}, {},0
 local available,covered,other={}, {},{}
 for _,bag in ipairs(otherBags or {})do local copy={};for k,v in pairs(bag)do copy[k]=math.max(0,math.floor(tonumber(v)or 0))end;other[#other+1]=copy end
 for k,v in pairs(stock or {})do available[k]=math.max(0,math.floor(tonumber(v)or 0))end
 for k,v in pairs(carried or {})do covered[k]=math.max(0,math.floor(tonumber(v)or 0))end
 for _,o in ipairs(orders)do
  local item=o.item_id;local n=math.max(0,math.floor(tonumber(o.quantity)or 0))
  -- Never split a ticket between two inventories: a colleague only covers
  -- a full remaining ticket. The collector may top up their own partial stack.
  local teammate=false
  if (covered[item]or 0)<n then for _,bag in ipairs(other)do if (bag[item]or 0)>=n then bag[item]=bag[item]-n;teammate=true;break end end end
  if teammate then goto nextTicket end
  local have=math.min(n,covered[item]or 0);covered[item]=(covered[item]or 0)-have
  local missing=n-have
  local take=missing<=math.min(available[item]or 0,limit-total) and missing or 0
  if missing>0 and take==0 then covered[item]=covered[item]+have end
  if take>0 then
   if not byItem[item]then local row={item=item,quantity=0};byItem[item]=row;result[#result+1]=row end
   byItem[item].quantity=byItem[item].quantity+take;available[item]=available[item]-take;total=total+take
  end
  if total>=limit then break end
  ::nextTicket::
 end
 return result,total
end
local profiles={
 {id='casual',minimum=100,maximum=350,rounds=3,stake=45,drink=35},
 {id='regular',minimum=200,maximum=750,rounds=5,stake=85,drink=65},
 {id='cautious',minimum=150,maximum=500,rounds=4,stake=55,drink=35},
 {id='competitive',minimum=250,maximum=1000,rounds=7,stake=125,drink=45},
 {id='impulsive',minimum=200,maximum=900,rounds=6,stake=155,drink=50},
 {id='wealthy',minimum=800,maximum=2000,rounds=6,stake=250,drink=70},
 {id='high_roller',minimum=2000,maximum=5000,rounds=8,stake=500,drink=75},
 {id='vip',minimum=4000,maximum=8000,rounds=8,stake=800,drink=85}
}
R.dailyCap=30000;R.premiumCap=10000;R.maxReserve=100000000
function R.choose(rep,quality,random,premiumAvailable)
 local n=random(1,1000)
 if premiumAvailable and rep>=65 and quality>=75 and n<=8 then return profiles[8]
 elseif premiumAvailable and rep>=35 and quality>=60 and n<=35 then return profiles[7]
 elseif premiumAvailable and rep>=15 and quality>=35 and n<=110 then return profiles[6] end
 return profiles[random(1,5)]
end
function R.new()
 return {cash=0,liability=0,guests={},tables={},day=0,sales=0,redemptions=0,wagers=0,visits=0,rounds=0,realized=0,history={},settings={npcServer=false,npcCook=true,pickup=''}}
end
function R.free(s)return s.cash-s.liability end
function R.rollDay(s,day)
 if s.day~=day then s.day=day;s.sales=0;s.redemptions=0;s.wagers=0;s.visits=0;s.rounds=0;s.realized=0 end
end
function R.valid(s)
 if type(s)~='table' or not int(s.cash,0,R.maxReserve) or not int(s.liability,0,s.cash) or type(s.guests)~='table' then return false end
 local owed=0
 for _,g in pairs(s.guests)do if not int(g.chips,0,R.maxReserve) then return false end;owed=owed+g.chips end
 return owed==s.liability
end
function R.table(s,id)
 local t=s.tables[id] or {open=true,min=10,max=200,game='house'}
 return t
end
function R.buy(s,budget,id,tableId,p,amount,t)
 if s.guests[id] or not int(amount,p.minimum,p.maximum) or amount>budget.remaining or s.cash+amount>R.maxReserve or R.free(s)<R.table(s,tableId).min then return false end
 if (p.id=='wealthy' or p.id=='high_roller' or p.id=='vip') and amount>budget.premium then return false end
 budget.remaining=budget.remaining-amount
 if p.id=='wealthy' or p.id=='high_roller' or p.id=='vip' then budget.premium=budget.premium-amount end
 s.cash=s.cash+amount;s.liability=s.liability+amount;s.sales=s.sales+amount;s.visits=s.visits+1;s.lifetimeVisits=(s.lifetimeVisits or 0)+1
 s.guests[id]={id=id,table=tableId,profile=p.id,chips=amount,bought=amount,rounds=0,maxRounds=p.rounds,stake=p.stake,drink=p.drink,expires=t+150,served=false,started=t,nextRound=t+25}
 return true
end
function R.cashOut(s,id,reason)
 local g=s.guests[id];if not g then return nil end
 s.cash=s.cash-g.chips;s.liability=s.liability-g.chips;s.redemptions=s.redemptions+g.chips
 local net=g.bought-g.chips;s.realized=s.realized+net
 local h={profile=g.profile,buyin=g.bought,cashout=g.chips,net=net,reason=reason,table=g.table}
 table.insert(s.history,1,h);while #s.history>20 do table.remove(s.history)end
 s.guests[id]=nil
 return h
end
function R.service(s,id,t)
 local g=s.guests[id];if not g or g.served then return false end
 g.served=true;g.maxRounds=math.min(10,g.maxRounds+2);g.expires=math.min(g.started+240,math.max(g.expires,t+65))
 return true
end
-- The house game is a bounded even-money abstract game with a 44% win,
-- 52% lose, 4% push distribution (one NPC-only simulated session).
-- No secret outcome adjustments based on the player/owner or accumulated losses.
function R.stepHouse(s,id,t,random)
 local g=s.guests[id];if not g then return false end
 local cfg=R.table(s,g.table)
 if not cfg.open or t>=g.expires or g.rounds>=g.maxRounds or g.chips<cfg.min or (g.profile=='cautious' and g.chips>=g.bought*1.35) then R.cashOut(s,id,'left');return true end
 if t<g.nextRound then return false end
 local stake=math.min(cfg.max,g.stake,g.chips,R.free(s))
 if stake<cfg.min then R.cashOut(s,id,'reserve_limit');return true end
 local roll=random(1,100)
 if roll<=44 then g.chips=g.chips+stake;s.liability=s.liability+stake elseif roll<=96 then g.chips=g.chips-stake;s.liability=s.liability-stake end
 g.rounds=g.rounds+1;g.nextRound=t+20;s.rounds=s.rounds+1;s.wagers=s.wagers+stake
 return true
end
-- Poker: guests wager against each other; a disclosed 5% rake is kept.
function R.stepPoker(s,ids,t,random)
 local players,stake,waiting={},nil,false
 for _,id in ipairs(ids)do
  local g=s.guests[id]
  if g then
   local c=R.table(s,g.table)
   if not c.open or t>=g.expires or g.rounds>=g.maxRounds or g.chips<c.min or (g.profile=='cautious' and g.chips>=g.bought*1.35)then R.cashOut(s,id,'left')
   elseif t>=g.nextRound then players[#players+1]=g;local n=math.min(c.max,g.stake,g.chips);stake=stake and math.min(stake,n)or n else waiting=true end
  end
 end
 if waiting then return false end
 if #players<2 then
  for _,g in ipairs(players)do R.cashOut(s,g.id,'table_closed')end
  return true
 end
 local pot=stake*#players;local rake=math.max(1,math.floor(pot*.05));local winner=players[random(1,#players)]
 for _,g in ipairs(players)do g.chips=g.chips-stake;g.rounds=g.rounds+1;g.nextRound=t+20 end
 winner.chips=winner.chips+pot-rake;s.liability=s.liability-rake;s.wagers=s.wagers+pot;s.rounds=s.rounds+1
 return true
end
