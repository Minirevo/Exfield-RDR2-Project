dofile('crime_config.lua');dofile('crime_rules.lua')
local R=SheriffCrimeRules
for _,v in ipairs({{0,0,0},{10,1,0},{25,2,350},{60,3,1200},{120,4,3000},{200,5,7500}})do local s,b=R.level(v[1]);assert(s==v[2] and b==v[3])end
assert(R.points(195,'pickpocket')==200);assert(R.points(0,'fake')==nil)
assert(R.visible(3,'valentine','valentine'));assert(not R.visible(3,'valentine','rhodes'));assert(R.visible(4,'valentine','rhodes'))
assert(R.hit(700,1,700,230));assert(not R.hit(10,1,1250,230));assert(R.hit(2500,2,700,230))
assert(R.facing(0,{x=0,y=0},{x=0,y=5}));assert(not R.facing(0,{x=0,y=0},{x=0,y=-5}))
assert(R.loot(1)=='outlaw_tobacco' and R.loot(100)=='outlaw_bonds')
print('Wanted thresholds, regional visibility, pickpocket timing and loot passed')
