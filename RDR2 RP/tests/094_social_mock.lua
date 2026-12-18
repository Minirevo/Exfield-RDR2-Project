-- Real social server, storage and rules; deterministic fake SQL, times and players.
local root='resources/[Frontier]/frontier_character/'
local clock=1000;local ms=0;os.time=function()return clock end
GetGameTimer=function()return ms end
local function copy(t)if type(t)~='table'then return t end;local o={};for k,v in pairs(t)do o[k]=copy(v)end;return o end
local encoded,serial={},0
json={encode=function(v)serial=serial+1;encoded[tostring(serial)]=copy(v);return tostring(serial)end,decode=function(s)return copy(encoded[s])end}
local at={[1]='valentine',[2]='valentine',[3]='rhodes'}
local core={}
function core:GetPlayerCharacterId(src)return ({[1]='a',[2]='b',[3]='c'})[src]end
function core:GetPlayer(src)return {name='Player'..src}end
FrontierLiving={saloons={valentine={name='Valentine'},rhodes={name='Rhodes'}},tables={}}
function FrontierLiving.near(src,sites)local k=at[src];return k,sites[k]end
function GetResourceState()return 'stopped'end
local handlers,threads,last={},{},nil
function RegisterNetEvent(name,fn)handlers[name]=fn end
function AddEventHandler()end
function TriggerClientEvent(_,src,seq,ok,result)last={ok=ok,result=copy(result)}end
function CreateThread(fn)threads[#threads+1]=coroutine.create(fn)end
function Wait()coroutine.yield()end
exports=setmetatable({frontier_core=core},{__call=function()end})
local rows={}
for k,v in pairs({version=1,house=5000,['wallet:a']=100,['wallet:b']=100,['wallet:c']=100})do rows[#rows+1]={part_key=k,payload=json.encode(v)}end
local commits=0
MySQL={query={await=function(s)if s:find('SELECT part_key',1,true)then return rows end;return {}end},scalar={await=function()return nil end},transaction={await=function(stmts)commits=commits+1;assert(#stmts>0);return true end},ready=function(fn)fn()end}
dofile(root..'social_rules.lua');dofile(root..'social_storage.lua');dofile(root..'social_server.lua')
local function action(src,d,success)
 source=src;ms=ms+300;last=nil;handlers['frontier_character:socialAction'](ms,d)
 assert(last and last.ok==success,(d.op..' expected '..tostring(success)..' got '..tostring(last and last.result)))
 return last.result
end
local function tick()
 clock=clock+1;ms=ms+1000;local ok,why=coroutine.resume(threads[1]);assert(ok,why)
end
tick()
local s=action(1,{op='createTable',kind='poker',stake=20},true);local first=s.table.id
assert(first and s.chips==80 and s.table.pot==20)
action(2,{op='join',round='stale'},false)
s=action(2,{op='join',round=first},true);assert(s.chips==80 and s.table.pot==40)
s=action(1,{op='startTable',round=first},true);assert(s.table.state=='draw' and #s.table.hand==5)
action(1,{op='draw',round=first,indices={[1]=1,[3]=3}},false)
action(1,{op='draw',round=first,indices={}},true)
-- Both absent in the SAME maintenance pass; do not pay the first one processed.
at[1]=nil;at[2]=nil;tick();at[1]='valentine';at[2]='valentine'
s=action(1,{op='snapshot'},true);assert(s.chips==100 and s.table.state=='done' and #s.table.people==2)
s=action(2,{op='snapshot'},true);assert(s.chips==100)
-- Completed all-folded result times out; a captured old click cannot mutate new table.
clock=clock+46;tick()
s=action(1,{op='createTable',kind='dice',stake=10},true);local second=s.table.id;assert(second~=first)
action(2,{op='join',round=first},false)
action(2,{op='join',round=second},true)
s=action(1,{op='startTable',round=second},true);assert(s.table.state=='done')
local b=action(2,{op='snapshot'},true)
assert(s.chips+b.chips==199,'95 percent payout / one chip fee')
assert((s.table.payout or 0)+(b.table.payout or 0)==19)
assert(#s.table.people==2 and #s.table.people[1].dice==2)
action(1,{op='leave',round=second},true);action(2,{op='leave',round=second},true)
-- Lobby departure refund, host handover and replay guard.
s=action(1,{op='createTable',kind='poker',stake=5},true);local third=s.table.id
action(2,{op='join',round=third},true)
action(1,{op='leave',round=third},true)
s=action(2,{op='snapshot'},true);assert(s.table.host and #s.table.people==1 and s.table.pot==5)
action(1,{op='leave',round=third},false)
assert(commits>=8)
print('0.9.4 social server: stale requests, sparse draw, simultaneous disconnect refund, dice pot/commission, host handover PASS')
