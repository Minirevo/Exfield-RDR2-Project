-- Isolated social server test: mock DB persistence and the economy receipt boundary.
local function copy(t)if type(t)~='table'then return t end;local o={};for k,v in pairs(t)do o[k]=copy(v)end;return o end
json={encode=copy,decode=copy}
local db,cash,receipts,events,threads,clock,serial=nil,{a=1000,b=1000},{},{},{},0,0
local result
source=1
GetGameTimer=function()return clock end
GetResourceState=function()return 'stopped'end
RegisterNetEvent=function(n,f)events[n]=f end
AddEventHandler=function()end
CreateThread=function(f)threads[#threads+1]=f end
Wait=function()coroutine.yield()end
TriggerClientEvent=function(_,_,_,ok,v)result={ok,v}end
FrontierLiving={saloons={},near=function()return 'test',{name='Test saloon'}end}
exports={frontier_core={GetPlayerCharacterId=function(_,src)return src==1 and 'a' or 'b'end,GetPlayer=function(_,src)return {name='Player'..src}end},frontier_economy={SocialExchange=function(_,key)
 if receipts[key]then return true end
 local p=db.pending;assert(p and p.key==key)
 if p.kind=='buy'then if cash[p.owner]<p.amount then return false,'insufficient_funds'end;cash[p.owner]=cash[p.owner]-p.amount else cash[p.owner]=cash[p.owner]+p.amount end
 receipts[key]=true;return true
end}}
MySQL={ready=function(f)f()end,query={await=function()return {}end},scalar={await=function(q)if q:find('UUID')then serial=serial+1;return tostring(serial)end;return copy(db)end},update={await=function(q,args)if q:find('INSERT IGNORE')then db=db or copy(args[1])else db=copy(args[1])end;return 1 end}}
dofile('social_rules.lua')
dofile('social_server.lua')
local function act(src,d,ok)
 source=src;clock=clock+500;events['frontier_character:socialAction'](clock,d);assert(result[1]==(ok~=false),tostring(result[2]));return result[2]
end
assert(FrontierLiving.social(1,'a').chips==0)
act(1,{op='buyChips',amount=100});assert(cash.a==900 and db.chips.a==100)
act(1,{op='sellChips',amount=50});assert(cash.a==950 and db.chips.a==50)
act(1,{op='sellChips',amount=51},false);assert(cash.a==950 and db.chips.a==50)
act(1,{op='buyChips',amount=1000},false);assert(cash.a==950 and db.chips.a==50 and not db.pending)
act(2,{op='buyChips',amount=100});assert(cash.b==900 and db.chips.b==100)
local conserved=db.house+db.chips.a+db.chips.b
act(1,{op='diceNPC',stake=25});assert(db.house+db.chips.a+db.chips.b==conserved)
act(1,{op='createTable',kind='poker',stake=10});act(2,{op='join'});assert(db.chips.a+db.chips.b+db.house+db.tables.town_test.pot==conserved)
dofile('social_server.lua');assert(db.chips.a+db.chips.b+db.house==conserved and not next(db.tables))
local v=act(1,{op='rangeStart',difficulty='easy',paid=false});assert(v.range.count==5 and v.range.wait==5000 and #v.range.npcs==4)
for i=1,5 do clock=clock+v.range.wait;v=act(1,{op='rangeHit',token=v.range.token,x=v.range.x,y=v.range.y})end
assert(v.range.done and v.range.hits==5 and v.range.accuracy==100 and v.range.score>300)
act(1,{op='rangeStart',difficulty='easy',paid=true},false)
print('Social cash conservation, restart refund, chip exchange and target scoring passed')
