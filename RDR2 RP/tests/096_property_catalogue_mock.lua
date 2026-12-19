local root='resources/[Frontier]/frontier_property/'
dofile(root..'config.lua');dofile(root..'shared/rules.lua')
local C,R=PropertyConfig,PropertyRules
local ids,counts,models={},{},{}
for _,id in ipairs(C.ExpansionFurniture)do
 assert(not ids[id]);ids[id]=true
 local d=C.Furniture[id];assert(d and d.name and d.model and d.grams>0 and d.price>0)
 local role=R.role(id,C);assert(role==d.role);counts[role]=(counts[role]or 0)+1;models[d.model]=true
 if role=='station'then assert(d.station and d.skill and #d.dimensions==3)end
 if role=='door'then assert(d.door)end
 if role=='seat'then assert(C.HospitalitySeatHeight[id])end
 assert(R.isFixture(id,C)==(role=='counter' or role=='storage'))
end
assert(#C.ExpansionFurniture==150 and counts.station==22 and counts.counter==5 and counts.storage==7 and counts.seat==15 and counts.door==10)
local s={x=0,y=0,z=0,radius=100,furniture={},venues={counter={kind='saloon',links={},open=true,gambling=true}}}
local function f(id,item,x,y) s.furniture[id]={item=item,x=x,y=y,z=0,heading=0}end
f('counter','property_counter_display',0,0)
f('other','property_counter_desk',0,2)
f('table','property_table_cloth',3,0)
f('chair','property_chair_bistro',3,1)
f('game','property_card_poker02',8,0)
f('game2','property_card_poker04',12,0)
f('gameseat1','property_chair_windsor',8,1)
f('gameseat2','property_stool_wood',8,-1)
f('pantry','property_storage_cabinet',0,5)
f('kitchen','property_station_stove_iron',0,6)
f('piano','property_piano_nbx',3,5)
f('piano2','property_piano',3,6)
local doorId;for _,id in ipairs(C.ExpansionFurniture)do if C.Furniture[id].door then doorId=id;break end end
f('door',doorId,1,1);s.furniture.door.doorLocked=true
for id in pairs(s.furniture)do if id~='counter' and id~='other'then assert(R.setVenueLink(s,C,'counter',id,true))end end
assert(not R.setVenueLink(s,C,'counter','other',true))
local v=R.hospitalityLayout(s,C,'counter')
assert(v.seats==1 and v.kitchen==1 and v.storage==1 and #v.gamingTables==2 and #v.gameSeats==2 and v.entertainment==2)
assert(R.diningCounter(s,C,'table')=='counter')
assert(R.doorPublic(s,C,'door'));s.venues.counter.open=false;assert(not R.doorPublic(s,C,'door'))
assert(not R.diningCounter(s,C,'table'))
for _,l in ipairs(v.links)do if l.id=='kitchen'then assert(l.station=='stove' and l.role=='station')elseif l.id=='pantry'then assert(l.role=='storage')end end
for _,id in ipairs(C.ExpansionBuildings)do local e=C.Exteriors[id];assert(e and e.radius>0 and e.seconds>0 and #R.parts(e,C)>0);for _,i in ipairs(e.indoorParts or {})do assert(C.IndoorBounds[R.parts(e,C)[i].model])end end
assert(#C.ExpansionBuildings==18)
local b={exterior='workers_pair',complete=true,x=44,y=17,z=10,heading=45}
for _,i in ipairs({2,4})do local point=R.transform(b,R.parts(C.Exteriors.workers_pair,C)[i]);assert(R.indoor(b,point,C))end
assert(not R.indoor(b,b,C))
local state='stopped'
function GetResourceState(resource)assert(resource=='spooni_tippi');return state end
assert(not R.exteriorAvailable(C.Exteriors.optional_tipi));assert(R.exteriorAvailable(C.Exteriors.camp_canvas))
state='started';assert(R.exteriorAvailable(C.Exteriors.optional_tipi))
local n,m=0,0;for _ in pairs(C.Furniture)do n=n+1 end;for _ in pairs(C.Exteriors)do m=m+1 end
print(('0.9.6 property catalogue: %d furniture, %d buildings, functional variants, hospitality caps and multi-shell indoor area PASS'):format(n,m))
