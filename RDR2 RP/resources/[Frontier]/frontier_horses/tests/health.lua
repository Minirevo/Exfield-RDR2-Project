dofile('config.lua');dofile('rules.lua')
local R=HorseRules
local m={acceptedAt=0}
assert(not R.deathConfirmed(m,5000,0))
for i=1,3 do R.healthSample(m,0,true,i*1500)end
assert(not m.live and not R.deathConfirmed(m,4500,0))
R.healthSample(m,500,false,6000);R.healthSample(m,500,false,7500)
assert(m.live and R.recentAlive(m,7500))
-- Healthy owner with missing server health must not lose the mount.
for i=1,6 do R.healthSample(m,500,false,7500+i*1500);assert(not R.deathConfirmed(m,7500+i*1500,0))end
-- Consecutive post-grace dead samples are required.
R.healthSample(m,0,true,18000);assert(not R.deathConfirmed(m,18000,0))
R.healthSample(m,0,true,19500);assert(not R.deathConfirmed(m,19500,0))
R.healthSample(m,0,true,21000);assert(R.deathConfirmed(m,21000,0))
m.serverBaseline=500;assert(not R.deathConfirmed(m,21000,500))
assert(not R.deathConfirmed(m,27000,0))
R.healthSample(m,500,false,22500);assert(not R.deathConfirmed(m,22500,0))
local fresh={acceptedAt=0};R.healthSample(fresh,500,false,1000);R.healthSample(fresh,500,false,2500)
for i=1,5 do R.healthSample(fresh,0,true,2500+i*1500)end
assert(not R.deathConfirmed(fresh,10000,0))
assert(not R.healthSample(fresh,0,true,10001))
print('horse health initialization, grace period, false zero, contradictory and genuine death tests passed')
