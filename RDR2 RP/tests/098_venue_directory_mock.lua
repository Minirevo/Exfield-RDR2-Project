-- Real directory functions isolated from the rest of the business server.
local file=assert(io.open('resources/[Frontier]/frontier_business/server/main.lua'))
local s=file:read('*a');file:close()
local start=assert(s:find('-- Read%-only on%-demand directory;'))
local finish=assert(s:find('local function stock(f)',start,true))
local allowedUser,closeEnough,valid=true,false,true
local b={id='company',status='active'}
local f={id='counter',kind='counter',owner_type='company',owner_id='company',property_id='plot',name='Saloon'}
local env=setmetatable({},{__index=_G})
env.Q=function(q,args)assert(args[1]==b.id);return {f}end
env.allowed=function(comp,who,permission)return comp==b and who=='owner' and permission=='retail' and allowedUser end
env.validFixture=function(x)return valid and x==f and {x=1,y=2,z=3}end
env.exports={frontier_property={HospitalityLayout=function()return {kind='saloon',open=false,quality=44,entrance={}}end}}
env.cid=function()return 'owner'end
env.fixture=function(id)return id==f.id and f or nil end
env.company=function(id)return id==b.id and b or nil end
env.requireThat=function(ok,msg)assert(ok,msg)end
env.near=function()return closeEnough end;env.C={storageDistance=5};env.sessions={}
assert(load(s:sub(start,finish-1),'directory','t',env))()
local rows=env.venueDirectory(b,'owner')
assert(#rows==1 and rows[1].open==false and rows[1].quality==44 and rows[1].point.x==1)
assert(#env.venueDirectory(b,'outsider')==0)
assert(not pcall(env.openDirectoryVenue,1,{id=f.id,company=b.id}))
assert(not env.sessions[1])
closeEnough=true
assert(not pcall(env.openDirectoryVenue,1,{id=f.id,company='another'}))
env.openDirectoryVenue(1,{id=f.id,company=b.id});assert(env.sessions[1].fixture==f.id)
allowedUser=false;assert(not pcall(env.openDirectoryVenue,1,{id=f.id,company=b.id}));assert(#env.venueDirectory(b,'owner')==0)
allowedUser=true;valid=false;assert(#env.venueDirectory(b,'owner')==0);assert(not pcall(env.openDirectoryVenue,1,{id=f.id,company=b.id}))
print('PASS venue directory: read-only permission, valid fixture, closed venue status, server-side proximity and company authorization')
