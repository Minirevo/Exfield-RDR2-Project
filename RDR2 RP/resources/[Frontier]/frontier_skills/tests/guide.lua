dofile('rules.lua');dofile('guide.lua')
local R=SkillsRules
local count=0
local function near(a,b)assert(math.abs(a-b)<.0001,tostring(a)..' != '..tostring(b))end
for id in pairs(R.names)do
 count=count+1
 local s=R.describe(id,0);assert(s.id==id and s.level==1 and s.remaining==108 and s.nextThreshold==108)
 assert(s.training and s.description and s.xpSource and s.note)
 local max=R.describe(id,R.threshold(100));assert(max.level==100 and max.remaining==0 and max.nextLevel==nil)
 for _,b in ipairs(max.benefits)do near(b.current,b.maximum);near(b.current,b.next)end
end
assert(count==28)
assert(R.describe('thievery',0).status=='xp_only')
assert(R.describe('not_registered',0).status=='unlinked')
local function effect(s,id)for _,b in ipairs(s.benefits)do if b.id==id then return b end end end
local log=R.describe('logging',R.threshold(50));near(effect(log,'yield').current,40*49/99);near(effect(log,'wear').maximum,25)
local fish=R.describe('fishing',0);assert(#fish.benefits==1 and fish.benefits[1].id=='wear')
assert(not effect(R.describe('prospecting',0),'yield'))
assert(not effect(R.describe('herbalism',0),'window'))
assert(not effect(R.describe('gunsmithing',0),'npcQuality'))
local doc=R.describe('doctoring',0);near(effect(doc,'perfect').maximum,60);near(effect(doc,'acceptable').maximum,50)
assert(R.describe('transportation',0).status=='xp_only')
assert(R.describe('farming',0).status=='active')
for _,id in ipairs({'husbandry','construction'})do assert(R.describe(id,0).status=='unlinked' and #R.describe(id,0).benefits==0)end
print('28 skill guides, exact progression thresholds, maximum level and verified modifiers passed')
