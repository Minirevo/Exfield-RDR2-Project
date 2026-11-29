local handlers,ops={},{}
local caller='frontier_market'
local id='11111111-1111-1111-1111-111111111111'
local company=string.rep('a',32)
local o={company=company,region='valentine',category='weapon',state='pay',amount=3000,buyer_bank=10,seller_bank=20,payer_owner='specialty_valentine',payer_type='market_population',payer_kind='bank',payer_currency='USD',seller_owner=company,seller_type='business',seller_kind='bank',seller_currency='USD',goods_taken=0}
local funded,goods=true,false
Economy={}
function Economy.PositiveInteger(v,max)return type(v)=='number' and v%1==0 and v>0 and v<=max end
function exports(name,fn)handlers[name]=fn end
function GetInvokingResource()return caller end
function Economy.Db(method,sql,args)
 if sql:find('FROM frontier_market_specialty j',1,true) then return true,o
 elseif sql:find('frontier_economy_provision_market_retail_hold',1,true) then return true,{}
 elseif sql:find("owner_type='market_retail_hold'",1,true) then return true,99
 elseif sql:find('frontier_economy_operations',1,true) then return true,funded and 'pay' or nil
 elseif sql:find('frontier_inventory_receipts',1,true) then return true,goods and 'goods' or nil end
 error('Unexpected SQL: '..sql)
end
function Economy.Apply(actor,kind,debit,credit,amount,opts)
 assert(actor=='market:commerce' and kind=='transfer')
 local prior=ops[opts.key]
 if prior then assert(prior.debit==debit and prior.credit==credit and prior.amount==amount)
 else ops[opts.key]={debit=debit,credit=credit,amount=amount} end
 return true,{operationId='ok'}
end
dofile('server/market_commerce.lua')
local f=handlers.MarketSpecialtyPayment;local key='market:retail:'..id..':specialty-'
assert(f(id,'pay'));assert(f(id,'pay'));assert(ops[key..'pay'].debit==10 and ops[key..'pay'].credit==99)
o.state='settle';assert(not f(id,'settle'));goods=true;funded=false;assert(not f(id,'settle'))
funded=true;assert(f(id,'settle'));assert(ops[key..'settle'].credit==20)
o.state='refund';assert(not f(id,'refund'));goods=false;assert(f(id,'refund'));assert(ops[key..'refund'].credit==10)
o.category='horse';o.goods_taken=1;assert(not f(id,'refund'));o.state='settle';assert(f(id,'settle'))
o.category='commodity';o.payer_owner='specialty_valentine';o.state='pay';assert(not f(id,'pay'));o.payer_owner='valentine';assert(f(id,'pay'))
o.seller_owner='wrong';assert(not f(id,'pay'));o.seller_owner=company;caller='frontier_trade';assert(not f(id,'pay'))
print('Specialty escrow, exact receipts, refund safeguards and caller restrictions passed')
