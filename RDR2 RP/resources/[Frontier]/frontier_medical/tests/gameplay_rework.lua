dofile('config.lua');dofile('model.lua');dofile('professional.lua')
local M,C=FrontierMedicalModel,FrontierMedicalConfig
local s=M.new()
M.injure(s,'left_arm','cut',3,0);assert(s.wounds.left_arm.minor and M.bleed(s)==0 and not M.restrictions(s).arms)
for i=1,30 do M.tick(s,i*5,true)end;assert(not s.wounds.left_arm)
s=M.new();M.testInjury(s,'left_leg','bullet',30,0)
assert(M.procedureEligible(s,'left_leg','suture',0))
assert(M.applyProcedure(s,'left_leg','suture','success',0))
assert(s.wounds.left_leg.closedDirty and s.wounds.left_leg.dirty and M.bleed(s)==0)
local old=math.random;math.random=function()return 1 end
for i=1,12 do M.tick(s,i*5,true)end
math.random=old;assert(s.wounds.left_leg.infection>0)
assert(M.applyProcedure(s,'left_leg','disinfect','success',60))
assert(not s.wounds.left_leg.dirty)
s=M.new();M.injure(s,'right_leg','penetrating',30,0);local bleed=M.bleed(s);assert(bleed>=15)
assert(M.applyProcedure(s,'right_leg','tourniquet','success',0));assert(M.bleed(s)==0 and M.restrictions(s).legs)
assert(M.applyProcedure(s,'right_leg','untourniquet','success',5));assert(not s.wounds.right_leg.tourniquet)
s=M.new();M.testInjury(s,'right_arm','fracture',30,0);assert(M.restrictions(s).armCount==1 and not C.effects.blockFireBothArms)
s=M.new();M.testInjury(s,'left_arm','deep',30,0);s.wounds.left_arm.infection=100
for i=1,40 do M.tick(s,i*5,true)end;assert(s.down or s.dead)
print('medical rework: minor injuries, treatment freedom, infection, tourniquet, conservative controls passed')
