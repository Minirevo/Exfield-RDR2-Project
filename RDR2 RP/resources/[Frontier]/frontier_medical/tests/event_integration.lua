-- Run by the existing Frontier medical CI (also usable from frontier_events).
local root='../frontier_events/'
for _,name in ipairs({'config.lua','locations.lua','scene_rules.lua','server.lua','client.lua','fugitive_server.lua','fugitive_client.lua','fxmanifest.lua'})do assert(loadfile(root..name),name)end
dofile(root..'config.lua');dofile(root..'locations.lua');dofile(root..'scene_rules.lua')
local R,C=FrontierSceneRules,FrontierEvents
local actor={}
R.healthSample(actor,0,true,0);R.healthSample(actor,0,true,1000);assert(not actor.live and not actor.confirmedDead)
R.healthSample(actor,200,false,2000);assert(not actor.live)
R.healthSample(actor,200,false,3000);assert(actor.live and actor.baseline==200)
R.healthSample(actor,200,true,6000);R.healthSample(actor,200,true,7000);assert(not actor.confirmedDead)
R.healthSample(actor,0,true,8000);assert(not actor.confirmedDead)
R.healthSample(actor,0,false,9000);assert(actor.deadSamples==0)
R.healthSample(actor,0,true,10000);R.healthSample(actor,0,true,11000);assert(actor.confirmedDead)
assert(R.deadReward(700)==105)
local group={0,0,0,0};for n=0,99 do local i=R.groupSize(n);group[i]=group[i]+1 end
assert(group[1]==50 and group[2]==30 and group[3]==15 and group[4]==5)
local profile=C.profiles.nervous
assert(R.fearOutcome(profile,profile.low,0,C.fear.holdMs)==nil)
assert(R.fearOutcome(profile,profile.low,C.fear.holdMs,C.fear.holdMs)=='surrender')
assert(R.fearOutcome(profile,profile.high+1,C.fear.holdMs,C.fear.holdMs)=='fight')
local count,seen=0,{}
for town,pools in pairs(C.locations)do
 for typ,points in pairs(pools)do for _,p in ipairs(points)do
  local key=('%f:%f'):format(p.x,p.y);assert(not seen[key],key);seen[key]=true;count=count+1
 end end
 for _,t in ipairs(C.templates)do if t.steps then
  local e={id='12345678123456781234567812345678',template=t.id,town=town,destination='',step=1}
  local p=C.sceneFor(e);assert(p and p.name and type(p.x)=='number')
 end end
end
assert(count==82,count)
print('Frontier event rules and Lua syntax OK')
