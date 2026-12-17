dofile('config.lua');dofile('rules.lua')
local R=GatherRules
local m=R.quality('steel',97,'Smith')
assert(m.maxUses==396 and math.abs(m.yield-1.8)<.0001 and m.condition==100)
assert(R.quality('iron',10,'Smith').maxUses==78)
local skill={yield=1,rare=1,wear=1,window=1}
local item,poor=R.reward('logging',{x=0,y=0},0,skill,nil,.5)
local _,great=R.reward('logging',{x=0,y=0},1,skill,nil,.5)
assert(item=='wood' and great>poor)
assert(R.key('logging',12,12,12)==R.key('logging',12.2,12.2,12.2))
assert(R.key('logging',12,12,12)~=R.key('mining',12,12,12))
print('gathering rules passed')

local p={x=0,y=0,z=0}
assert(R.inReach('logging',p,{x=4,y=0,z=0}))
assert(R.inReach('logging',p,{x=5,y=0,z=-5}))
assert(R.inReach('logging',p,{x=7,y=0,z=0}))
assert(R.inReach('logging',p,{x=0,y=0,z=-8}))
assert(not R.inReach('logging',p,{x=9,y=0,z=0}))
assert(not R.inReach('logging',p,{x=0,y=0,z=-11}))
assert(R.treeOriginNearby(p,{x=5,y=0,z=-5}))
assert(not R.treeOriginNearby(p,{x=7,y=0,z=0}))
assert(not R.treeOriginNearby(p,{x=0,y=0,z=-8}))
assert(R.inReach('mining',p,{x=7,y=0,z=-5}))
assert(not R.inReach('mining',p,{x=9,y=0,z=0}))
assert(not R.inReach('mining',p,{x=0,y=0,z=-8}))

local duration,round,sweep,width,labels=GatherRules.workTiming('logging',1)
assert(#labels==3 and duration==round*3 and sweep==3000)
assert(GatherRules.strikeScore(1500,1,round,sweep,.5,.15)==1)
assert(GatherRules.strikeScore(round+1950,2,round,sweep,.5,.15)>.24)
assert(GatherRules.strikeScore(round+1951,2,round,sweep,.5,.15)==0)
assert(GatherRules.captureTime(1570,1500,70)==1500)
assert(GatherRules.captureTime(2000,1500,70)==nil)
assert(GatherRules.workScore({targets={.5,.5,.5},hits={[1]=1,[3]=.5}})==.5)
assert(GatherConfig.actions.herbalism.tool=='sickle')
assert(GatherConfig.herbs.rdr_bush_ficus_aa_sim=='gather_herbs')
assert(GatherConfig.herbs.rdr_bush_sumac_aa_sim=='gather_herbs')
assert(GatherConfig.herbs.rdr_bush_mang_aa_sim=='gather_herbs')
assert(not GatherConfig.herbs.p_tree_apple_01 and not GatherConfig.herbs.crp_cotton_bd_sim and not GatherConfig.herbs.unlisted_decorative_bush)
local herbCount=0
for _,reward in pairs(GatherConfig.herbs) do herbCount=herbCount+1;assert(GatherConfig.items[reward], 'Plant reward must be a registered gather item') end
assert(herbCount==14)
assert(GatherConfig.items[R.reward('herbalism',{item=GatherConfig.herbs.rdr_bush_ficus_aa_sim},.65,skill,nil,.5)])
assert(GatherRules.focusScore({x=0,y=0},{x=0,y=2},{x=0,y=1},'logging')==2)
assert(GatherRules.focusScore({x=0,y=0},{x=0,y=-2},{x=0,y=1},'logging')>2)
print('Gathering work stages and focus passed')

assert(R.nodeKey('logging',10,10,10,123)~=R.nodeKey('logging',11,10,10,123))
assert(R.nodeKey('logging',10,10,10,123)~=R.nodeKey('logging',10,10,10,124))
assert(R.sameTree({x=10,y=10,z=10,model='123'},{x=10.2,y=10,z=10,model=123}))
assert(not R.sameTree({x=10,y=10,z=10,model=123},{x=11,y=10,z=10,model=123}))

assert(R.renewable('logging') and R.renewable('mining'))
assert(not R.renewable('herbalism') and not R.renewable('prospecting'))
assert(R.staticTreeMaterial(-1775485061) and R.staticTreeMaterial(2519482235))
assert(not R.staticTreeMaterial(0) and not R.staticTreeMaterial('2519482235'))
assert(R.inReach('logging',p,{x=2,y=0,z=1,material=2519482235}))
assert(not R.inReach('logging',p,{x=4,y=0,z=1,material=2519482235}))
local a={material=2519482235,entity=4,height=.55,point={x=1,y=0,z=.55}}
local b={material=2519482235,entity=4,height=1.1,point={x=1.1,y=0,z=1.1}}
assert(R.trunkPair(a,b));b.point.x=2;assert(not R.trunkPair(a,b))
GatherConfig.strictSurvey=true;assert(not R.staticTreeMaterial(-1775485061));GatherConfig.strictSurvey=false
print('Repeatable resources and mature tree material passed')
