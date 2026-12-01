dofile('rules.lua')
local origin={x=0,y=0,z=0}
local targets={{key='behind',x=-1,y=0,z=0,range=4},{key='ahead',x=2,y=0,z=0,range=4},{key='far',x=9,y=0,z=0,range=4}}
local ranked=FrontierInteractionRules.rank(targets,origin,origin,{x=1,y=0,z=0})
assert(#ranked==2 and ranked[1].target.key=='ahead')
print('Interaction camera ranking and range checks passed')
