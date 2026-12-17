local clock,sqlCalls=1000,0
os.time=function()return clock end
GetGameTimer=function()return 0 end
MarketConfig={pilot={},primary={m={items={bread={cap=100,rate=10}}}},harbour={id='h',items={}},supply={producers={}},regions={r={population=20}},merchants={m={region='r'}},products={bread={base=100}},tickSeconds=300}
MySQL={query={await=function()sqlCalls=sqlCalls+1;return {{owner_type='market_merchant',owner_id='m'},{owner_type='market_population',owner_id='r'},{owner_type='market_population',owner_id='specialty_r'}}end}}
exports={frontier_economy={ProvisionMarketWallet=function()error('unexpected wallet')end}}
dofile('simple.lua')
local M=MarketSimple;M.initialize();assert(M.stock('m').bread==100)
assert(M.reserve('a','m',{{id='bread',quantity=20}}));assert(M.stock('m').bread==80)
assert(M.reserve('a','m',{{id='bread',quantity=20}}));assert(M.stock('m').bread==80)
M.resolve('a','failed');assert(M.stock('m').bread==100)
assert(not M.reserve('b','m',{{id='bread',quantity=101}}))
for i=1,10 do clock=clock+300;M.step()end
assert(M.stock('m').bread==100,'basic stock replenishes in ten minutes once low')
for i=1,9 do clock=clock+300;M.step()end
assert(M.stock('m').bread==10)
assert(M.price('m','bread',100)==120)
clock=clock+300;M.step();assert(M.stock('m').bread==100)
assert(sqlCalls==1,'market simulation must not access SQL')
M.initialize();assert(M.stock('m').bread==100)
MarketConfig.exportBuyers={m={items={bread={cap=100,rate=10}}}}
M.initialize();assert(M.stock('m').bread==0)
assert(M.reserveSale('sale1','m','bread',30));assert(M.stock('m').bread==30)
assert(M.reserveSale('sale1','m','bread',30));assert(M.stock('m').bread==30)
assert(not M.reserveSale('sale2','m','bread',80));M.resolve('sale1','failed');assert(M.stock('m').bread==0)
assert(M.reserveSale('sale3','m','bread',80));M.resolve('sale3','done')
clock=clock+300;M.step();assert(M.stock('m').bread==70)
assert(sqlCalls==3,'regional demand must not require SQL simulation')
print('session stock and regional incoming-demand tests passed')
