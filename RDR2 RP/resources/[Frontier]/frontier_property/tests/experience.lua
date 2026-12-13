dofile('config.lua');dofile('shared/rules.lua');local R=PropertyRules
assert(R.constructionStrike(216)>=20 and math.ceil(216/R.constructionStrike(216))<=18)
assert(R.terrainProfile({2,2.1,2.2,2.3,2.4},.65))
assert(not R.terrainProfile({2,2.1,3,2.3,2.4},.65))
assert(not R.terrainProfile({2,2},.65))
-- Furniture associations work without any building model or bounds.
local c=PropertyConfig
local s={x=0,y=0,z=0,radius=100,buildings={},furniture={
 c={item='property_counter',x=0,y=0,z=0},
 second={item='property_counter',x=15,y=0,z=0},
 t={item='property_round_table',x=2,y=0,z=0},
 a={item='property_saloon_chair',x=3,y=0,z=0},
 b={item='property_saloon_chair',x=3.1,y=0,z=0},
 q={item='property_saloon_chair',x=4.8,y=4.8,z=0},
 distant={item='property_saloon_chair',x=50,y=0,z=0},
 storage={item='property_storage',x=5,y=0,z=0},
 },venues={c={kind='saloon',links={},entrance={x=0,y=4,z=0}},second={kind='restaurant',links={}}}}
assert(R.hospitalityLayout(s,c,'c').seats==0)
for _,id in ipairs({'t','a','b','q','storage'})do assert(R.setVenueLink(s,c,'c',id,true))end
assert(not R.setVenueLink(s,c,'second','t',true))
assert(not R.setVenueLink(s,c,'c','distant',true))
assert(not R.setVenueLink(s,c,'c','second',true))
assert(not R.setVenueLink(s,c,'c','missing',true))
local l=R.hospitalityLayout(s,c,'c')
assert(l.seats==1 and l.tables==1 and l.storage==1 and l.linked==5 and l.active==5 and l.entrance and l.multiplier<1)
assert(R.diningCounter(s,c,'t')=='c')
s.venues.c.open=false;assert(not R.diningCounter(s,c,'t'));s.venues.c.open=true
s.furniture.a.x=44;assert(R.hospitalityLayout(s,c,'c').active==4)
s.furniture.a.x=3;assert(R.hospitalityLayout(s,c,'c').active==5)
assert(R.setVenueLink(s,c,'c','t',false));assert(not R.diningCounter(s,c,'t'))
assert(R.setVenueLink(s,c,'second','t',true));assert(R.diningCounter(s,c,'t')=='second')
R.removeVenueFurniture(s,'t');s.furniture.t=nil;assert(not s.venues.second.links.t)
R.removeVenueFurniture(s,'c');s.furniture.c=nil;assert(not R.linkOwner(s,'a'))
print('Construction pacing, terrain limits, explicit outdoor links, exclusive ownership, range, seating and removal passed')

local venue={x=0,y=0,z=0,radius=100,furniture={counter={item='property_counter',x=0,y=0,z=0},game={item='property_card_table',x=5,y=0,z=0},a={item='property_chair',x=4,y=0,z=0},b={item='property_chair',x=6,y=0,z=0}},venues={counter={kind='saloon',links={game=true,a=true,b=true}}}}
local rating=R.hospitalityLayout(venue,c,'counter');assert(rating.gambling and #rating.gameSeats==2 and #rating.gamingTables==1)
venue.venues.counter.gambling=false;assert(not R.hospitalityLayout(venue,c,'counter').gambling)
venue.venues.counter.kind='store';assert(R.hospitalityLayout(venue,c,'counter').priceFactor==1)
print('Gambling seat geometry, venue switch and retail price neutrality passed')
