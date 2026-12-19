-- Runs without RedM using a tiny mock of the actual Cfx callbacks and SQL API.
local root=arg and arg[1] or 'resources/[Frontier]/frontier_character'
local id='test-character'
local other='other-character'
local caller='frontier_shops'
local ticks=0
local persisted={}
local reg,net,threads,packets={}, {}, {}, {}
local current={[7]=id}
local creditCount=0
local economicReceipts={}
local failReward=false
local eco={}
function eco:QuestReward(src,expected,group,amount)
 assert(current[src]==expected)
 local key=expected..':'..group
 if not economicReceipts[key] then creditCount=creditCount+1;economicReceipts[key]=amount end
 return true
end
local core={}
function core:GetPlayerCharacterId(src)return current[src] end
function core:GetPlayers()local out={};for src,c in pairs(current)do out[#out+1]={source=src,frontierCharacterId=c}end;return out end
exports=setmetatable({frontier_core=core,frontier_economy=eco},{__call=function(_,name,fn)reg[name]=fn end})
function GetInvokingResource()return caller end
function GetResourceState()return 'started' end
function GetGameTimer()ticks=ticks+1500;return ticks end
function RegisterNetEvent(name,fn)net[name]=fn end
function AddEventHandler()end
function SetTimeout()end
function TriggerClientEvent(event,src,...)packets[#packets+1]={event,src,...}end
function CreateThread(fn)threads[#threads+1]=coroutine.create(fn)end
function Wait()coroutine.yield()end
MySQL={ready=function(fn)fn()end,
 query={await=function(sql,args)
 if sql:match('CREATE TABLE') then return {} end
 assert(sql:match('SELECT milestone'));local out={}
 for k in pairs(persisted[args[1]] or {})do out[#out+1]={milestone=k}end
 return out
 end},
 update={await=function(sql,args)
 assert(sql:match('INSERT IGNORE'))
 if failReward and args[2]:match('^reward:') then error('simulated DB disconnect')end
 local marks=persisted[args[1]] or {};persisted[args[1]]=marks
 local existed=marks[args[2]];marks[args[2]]=true
 return existed and 0 or 1
 end}}
dofile(root..'/quest_config.lua');dofile(root..'/quest_server.lua')
local function poll(n)for _=1,n do local ok,e=coroutine.resume(threads[1]);assert(ok,e)end end
local function claim(group,seq)
 source=7;net['frontier_character:questClaim'](seq or 1,group)
 local p=packets[#packets];assert(p[1]=='frontier_character:questClaimResult');return p[4],p[5]
end
assert(reg.QuestProgress(id,'shop_visit'))
assert(not reg.QuestProgress(id,'deposit'))
assert(not reg.QuestProgress(id,'reward:start'))
source=7
assert(not net['frontier_character:questProgress'])
local ok,why=claim('start');assert(not ok and why=='incomplete')
poll(3);assert(FrontierQuests.page(7,id).completed.shop_visit)
for _,s in ipairs(FrontierQuests.byId.start.steps)do caller=s.resource;assert(reg.QuestProgress(id,s.id)) end
poll(4)
local d=FrontierQuests.page(7,id)
for _,s in ipairs(FrontierQuests.byId.start.steps)do assert(d.completed[s.id],s.id)end
failReward=true;ok,why=claim('start',2);assert(not ok and creditCount==1)
failReward=false;ok,why=claim('start',3);assert(ok and why=='paid' and creditCount==1)
ok,why=claim('start',4);assert(not ok and why=='claimed' and creditCount==1)
caller='frontier_jobs';assert(reg.QuestProgress(id,'farm_plant'));poll(3)
assert(not reg.QuestProgress(id,'outlaw_raid'),'unrelated resource cannot complete outlaw quest')
caller='frontier_outlaw';for _,s in ipairs(FrontierQuests.byId.outlaw.steps)do assert(reg.QuestProgress(id,s.id))end
poll(4);assert(FrontierQuests.page(7,id).completed.outlaw_raid)
assert(FrontierQuests.page(7,id).completed.farm_plant)
current[7]=other
assert(not FrontierQuests.page(7,other).completed.shop_visit)
ok,why=claim('start',5);assert(not ok and why=='incomplete' and creditCount==1)
local total,seen=0,{}
for _,g in ipairs(FrontierQuests.groups)do
 assert(g.reward>0 and #g.title==2)
 for _,s in ipairs(g.steps)do assert(not seen[s.id]);seen[s.id]=true;total=total+1;assert(#s.title==2 and #s.hint==2 and #s.frames==3);for _,f in ipairs(s.frames)do assert(#f.caption==2 and f.icon~='')end end
end
print('Quest server PASS: '..#FrontierQuests.groups..' categories, '..total..' bilingual steps; trusted callers, read, persistence, no client completion, incomplete and replayed claims, per-character isolation.')
