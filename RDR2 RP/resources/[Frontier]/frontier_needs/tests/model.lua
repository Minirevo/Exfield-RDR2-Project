dofile('config.lua');dofile('model.lua')
local M,C=FrontierNeedsModel,FrontierNeedsConfig
local function full() return {hunger=1000,thirst=1000,energy=1000,stamina=1000} end
local s=full()
for i=1,25 do s=M.step(s,'sprint',false,s.locked) end
assert(s.stamina==0 and s.locked and s.energy==1000 and s.hunger==1000 and s.thirst==1000)
for i=1,4 do s=M.step(s,'idle',false,s.locked) end
assert(s.stamina==200 and not s.locked and s.energy==948 and s.hunger==1000 and s.thirst==1000)
for i=1,16 do s=M.step(s,'idle',false,s.locked) end
assert(s.stamina==1000 and s.energy==740 and s.hunger==1000 and s.thirst==1000)
s=M.step(s,'idle',false,s.locked)
assert(s.energy==760 and s.hunger==993 and s.thirst==989)
s=M.step(full(),'sprint',true,false)
assert(s.hunger==999 and s.thirst==998 and s.energy==1000 and s.stamina==960)
s=full();s.thirst=0;s.energy=0;s.stamina=0
s=M.step(s,'idle',false,true)
assert(s.energy==0 and s.stamina==0 and s.locked and M.damage(s.hunger,s.thirst)==3)
s.hunger=0;assert(M.damage(s.hunger,s.thirst)==5)
s=full();s.energy=0;s.stamina=0
s=M.step(s,'idle',false,true);assert(s.energy==20 and s.stamina==0)
s=M.step(s,'idle',false,true);assert(s.stamina==50 and s.energy==7)
s=full();s.thirst=1;s.energy=999;s.stamina=250
s=M.step(s,'idle',false,false);assert(s.thirst>=0 and s.energy<=1000)
assert(M.capacity(1000,1000)==1000 and M.capacity(0,1000)==250)
assert(M.damage(0,1000)==2 and M.damage(1000,1000)==0)
s=full();s.energy=30;s.thirst=100;s.stamina=950
local before=s.stamina
for i=1,20 do s=M.step(s,'idle',i%5==0,s.locked);assert(s.stamina>=before);before=s.stamina end
s=full();s.stamina=0;s=M.step(s,'idle',false,true);assert(s.locked and s.stamina==50)
-- Reproduce the low-energy cap loop: every paid stamina point must be real.
for _,activity in ipairs({'idle','walk','mounted'}) do
 for _,energy in ipairs({1,30,100,180}) do
  s=full();s.energy=energy;s.stamina=M.capacity(energy,s.thirst)
  local start=s.energy
  for i=1,120 do
   local old=s;s=M.step(s,activity,i%5==0,s.locked)
   assert(s.stamina>=old.stamina)
   if s.energy<old.energy then
    assert(s.stamina>old.stamina)
    assert(old.energy-s.energy==math.ceil((s.stamina-old.stamina)/C.staminaPerEnergy))
    assert(s.stamina<=s.capacity)
   end
  end
  assert(s.energy>start,'Energy recovery stalled: '..activity..' at '..energy)
 end
end
s=full();s.energy=0;s.stamina=0
for i=1,650 do
 if s.hunger<300 then s.hunger=1000 end
 if s.thirst<300 then s.thirst=1000 end
 s=M.step(s,'idle',i%5==0,s.locked)
end
assert(s.energy==1000 and s.stamina==1000 and not s.locked)
-- Gameplay pacing: recover both bars from zero with full initial nutrition.
for _,case in ipairs({{'idle',100},{'mounted',100},{'walk',190}}) do
 s=full();s.energy=0;s.stamina=0;s.locked=true
 local ticks=0
 while ticks<case[2] and (s.energy<1000 or s.stamina<1000) do
  ticks=ticks+1;s=M.step(s,case[1],ticks%5==0,s.locked)
 end
 assert(s.energy==1000 and s.stamina==1000 and not s.locked,case[1]..' recovery too slow')
 assert(s.hunger>0 and s.thirst>0)
 print(case[1]..' full recovery in '..(ticks*C.tickMs/1000)..' seconds')
end
s=full();s.energy=500
for i=1,25 do s=M.step(s,'idle',i%5==0,s.locked) end
assert(s.energy==1000 and s.stamina==1000)
for _,activity in ipairs({'sprint','jog','swim','unknown'}) do
 s=full();s.energy=500;s=M.step(s,activity,false,false);assert(s.energy==500)
end
for _,fuel in ipairs({'hunger','thirst'}) do
 s=full();s.energy=500;s[fuel]=0;s=M.step(s,'idle',false,false);assert(s.energy==500)
end
print('Needs model: sprint, recovery fuel, basal decay, exhaustion, starvation, low-energy recovery and gameplay pacing tests passed')

local drunk=full();drunk.alcohol=800;local x=M.step(drunk,'idle',false,false);assert(x.alcohol==796 and x.locked and x.stamina<=988)
for i=1,250 do x=M.step(x,'idle',false,x.locked)end
assert(x.alcohol==0 and not x.locked)
print('Alcohol decay and sprint lock passed')
