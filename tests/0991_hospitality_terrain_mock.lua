local root='resources/[Frontier]/'
dofile(root..'frontier_property/config.lua');dofile(root..'frontier_property/shared/rules.lua');dofile(root..'frontier_business/server/hospitality_rules.lua')
local C,R,H=PropertyConfig,PropertyRules,FrontierHospitalityRules
local orders={{item_id='coffee',quantity=3},{item_id='coffee',quantity=2},{item_id='meal',quantity=2}}
local p,n=H.pickupPlan(orders,{coffee=12,meal=1},{coffee=2},20)
assert(n==3 and #p==1 and p[1].item=='coffee' and p[1].quantity==3)
p,n=H.pickupPlan(orders,{coffee=12,meal=4},{coffee=5},20);assert(n==2 and #p==1 and p[1].item=='meal')
p,n=H.pickupPlan(orders,{coffee=12,meal=4},{coffee=5,meal=2},20);assert(n==0 and #p==0)
p,n=H.pickupPlan({{item_id='coffee',quantity=3},{item_id='coffee',quantity=2}},{coffee=2},{},20);assert(n==2 and p[1].quantity==2)
p,n=H.pickupPlan({{item_id='coffee',quantity=3}},{coffee=9},{},20,{{coffee=2}});assert(n==3,'partial stock in someone else’s bag cannot complete this ticket')
p,n=H.pickupPlan({{item_id='coffee',quantity=3}},{coffee=9},{},20,{{coffee=3}});assert(n==0,'a coworker can already serve the entire ticket')
local e=C.Exteriors.workers_pair;local parts=R.parts(e,C);local groups=R.groundGroups(parts)
assert(#groups==2 and groups[1].primary==1 and #groups[1].indices==2 and groups[2].primary==3 and #groups[2].indices==2)
local h,s=R.buildingTerrain(e,C,{['1']=0,['2']=1.5},{{model=C.FoundationModels[1],x=1,y=2,z=-1,heading=30}})
assert(h and h['2']==1.5 and #s==1)
local b={x=10,y=20,z=30,heading=90,partHeights=h}
assert(math.abs(R.transform(b,parts[3]).z-31.5)<.001 and math.abs(R.transform(b,parts[4]).z-31.55)<.001)
assert(math.abs(R.transform(b,parts[2]).z-30.05)<.001)
assert(not R.buildingTerrain(e,C,{['99']=1},{}))
assert(not R.buildingTerrain(e,C,{['2']=6},{}))
assert(not R.buildingTerrain(e,C,{['1']=1},{}))
assert(not R.buildingTerrain(e,C,{},{{model='unsupported',x=1,y=1,z=1,heading=0}}))
assert(not R.buildingTerrain(e,C,{},{{model=C.FoundationModels[1],x=100,y=1,z=1,heading=0}}))
assert(R.foundationProfile({10,10.5,10.8,11,10.2},C.MaxFoundationSlope))
assert(not R.foundationProfile({10,11,12,10,10},C.MaxFoundationSlope))
local st={x=0,y=0,z=0,radius=100,furniture={},venues={counter={kind='saloon',links={},gambling=true}}}
local function add(id,item,x,y)
 st.furniture[id]={item=item,x=x,y=y,z=0,heading=0}
 if id~='counter'then assert(R.setVenueLink(st,C,'counter',id,true))end
end
add('counter','property_counter',0,0)
add('table','property_dining_table',3,0)
add('chair1','property_chair',3,1)
add('chair2','property_chair',3,-1)
add('chair3','property_chair',25,25)
add('k1','property_station_stove',2,5);add('k2','property_station_oven',4,5);add('k3','property_station_prep',6,5)
add('d1','property_candle',8,5);add('d2','property_candle',9,5);add('d3','property_lantern',10,5)
add('card','property_card_table',15,0);add('g1','property_chair',15,1);add('g2','property_chair',15,-1)
add('piano','property_piano',18,3)
local v=R.hospitalityLayout(st,C,'counter');local fx={}
for _,l in ipairs(v.links)do fx[l.id]=l.effects end
assert(v.seats==2 and #v.gameSeats==2)
assert(v.quality==20+v.breakdown.quality and math.abs(v.multiplier-math.min(1.4,.65+v.breakdown.demand/100))<.00001)
assert(fx.chair1.rating==3 and fx.chair3.status=='unseated' and fx.k3.status=='cap' and fx.d2.status=='duplicateOrCap' and fx.card.rating==6 and fx.g1.status=='gamingSeat')
print('PASS: full ticket pickup plan, duplicate prevention, compound geometry, group and support validation, exact furniture rating/demand attribution')
