dofile('scene_rules.lua');dofile('config.lua');dofile('locations.lua')
local R,C=FrontierSceneRules,FrontierEvents
for town,loc in pairs(C.locations)do
 for _,p in ipairs(loc.shop)do
  local id=C.shopId(p);assert(id and C.shopHeadings[id],p.name)
  local a=R.shopPoint(p,C.shopHeadings[id]);assert(a.z==p.z and math.abs(math.sqrt((a.x-p.x)^2+(a.y-p.y)^2)-2.1)<.001)
 end
end
local a={};assert(not R.ropeSample(a,1000));assert(not R.ropeSample(a,1100));assert(R.ropeSample(a,1600));assert(not R.ropeExpired(a,6000));assert(R.ropeExpired(a,7000));assert(not R.ropeSample(a,8000))
print('shop-facing spawn anchors and lasso evidence freshness passed')

local tied={};assert(not R.ropeSample(tied,1000));assert(R.ropeSample(tied,1600));assert(not R.hogtieSample(tied,1700));assert(not R.hogtieSample(tied,1800));assert(R.hogtieSample(tied,2300));assert(not R.hogtieSample(tied,5000))
