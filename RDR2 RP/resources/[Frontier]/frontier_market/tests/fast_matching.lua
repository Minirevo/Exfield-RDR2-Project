dofile('config.lua')
local calls,queries={},0
local wall=1000
os.time=function()return wall end
exports={frontier_trade={},frontier_business={}}
MySQL={query={await=function(sql,args)
 queries=queries+1
 assert(sql:find("r.state='open'",1,true))
 assert(sql:find("r.active_contract IS NULL",1,true))
 return {{id='a',buyer_id='valentine_store',item_id='bread',remaining=5}}
end},single={await=function()end},update={await=function()end},scalar={await=function()end}}
dofile('commercial.lua')
MarketCommercial.match=function(r,cycle) calls[#calls+1]=cycle;return true,'Matched player offer' end
MarketCommercial.step(nil,1000);assert(queries==0)
MarketCommercial.step('n:1',1000);assert(queries==1 and #calls==1)
MarketCommercial.step('n:1',1029);assert(queries==1)
wall=1030;MarketCommercial.step('n:1',1030);assert(queries==2 and calls[1]~=calls[2])
assert(MarketCommercial.diagnostics()[1].matched==true)
print('Company matching is independent of simulation tick')
