dofile('config.lua');dofile('model.lua');dofile('professional.lua')
local M=FrontierMedicalModel
local s=M.new()
for i=1,10 do assert(M.injure(s,'chest','penetrating',3,0))end
assert(s.wounds.chest.bandages==10 and M.bleed(s)>=10)
for i=1,9 do assert(M.treat(s,'bandage','chest',0));assert(M.bleed(s)>0)end
assert(M.treat(s,'bandage','chest',0));assert(M.bleed(s)==0)
s=M.new();assert(M.applyRaw(s,'chest','penetrating',30,0,10));assert(s.wounds.chest.bandages==10)
assert(not M.validReport({{region='chest',kind='penetrating',raw=5,count=6}},false))
print('Ten stacked wound dressings and grouped report validation passed')
