dofile('config.lua');dofile('rules.lua')
local R=GatherRules
assert(R.herbReward({item='gather_roots',x=0,y=0},{rare=1},.9)=='gather_roots')
assert(R.herbReward({item='gather_herbs',x=-4000,y=-2500},{rare=1},.15)=='gather_cactus')
assert(R.herbReward({item='gather_herbs',x=2200,y=-500},{rare=1},.15)=='gather_aromatics')
