local root='resources/[Frontier]/'
SheriffCrimeConfig={};dofile(root..'frontier_sheriff/crime_rules.lua')
local R=SheriffCrimeRules
assert(not R.reportableInjury(false,false,false,70,100,30))
assert(not R.reportableInjury(false,true,false,70,100,0))
assert(R.reportableInjury(false,true,false,70,100,nil))
assert(R.reportableInjury(false,true,false,70,100,10))
assert(R.reportableInjury(false,false,true,70,100,10))
assert(R.reportableInjury(true,false,false,0,100,100))
dofile(root..'frontier_bank/rules.lua')
local B=FrontierBankRules
assert(B.credit(0,0,2499,10000)=='New customer')
assert(B.credit(0,0,2500,10000)=='Saver')
assert(B.credit(0,0,5000,10000)=='Reliable')
assert(B.credit(0,0,10000,10000)=='Established')
assert(B.credit(3,1,10000,10000)=='Restricted')
assert(B.status({state='active',days=10,started=0,total=1000,installment=100,paid=99},86400)=='overdue')
local t=1000;os.time=function()return t end;GetGameTimer=function()return t*1000 end
MarketConfig={merchants={retail={region='v'},primary={region='v'},harbour={region='v'}},regions={v={population=100}},products={water={demand=1,base=10},bread={demand=1,base=10}},pilot={shop={merchant='retail',items={water={target=80},bread={target=80}}}},primary={primary={items={water={cap=80,rate=1}}}},harbour={id='harbour',items={}},supply={producers={}},tickSeconds=300}
MarketRetailRules={demand=function()return 3 end}
MySQL={query={await=function()return {}end}}
exports={frontier_economy={ProvisionMarketWallet=function()return true end}}
GlobalState={}
dofile(root..'frontier_market/simple.lua')
MarketSimple.initialize()
assert(MarketSimple.stock('retail').water==48)
assert(MarketSimple.reserve('test','retail',{{id='water',quantity=45}}))
assert(MarketSimple.reserve('wholesale','primary',{{id='water',quantity=77}}))
MarketSimple.step()
t=1119;MarketSimple.step();assert(MarketSimple.stock('retail').water==3)
t=1180;MarketSimple.step();assert(MarketSimple.stock('retail').water==48);assert(MarketSimple.stock('primary').water==3)
assert(MarketSimple.stock('retail').bread==48)
assert(MarketSimple.reserve('test','retail',{{id='water',quantity=45}})) -- idempotent retry
assert(MarketSimple.stock('retail').water==48)
print('0.9.4 injury, credit thresholds and isolated essential stock regression PASS')
