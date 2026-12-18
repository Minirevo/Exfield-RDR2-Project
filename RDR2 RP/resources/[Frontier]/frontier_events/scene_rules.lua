-- Shared, pure encounter rules; deterministic choices survive event restoration.
FrontierSceneRules={}
local R=FrontierSceneRules
function R.seed(id,offset)
 local n=tonumber(id:sub(1,8),16) or 0
 return (n+(offset or 0)*7919)%2147483647
end
function R.groupSize(seed)
 local n=seed%100
 return n<50 and 1 or n<80 and 2 or n<95 and 3 or 4
end
function R.profile(seed)
 local n=seed%100
 return n<22 and 'coward' or n<50 and 'nervous' or n<70 and 'aggressive' or n<87 and 'hostile' or 'experienced'
end
function R.fearOutcome(profile,fear,holdMs,required)
 if fear>profile.high then return profile.armed and 'fight' or 'flee' end
 if fear>=profile.low and holdMs>=required then return 'surrender' end
 return nil
end
-- A zero or unavailable server health value on first replication is not a death.
-- Require an initialized, previously alive actor and two consecutive death samples.
function R.healthSample(a,health,dead,now)
 if type(health)~='number' or health~=health or health<0 or health>10000 or type(dead)~='boolean' then return end
 if not a.live then
  if health>0 and not dead then
   a.liveSamples=(a.liveSamples or 0)+1
   if a.liveSamples>=2 then a.live=true;a.liveAt=now;a.baseline=health end
  else a.liveSamples=0 end
  return
 end
 if dead and (health<=0 or health<a.baseline) and now-(a.liveAt or now)>=2000 then a.deadSamples=(a.deadSamples or 0)+1
 else a.deadSamples=0 end
 a.health=health
 if a.deadSamples>=2 then a.confirmedDead=true end
end
function R.deadReward(reward)return math.max(1,math.floor(reward*.15+.5))end

-- Shopkeeper heading defines the public-facing side of the counter.
function R.shopPoint(anchor,heading)
 local angle=math.rad(heading);local distance=2.1
 return {name=anchor.name,x=anchor.x-math.sin(angle)*distance,y=anchor.y+math.cos(angle)*distance,z=anchor.z,heading=(heading+180)%360}
end
function R.ropeSample(a,now)
 if a.ropeAt and now-a.ropeAt<350 then return false end
 if not a.ropeAt or now-a.ropeAt>1800 then a.ropeSamples=0 end
 a.ropeAt=now;a.ropeSamples=(a.ropeSamples or 0)+1
 return a.ropeSamples>=2
end
function R.ropeExpired(a,now)return not a.ropeAt or now-a.ropeAt>5000 end

-- Confirm completed hogties independently of ordinary lasso telemetry.
function R.hogtieSample(a,now)
 a.hogtie=a.hogtie or {};return R.ropeSample(a.hogtie,now)
end
