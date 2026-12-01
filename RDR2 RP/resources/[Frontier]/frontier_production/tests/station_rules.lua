dofile('../frontier_gathering/config.lua')
dofile('../frontier_gathering/rules.lua')
json={encode=function(v)return string.format('%q',v) end}
dofile('stations.lua')
local R=StationRules
assert(R.npcQuality(42,function(lo,hi)assert(lo==0 and hi==42);return hi end)==42)
assert(R.npcQuality(100,function(lo,hi)return lo end)==0)
assert(R.manualQuality(100,1,75)==95)
assert(R.manualQuality(0,0,0)==0)
assert(R.score(800,.5)==1)
local m=R.materials(StationConfig.recipes.saw,3)
assert(m[1].id=='wood' and m[1].count==6)
assert(R.outputs(StationConfig.recipes.saw,3,1,'npc',0,75,'test')[1].count==9)
local count=0
for _,r in pairs(StationConfig.recipes) do assert(r.manual>0 and r.npc>=r.manual and next(r.inputs));count=count+1 end
assert(count>=40)
print('Station rules OK: '..count..' recipes')

for _,mat in ipairs({'crude','iron','steel','hardened'}) do for q=0,100 do assert(R.encodeTool(mat,q,'Test')==GatherRules.encodeQuality(mat,q,'Test')) end end

assert(StationConfig.recipes.nails.rounds==1)
assert(StationConfig.recipes.tool_pickaxe_crude.rounds==2)
assert(StationConfig.recipes.tool_pickaxe_iron.rounds==3)
assert(StationConfig.recipes.tool_pickaxe_steel.rounds==4)
assert(StationConfig.recipes.tool_pickaxe_hardened.rounds==5)
for _,r in pairs(StationConfig.recipes) do assert(r.rounds>=1 and r.rounds<=5 and r.manual==r.rounds*StationConfig.roundMs/1000) end
assert(R.roundScore(1200,1,3000,2400,.5)==1)
assert(R.roundScore(4200,2,3000,2400,.5)==1)
assert(R.roundScore(1200,2,3000,2400,.5)==nil)
assert(R.roundScore(2700,1,3000,2400,.5)==nil)
assert(R.batchScore({[1]=1,[3]=.5,[4]=1},1,2)==.5)
assert(R.batchScore({[1]=1,[3]=.5,[4]=1},2,2)==.75)
local results=R.outputs(StationConfig.recipes.tool_pickaxe_iron,2,100,'manual',{0,1},75,'Test')
assert(#results==2 and results[1].metadata==R.encodeTool('iron',55,'Test') and results[2].metadata==R.encodeTool('iron',95,'Test'))
assert(R.materials(StationConfig.recipes.nails,10)[1].count==10)
print('Manual batch and round rules passed')

local easy=StationConfig.recipes.nails
local hard=StationConfig.recipes.tool_pickaxe_hardened
local _,es,ew=R.timing(easy,1);local _,hs,hw=R.timing(hard,1);local _,_,expert=R.timing(hard,100)
assert(es>hs and ew>hw and expert>hw)
assert(R.roundScore(hs*.5,1,hs+600,hs,.5,hw)==1)
assert(R.roundScore(hs*.7,1,hs+600,hs,.5,hw)==0)
dofile('gunsmith_catalog.lua');dofile('gunsmith.lua')
local gun=StationConfig.recipes.craft_weapon_cattleman
assert(gun.manualOnly and gun.rounds==7)
local d={name='Test',materials={body='iron',balance='steel',finish='copper'},cosmetics={}}
local design=assert(GunCraft.design(gun,d));assert(design.inputs.iron_ingot==1 and design.inputs.gather_steel==1 and design.inputs.prod_copper==1)
d.cosmetics={frame=999999999};assert(not GunCraft.design(gun,d))
print('Difficulty and gunsmith design validation passed')

-- Both green-zone boundaries are successful, adjacent positions are not.
assert(R.roundScore(1410,1,10000,3000,.5,.03)>.24)
assert(R.roundScore(1590,1,10000,3000,.5,.03)>.24)
assert(R.roundScore(1409,1,10000,3000,.5,.03)==0)
assert(R.roundScore(1591,1,10000,3000,.5,.03)==0)
assert(R.strikeElapsed(1660,1590,70)==1590)
assert(R.strikeElapsed(1660,1000,70)==nil)
assert(R.strikeElapsed(1500,1590,70)==nil)
assert(R.strikeElapsed(1500,1000,1000)==nil)
assert(R.strikeElapsed(1500,-1,10)==nil)
print('Green zone edges and bounded timing compensation passed')

-- New work modes share the original round clock and server scoring.
local qs=R.qteChallenges(StationConfig.recipes.saw,{.5},.15)[1];assert(qs.mode=='rhythm')
local st={};local ok,score,done,steps=R.qteInput(qs,st,280,1000,'down','SPACE')
assert(ok and score==.5 and not done and steps==1)
ok,score,done,steps=R.qteInput(qs,st,720,1000,'down','SPACE');assert(ok and score==1 and done and steps==2)
assert(not R.qteInput(qs,st,800,1000,'down','SPACE'))
local hold=R.qteChallenges(StationConfig.recipes.extract,{.5},.15)[1];assert(hold.mode=='hold')
st={};assert(not R.qteInput(hold,st,525,1000,'up','SPACE'))
assert(R.qteInput(hold,st,100,1000,'down','SPACE'))
ok,score,done=R.qteInput(hold,st,625,1000,'up','SPACE');assert(ok and math.abs(score-1)<.00001 and done)
local seq=R.qteChallenges(StationConfig.recipes.tonic,{.5},.15,function()return 1 end)[1]
assert(seq.mode=='sequence' and seq.keys[3]=='E')
st={};for i,pos in ipairs(seq.positions)do ok,score,done=R.qteInput(seq,st,math.floor(pos*1000),1000,'down',seq.keys[i]);assert(ok)end
assert(done and score>.99)
assert(R.qteMode(StationConfig.recipes.craft_weapon_cattleman)=='precision')
assert(not R.qteInput(seq,{},-1,1000,'down','SPACE'))
print('Production rhythm, pressure, sequence and precision validation passed')
