dofile('config.lua');dofile('shared/rules.lua');local R=PropertyRules
assert(R.constructionStrike(216)>=20 and math.ceil(216/R.constructionStrike(216))<=18)
assert(R.terrainProfile({2,2.1,2.2,2.3,2.4},.65))
assert(not R.terrainProfile({2,2.1,3,2.3,2.4},.65))
assert(not R.terrainProfile({2,2},.65))
local s={buildings={b={exterior='tavern_pavilion',complete=true,x=0,y=0,z=0,heading=0}},furniture={c={item='property_counter',x=0,y=0,z=0},t={item='property_round_table',x=2,y=0,z=0},a={item='property_saloon_chair',x=3,y=0,z=0},b={item='property_saloon_chair',x=3.1,y=0,z=0},q={item='property_saloon_chair',x=4.8,y=4.8,z=0}}}
local l=R.hospitalityLayout(s,PropertyConfig,'c');assert(l.seats==1 and l.tables==1 and l.multiplier<1)
print('Construction pacing, terrain limits and functional venue seats passed')
