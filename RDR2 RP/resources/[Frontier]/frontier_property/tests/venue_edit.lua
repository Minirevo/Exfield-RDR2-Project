-- Exercise actual property exports and owner selection handler without RedM.
dofile('config.lua');dofile('shared/rules.lua')
local C,R=PropertyConfig,PropertyRules
local who,pos,caller,permitted='owner',{x=0,y=0,z=0,bucket=0},'frontier_business',true
local saved,lastEvent,lastNotice=0,nil,nil
local api={}
local s={id='plot',x=0,y=0,z=0,radius=100,status='active',owners={owner=true},members={},buildings={},furniture={
 counter={item='property_counter',x=0,y=0,z=0},
 table1={item='property_round_table',x=30,y=0,z=0},
 chair={item='property_chair',x=31,y=0,z=0},
 far={item='property_chair',x=50,y=0,z=0}
}}
PropertyRuntime=setmetatable({C=C,R=R,S={settlements={plot=s},jobs={}},ready=true,busy=false,E='frontier_property:',venueEdits={},
 cid=function()return who end,position=function()return pos end,close=function(_,f,d)return pos.bucket==0 and R.near(pos,f,d)end,
 save=function()saved=saved+1 end,notice=function(_,v)lastNotice=v end},{__index=_G})
CreateThread=function()end
GetInvokingResource=function()return caller end
GetPlayerPed=function()return 1 end
GetEntityHeading=function()return 90 end
TriggerClientEvent=function(_,_,v)lastEvent=v end
exports=setmetatable({frontier_business={CanConfigureVenue=function()return permitted end}},{__call=function(_,name,fn)api[name]=fn end})
dofile('server/permissions.lua')
local E=PropertyRuntime
caller='other';assert(not api.ConfigureHospitality(1,'plot','counter','begin','saloon'));caller='frontier_business'
who='stranger';assert(not api.ConfigureHospitality(1,'plot','counter','begin','saloon'));who='owner'
assert(api.ConfigureHospitality(1,'plot','counter','begin','restaurant'));assert(lastEvent.kind=='restaurant' and E.venueEdits[1])
E.venueEditAction(1,'venueToggle',{fid='table1'});assert(not s.venues.counter.links.table1)
pos={x=30,y=0,z=0,bucket=0};E.venueEditAction(1,'venueToggle',{fid='table1'});assert(s.venues.counter.links.table1)
E.venueEditAction(1,'venueToggle',{fid='chair'});assert(s.venues.counter.links.chair)
assert(api.ValidateHospitalityTable(1,'plot','counter','table1'))
pos={x=0,y=0,z=0,bucket=0};assert(not api.ValidateHospitalityTable(1,'plot','counter','table1'))
pos={x=2,y=2,z=0,bucket=0};E.venueEditAction(1,'hospitalityEntrance',{x=999,y=999,z=999});assert(s.venues.counter.entrance.x==2 and s.venues.counter.entrance.heading==90)
permitted=false;pos={x=30,y=0,z=0,bucket=0};E.venueEditAction(1,'venueToggle',{fid='table1'});assert(s.venues.counter.links.table1 and not E.venueEdits[1] and lastEvent==false)
permitted=true;pos={x=0,y=0,z=0,bucket=0};assert(api.ConfigureHospitality(1,'plot','counter','begin','saloon'));E.endVenueEdit(1);assert(not E.venueEdits[1])
assert(api.ConfigureHospitality(1,'plot','counter','unlink','chair'));assert(not s.venues.counter.links.chair)
assert(api.ConfigureHospitality(1,'plot','counter','reset'));assert(not s.venues.counter)
assert(saved>=6)
print('Venue edit caller/ownership, proximity, actual entrance position, permission revocation and remote table session validation passed')

assert(api.ConfigureHospitality(1,'plot','counter','begin','saloon'))
s.venues.counter.entrance={x=2,y=2,z=0}
assert(api.QueueHospitalityVisit('plot','counter','sale1','saloon_beer'))
assert(not api.QueueHospitalityVisit('plot','counter','sale1','saloon_beer'))
local patrons=E.nearbyVenueVisits({x=0,y=0,z=0});assert(#patrons==1 and patrons[1].chairs[1].standing)
assert(#E.nearbyVenueVisits({x=500,y=0,z=0})==0)
assert(api.HospitalityVisitCount('counter')==1)
s.venues.counter.open=false;assert(#E.nearbyVenueVisits({x=0,y=0,z=0})==0)
print('Customer visit replay, bar standing fallback, deduplication and closed venue checks passed')
