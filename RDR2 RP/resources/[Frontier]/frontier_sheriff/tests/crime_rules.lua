dofile('crime_config.lua');dofile('crime_rules.lua')
local R=SheriffCrimeRules
for _,v in ipairs({{0,0,0},{10,1,0},{25,2,350},{60,3,1200},{120,4,3000},{200,5,7500}})do local s,b=R.level(v[1]);assert(s==v[2] and b==v[3])end
assert(R.points(195,'pickpocket')==200);assert(R.points(0,'fake')==nil)
assert(R.visible(3,'valentine','valentine'));assert(not R.visible(3,'valentine','rhodes'));assert(R.visible(4,'valentine','rhodes'))
assert(R.hit(700,1,700,230));assert(not R.hit(10,1,1250,230));assert(R.hit(2500,2,700,230))
assert(R.facing(0,{x=0,y=0},{x=0,y=5}));assert(not R.facing(0,{x=0,y=0},{x=0,y=-5}))
assert(R.loot(1)=='outlaw_tobacco' and R.loot(100)=='outlaw_bonds')
print('Wanted thresholds, regional visibility, pickpocket timing and loot passed')

local models={[0x838f50ce]=true}
assert(R.hash(-2087759666)==0x838f50ce or R.hash(0x838f50ce-0x100000000)==0x838f50ce)
local signed=0x838f50ce-0x100000000
assert(R.civilian(signed,5,nil,0x838f50ce,5,true,models))
assert(R.civilian(signed,0,nil,0x838f50ce,5,false,models))
assert(R.civilian(0,5,nil,0x838f50ce,5,true,models))
assert(R.civilian(0,0,nil,0x838f50ce,5,true,models))
assert(not R.civilian(0,5,nil,0x838f50ce,5,false,models))
assert(not R.civilian(0,7,nil,0x838f50ce,5,true,models))
assert(not R.civilian(signed,7,nil,0x838f50ce,5,true,models))
assert(not R.civilian(12345,5,nil,0x838f50ce,5,true,models))
assert(not R.civilian(signed,5,false,0x838f50ce,5,true,models))
assert(not R.civilian(0,0,nil,0x838f50ce,0,true,models))
print('RedM civilian network compatibility and rejection checks passed')

assert(R.xyz({x=1,y=2,z=3}).z==3);assert(not R.xyz({x=0/0,y=0,z=0}));assert(not R.xyz({x=1,y=2,z=10001}))
assert(R.localEligible('missing',0x838f50ce,4,models))
assert(not R.localEligible('dead',0x838f50ce,4,models));assert(not R.localEligible('not_ped type=2',0x838f50ce,4,models));assert(not R.localEligible('missing',0x838f50ce,7,models))
assert(R.localKey(0x838f50ce,{x=1,y=1,z=1})==R.localKey(0x838f50ce,{x=2,y=2,z=2}))
print('Local ambient fallback bounds passed')
