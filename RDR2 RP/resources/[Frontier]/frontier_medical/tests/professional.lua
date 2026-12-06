dofile('config.lua');dofile('model.lua');dofile('professional.lua');dofile('qte.lua')
local M,C=FrontierMedicalModel,FrontierMedicalConfig
local s=M.new()
for i=1,4 do assert(M.injure(s,'left_leg','penetrating',7,0)) end
local w=s.wounds.left_leg
assert(w.fracture and w.bone==100 and w.projectile==2)
assert(M.treat(s,'splint','left_leg',0) and not M.canHeal(w))
assert(M.applyProcedure(s,'left_leg','realign','success',0) and w.aligned)
s=M.new();M.injure(s,'chest','penetrating',10,0)
w=s.wounds.chest;assert(w.internal>0 and w.organ>0 and w.projectile==1)
M.treat(s,'bandage','chest',0);assert(M.bleed(s)==0 and M.internalBleed(s)>0)
local blood=s.blood;M.tick(s,5,true);assert(s.blood<blood)
assert(not M.procedureEligible(s,'chest','suture',5))
assert(M.applyProcedure(s,'chest','haemostasis','success',5))
assert(M.applyProcedure(s,'chest','repair','success',5))
assert(M.applyProcedure(s,'chest','extract','success',5))
assert(M.applyProcedure(s,'chest','disinfect','success',5))
assert(M.applyProcedure(s,'chest','suture','success',5) and M.canHeal(w))
s=M.new();assert(M.testInjury(s,'right_arm','splinter',30,0));w=s.wounds.right_arm
local bleed=w.bleed
assert(not M.applyProcedure(s,'right_arm','extract','failed',0) and w.fragment==1)
assert(M.applyProcedure(s,'right_arm','extract','complication',0) and w.fragment==1 and w.bleed>bleed)
assert(M.applyProcedure(s,'right_arm','extract','success',0) and w.fragment==0)
s=M.new();M.testInjury(s,'right_arm','splinter',30,0)
local before=s.pain;local trauma=s.trauma;local ext=s.wounds.right_arm.bleed
assert(M.applyProcedure(s,'right_arm','extract','acceptable',0))
assert(s.wounds.right_arm.fragment==0 and s.pain==before and s.trauma==trauma and s.wounds.right_arm.bleed==ext)
assert(not M.testInjury(s,'head','fracture',30,0))
assert(not M.testInjury(s,'left_leg','organ',30,0))
s=M.new();s.shock=500
assert(M.applyProcedure(s,'chest','saline','success',0) and s.blood==1000 and s.shock==300)
assert(not M.procedureEligible(s,'invalid','saline',0))
-- Recovery is deliberate, uses the existing operation journal, and never
-- resurrects a terminal death or clears unrelated fractures.
s=M.new();s.blood=320;s.shock=800;s.down=true
M.testInjury(s,'left_leg','fracture',30,0)
assert(M.procedureEligible(s,'chest','resuscitate',0))
assert(M.applyProcedure(s,'chest','resuscitate','success',0))
assert(not s.down and not s.dead and s.wounds.left_leg.fracture)
s.dead=true;assert(not M.procedureEligible(s,'chest','resuscitate',0))
s=M.new();s.blood=350;s.down=true;s.wounds.chest={bleed=100,internal=45}
for i=1,60 do M.tick(s,i*5,false) end
assert(not s.dead,'critical untreated bleeding should allow at least five minutes')
assert(C.bones[55120]=='left_leg' and C.bones[45454]=='left_leg')
assert(M.region('unmapped')=='unknown')
print('Professional injury, prolonged survival and resuscitation model tests passed')
