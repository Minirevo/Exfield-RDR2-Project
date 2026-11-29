-- Exercise real Business handlers with controlled resource/database adapters.
local who='f_'..string.rep('a',32)
local target=string.rep('b',32)
local sid=string.rep('c',32)
local fid=string.rep('d',32)
local storage='business_'..fid
local owner,grant,companyPermission=true,true,true
local fixture,box=nil,nil
local position={x=0,y=0,z=0,item='property_storage'}
local caller='frontier_property'
local event,api={},{}
local opened,views,updates=0,0,0
BusinessConfig={storageDistance=4}
local core={GetPlayerCharacterId=function(_,src)assert(src==1);return who end}
local inv={
 GetStorageContents=function(_,id)assert(id==storage);if box then return true,box end;return false,'not_found' end,
 CreateStorage=function(_,d)assert(d.id==storage);box=box or {slots={},revision=0};return true end,
 OpenStorage=function(_,src,id)assert(src==1 and id==storage);opened=opened+1;return true end
}
exports=setmetatable({frontier_core=core,frontier_inventory=inv,frontier_economy={},frontier_property={GetBusinessFixture=function(_,s,i)if s==sid and i==fid then return position end end}},{__call=function(_,k,v)api[k]=v end})
GetInvokingResource=function()return caller end
GetResourceState=function()return 'missing' end
GetPlayerPed=function()return 5 end
GetPlayerRoutingBucket=function()return 0 end
GetEntityCoords=function()return {x=0,y=0,z=0}end
RegisterNetEvent=function(e,f)event[e]=f end
AddEventHandler=function(e,f)event[e]=f end
RegisterCommand=function()end
TriggerClientEvent=function(e)if e=='frontier_business:view' then views=views+1 end end
CreateThread=function(f)f()end
json={decode=function(v)return v end,encode=function(v)return v end}
local function query(q,a)
 if q:find('INSERT INTO fb_fixtures',1,true) then
  fixture={id=a[1],property_id=a[2],owner_type=a[3],owner_id=a[4],kind=a[5],name=a[6],grantor=a[7]};return {}
 end
 if q:find('SELECT c.id,c.name FROM fb_companies',1,true) then return {{id=target,name='Test company'}}end
 error('Unexpected query: '..q)
end
local function single(q,a)
 if q:find('FROM fb_fixtures WHERE id=',1,true) then return fixture end
 if q:find('FROM fb_companies WHERE id=',1,true) and a[1]==target then return {id=target,name='Test company',status='active'}end
 if q:find('FROM fb_locations WHERE',1,true) then return grant and {grantor=who,rights={stock=true}}or nil end
 if q:find('FROM fb_employees',1,true) or q:find('FROM fb_retail WHERE',1,true) then return nil end
 error('Unexpected single: '..q)
end
local function scalar(q)
 if q:find('FROM fp_owners',1,true) then return owner and 1 or 0 end
 if q:find('FROM fb_shares',1,true) then return companyPermission and 10000 or nil end
 error('Unexpected scalar: '..q)
end
MySQL={query={await=query},single={await=single},scalar={await=scalar},update={await=function(q,a)
 assert(q:find('c.revision=c.revision+1',1,true) and q:find('NOT EXISTS',1,true))
 assert(a[1]=='s_'..storage and a[2]==target and a[4]==fid and a[5]==who)
 if next(box.slots) or a[6]~=box.revision then return 0 end
 fixture.owner_type='company';fixture.owner_id=target;box.revision=box.revision+1;updates=updates+1;return 2
end},ready=function()end}
dofile('server/main.lua')
-- Skip worker startup; ready is the shared lexical variable.
for i=1,30 do local n=debug.getupvalue(api.LinkChest,i);if n=='ready' then debug.setupvalue(api.LinkChest,i,true);break elseif not n then break end end
local interact=event['frontier_business:fixture']
owner=false;interact(1,sid,fid);assert(not fixture and opened==0)
owner=true;interact(1,sid,fid);assert(fixture.owner_type=='character' and opened==1 and views==0)
interact(1,sid,fid);assert(opened==2 and views==0)
caller='frontier_inventory';local h=api.GetChestHeader(1,storage);assert(h and not h.linked and #h.options==1)
box.slots={1};local ok,e=api.LinkChest(1,storage,target,0);assert(not ok and e=='chest_not_empty' and updates==0)
box.slots={};grant=false;ok,e=api.LinkChest(1,storage,target,0);assert(not ok and e=='forbidden')
grant=true;ok,e=api.LinkChest(1,storage,target,1);assert(not ok and e=='conflict')
caller='untrusted';ok,e=api.LinkChest(1,storage,target,0);assert(not ok and e=='forbidden')
caller='frontier_inventory';assert(api.LinkChest(1,storage,target,0));assert(fixture.owner_type=='company' and updates==1 and box.revision==1)
assert(api.LinkChest(1,storage,target,0) and updates==1,'Same target retry must be harmless')
h=api.GetChestHeader(1,storage);assert(h.linked and h.owner=='Test company' and #h.options==0)
companyPermission=false;assert(not api.GetChestHeader(1,storage));caller='frontier_property';interact(1,sid,fid);assert(opened==2 and views==0)
print('Direct storage opening, personal registration, link authorization and revision guard passed')
