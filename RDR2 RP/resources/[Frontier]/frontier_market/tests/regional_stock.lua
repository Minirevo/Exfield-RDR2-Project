local clock,sqlCalls=1000,0
os.time=function()return clock end
GetGameTimer=function()return 0 end
MarketConfig={pilot={},primary={m={items={bread={cap=100,rate=10}}},n={items={bread={cap=100,rate=10}}}},harbour={id='h',items={bread={cap=100,rate=10}}},supply={producers={}},regions={r={population=20},s={population=20}},merchants={m={region='r'},n={region='s'},h={region='s'}},products={bread={base=100}},tickSeconds=300}
MySQL={query={await=function()sqlCalls=sqlCalls+1;local rows={};for _,id in ipairs({'m','n','h'})do rows[#rows+1]={owner_type='market_merchant',owner_id=id}end;for _,id in ipairs({'r','s','specialty_r','specialty_s'})do rows[#rows+1]={owner_type='market_population',owner_id=id}end;return rows end}}
exports={frontier_economy={ProvisionMarketWallet=function()error('unexpected wallet')end}}
GlobalState={frontierEventMarket={bread={{region='r',ask=1.5,demand=2,localRate=.5,expires=20000},{region='',ask=1.5,rate=.5,expires=20000}}}}
dofile('simple.lua')
local M=MarketSimple;M.initialize()
assert(M.price('m','bread',100)==135 and M.price('n','bread',100)==90 and M.price('h','bread',100)==90)
local a,d,r=M.factors('m','bread');assert(a==1.5 and d==2 and r==.5)
local _,_,hr=M.factors('h','bread');assert(hr==.5)
clock=1300;M.step();assert(M.stock('m').bread==80 and M.stock('n').bread==90)
clock=20001;assert(M.price('m','bread',100)==90)
assert(sqlCalls==1)
print('regional stock isolation, prices, expiry and no extra SQL passed')
