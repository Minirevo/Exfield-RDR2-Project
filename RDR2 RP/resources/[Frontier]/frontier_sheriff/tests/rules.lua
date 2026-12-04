dofile('config.lua');dofile('rules.lua')
local R=SheriffRules
assert(not R.can(1,'fine') and R.can(2,'fine') and not R.can(3,'warrant') and R.can(4,'warrant'))
assert(not R.plan(1,'item','weapon_pump',1,{}))
local lines,cost=R.plan(1,'kit','patrol',1,{weapon_cattleman=1,law_badge=1,ammo_revolver=30})
assert(#lines==2 and cost==148)
assert(R.tick(60,200)==50 and R.tick(2,5)==0)
assert(not R.text('bad\nreason',100) and R.text('Valid reason',100))
assert(SheriffConfig.salarySeconds==600)
print('Sheriff permissions, supply limits and custody rules passed')

assert(R.held('cuffed') and R.held('arrested') and not R.held('jailed'))
assert(R.quickTarget('f_a','f_a',3.5,3.5) and not R.quickTarget('f_a','f_b',1,3.5) and not R.quickTarget('f_a','f_a',4,3.5))
assert(R.lookScore(.95,2,3.5) and not R.lookScore(.3,1,3.5) and not R.lookScore(.99,4,3.5))
for _,op in ipairs({'hire','pardon','duty','warrant','pay','supply'})do assert(not R.quickAction(op),op)end
assert(R.quickAction('arrest') and R.quickAction('seize'))

local ration,cost=R.plan(1,'kit','rations',1,{bread=2,water=3,apple=2,cooked_meat=1});assert(#ration==1 and ration[1].item=='bread' and cost==20)

assert(R.freeSeat({},2)==1 and R.freeSeat({[1]=true},2)==2 and not R.freeSeat({[1]=true,[2]=true},2))
assert(R.transportAllowed('arrested',3,4,5,true) and not R.transportAllowed('free',1,1,5,true) and not R.transportAllowed('cuffed',1,1,5,false))
assert(R.quickAction('loadHorse') and R.quickAction('loadWagon') and R.quickAction('unload'))

local complete,total=R.plan(1,'kit','rations',1,{bread=3,water=3,apple=2,cooked_meat=1});assert(#complete==0 and total==0)
local restock,price=R.plan(1,'item','bread',3,{bread=4});assert(#restock==1 and restock[1].count==1 and price==20)
