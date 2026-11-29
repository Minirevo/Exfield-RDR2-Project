dofile('config.lua')
dofile('specialty_rules.lua')
local R,C=MarketSpecialtyRules,MarketConfig
local weapon={crafted=true,quality=85,condition=100,loaded=0,craftStats={durability=110,handling=105,service=100},cosmetics={finish='Gold'}}
local tool={quality=70,condition=100,maxUses=100,uses=100}
local horse={breed='morgan',genes={speed=50,stamina=55,health=60},health=100,training=40}
assert(R.category('weapon_cattleman',weapon)=='weapon')
assert(not R.category('weapon_cattleman',{condition=100}))
weapon.loaded=1;assert(not R.category('weapon_cattleman',weapon));weapon.loaded=0
assert(R.category('gather_axe_steel',tool)=='tool')
assert(not R.category('gather_fish',tool))
local a,p=R.quote('weapon','weapon_cattleman',weapon,'saint_denis')
assert(a>0 and p=='collector')
local b=R.quote('weapon','weapon_cattleman',weapon,'valentine')
assert(a>b)
local t=R.quote('tool','gather_axe_steel',tool,'annesburg')
tool.uses=50;assert(R.quote('tool','gather_axe_steel',tool,'annesburg')<t);tool.uses=100
assert(R.quote('horse','a_c_horse_morgan_bay',horse,'valentine')>0)
horse.health=60;assert(not R.quote('horse','a_c_horse_morgan_bay',horse,'valentine'));horse.health=100
local r={category='weapon',profile='collector',min_quality=75,min_condition=95}
assert(R.commissionMatch(r,'weapon_cattleman',weapon))
weapon.cosmetics={};assert(not R.commissionMatch(r,'weapon_cattleman',weapon));weapon.cosmetics={finish='Gold'}
weapon.quality=60;assert(not R.commissionMatch(r,'weapon_cattleman',weapon));weapon.quality=85
assert(R.commissionMatch({category='horse',profile='rancher',min_quality=50,min_condition=90},'horse',horse))
assert(R.commissionMatch({category='tool',profile='worker',min_quality=50,min_condition=90},'gather_axe_steel',tool))
tool.uses=70;assert(not R.commissionMatch({category='tool',profile='worker',min_quality=50,min_condition=90},'gather_axe_steel',tool))
local caps=C.specialty.caps
assert(R.available('weapon',0,0,0,3000,caps))
assert(not R.available('weapon',caps.weapon.units,0,0,3000,caps))
assert(not R.available('weapon',0,caps.weapon.identical,0,3000,caps))
assert(not R.available('weapon',0,0,caps.weapon.budget,3000,caps))
assert(R.reputation(0)==50 and R.reputation(12)==62 and R.reputation(-100)==0 and R.reputation(100)==100)
assert(C.specialty.wallet.initial<=C.specialty.wallet.cap and C.specialty.wallet.cap>=6500)
for region,d in pairs(C.specialty.commissions.institutional) do
 assert(C.regions[region] and d.units>1 and d.units<=caps[d.category].units and d.units*d.amount<=caps[d.category].budget)
end
print('Specialty valuation, condition, commissions, reputation and saturation passed')
