dofile('client/npc_layout.lua')
local L=FrontierNpcLayout
assert(L.conflict(0,0,0,{x=0,y=0,z=0},1.65))
assert(not L.conflict(0,0,0,{x=0,y=0,z=2},1.65))
assert(not L.conflict(0,0,0,{x=2,y=0,z=0},1.65))
local list=L.candidates(3,4,5,45);assert(#list==17)
for i=2,#list do local c=list[i];local d=(c.x-3)^2+(c.y-4)^2;assert(d>1.65^2 and d<=2.4^2+.00001 and c.z==5)end
print('Static NPC spacing candidate and floor separation tests passed')
