-- Exercise the real server event handlers with a deterministic clock and mock DB.
dofile('stations.lua')
local events,commands,handlers,emitted,registered={},{},{},{},{}
local worker,clock,sequence= nil,0,0
local stock={gather_herbs=120,water=30,prod_herbal_extract=0}
local settled,labour,creditedBonus=0,0,0
local shift={shift='shift1',worker='f_test',merchant='valentine_herbalworks',recipe='extract',output='prod_herbal_extract',quantity=1,profession='medicine',quality=30,bonus=4}
local receipts={}
local activeDuty,fit=true,true
local endMessage
local E='frontier_production:station:'
local latest
source=1
function RegisterNetEvent(name,fn) events[name]=fn end
function RegisterCommand(name,fn) commands[name]=fn end
function AddEventHandler(name,fn) handlers[name]=fn end
function CreateThread() end
function Wait() coroutine.yield() end
function GetGameTimer() return clock end
function GetPlayerPing() return 20 end
function GetResourceState() return 'started' end
function GetInvokingResource() return 'frontier_jobs' end
function TriggerClientEvent(name,src,data)
 assert(src==1)
 if name==E..'work' then latest=data;emitted[#emitted+1]=data
 elseif name==E..'end' then endMessage=data;latest=nil end
end
ProductionConfig={Enabled=false}
json={encode=function(v)return v end}
exports=setmetatable({
 frontier_core={GetPlayerCharacterId=function(_,src) if src==1 then return 'f_test' end end},
 frontier_inventory={RegisterItem=function()return true end},
 frontier_jobs={IndustrialAssignment=function()if activeDuty then return true,shift end;return false,'End duty' end,IndustrialDuty=function()return true end},
 frontier_skills={GetSkill=function()return true,{level=1}end},
 frontier_needs={CanWork=function()return fit,'Too exhausted' end,SpendLabour=function()labour=labour+1;return true end},
 frontier_market={IndustryEmergencyInputs=function()return true,{}end}
},{__call=function(_,name,fn)registered[name]=fn end})
MySQL={
 ready=function(fn)worker=coroutine.create(fn)end,
 query={await=function(q,args)
  if q:find('SELECT item_id,quantity,reserved',1,true)then
   local r={};for item,n in pairs(stock)do r[#r+1]={item_id=item,quantity=n,reserved=0}end;return r
  end
  if q:find('CALL frontier_employment_industry_finish',1,true)then
   assert(not receipts[args[1]])
   assert(stock.gather_herbs>=2 and stock.water>=1)
   stock.gather_herbs=stock.gather_herbs-2;stock.water=stock.water-1;stock.prod_herbal_extract=stock.prod_herbal_extract+1
   assert(args[9]>=1 and args[9]<=4);creditedBonus=creditedBonus+args[9];settled=settled+1;receipts[args[1]]={worker='f_test'};return {{ {code='ok'} }}
  end
  return {}
 end},
 single={await=function(q,args)if q:find('frontier_employment_industry_xp',1,true) then return receipts[args[1]]end end},
 scalar={await=function(q)
  if q:find('UUID()',1,true)then sequence=sequence+1;return ('%032x'):format(sequence)end
 end},
 update={await=function()return 1 end}
}
dofile('server/stations.lua')
local ok,why=coroutine.resume(worker);assert(ok,why)
local function start() commands.industry(1);assert(latest and latest.industrial);return latest,clock+500 end
local function strike(d,t,pos)
 local q=d.challenges[1]
 clock=t
 events[E..'strike'](d.id,1,0,'down','SPACE')
 clock=t+math.floor(d.sweepMs*(pos==0 and .01 or q.target))
 events[E..'strike'](d.id,1,clock-t,'up','SPACE')
end
local function finish(d,t)
 clock=t+d.ms+200;events[E..'finish'](d.id)
end
local d,t=start()
strike(d,t,d.targets[1]);finish(d,t)
assert(settled==1 and labour==1 and latest and latest.previous==d.id and latest.completed==1 and latest.id~=d.id and latest.lastBonus>=2 and latest.earnedBonus==creditedBonus)
events[E..'finish'](d.id);assert(settled==1)
local second=latest;local t2=clock+500
-- A valid strike outside the target still counts as manual participation.
strike(second,t2,0);finish(second,t2)
assert(settled==2 and labour==2 and latest.completed==2 and latest.lastBonus==2 and latest.earnedBonus==creditedBonus)
local third=latest
events[E..'cancel'](second.id) -- late cancellation during batch transition
assert(not latest and endMessage:find('2 batches completed',1,true))
events[E..'finish'](third.id);assert(settled==2)
d,t=start();finish(d,t) -- no input, no output, no labour
assert(not latest and settled==2 and labour==2)
d,t=start();strike(d,t,d.targets[1]);fit=false;finish(d,t)
assert(not latest and settled==3 and labour==3 and endMessage:find('Too exhausted',1,true))
fit=true
d,t=start();events[E..'cancel'](d.id);finish(d,t);assert(not latest and settled==3)
assert(stock.gather_herbs==114 and stock.water==27 and stock.prod_herbal_extract==3)
print('Industrial loop: repeated batches, replay, missed targets, cancellation, no-input and exhaustion passed')
