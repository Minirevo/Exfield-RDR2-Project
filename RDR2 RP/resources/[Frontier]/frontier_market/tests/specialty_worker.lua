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
