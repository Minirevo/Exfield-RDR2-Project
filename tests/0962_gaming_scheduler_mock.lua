local root='resources/[Frontier]/frontier_property/'
dofile(root..'config.lua');dofile(root..'shared/rules.lua')
local C,R=PropertyConfig,PropertyRules
local clock=1700000000;os.time=function()return clock end
local players={{source=1}};local pos={x=0,y=0,z=10,bucket=0};local cores={GetPlayers=function()return players end}
local s={id='plot',x=0,y=0,z=10,radius=100,status='active',owners={owner=true},members={},buildings={},furniture={},venues={counter={kind='saloon',links={},open=true,gambling=true,entrance={x=0,y=0,z=10}}}}
local function f(id,item,x,y,link)
 s.furniture[id]={item=item,x=x,y=y,z=10,heading=0}
 if link then s.venues.counter.links[id]=true end
end
f('counter','property_counter_display',2,0,false)
for index,x in ipairs({8,16})do
 local prefix='table'..index
 f(prefix,'property_card_poker02',x,0,true)
 for i,o in ipairs({{1,0},{-1,0},{0,1},{0,-1}})do f(prefix..'seat'..i,'property_chair_bistro',x+o[1],o[2],true)end
end
f('dine','property_table_cloth',4,8,true)
for i,o in ipairs({{1,0},{-1,0},{0,1},{0,-1}})do f('diner'..i,'property_stool_wood',4+o[1],8+o[2],true)end
local calls,exported,human={}, {}, {};local registered=true;local caller='frontier_business';local rt=setmetatable({C=C,R=R,E='frontier_property:',S={settlements={plot=s},jobs={}},ready=true,core=cores},{__index=_G})
PropertyRuntime=rt
function RegisterNetEvent()end;function AddEventHandler()end;function CreateThread()end
function GetResourceState()return 'started'end;function GetInvokingResource()return caller end
function rt.position()return pos end
local live={}
exports=setmetatable({frontier_business={
 VenueGamblingRegistered=function()return registered,'company:owner',30 end,
 HospitalityGamingTableOpen=function()return true end,
 HospitalityGamingStart=function(_,sid,fid,tableId,patrons,q)
  assert(sid=='plot' and fid=='counter' and patrons>=2 and patrons<=4);calls[#calls+1]={tableId=tableId,patrons=patrons};local group={}
  for n=1,patrons do local id=tableId..':'..clock..':'..n;local guest={id=id,profile='regular',chips=100,untilAt=clock+150,drink=100};group[n]=guest;live[id]=guest end
  return true,{slot=clock,nextAt=clock+150,commission=0,patrons=patrons,guests=group}
 end,
 HospitalityGamingTick=function(_,fid,visible)
  for id,g in pairs(live)do if not visible[id] then live[id]=nil end end
  return true,live
 end,
 HospitalityGamingService=function(_,fid,gid) live[gid].untilAt=clock+240;return true,live[gid].untilAt end
},frontier_inventory={HospitalityItemDefinition=function()return true,{classification='drink'}end},frontier_character={
 ActiveVenueTables=function()return human end
}},{__call=function(_,name,fn)exported[name]=fn end})
dofile(root..'server/permissions.lua')
local l=R.hospitalityLayout(s,C,'counter');assert(#R.gamingGroups(l)==2 and #l.gameSeats==8 and l.seats==4)
for i=1,4 do assert(exported.QueueHospitalityVisit(s.id,'counter','dining'..i,'saloon_beer',false))end
rt.runNpcGambling(clock)
assert(#calls==2 and calls[1].patrons==4 and calls[2].patrons==4)
local stats=exported.HospitalityGamblingStats('counter','plot');assert(stats.active==8 and stats.activeTables==2 and stats.guests==8 and stats.chips==0 and stats.remaining==nil)
assert(exported.HospitalityVisitCount('counter')==12)
local visits=rt.nearbyVenueVisits(pos);assert(#visits==12)
local seats={};for _,v in ipairs(visits)do assert(v.remainingMs>0 and not seats[v.chairs[1].id]);seats[v.chairs[1].id]=true end
rt.runNpcGambling(clock+15);assert(#calls==2)
assert(exported.QueueHospitalityVisit(s.id,'counter','drink1','saloon_beer',true,'local',1));local linked;for _,v in pairs(rt.venueVisits)do if v.order=='drink1' then linked=v end end;assert(linked and linked.kind=='gambling');assert(exported.QueueHospitalityVisit(s.id,'counter','drink1','saloon_beer',false));assert(linked.drinkServed and linked.untilAt==clock+240);linked.untilAt=clock+150;live[linked.id].untilAt=clock+150
-- Human table activity removes cosmetic occupants without touching other groups.
human.table1=true;clock=clock+15;rt.runNpcGambling(clock);assert(exported.HospitalityGamblingStats('counter','plot').active==4)
clock=clock+150;rt.runNpcGambling(clock);assert(#calls==3 and calls[3].tableId=='table2')
s.venues.counter.gambling=false;assert(exported.HospitalityGamblingStats('counter','plot').active==0)
s.venues.counter.gambling=true;players={};clock=clock+180;rt.runNpcGambling(clock);assert(#calls==3)
players={{source=1}};human={};registered=false;rt.runNpcGambling(clock);assert(#calls==3)
registered=true;clock=clock+61;s.owners.other=true;rt.runNpcGambling(clock);assert(#calls==5) -- registered company venue remains eligible on shared property
s.owners.other=nil;rt.runNpcGambling(clock);assert(#calls==5)
print('0.9.6.2 venue scheduler: simultaneous four-player groups, separate dining cap, seat exclusivity, cooldown, human table priority, closed/empty/unregistered/co-owned gates PASS')
