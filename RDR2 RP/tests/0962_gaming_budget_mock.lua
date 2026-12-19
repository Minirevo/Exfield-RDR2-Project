local root='resources/[Frontier]/frontier_character/'
local clock=1700000000;os.time=function()return clock end
local function copy(t)if type(t)~='table'then return t end;local o={};for k,v in pairs(t)do o[k]=copy(v)end;return o end
local encoded,serial={},0
json={encode=function(v)serial=serial+1;encoded[tostring(serial)]=copy(v);return tostring(serial)end,decode=function(s)return copy(encoded[s])end}
dofile(root..'living_config.lua');dofile(root..'social_rules.lua');dofile(root..'social_storage.lua')
assert(FrontierLiving.npcGambling.dailyCap==3500 and FrontierLiving.npcGambling.interval==150)
FrontierLiving.npcGambling.dailyCap=100
local owner='f_owner';local a,b,c=string.rep('a',32),string.rep('b',32),string.rep('c',32)
local caller='frontier_property';function GetInvokingResource()return caller end
function GetResourceState()return 'started'end
function GetGameTimer()return 10000 end
local registered,net,threads={},{},{}
function RegisterNetEvent(n,f)net[n]=f end
function AddEventHandler()end
function CreateThread(f)threads[#threads+1]=f end
function TriggerClientEvent()end
local core={GetPlayerCharacterId=function()return owner end,GetPlayer=function()return {name='Owner'}end}
exports=setmetatable({frontier_core=core,frontier_property={NearbySocialTable=function()return {id=a,name='Table',owner=owner}end}},{__call=function(_,name,fn)registered[name]=fn end})
local data={version=1,house=50,['wallet:'..owner]=100,['npcround:'..owner]={day=math.floor(clock/86400),slot=math.floor(clock/300),paid=2}}
local db={};for k,v in pairs(data)do db[k]=json.encode(v)end
MySQL={query={await=function(s)
 if s:find('SELECT part_key',1,true)then local rows={};for k,v in pairs(db)do rows[#rows+1]={part_key=k,payload=v}end;return rows end;return {}
end},scalar={await=function()return nil end},transaction={await=function(stmts)
 for _,x in ipairs(stmts)do if x.query:find('DELETE',1,true)then db[x.values[1]]=nil else db[x.values[1]]=x.values[2]end end;return true
end},ready=function(fn)fn()end}
local function load()dofile(root..'social_server.lua')end
load()
local function value(k)return db[k] and json.decode(db[k])end
local function round(tableId,patrons,quality)return registered.NpcVenueRound(owner,'venue',tableId,patrons,quality)end
caller='another';assert(not round(a,4,100));caller='frontier_property'
assert(not round(a,1,100))
local ok,r=round(a,4,100);assert(ok and r.commission==48 and r.remaining==50 and r.nextAt==clock+150)
assert(value('house')==50 and value('wallet:'..owner)==148)
assert(not round(a,4,100))
-- Restart preserves both the existing wallet and the table cooldown.
load();assert(not round(a,4,100));assert(registered.NpcVenueBudget(owner).remaining==50)
ok,r=round(b,4,100);assert(ok and r.commission==48 and r.remaining==2)
assert(not round(c,2,20))
assert(value('house')==50 and value('wallet:'..owner)==196 and value('npcround:'..owner).paid==98)
caller='frontier_business';local ledger=registered.VenueGamingLedger({a,b});assert(ledger[a].npcGuests==4 and ledger[b].npcChips==48)
caller='frontier_property';clock=clock+86400;assert(registered.NpcVenueBudget(owner).remaining==100)
ok,r=round(a,2,0);assert(ok and r.commission==16 and r.remaining==84)
assert(value('gaming:'..a..':'..owner).npcChips==64,'ledger updates must survive restart')
assert(value('gaming:'..a..':'..owner).npcGuests==6)
-- A live human lobby prevents simulated sessions on that physical table.
clock=clock+151;source=1;net['frontier_character:socialAction'](1,{op='createTable',kind='dice',stake=5});source=nil
assert(registered.ActiveVenueTables()[a]);assert(not round(a,4,100))
assert(value('wallet:'..owner)==207 and value('house')==50)
print('0.9.6.2 gaming revenue: old ledger migration, proportional NPC commission, restart-proof cooldown and owner cap, fresh daily allowance, human table exclusion and untouched house reserve PASS')
-- New company venues settle durable bank intents, never character chips.
caller='frontier_property';clock=clock+86400
local company='company:0123456789abcdef0123456789abcdef'
local originalRandom=math.random
math.random=function(lo,hi)if not lo then return .001 end return lo end
local ok,v=registered.NpcVenueRound(company,'venue','companytable',4,100,90)
assert(ok and v.profile=='vip' and v.bonus==1000 and v.commission==1048)
local count=0
for key,payload in pairs(db)do if key:match('^gamepay:')then local v=json.decode(payload);assert(v.company==company:sub(9) and v.amount==1048);count=count+1 end end
assert(count==1 and not value('wallet:'..company))
load();clock=clock+151
ok,v=registered.NpcVenueRound(company,'venue','companytable',4,100,90)
assert(ok and v.profile=='regular' and v.bonus==0 and value('npcround:'..company).vipPaid==1000)
assert(value('npcround:'..company).vipAt>clock)
math.random=originalRandom
print('0.9.7 premium allowance, durable cooldown and company payment intent PASS')
