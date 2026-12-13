-- Isolated social server test: durable rows, migration, receipt boundary.
local function copy(t)if type(t)~='table'then return t end;local o={};for k,v in pairs(t)do o[k]=copy(v)end;return o end
json={encode=copy,decode=copy}
local legacy={chips={legacy=30},house=4980,solo={legacy={stake=20}}}
local db,cash,receipts,events,threads,clock,serial,writes={},{a=1000,b=1000},{},{},{},0,0,0
local result,uncertain
local api={};local caller='frontier_property'
GetInvokingResource=function()return caller end
source=1
GetGameTimer=function()return clock end
GetResourceState=function()return 'stopped'end
RegisterNetEvent=function(n,f)events[n]=f end
AddEventHandler=function()end
CreateThread=function(f)threads[#threads+1]=f end
Wait=function()coroutine.yield()end
TriggerClientEvent=function(_,_,_,ok,v)result={ok,v}end
FrontierLiving={saloons={},near=function()return 'test',{name='Test saloon'}end}
exports=setmetatable({frontier_core={GetPlayerCharacterId=function(_,src)return src==1 and 'a' or 'b'end,GetPlayer=function(_,src)return {name='Player'..src}end},frontier_economy={SocialExchange=function(_,key)
 if receipts[key]then return true end
 local p=db['exchange:'..key];assert(p and p.key==key)
 if p.kind=='buy'then if cash[p.owner]<p.amount then return false,'insufficient_funds'end;cash[p.owner]=cash[p.owner]-p.amount else cash[p.owner]=cash[p.owner]+p.amount end
 receipts[key]=true
 if uncertain==p.owner then uncertain=nil;return false,'database_error'end
 return true
end}},{__call=function(_,name,fn)api[name]=fn end})
MySQL={ready=function(f)f()end,
 query={await=function(q)
  if q:find('SELECT part_key')then local rows={};for k,v in pairs(db)do rows[#rows+1]={part_key=k,payload=copy(v)}end;return rows end
  return {}
 end},
 scalar={await=function(q)if q:find('UUID')then serial=serial+1;return tostring(serial)end;return copy(legacy)end},
 transaction={await=function(stm)
  writes=writes+1
  for _,v in ipairs(stm)do if v.query:find('DELETE')then db[v.values[1]]=nil else db[v.values[1]]=copy(v.values[2])end end
  return true
 end}}
dofile('social_rules.lua');dofile('social_storage.lua');dofile('social_server.lua')
local function act(src,d,ok)
 source=src;clock=clock+500;events['frontier_character:socialAction'](clock,d);assert(result[1]==(ok~=false),tostring(result[2]));return result[2]
end
local function bal(id)return db['wallet:'..id] or 0 end
assert(bal('legacy')==50 and db.house==5000 and db.version==1)
assert(FrontierLiving.social(1,'a').chips==0)
act(1,{op='buyChips',amount=100});assert(cash.a==900 and bal('a')==100)
act(1,{op='sellChips',amount=50});assert(cash.a==950 and bal('a')==50)
act(1,{op='sellChips',amount=51},false);assert(cash.a==950 and bal('a')==50)
act(1,{op='buyChips',amount=1000},false);assert(cash.a==950 and bal('a')==50)
uncertain='a';act(1,{op='buyChips',amount=10},false)
assert(cash.a==940 and bal('a')==50)
act(2,{op='buyChips',amount=100});assert(cash.b==900 and bal('b')==100)
-- Recover the unknown cash result using the same persisted receipt key.
dofile('social_server.lua')
local worker=coroutine.create(threads[#threads]);assert(coroutine.resume(worker));assert(coroutine.resume(worker))
local retry=coroutine.create(threads[#threads]);assert(coroutine.resume(retry))
assert(cash.a==940 and bal('a')==60)
local conserved=db.house+bal('a')+bal('b')
act(1,{op='diceNPC',stake=25});assert(db.house+bal('a')+bal('b')==conserved)
act(1,{op='createTable',kind='poker',stake=10});act(2,{op='join'})
assert(db['escrow:table:town_test'] and bal('a')+bal('b')+db.house+20==conserved)
dofile('social_server.lua');assert(bal('a')+bal('b')+db.house==conserved and not db['escrow:table:town_test'])
dofile('social_server.lua');assert(bal('a')+bal('b')+db.house==conserved)
local before=writes
local v=act(1,{op='rangeStart',difficulty='easy',paid=false});assert(v.range.count==5 and v.range.wait==5000 and #v.range.npcs==4)
for i=1,5 do clock=clock+v.range.wait;v=act(1,{op='rangeHit',token=v.range.token,x=v.range.x,y=v.range.y})end
assert(v.range.done and v.range.hits==5 and v.range.accuracy==100 and v.range.score>300 and writes==before)
act(1,{op='rangeStart',difficulty='easy',paid=true},false)
print('Social migration, isolated pending exchange, cash conservation, restart refund, and zero-write practice passed')

-- NPC-only rounds conserve chips and cannot be replayed after restart.
local funds=db.house+bal('a');caller='frontier_property'
assert(api.NpcVenueRound('a','venue','table'))
assert(db.house+bal('a')==funds and db['npcround:a'].paid==2)
assert(not api.NpcVenueRound('a','othervenue','other'))
dofile('social_server.lua');assert(not api.NpcVenueRound('a','venue','table'))
caller='other';assert(not api.NpcVenueRound('a','venue','table'))
print('NPC gambling commission conservation, restart cooldown and caller check passed')
