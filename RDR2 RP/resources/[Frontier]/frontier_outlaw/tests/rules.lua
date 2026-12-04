dofile('config.lua');dofile('rules.lua')
local R=OutlawRules
assert(R.share(65,65)==65 and R.share(65,130)==50 and R.share(100,300)==33)
assert(R.protection(60,100,74) and not R.protection(59,100,0) and not R.protection(70,99,0) and not R.protection(90,500,75))
assert(R.policeAllowed(false,0,1) and not R.policeAllowed(true,0,1) and R.policeAllowed(true,1,1))
local a,b=R.feud('z','a');assert(a=='a' and b=='z')
for _,d in pairs(OutlawConfig.goods)do
 for n=0,d.max do local buy,sell=R.price(d.price,n,d.max-n,d.max);assert(buy>sell and sell>0)end
end
local n=R.npc('Silas','Crowley','Ambitious',4,function(a,b)return a end)
assert(n.name=='Silas Crowley' and n.rank==4 and n.combat==35 and n.grudge==0)
assert(R.standing(600)=='Notorious' and R.feudLabel(90)=='Leadership challenge')
print('Outlaw influence, police gates, market spreads and NPC rules passed')

assert(R.raidStatus(1200,0,100)=='available')
local state,seconds=R.raidStatus(1200,160,100);assert(state=='cooldown' and seconds==60)
assert(R.raidStatus(99,0,100)=='depleted')
assert(R.npcRaidAmount(200,350,175)==25 and R.npcRaidAmount(100,350,175)==0 and R.npcRaidAmount(1200,350,175)==350)

assert(R.raidStep(10,20,true,true,true,true)=='wait')
assert(R.raidStep(20,20,true,true,true,true)=='complete')
assert(R.raidStep(20,20,true,false,true,true)=='abort')
assert(R.raidStep(20,20,false,true,true,true)=='abort')
assert(R.raidStep(20,20,true,true,false,true)=='abort')
assert(R.raidStep(20,20,true,true,true,false)=='abort')
assert(R.raidStep(111,20,true,true,true,true)=='abort')
dofile('../frontier_interaction/rules.lua')
local function target(key,priority)return {key=key,x=0,y=0,z=0,range=5,priority=priority}end
local pos={x=0,y=1,z=0};local forward={x=0,y=-1,z=0}
local ranked=FrontierInteractionRules.rank({target('raid',-1),target('shop',0)},pos,pos,forward);assert(ranked[1].target.key=='shop')
ranked=FrontierInteractionRules.rank({target('raid',1),target('shop',0)},pos,pos,forward);assert(ranked[1].target.key=='raid')

local settings=OutlawConfig.intimidation
assert(R.fearStep(0,true,false,settings)==11)
assert(R.fearStep(90,true,true,settings)==100)
assert(R.fearStep(3,false,false,settings)==0)
assert(R.fearStage(65,65)=='complying' and R.fearStage(40,65)=='frightened')
assert(not R.canDemand(64,65,100,3000,true))
assert(not R.canDemand(80,65,3001,3000,true))
assert(not R.canDemand(80,65,100,3000,false))
assert(R.canDemand(80,65,100,3000,true))

assert(OutlawConfig.targets.valentine.robbery and OutlawConfig.targets.valentinegunstore.robbery)
assert(OutlawConfig.targets.valentinegunstore.threshold>OutlawConfig.targets.valentine.threshold)
assert(OutlawConfig.targets.bank_valentine.robbery==false and OutlawConfig.targets.bank_valentine.resource=='frontier_bank')
for id,v in pairs(OutlawConfig.targets)do assert(OutlawConfig.towns[v.town] and v.reach>0 and v.threshold<=100,id)end

local count=0
for id,t in pairs(OutlawConfig.targets)do if t.robbery then count=count+1;assert(t.cash and t.cash.capacity>=t.cash.majorMax,id)end end
assert(count==18)
local cash=OutlawConfig.shopCash.general
assert(R.shopReward(cash,6000,false,function(lo,hi)return hi end)==1800)
assert(R.shopReward(cash,799,false)==nil)
assert(R.shopReward(cash,3000,true,function(lo,hi)return hi end)==3000)
