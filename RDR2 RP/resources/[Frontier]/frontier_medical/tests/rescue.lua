dofile('config.lua');dofile('model.lua');dofile('professional.lua');dofile('rescue_rules.lua')
local R,M,C=FrontierMedicalRescueRules,FrontierMedicalModel,FrontierMedicalConfig
assert(not R.due(24999,0,false,false) and R.due(25000,0,false,false))
assert(not R.due(89999,0,true,false) and R.due(90000,0,true,false) and not R.due(999999,0,false,true))
assert(R.spawnDistance(40) and not R.spawnDistance(2) and not R.spawnDistance(100))
local s=M.new(7);s.down=true;s.blood=200;s.pain=980;s.trauma=800;s.shock=950
s.wounds.left_leg={bleed=30,internal=5,fracture=true,splinted=false,severity=600,projectile=1}
assert(R.stabilize(s,100) and not s.down and s.life==7 and s.blood==650 and s.wounds.left_leg.bleed==0 and s.wounds.left_leg.fracture and s.wounds.left_leg.projectile==1)
local dead=M.new(9);dead.dead=true;dead.down=true;assert(not R.stabilize(dead,100) and dead.dead)
assert(not R.stabilize(M.new(10),100))
print('Rescue dispatch priority, spawn bounds and nonfatal stabilization passed')

assert(s.tonicUntil==100+C.tonicSeconds and M.pain(s,100)==200,'rescue tonic effect')
print('NPC rescue pain relief passed')
