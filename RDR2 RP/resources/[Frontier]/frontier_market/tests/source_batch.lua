-- Regression: one SQL insert per source cycle; pending stock does not enqueue again.
dofile('exchange_rules.lua')
MarketConfig={primary={},harbour={id='port',items={water={rate=20,cap=100},flour={rate=10,cap=100},bread={rate=5,cap=100}}},wholesaleManufacturers={},merchants={port={region='test'}},v3={sourceSeconds=900},performance={}}
exports={frontier_inventory={},frontier_economy={},frontier_business={}}
setmetatable(exports,{__call=function()end})
RegisterNetEvent=function()end
GetResourceState=function()return 'stopped' end
local inserts=0
MySQL={query={await=function(q)
 if q:find('frontier_stock_quantities',1,true) then return {{item_id='water',quantity=95}} end
 if q:find('frontier_market_source_runs',1,true) then return {{item_id='bread'}} end
 error(q)
end},single={await=function()end},scalar={await=function()error('Unexpected scalar query')end},update={await=function(q,a)
 inserts=inserts+1
 assert(q:find('LOWER(UUID())',1,true))
 assert(#a==10)
 assert(a[2]=='flour' and a[4]==10 and a[7]=='water' and a[9]==5)
 return 2
end}}
dofile('exchange.lua')
MarketExchange.planSource('port','v3:900')
assert(inserts==1)
print('Source batching and pending protection passed')
