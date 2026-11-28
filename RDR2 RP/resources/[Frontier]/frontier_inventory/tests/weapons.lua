dofile('weapons.lua')
local R=FrontierWeaponRules
local e={slots={[3]={item='ammo_revolver',quantity=2},[4]={item='ammo_repeater',quantity=5}},slot_limit=4}
local b={slots={[1]={item='ammo_revolver',quantity=20},[2]={item='ammo_repeater',quantity=5}},slot_limit=30}
local src,n=R.plan(e,b,'ammo_revolver',0,6);assert(src=='quick' and n==2)
e.slots[3]=nil;src,n=R.plan(e,b,'ammo_revolver',2,6);assert(src=='satchel' and n==4)
src,n=R.plan(e,b,'ammo_repeater',14,14);assert(src==nil and n==0)
src,n=R.plan(e,b,'unknown',0,6);assert(src==nil and n==0)
assert(R.remaining(6,2)==2 and R.remaining(2,3)==nil and R.remaining(2,-1)==nil)
assert(R.remaining(2,0)==0 and R.remaining(2,1.5)==nil)
assert(R.models.weapon_lancaster.slot==1 and R.models.weapon_cattleman.slot==2)
print('Weapon rules passed')

local M=FrontierWeaponRules
local m={condition=80,dirt=60,loaded=3,customName='Test',components={frame=1},craftStats={durability=100},crafted=true,quality=70}
assert(M.maintenanceQuote(m,'weapon').maintenance_parts==1)
M.recordWear(m,20);assert(m.dirt==80 and m.condition<80 and m.shotsFired==20)
local prior=m.condition;assert(M.clean(m,1) and m.dirt==0 and m.condition==prior)
assert(not M.clean(m,2))
assert(M.service(m,'weapon',3) and m.condition==100 and m.loaded==3 and m.customName=='Test' and m.components.frame==1 and m.quality==70 and m.shotsFired==20)
assert(not M.service(m,'weapon',4))
local tool={materialId='steel',uses=0,maxUses=100,condition=0,quality=87}
assert(M.maintenanceQuote(tool,'tool').gather_steel==1)
assert(M.service(tool,'tool',1) and tool.uses==100 and tool.quality==87)
print('Maintenance rules passed')
