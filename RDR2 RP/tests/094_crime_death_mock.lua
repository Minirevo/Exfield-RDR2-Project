-- Real crime journal tick / medical death handler. SQL and native fixtures.
local root='resources/[Frontier]/frontier_sheriff/'
local now=1000;local ms=1000;os.time=function()return now end
function GetGameTimer()return ms end
function joaat(s)return #s end
function GetInvokingResource()return 'frontier_medical'end
function GetPlayerPed(s)return s+100 end
function DoesEntityExist()return true end
function GetEntityModel()return 123 end
function GetResourceState()return 'stopped'end
local inbox={};local profiles={};local reports=0;local stopped=0;local statuses={}
local function apply(q,v)
 if q:find('DELETE FROM fs_crime_inbox WHERE suspect_id=',1,true)then inbox[v[1]]=nil end
 if q:find('UPDATE fs_crime_profiles SET stars=0',1,true)then
  for _,p in pairs(profiles)do if p.case_id==v[2]then p.stars=0;p.points=0;p.expires=0;p.updated=v[1]end end
 end
 if q:find('INSERT INTO fs_crime_reports',1,true)then reports=reports+1 end
end
MySQL={query={await=function(q)
 if q:find('SELECT * FROM fs_crime_inbox',1,true)then local a={};for _,v in pairs(inbox)do a[#a+1]=v end;return a end
 return {}
end},single={await=function(q,v)if q:find('active_actor',1,true)then return profiles[v[1]]end end},scalar={await=function()return nil end},update={await=apply},transaction={await=function(stmts)for _,s in ipairs(stmts)do apply(s.query,s.values)end;return true end}}
local core={GetPlayers=function()return {}end}
exports=setmetatable({frontier_core=core},{__call=function()end})
local handlers={}
function RegisterNetEvent(name,fn)handlers[name]=fn end
function AddEventHandler(name,fn)handlers[name]=fn end
function TriggerClientEvent(e,src,v)if e=='frontier_sheriff:crime:status' then statuses[src]=v end end
SheriffConfig={stations={valentine={x=0,y=0,z=0}}}
SheriffRules={distance=function(a,b)if not a or not b then return math.huge end;return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2)end}
SheriffNpcLaw={near=function()return true end,update=function()end,stop=function()stopped=stopped+1 end}
dofile(root..'crime_config.lua');dofile(root..'crime_rules.lua');dofile(root..'crime_server.lua')
local id=0;local dead={}
local names={[1]='alice',[2]='bob'}
local adapter={cid=function(src)return names[src]end,online=function(who)for s,c in pairs(names)do if c==who then return s end end end,
 npcAlive=function(src)return not dead[src]end,officer=function()return false end,capable=function(src)return not dead[src]end,pos=function()return {x=0,y=0,z=0}end,ready=function()return true end,
 uid=function()id=id+1;return tostring(id)end,name=function(src)return names[src]end,notify=function()end,check=function(x,msg)assert(x,msg);return x end}
SheriffCrime.install(adapter)
-- Alice dies while first offence is only in the inbox and in memory.
inbox.alice={suspect_id='alice',id='old',offence='assault'}
assert(SheriffCrime.confirmed(1,'assault','pending',false))
dead[1]=true;handlers['frontier:confirmedDeath'](1,'alice','life1')
assert(not SheriffCrime.confirmed(1,'assault','late',false))
-- Bob dies with an active wanted record and outstanding bounty.
profiles.bob={case_id='caseB',suspect_id='bob',stars=4,points=120,bounty=3000,updated=999,department='valentine',expires=0}
inbox.bob={suspect_id='bob',id='oldB',offence='assault'}
dead[2]=true;handlers['frontier:confirmedDeath'](2,'bob','life2')
SheriffCrime.tick(now)
assert(not inbox.alice and not inbox.bob and reports==0)
assert(profiles.bob.stars==0 and profiles.bob.points==0 and profiles.bob.bounty==3000)
assert(statuses[1]==false and statuses[2].stars==0 and statuses[2].bounty==3000 and stopped==2)
-- A fresh life is able to commit an offence rather than being permanently exempt.
dead[1]=false;assert(SheriffCrime.confirmed(1,'assault','new offence',false))
now=now+1;ms=ms+1000;SheriffCrime.tick(now);assert(reports==1)
print('0.9.4 confirmed-death registry: queued/inbox cleanup, bounty retention, pursuit stop and new life offence PASS')
