-- Test the real network handler with a minimal server adapter.
local events,replies,queries={},{},{}
local character='f_'..string.rep('a',32)
local clock=1000
source=21
GetGameTimer=function()return clock end
GetResourceState=function()return 'started' end
RegisterNetEvent=function(e,f)events[e]=f end
AddEventHandler=function(e,f)events[e]=f end
TriggerClientEvent=function(e,src,seq,page,ok,data)replies[#replies+1]={src=src,seq=seq,page=page,ok=ok,data=data}end
local core={}
function core:GetPlayerCharacterId(src)assert(src==21);return character end
function core:GetPlayer(src)assert(src==21);return {frontierCharacterId=character,name='Ledger tester',age=27,characterData={dateOfBirth='1870-01-01'}}end
exports={frontier_core=core,frontier_economy={GetLedgerBalances=function(_,src)assert(src==21);return true,{characterId=character,cash=100,bank=200}end},frontier_business={HasCompanyPermission=function(_,company,id,perm)assert(id==character and perm=='licenses');return company=='yes'end},frontier_property={LedgerOwnedPlots=function(_,src)assert(src==21);return {{name='Ranch',radius=100}}end},frontier_skills={LedgerSkills=function(_,src)assert(src==21);return {{name='Logging',xp=5,level=1,progress=.05}}end}}
MySQL={query={await=function(q,a)
 queries[#queries+1]=q
 for _,id in ipairs(a)do assert(id==character)end
 if q:find('FROM fb_licenses l',1,true) then return {{owner_id='yes',category='commerce'},{owner_id='no',category='weapons'}} end
 if q:find('FROM fb_licenses WHERE',1,true) then return {{category='agriculture'}} end
 return {}
end}}
dofile('server.lua')
local req=events['frontier_character:request']
req(1,'character')
assert(#queries==0 and replies[1].ok and replies[1].data.cash==100 and replies[1].data.age==27 and replies[1].data.birth==nil)
req(2,'trade')
assert(not replies[2].ok and #queries==0,'Throttle must prevent query spam')
clock=1500;req(3,'trade')
assert(replies[3].ok and #queries==2 and queries[1]:find('WHERE buyer_id=?',1,true))
clock=2000;req(4,'licenses')
local licenses=replies[4].data.licenses
assert(#licenses==2 and licenses[2].owner_id=='yes','Do not expose unauthorized company licenses')
clock=2500;req(5,'properties')
assert(replies[5].data.plots[1].name=='Ranch')
clock=3000;req(6,'professions')
assert(replies[6].data.skills[1].xp==5)
local before=#replies
req(7,'admin');req({},'trade');req(9,'inventory')
assert(#replies==before,'Reject invalid pages and sequence types')
character=nil;clock=4000;req(8,'character')
assert(#replies==before,'No data without loaded character')
print('Ledger requests, lazy queries, permissions, page validation and session check passed')
