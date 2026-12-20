local root='resources/[Frontier]/frontier_property/'
dofile(root..'config.lua');dofile(root..'shared/rules.lua')
local C,R=PropertyConfig,PropertyRules
local f=R.foundationFootprint({x=-2,y=-3},{x=4,y=5})
assert(f.x==1 and f.y==1 and math.abs(f.width-5.04)<.001)
local panels,short=R.foundationPanels({width=6,depth=4,x=1,y=2},2.5)
assert(#panels==10 and #short==0)
for _,v in ipairs(panels)do
 for _,sign in ipairs({-1,1})do
  local x,y=v.x+sign*v.dx*1.25,v.y+sign*v.dy*1.25
  assert(x>=-2-.001 and x<=4+.001 and y>=-.001 and y<=4+.001)
 end
end
panels,short=R.foundationPanels({width=6,depth=1,x=0,y=0},2.5);assert(#panels==6 and #short==2)
local e=C.Exteriors.workers_pair
local h,s,o=R.buildingTerrain(e,C,{['1']=0},{{model=C.FoundationWallModel,x=1,y=1,z=-1,heading=90}},{['1']={width=3,depth=2,x=0,y=0}})
assert(h and #s==1 and o['1'].depth==2)
assert(not R.buildingTerrain(e,C,{}, {},{['999']={width=3,depth=2,x=0,y=0}}))
assert(not R.buildingTerrain(e,C,{}, {},{['1']={width=300,depth=2,x=0,y=0}}))
assert(not R.linkable('property_wall_plank',C) and R.hospitalityPotential('property_wall_stone',C)=='none')
print('PASS: bounded wall panel tiling, outline calibration and validation, construction kits excluded from venue bonuses')
