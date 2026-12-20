local root='resources/[Frontier]/frontier_property/'
dofile(root..'config.lua');dofile(root..'shared/rules.lua')
local C,R=PropertyConfig,PropertyRules
local function near(a,b)assert(math.abs(a-b)<.00001,('expected %.6f got %.6f'):format(b,a))end
-- Analytical slope and rigid transformation, including arbitrary yaw and rotated secondary part.
local pts={};for _,x in ipairs({-2,0,2})do for _,y in ipairs({-3,0,3})do pts[#pts+1]={x=x,y=y,z=10+.1*x-.05*y}end end
local plane=assert(R.fitSlope(pts,5));near(plane.z,10);assert(plane.angle>5 and R.validTilt(plane.pitch,plane.roll,5))
local e=C.Exteriors.workers_pair;local parts=R.parts(e,C)
local b={x=10,y=20,z=30,heading=71,partHeights={['1']=0,['2']=2},partTilts={['1']={pitch=3,roll=4},['2']={pitch=-2,roll=1}}}
local q1,q2=R.buildingPart(b,parts[1],parts),R.buildingPart(b,parts[2],parts)
local localQ=R.localPoint(q1,q2);near(localQ.x,parts[2].x-parts[1].x);near(localQ.y,parts[2].y-parts[1].y);near(localQ.z,parts[2].z-parts[1].z)
local q3=R.buildingPart(b,parts[3],parts);near(q3.z,32)
local q=R.pose({x=1,y=2,z=3,heading=90,pitch=4,roll=-3},{x=2,y=-.2,z=.6,heading=120})
local localP=R.localPoint({x=1,y=2,z=3,heading=90,pitch=4,roll=-3},q);near(localP.x,2);near(localP.y,-.2);near(localP.z,.6)
assert(R.placementTilts(e,C,b.partTilts));assert(not R.placementTilts(e,C,{['9']={pitch=1,roll=1}}));assert(not R.placementTilts(e,C,{['1']={pitch=8,roll=8}}));assert(not R.placementTilts(e,C,{['1']={pitch=0/0,roll=0}}))
local closed={x=10,y=20,z=30,heading=60,pitch=3,roll=4};local open=R.doorTransform(setmetatable({doorOpen=true},{__index=closed}))
local upClosed=R.pose(closed,{z=1});local upOpen=R.pose(open,{z=1})
near(upClosed.x,upOpen.x);near(upClosed.y,upOpen.y);near(upClosed.z,upOpen.z)
-- Actual server world projection, remote markers and cached grants.
local now,character,reads,packet=0,'owner',0,nil
local coords={x=9000,y=9000,z=10,bucket=0}
local grants={{property_id='co',grantor='owner'},{property_id='stale',grantor='former'}}
local function plot(id,owners,members,public)
 return {id=id,name=id,x=0,y=0,z=10,radius=100,status='active',owners=owners,members=members,map=public,buildings={},furniture={}}
end
local all={own=plot('own',{owner=true},{member={work=true}},false),co=plot('co',{owner=true},{},false),stale=plot('stale',{other=true},{},false),pub=plot('pub',{other=true},{},true)}
PropertyRuntime=setmetatable({C=C,R=R,S={settlements=all},visits={},E='property:',
 cid=function()return character end,position=function()return coords end,public=function(s)return {id=s.id,name=s.name,x=s.x,y=s.y,z=s.z,map=s.map}end,
 owner=function(s,who)return s.owners[who]end,allowed=function(s,who,perm)return s.owners[who] or (s.members[who] and s.members[who][perm])end,
 nearbyVenueVisits=function()return {}end,GetGameTimer=function()return now end,GetResourceState=function()return 'started'end,
 exports={frontier_business={PropertyMapGrants=function(_,who)reads=reads+1;return who=='worker' and grants or {}end}},
 TriggerClientEvent=function(_,_,d)packet=d end},{__index=_G})
dofile(root..'server/streaming.lua')
local function markers()
 PropertyRuntime.world(1);local m={};for _,v in ipairs(packet.markers)do m[v.id]=v.kind end;return m
end
local m=markers();assert(m.own=='owner' and m.co=='owner' and m.pub=='public' and not m.stale);assert(#packet.claims==0)
character='member';m=markers();assert(m.own=='member' and not m.co)
character='worker';m=markers();assert(m.co=='company' and not m.own and not m.stale and m.pub=='public')
local before=reads;markers();assert(reads==before)
grants={};now=31000;m=markers();assert(not m.co and reads==before+1)
character='stranger';m=markers();assert(m.pub=='public' and not m.own and not m.co)
-- Tilted building and independently tilted furniture use identical transforms in world data.
coords={x=0,y=0,z=30,bucket=0};all.own.buildings.b=b;b.complete=true;b.exterior='workers_pair'
all.own.furniture.wall={x=4,y=5,z=30,heading=15,pitch=4,roll=-2,item='property_wall_stone'}
character='owner';markers()
local objects={};for _,v in ipairs(packet.objects)do objects[v.key]=v end
near(objects['b:2'].z,q2.z);near(objects['b:2'].pitch,q2.pitch);near(objects.wall.pitch,4);near(objects.wall.roll,-2)
assert(not R.linkable('property_wall_stone',C) and C.Furniture.property_wall_plank and C.Furniture.property_wall_stone)
print('PASS: capped slope and inverse transform, rigid compounds, local door swing, tilted streaming, remote private marker access and grant expiry')
