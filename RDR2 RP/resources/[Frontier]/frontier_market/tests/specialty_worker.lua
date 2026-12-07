-- Exercise the actual worker, not just the valuation rules.
dofile('config.lua')
dofile('specialty_rules.lua')
local counterRuns=0
local wall=1000
os.time=function()return wall end
RegisterCommand=function()end
exports=setmetatable({frontier_economy={},frontier_business={},frontier_inventory={}}, {__call=function()end})
MySQL={
 query={await=function(sql,args)
  if sql:find('FROM fb_prices p JOIN fb_fixtures',1,true) then
   assert(type(args[1])=='string')
   assert(type(args[2])=='number' and args[2]==MarketConfig.performance.counterMatchBatch)
   assert(#args==2)
   counterRuns=counterRuns+1
  end
  return {}
 end},
 single={await=function()return nil end},
 scalar={await=function(sql)
  if sql:find('UTC_DATE()',1,true) then return '2026-11-29' end
  return string.rep('a',64)
 end},
 update={await=function()return 1 end}
}
dofile('specialty.lua')
MarketSpecialty.step(wall,false)
assert(counterRuns==0,'Legacy specialty worker must not duplicate V3 commodity demand')
assert(not MarketSpecialty.overview().issue,'Specialty worker reported error')
wall=wall+MarketConfig.specialty.pollSeconds
MarketSpecialty.step(wall,false)
assert(counterRuns==0,'Legacy worker must remain disabled after another cycle')
assert(not MarketSpecialty.overview().issue)
print('Specialty worker does not duplicate V3 counter demand and completes without an error')

-- Exercise the regional scheduler that now owns commodity counter demand.
MarketConfig={v3={points={test={x=0,y=0,z=0}},auctionBatch=10,taskBatch=10},products={bread={base=20,demand=100,category='food'}},harbour={items={}},regions={test={population=100}},pilot={},demandPattern={}}
MarketRetailRules={demandProfile=function()return 1 end}
exports.frontier_business.MarketSpecialtySeller=function()return {bank=2,x=0,y=0,z=0} end
local queued=0
GetGameTimer=function()return 0 end
GetResourceState=function()return 'missing' end
Wait=function()end
MySQL.query.await=function(sql)
 if sql:find('FROM fb_prices p JOIN fb_fixtures',1,true) then return {{fixture='counter',company='business',item_id='bread',price=20,stock=50,reputation=50}} end
 if sql:find('SELECT * FROM frontier_market_v3_tasks WHERE due_at',1,true) then return {{kind='demand',subject='test',due_at=900,interval_seconds=900,task_key='test:demand'}} end
 return {}
end
MySQL.single.await=function(sql)
 if sql:find('FROM frontier_economy_accounts',1,true) then return {id=1,balance_minor=1000} end
end
MySQL.scalar.await=function()return 0 end
MySQL.transaction={await=function(tx)
 for _,line in ipairs(tx)do
  if line.query:find('INSERT IGNORE INTO frontier_market_specialty',1,true) then
   assert(line.values[5]=='bread' and line.values[7]==50 and line.values[8]==1000)
   queued=queued+1
  end
 end
 return true
end}
dofile('v3_rules.lua');dofile('v3.lua')
MarketV3.initialize=function()end
MarketV3.step()
assert(MarketV3.overview().failed==0 and queued==1,'V3 must queue regional counter purchase once within budget')
print('Regional V3 counter purchase passed')
