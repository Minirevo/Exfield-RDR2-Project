-- Isolated server contract test: the real handler queues, persists and deduplicates offences.
dofile('config.lua');dofile('rules.lua');dofile('crime_config.lua');dofile('crime_rules.lua')
local C,R=SheriffCrimeConfig,SheriffCrimeRules
local events,exposed,rows,profiles={}, {}, {}, {}
local ms=100000;local uid=0
local caller='frontier_logistics'
local model=1124384604
function joaat(name) if name=='s_m_m_valcowpoke_01' then return model end return 1 end
local here={x=-277.73,y=804.84,z=119.38}
local q={x=here.x+4,y=here.y,z=here.z}
local w={x=here.x+5,y=here.y+3,z=here.z}
local peds={[10]={p=here,model=5,owner=2,hp=100},[20]={p=q,model=model,owner=2,hp=0},[30]={p=w,model=model,owner=2,hp=100}}
function GetGameTimer()return ms end
function GetPlayerPed(src)return src==2 and 10 or 0 end
function DoesEntityExist(p)return peds[p]~=nil end
function GetEntityType(p)return DoesEntityExist(p) and 1 or 0 end
function GetEntityCoords(p)return peds[p].p end
function GetEntityModel(p)return peds[p] and peds[p].model or 0 end
function GetEntityHealth(p)return peds[p] and peds[p].hp or 0 end
function GetEntityMaxHealth(p)return 100 end
function GetEntityRoutingBucket()return 0 end
function GetEntityPopulationType()return 4 end
function NetworkGetEntityFromNetworkId(n)return peds[n] and n or 0 end
function NetworkGetNetworkIdFromEntity(n)return n end
function NetworkGetEntityOwner(p)return peds[p] and peds[p].owner end
function GetPedSourceOfDeath(p)return p==20 and 10 or 0 end
function GetInvokingResource()return caller end
function GetResourceState()return 'stopped' end
function TriggerClientEvent()end
function RegisterNetEvent(name,fn)events[name]=fn end
function AddEventHandler(name,fn)events[name]=fn end
exports=setmetatable({frontier_core={GetPlayers=function()return {{source=2}}end},frontier_inventory={},frontier_economy={},frontier_skills={}},{__call=function(_,name,fn)exposed[name]=fn end})
MySQL={query={await=function()return {}end},single={await=function(sql,v)if sql:find('active_actor',1,true)then return profiles[v[1]]end end},scalar={await=function()return nil end},update={await=function()return 1 end},transaction={await=function(statements)
 for _,x in ipairs(statements)do
  if x.query:find('INSERT INTO fs_crime_reports',1,true)then rows[#rows+1]=x.values[4] end
  if x.query:find('INSERT INTO fs_crime_profiles',1,true)then local a=x.values;profiles[a[2]]={case_id=a[1],suspect_id=a[2],department=a[4],points=a[5],stars=a[6],bounty=a[7],identified=a[8],suspect_name=a[9],expires=a[13]}end
  if x.query:find('UPDATE fs_crime_profiles SET department',1,true)then local a=x.values;for _,p in pairs(profiles)do if p.case_id==a[11]then p.department=a[1];p.points=a[2];p.stars=a[3];p.bounty=a[4];p.expires=a[10]end end end
 end
 return true
end}}
dofile('crime_server.lua')
SheriffCrime.install({cid=function(s)return s==2 and 'character2' or nil end,pos=function(s)return s==2 and here or nil end,officer=function()return nil end,ready=function()return true end,uid=function()uid=uid+1;return ('%032x'):format(uid)end,online=function()return nil end,name=function()return 'Test' end,notify=function()end,check=function(x,msg)assert(x,msg);return x end,run=function(_,fn)fn()end})
local E='frontier_sheriff:crime:'
local victim={token=1,net=20,model=model,population=4,p=q,dead=true,player=false,witness={net=30,model=model,population=4,p=w,visible=true}}
source=2;events[E..'violence']({victim});SheriffCrime.tick(os.time())
assert(rows[1]=='murder' and profiles.character2.points==80 and profiles.character2.stars==3,'murder must reach wanted registry')
ms=ms+1000;events[E..'violence']({victim});SheriffCrime.tick(os.time());assert(#rows==1,'same death must not repeat')
assert(exposed.RecordVerifiedOffence(2,'theft','Verified stolen freight'))
assert(not exposed.RecordVerifiedOffence(2,'murder','Forged offence'))
caller='untrusted';assert(not exposed.RecordVerifiedOffence(2,'theft','Forged offence'))
SheriffCrime.tick(os.time());assert(rows[2]=='theft' and profiles.character2.points==95)
assert(SheriffCrime.confirmed(2,'escape','Escaped custody',true));SheriffCrime.tick(os.time());assert(rows[3]=='escape' and profiles.character2.points==135)
print('Verified crime handlers, murder deduplication, wanted escalation and trusted exports passed')
