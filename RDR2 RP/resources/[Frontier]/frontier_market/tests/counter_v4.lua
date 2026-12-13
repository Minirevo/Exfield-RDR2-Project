dofile('config.lua')
dofile('specialty_rules.lua')
local wall=1000
os.time=function()return wall end
local price,opened,provisioned,queued=30,true,0,0
local api={}
RegisterCommand=function()end
GetInvokingResource=function()return 'frontier_business'end
MarketSimple={}
exports=setmetatable({
 frontier_economy={ProvisionMarketWallet=function(_,kind,region)assert(kind=='market_population' and region=='valentine');provisioned=provisioned+1;return true,{id=1,balance_minor=0}end},
 frontier_business={MarketSpecialtySeller=function()return {bank=2,x=-325,y=804,layout={open=opened,multiplier=1}}end},
 frontier_inventory={MarketCounterStock=function()return true,1 end}
},{__call=function(_,name,fn)api[name]=fn end})
MySQL={
 query={await=function(sql)
  if sql:find('FROM fb_prices p JOIN fb_fixtures',1,true)then return {{fixture_id='counter',company='business',item_id='bread',price=price,cursor_key='counter:bread'}}end
  return {}
 end},
 single={await=function(sql)
  if sql:find('COALESCE(SUM(quantity)',1,true)then return {used=0,recent=0}end
  if sql:find('FROM frontier_economy_accounts',1,true)then return nil end
  if sql:find('active_asset',1,true)then return nil end
  return {good=0,bad=0,sales=0,orders=0}
 end},
 scalar={await=function(sql)if sql:find('UUID',1,true)then return 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'end;return string.rep('a',64)end},
 update={await=function(sql,args)
  if sql:find('INSERT INTO frontier_market_specialty',1,true)then assert(args[8]==1 and args[9]==30 and args[10]==1);queued=queued+1 end
  return 1
 end}
}
dofile('specialty.lua')
MarketSpecialty.step(wall,false)
assert(queued==1 and provisioned==1,'V4 must provision missing buyer wallet and buy even one unit')
assert(api.CounterMarketStatus('counter',{bread=true}).bread.code=='purchase_pending')
wall=wall+60;price=10000;MarketSpecialty.step(wall,false)
assert(queued==1 and api.CounterMarketStatus('counter',{bread=true}).bread.code=='price_high')
wall=wall+60;price=30;opened=false;MarketSpecialty.step(wall,false)
assert(queued==1 and api.CounterMarketStatus('counter',{bread=true}).bread.code=='venue_closed')
assert(not MarketSpecialty.overview().issue)
print('V4 missing population wallet, small stock, price ceiling and closed venue checks passed')

local R=MarketSpecialtyRules;local product={base=100};local policy={pricePremium=1.15}
assert(R.counterCeiling(product,nil,policy,{kind='saloon',priceFactor=1.3})>R.counterCeiling(product,nil,policy,{kind='saloon',priceFactor=.9}))
assert(R.counterCeiling(product,nil,policy,{kind='store',priceFactor=1.3})==R.counterCeiling(product,nil,policy,nil))
print('Venue quality price ceiling and ordinary store neutrality passed')
