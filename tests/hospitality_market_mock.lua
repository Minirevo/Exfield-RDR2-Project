-- Run the real market scheduler with controlled SQL and exports.
local root='resources/[Frontier]/'
local t=1000;os.time=function()return t end
local rows={}
local paid,taken,visits,quests=0,0,0,0
local prod='saloon_stew';local manual=true;local player=true;local stock=0;local venueKind='restaurant';local fixture='fixture1';local created=0
MarketConfig={performance={counterMatchBatch=12,recoveryBatch=20,recoverySeconds=1,specialtyMatchBatch=10},
specialty={everyday={interval=1,minDaily=10,unitsPer100=10,maxBatch=2},pollSeconds=30},
products={saloon_stew={base=100}},harbour={items={}},regions={valentine={population=100}}}
dofile(root..'frontier_market/specialty_rules.lua');MarketSpecialtyRules.counterCeiling=function()return 150 end
local actualCustomer=MarketSpecialtyRules.restaurantCustomer
MarketSpecialtyRules.restaurantCustomer=function(item,q,rep)return actualCustomer(item,q,rep,.55)end
MarketSimple=true
local B,I,E,core,quest={},{},{},{},{}
function B:MarketSpecialtySeller()return {bank=42,x=-325,y=804,z=100,layout={open=true,kind=venueKind,serviceMode=manual and 'manual' or 'automatic',entrance={x=1,y=1,z=1},seats=3}}end
function B:MarketCounterVisit(_,_,_,_,waiting)if waiting then visits=visits+1 end;return true end
function B:VerifyLicense()return true end
function I:HospitalityItemDefinition()return true,{classification='food'}end
function I:MarketCounterStock()return true,stock end
function I:MarketSpecialtyTake(id)assert(rows[id].state=='goods');taken=taken+1;return true end
function E:MarketSpecialtyPayment(id,phase)assert(rows[id].state==phase and rows[id].profile~='hospitality:waiting');paid=paid+1;return true end
function core:GetPlayers()return player and {{source=1}} or {} end
function quest:QuestProgress(who,step)assert(who=='staff' and step=='hospitality_serve');quests=quests+1;return true end
exports=setmetatable({frontier_business=B,frontier_economy=E,frontier_inventory=I,frontier_core=core,frontier_character=quest},{__call=function()end})
function GetPlayerPed()return 1 end
function GetPlayerRoutingBucket()return 0 end
function GetEntityCoords()return {x=-325,y=804,z=100}end
function GetResourceState()return 'started'end
function RegisterCommand()end
function GetInvokingResource()return 'frontier_market'end
json={decode=function()return {servedBy='staff',customerType='local'}end,encode=function(v)return '{"customerType":"'..v.customerType..'"}' end}
local function query(sql,args)
 if sql:find("FROM fb_prices",1,true)then return {{fixture_id=fixture,company='company',item_id=prod,price=100,cursor_key=fixture..':'..prod}} end
 if sql:find("state IN ('pay','goods','settle','refund')",1,true)then
  assert(sql:find("NOT (state='pay' AND profile='hospitality:waiting')",1,true),'waiting ticket was not excluded')
  local out={};for _,o in pairs(rows)do if o.state=='pay' and o.profile~='hospitality:waiting' or o.state=='goods' or o.state=='settle' or o.state=='refund'then out[#out+1]=o end end;return out
 end
 if sql:find("WHERE state='open'",1,true)then return {}end
 error(sql)
end
local function single(sql,args)
 if sql:find("market_population",1,true)then return {id=12,balance_minor=5000}end
 if sql:find("AS used",1,true)then return {used=0,recent=0}end
 if sql:find("AS good",1,true)then return {good=0,bad=0}end
 if sql:find('active_asset',1,true)then for _,o in pairs(rows)do if o.state~='failed' and o.state~='done'then return {id=o.id}end end;return nil end
 error(sql)
end
local function scalar(sql,args)
 if sql:find('COUNT',1,true)then local n=0;for _,r in pairs(rows)do if r.profile=='hospitality:waiting' and r.state=='pay'then n=n+1 end end;return n end
 if sql:find('SHA2',1,true)then return 'hash' end
 if sql:find('UUID',1,true)then created=created+1;return 'order'..created end
 error(sql)
end
local function update(sql,args)
 if sql:find("Customer left before service",1,true)then
  for _,o in pairs(rows)do if o.state=='pay' and o.profile=='hospitality:waiting' and t>=o.deadline then o.state='failed'end end;return 0
 elseif sql:find('Commission expired',1,true)then return 0
 elseif sql:find('INSERT INTO frontier_market_specialty',1,true)then
  assert(sql:find("IF(?='hospitality:waiting'",1,true))
  local id=args[1];rows[id]={id=id,company=args[2],seller_bank=args[3],region=args[4],category='commodity',asset_id=args[5],item_id=args[6],fixture_id=args[7],quantity=args[9],amount=args[10],buyer_bank=args[11],profile=args[12],mode='counter',state='pay',deadline=t+240,asset_snapshot=args[8]}
  return 1
 elseif sql:find('SET state=?,issue',1,true)then local r=rows[args[5]];assert(r.state==args[6]);r.state=args[1];return 1
 end
 error(sql)
end
MySQL={query={await=query},single={await=single},scalar={await=scalar},update={await=update}}
dofile(root..'frontier_market/specialty.lua')
local function step(advance) t=t+(advance or 1);MarketSpecialty.step(t,false)end
step();assert(rows.order1 and rows.order1.profile=='hospitality:waiting' and rows.order1.quantity==1 and paid==0 and visits==1)
step();assert(paid==0 and taken==0)
-- After an authorized service release, normal escrow and goods steps resume.
rows.order1.profile='hospitality:served';rows.order1.asset_snapshot='{"servedBy":"staff"}'
step();assert(rows.order1.state=='goods' and paid==1)
step();assert(rows.order1.state=='settle' and taken==1)
step();assert(rows.order1.state=='done' and paid==2 and quests==1)
-- A second unattended order expires before any debit.
step(31);assert(rows.order2 and rows.order2.state=='pay')
player=false;step(241);assert(rows.order2.state=='failed' and paid==2 and taken==1 and not rows.order3)
-- Old automatic configuration now uses real tickets; general stores still sell stock.
manual=false;stock=2;player=true;step(31);assert(rows.order3 and rows.order3.profile=='hospitality:waiting' and rows.order3.quantity==1)
player=false;step(241);assert(rows.order3.state=='failed' and paid==2)
venueKind='store';step(31);assert(rows.order4 and rows.order4.profile~='hospitality:waiting' and rows.order4.quantity>=1)
step();step();step();assert(rows.order4.state=='done' and paid==4 and taken==2)
print('PASS: restaurant tickets always unpaid until delivery, expire safely, regular stores retain stock sales')
