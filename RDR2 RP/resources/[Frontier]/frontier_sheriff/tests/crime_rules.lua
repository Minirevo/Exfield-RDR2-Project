dofile('crime_config.lua');dofile('crime_rules.lua')
local R=SheriffCrimeRules
for _,v in ipairs({{0,0,0},{10,1,0},{25,2,350},{60,3,1200},{120,4,3000},{200,5,7500}})do local s,b=R.level(v[1]);assert(s==v[2] and b==v[3])end
assert(R.points(195,'pickpocket')==200);assert(R.points(0,'fake')==nil)
assert(R.visible(3,'valentine','valentine'));assert(not R.visible(3,'valentine','rhodes'));assert(R.visible(4,'valentine','rhodes'))
assert(R.hit(700,1,700,230));assert(not R.hit(10,1,1250,230));assert(R.hit(SheriffCrimeConfig.roundMs+700,2,700,230))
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

-- Exact RedM reports from live Valentine test: client ambient 4 / server mission 6.
local liveModels={[1124384604]=true,[2505110609]=true,[3697604759]=true}
for _,v in ipairs({{1124384604,1124384604},{-1789856687,2505110609},{-597362537,3697604759}})do
 assert(R.civilian(v[1],6,nil,v[2],4,true,liveModels))
 assert(not R.civilian(v[1],6,nil,v[2],4,false,liveModels))
 assert(not R.civilian(v[1],6,nil,v[2],6,true,liveModels))
 assert(not R.civilian(v[1],6,false,v[2],4,true,liveModels))
 assert(not R.civilian(v[1],7,nil,v[2],4,true,liveModels))
 assert(R.clientPopulation(6,v[1],{model=v[2],population=4},liveModels))
 assert(not R.clientPopulation(6,v[1],nil,liveModels))
end
assert(not R.civilian(0,6,nil,1124384604,4,true,liveModels))
assert(not R.civilian(1124384604,6,nil,2505110609,4,true,liveModels))
assert(not R.civilian(12345,6,nil,12345,4,true,liveModels))
assert(not R.clientPopulation(6,1124384604,{model=2505110609,population=4},liveModels))
print('Live population 4 to 6 transition regression passed')

assert(R.witnessChance(2,false)==25 and R.witnessChance(6,false)==25 and R.witnessChance(10,false)==10 and R.witnessChance(13,false)==0)
assert(R.witnessChance(2,true)==10 and R.witnessChance(10,true)==3 and R.witnessChance(13,true)==0)
assert(R.victimChance(false,false,false)==100 and R.victimChance(true,true,false)==5 and R.victimChance(true,false,false)==15 and R.victimChance(true,true,true)==5)
assert(R.precise(800,1,800,280) and not R.precise(1200,1,800,280) and R.hit(1200,1,800,280))
assert(not R.precise(1400,1,800,280))
assert(R.hitCount({true,false})==1 and R.hitCount({true,true})==2 and R.hitCount({})==0)
print('Pickpocket witness distance and score passed')

assert(R.violenceOffence(false,false)=='assault' and R.violenceOffence(true,false)=='murder' and R.violenceOffence(true,true)=='officer_attack')
assert(R.violenceProgress(nil,false)=='hurt' and R.violenceProgress('hurt',false)==nil and R.violenceProgress('hurt',true)=='dead' and R.violenceProgress('dead',true)==nil)
assert(not R.assetMoved({x=0,y=0,z=0},{x=1,y=1,z=0}) and R.assetMoved({x=0,y=0,z=0},{x=8,y=0,z=0}))
print('Automatic offence classification, duplicate suppression and asset movement checks passed')

assert(R.patrolPoints(0,'pickpocket',true)==25 and R.patrolPoints(0,'assault',true)==25)
assert(R.patrolPoints(0,'weapon_display',true)==10 and R.patrolPoints(60,'pickpocket',true)==70)
local n,mode=R.npcResponse(3);assert(n==1 and mode=='capture');n,mode=R.npcResponse(4);assert(n==2 and mode=='lethal');assert(R.npcResponse(5)==3 and R.npcResponse(2)==1)
assert(R.npcSpawnDistance(35) and not R.npcSpawnDistance(3) and not R.npcSpawnDistance(90))
print('NPC law response and guaranteed patrol report thresholds passed')

assert(R.decaySeconds[5]==1800 and R.decayEligible(3,'valentine','rhodes',true,false,true))
assert(not R.decayEligible(3,'valentine','valentine',false,false,true) and not R.decayEligible(5,'valentine','rhodes',true,false,true))
assert(not R.decayEligible(2,'valentine','rhodes',false,true,true) and R.surrenderSeconds(5)==360)

assert(not R.reportableInjury(false,false,false,100,100,0));assert(not R.reportableInjury(false,false,false,98,100,2));assert(R.reportableInjury(false,true,false,90,100,10));assert(R.reportableInjury(true,false,false,0,100,0));print('Collision filtering and two-star capture passed')
