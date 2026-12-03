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
