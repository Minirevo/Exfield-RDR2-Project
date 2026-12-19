local root='resources/[Frontier]/frontier_property/'
dofile(root..'config.lua');dofile(root..'shared/rules.lua')
local C,R=PropertyConfig,PropertyRules
local events,notes,jobs={},{},{}
local pos={x=0,y=0,z=10,bucket=0};local user='owner';local bound=false;local busyStation=false
local s={id='plot',name='Ranch',x=0,y=0,z=10,radius=100,status='active',owners={owner=true},members={member={furnish=true}},buildings={},furniture={
 chair={item='property_chair_bistro',x=65,y=0,z=10,heading=30},
 counter={item='property_counter_display',x=68,y=0,z=10,heading=0},
 stove={item='property_station_stove_iron',x=70,y=0,z=10,heading=0}}}
local rt=setmetatable({C=C,R=R,E='frontier_property:',S={settlements={plot=s},jobs={}},previews={},visits={},ready=true},{__index=_G})
PropertyRuntime=rt
function RegisterNetEvent()end
function AddEventHandler()end
function CreateThread()end
function GetResourceState()return 'started'end
exports=setmetatable({frontier_production={StationBound=function()return busyStation end},frontier_business={FixtureBound=function()return bound end}},{__call=function()end})
function rt.cid()return user end
function rt.position()return pos end
function rt.close(_,f,d,bucket)return pos.bucket==(bucket or 0) and R.near(pos,f,d or C.InteractionDistance)end
function rt.notice(_,s)notes[#notes+1]=s end
function rt.queue(j)jobs[#jobs+1]=j end
function rt.save()end
function rt.nearbyVenueVisits()return {}end
function rt.public(s)return {id=s.id,name=s.name,x=s.x,y=s.y,z=s.z,radius=s.radius}end
function rt.TriggerClientEvent(event,src,data,label)events[#events+1]={event=event,src=src,data=data,label=label}end
-- Load actual permission, preview, dispatcher and streaming implementations.
dofile(root..'server/permissions.lua')
dofile(root..'server/placement.lua')
dofile(root..'server/actions.lua')
dofile(root..'server/streaming.lua')
local function request(a,fid)rt.request(1,a,{sid=s.id,fid=fid})end
local function last()return events[#events]end
request('moveFurniture','chair');assert(notes[#notes]:find('Approach the furniture',1,true) and not rt.previews[1])
request('furnitureMark','chair');assert(events[#events-1].event=='frontier_property:close' and last().event=='frontier_property:facilityRoute' and last().data.x==65)
pos.x=64
request('furnitureEdit','chair');assert(last().data.kind=='furnitureEdit' and last().data.target.id=='chair' and not last().data.target.blocked)
request('moveFurniture','chair');assert(last().event=='frontier_property:preview' and last().data.fid=='chair' and last().data.origin.heading==30)
assert(rt.previews[1].original.x==65)
rt.request(1,'place',{x=64,y=2,z=10,heading=90});assert(s.furniture.chair.x==64 and s.furniture.chair.heading==90)
request('moveFurniture','chair');s.furniture.chair.x=63
rt.request(1,'place',{x=64,y=3,z=10,heading=180});assert(s.furniture.chair.x==63 and notes[#notes]:find('Furniture changed',1,true))
request('removeFurniture','chair');assert(jobs[#jobs].physical and jobs[#jobs].fid=='chair' and last().event=='frontier_property:close')
-- Live registration checks at inspect, start and placement confirmation.
pos.x=68;bound=true;request('furnitureEdit','counter');assert(last().data.target.blocked:find('Unregister',1,true))
local n=#jobs;request('removeFurniture','counter');assert(#jobs==n)
bound=false;request('moveFurniture','counter');bound=true;rt.request(1,'place',{x=67,y=2,z=10,heading=12});assert(s.furniture.counter.x==68 and notes[#notes]:find('Unregister',1,true))
busyStation=true;request('furnitureEdit','stove');assert(last().data.target.blocked:find('Release production',1,true))
-- Direct target permissions, same plot/routing bucket, listing protection.
local function streamed(id)rt.world(1);for _,o in ipairs(last().data.objects)do if o.key==id then return o end end end
assert(streamed('counter').editable and streamed('counter').action=='fixture')
assert(streamed('chair').editable)
user='member';pos.x=63;assert(streamed('chair').editable);request('furnitureEdit','chair');assert(last().data.target.id=='chair')
user='stranger';assert(not streamed('chair').editable);local eventCount=#events;request('removeFurniture','counter');request('furnitureEdit','chair');assert(#jobs==n and #events==eventCount)
user='owner';s.listing={active=true};assert(not streamed('chair').editable);request('removeFurniture','chair');assert(#jobs==n)
s.listing=nil;pos.bucket=7;request('removeFurniture','chair');assert(#jobs==n)
-- The actual persistent pickup job keeps the world object when inventory is full.
dofile(root..'server/transactions.lua')
local result=false
rt.inv={PropertyChangeCharacter=function(_,actor,item,qty,add,key)assert(actor=='owner' and item=='property_chair_bistro' and qty==1 and add and key=='job:return');return result,result and nil or 'slots'end}
local j={id='job',kind='removeFurniture',sid='plot',fid='chair',src=1,actor='owner',item='property_chair_bistro',physical=true};rt.S.jobs.job=j
rt.process(j);assert(s.furniture.chair and not rt.S.jobs.job and notes[#notes]:find('Not enough inventory space',1,true))
result=true;rt.S.jobs.job=j;rt.process(j);assert(not s.furniture.chair and not rt.S.jobs.job)
print('0.9.6.1 furniture server: remote rejection and route, exact edit target, private permission, listing, fixture protection, move snapshot and pickup queue PASS')
