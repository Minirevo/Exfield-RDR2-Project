-- Real hospitality module, in-memory SQL and durable economy/inventory boundaries.
local root='resources/[Frontier]/frontier_business/server/'
dofile(root..'hospitality_rules.lua')
local t=1700000000;os.time=function()return t end
local f={id=('a'):rep(32),property_id='plot',kind='counter',owner_type='company',owner_id=('b'):rep(32),name='Venue'}
local tid=('c'):rep(32);local oid=('d'):rep(32);local oid2='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'
local l={kind='saloon',open=true,gambling=true,entrance={},center={},links={},gamingTables={{id=tid}}}
local serial,encoded=0,{}
local function clone(v)if type(v)~='table'then return v end;local o={};for k,x in pairs(v)do o[k]=clone(x)end;return o end
json={encode=function(v)serial=serial+1;encoded[tostring(serial)]=clone(v);return tostring(serial)end,decode=function(v)return clone(encoded[v]or {})end}
local functions,events,threads={}, {},{};local caller='frontier_property'
function GetInvokingResource()return caller end;function GetResourceState()return 'started'end
function GetGameTimer()return t*1000 end;function TriggerClientEvent()end
function RegisterNetEvent(name,fn)events[name]=fn end
function AddEventHandler()end;function CreateThread(fn)threads[#threads+1]=fn end
function Wait()coroutine.yield()end
local targeted=true
local players={{source=7,frontierCharacterId='waiter'},{source=8,frontierCharacterId='buyer'},{source=9,frontierCharacterId='owner'}}
exports=setmetatable({frontier_property={
 HospitalityLayout=function()return l end,ValidateHospitalityVisit=function()return targeted end,ValidateHospitalityTable=function()return targeted end,
 HospitalityVisitExists=function()return true end,HospitalityGuest=function()return {}end,DismissHospitalityGuest=function()return true end
},frontier_character={QuestProgress=function()end}},{__call=function(_,name,fn)functions[name]=fn end})
local row,ops,inventory,intents,budget=nil,{}, {waiter=5}, {},{}
local orders={[oid]={id=oid,fixture_id=f.id,owner_id=f.owner_id,item_id='saloon_coffee',quantity=2,state='reserve',ticket_status='waiting',buyer='buyer',table_id=tid,expires=t+240},[oid2]={id=oid2,fixture_id=f.id,owner_id=f.owner_id,item_id='saloon_coffee',quantity=1,state='pay',profile='hospitality:waiting',expires=t+240,asset_snapshot=json.encode({customerType='regular'})}}
local function Q(sql,args)
 if sql:find('CREATE TABLE',1,true)then return {}end
 if sql:find('SELECT fixture_id,owner_id,payload',1,true)then return row and {clone(row)}or {}end
 if sql:find('SELECT * FROM fb_hospitality_dispatch',1,true)then local out={};for _,v in pairs(intents)do if v.state~='complete' and v.state~='returned'then out[#out+1]=clone(v)end end;return out end
 if sql:find('SELECT * FROM fb_hospitality_gaming',1,true)then return row and {clone(row)} or {} end
 if sql:find('UNION ALL',1,true)then return {}end
 error(sql)
end
local function S(sql,a)
 if sql:find('FROM fb_hospitality_gaming',1,true)then return clone(row)end
 if sql:find('FROM fb_hospitality_budget',1,true)then return clone(budget)end
 if sql:find('FROM fb_hospitality_dispatch',1,true)then return clone(intents[a[1]])end
 if sql:find('FROM fb_retail',1,true)or sql:find('FROM frontier_market_specialty',1,true)then return clone(orders[a[1]])end
 error(sql)
end
local function U(sql,a)
 if sql:find('INSERT IGNORE INTO fb_hospitality_gaming',1,true)then row=row or {fixture_id=a[1],owner_id=a[2],payload=a[3],active=0,funding=0};return 1 end
 if sql:find('UPDATE fb_hospitality_gaming SET payload',1,true)then row.payload=a[1];row.active=a[2];row.funding=a[3];return 1 end
 if sql:find('INSERT INTO fb_hospitality_budget',1,true)then budget.spent=(budget.spent or 0)+a[3];budget.premium=(budget.premium or 0)+a[4];return 1 end
 if sql:find('INSERT INTO fb_hospitality_dispatch',1,true)then intents[a[1]]={order_id=a[1],source=a[2],fixture_id=a[3],actor=a[4],container=a[5],item_id=a[6],quantity=a[7],bank=a[8],state='reserving'};return 1 end
 if sql:find('UPDATE fb_hospitality_dispatch SET state=',1,true)then intents[a[1]].state=sql:match("SET state='([^']+)'");return 1 end
 if sql:find('UPDATE fb_retail r JOIN',1,true)then orders[a[2]].state='payment';orders[a[2]].ticket_status='served';return 1 end
 if sql:find('UPDATE frontier_market_specialty SET profile=',1,true)then orders[a[2]].profile='hospitality:served';orders[a[2]].asset_snapshot=a[1];return 1 end
 if sql:find('UPDATE fb_retail SET state=',1,true)then orders[a[1]].state='failed';return 1 end
 error(sql)
end
MySQL={query={await=Q},single={await=S},update={await=U},scalar={await=function()return nil end},ready=function(fn)fn()end,transaction={await=function(stmts)for _,v in ipairs(stmts)do U(v.query,v.values)end;return true end}}
local balance=20000;local bankOps={}
local D={uuid=function()serial=serial+1;return ('%032x'):format(serial)end,fixture=function(id)return id==f.id and f end,validFixture=function()return {}end,right=function(_,who,perm)return who=='owner' or who=='waiter' and perm=='stock'end,role=function(_,who)return who=='waiter' and 'waiter'or nil end,stock=function()return {}end,company=function()return {}end,account=function()return 42 end,core={GetPlayers=function()return players end},cid=function(src)for _,p in ipairs(players)do if p.source==src then return p.frontierCharacterId end end end,near=function()return true end,position=function()return {}end,tell=function()end,ready=function()return true end,busy=function()return false end,eco={
 DebitAccount=function(_,bank,n,opts)if not bankOps[opts.key]then assert(n<=balance);balance=balance-n;bankOps[opts.key]=true end;return true end,
 CreditAccount=function(_,bank,n,opts)if not bankOps[opts.key]then balance=balance+n;bankOps[opts.key]=true end;return true end,
 GetAccountBalance=function()return true,{balance_minor=balance}end,
},inv={GetTradeItemDefinition=function()return true,{transferable=true,classification='drink'}end,HospitalityCarry=function(_,id,action)
 local v=intents[id];local key=id..action
 if ops[key]then return true end
 if action=='reserve'then assert(inventory[v.actor]>=v.quantity);inventory[v.actor]=inventory[v.actor]-v.quantity;inventory[id]=v.quantity
 else assert(inventory[id]==v.quantity);inventory[v.actor]=inventory[v.actor]+v.quantity;inventory[id]=nil end
 ops[key]=true;return true
end}}
local function start()dofile(root..'hospitality_v3.lua');FrontierHospitalityV3.init(D);return FrontierHospitalityV3,coroutine.create(threads[#threads])end
local H,worker=start()
local function tick()
 local ok,e=coroutine.resume(worker);assert(ok,e)
end
tick()
assert(not functions.HospitalityGamingStart(f.property_id,f.id,tid,2,70,20))
assert(not pcall(H.action,7,f,l,'waiter','hospitalityGamingFund',{kind='deposit',amount=3000}))
assert(H.action(9,f,l,'owner','hospitalityGamingFund',{kind='deposit',amount=3000}))
assert(balance==20000 and row.funding==1);tick();assert(balance==17000 and json.decode(row.payload).cash==3000)
local ok,v=functions.HospitalityGamingStart(f.property_id,f.id,tid,2,70,20)
assert(ok and #v.guests==2 and v.commission==0 and json.decode(row.payload).liability>0)
assert(not functions.HospitalityGamingStart(f.property_id,f.id,tid,2,70,20))
-- Restart redeems outstanding chips with no invented profit or second bank deposit.
H,worker=start();tick();assert(json.decode(row.payload).liability==0 and json.decode(row.payload).cash==3000 and balance==17000)
assert(H.action(9,f,l,'owner','hospitalityGamingFund',{kind='withdraw',amount=1000}));tick()
assert(balance==18000 and json.decode(row.payload).cash==2000)
assert(H.action(7,f,l,'waiter','hospitalityDuty',{on=true}))
source=7;targeted=false;events['frontier_business:hospitalityServeWorld'](f.id,oid,'Player');assert(not intents[oid])
targeted=true;t=t+1;events['frontier_business:hospitalityServeWorld'](f.id,oid,'Player')
assert(intents[oid].state=='sent' and orders[oid].state=='payment' and inventory.waiter==3)
t=t+1;events['frontier_business:hospitalityServeWorld'](f.id,oid,'Player');assert(inventory.waiter==3)
orders[oid].state='return';tick();assert(intents[oid].state=='returning');tick();assert(intents[oid].state=='returned' and inventory.waiter==5 and orders[oid].state=='failed')
t=t+1;events['frontier_business:hospitalityServeWorld'](f.id,oid2,'NPC');assert(intents[oid2].state=='sent' and orders[oid2].profile=='hospitality:served' and inventory.waiter==4)
assert(json.decode(orders[oid2].asset_snapshot).carry==oid2);orders[oid2].state='done';tick();assert(intents[oid2].state=='complete')
-- The actual net event ignores client quantities, rejects wrong chest / off-duty,
-- and collects outstanding prepared stock once even if two staff are on duty.
local newOrder={id=('e'):rep(32),fixture_id=f.id,owner_id=f.owner_id,item_id='saloon_coffee',quantity=3,expires=t+180,source='NPC'}
D.right=function(_,who,perm)return who=='owner' or who=='waiter' and (perm=='stock' or perm=='retrieve')end
local originalQ=Q
-- Q is captured at H.init, so reinitialize the module with the pickup-aware SQL mock.
MySQL.query.await=function(sql,args)
 if sql:find('UNION ALL',1,true)then return {clone(newOrder)}end
 if sql:find('SELECT order_id FROM fb_hospitality_dispatch WHERE fixture_id=',1,true)then return {}end
 return originalQ(sql,args)
end
local pantry=12;inventory.waiter=1;inventory.owner=0
D.stock=function()return {saloon_coffee=pantry}end
D.inv.GetItemCounts=function(_,src,items)return true,{saloon_coffee=src==7 and inventory.waiter or inventory.owner}end
D.inv.HospitalityPickupBatch=function(_,chest,actor,plan,key)
 assert(chest==f.id and actor=='waiter' and #plan==1 and plan[1].item=='saloon_coffee' and plan[1].quantity==2)
 pantry=pantry-2;inventory.waiter=inventory.waiter+2;return true
end
H,worker=start();tick()
source=7;t=t+1;events['frontier_business:hospitalityCollect'](f.id,f.id);assert(pantry==12)
assert(H.action(7,f,l,'waiter','hospitalityDuty',{on=true}))
t=t+1;events['frontier_business:hospitalityCollect'](f.id,tid);assert(pantry==12)
t=t+1;events['frontier_business:hospitalityCollect'](f.id,f.id);assert(pantry==10 and inventory.waiter==3)
t=t+1;events['frontier_business:hospitalityCollect'](f.id,f.id);assert(pantry==10)
print('PASS: actual hospitality module: permissions, fund/withdraw, duplicate group rejection, restart cashout, distance, exact physical dispatch, failed payment return, no duplicate goods, NPC settlement')
