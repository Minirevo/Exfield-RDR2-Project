
local handlers,caller,ops={},'frontier_trade',{}
local id='11111111-1111-1111-1111-111111111111'
local company=string.rep('a',32)
local job={company=company,seller_bank=10,buyer_bank=20,actual_buyer=20,seller_type='business',seller_owner=company,buyer_type='market_merchant',buyer_owner='valentine_store',buyer_id='valentine_store',deposit=1200,quantity=200,delivered=150,returned=900}
local freight={customer_id='valentine_store',buyer_id='valentine_store',customer_bank=20,bank_id=20,payer_kind='market_merchant',payer_owner='valentine_store',carrier_bank=30,carrier_id=company,carrier_type='company',reward=700,state='fund'}
local funding,goods=true,true
Economy={MaxId=1000000,MaxMinor=1000000}
function Economy.PositiveInteger(v,max)return type(v)=='number' and v%1==0 and v>0 and v<=max end
function Economy.Export(name,fn)handlers[name]=fn end
function exports(name,fn)handlers[name]=fn end
function GetInvokingResource()return caller end
function Economy.Db(method,sql,args)
 if sql:find('FROM frontier_market_commercial_contracts j',1,true) then return true,job
 elseif sql:find('FROM fl_contracts f JOIN frontier_market_freight',1,true) then return true,freight
 elseif sql:find('SUM(quantity)',1,true) then return true,150
 elseif sql:find("owner_type = 'trade_hold'",1,true) then return true,99
 elseif sql:find('frontier_economy_provision_trade_hold',1,true) then return true,{}
 elseif sql:find('FROM frontier_economy_operations o',1,true) then return true,funding and 1 or nil
 elseif sql:find('frontier_inventory_receipts',1,true) then return true,goods and 'receipt' or nil
 elseif sql:find('SELECT id FROM frontier_economy_accounts WHERE id=? AND owner_id=?',1,true) then return true,30 end
 error('Unexpected SQL: '..sql)
end
function Economy.Apply(actor,kind,debit,credit,amount,opts)
 assert(actor=='trade:escrow' and kind=='transfer' and amount>0)
 local op={debit=debit,credit=credit,amount=amount}
 if ops[opts.key] then local old=ops[opts.key];assert(old.debit==debit and old.credit==credit and old.amount==amount) else ops[opts.key]=op end
 return true,{operationId='1'}
end
dofile('server/trade_holds.lua')
local settle=handlers.SettleCommercialDeposit
assert(settle(id))
assert(ops[id..':deposit-return'].credit==10 and ops[id..':deposit-return'].amount==900)
assert(ops[id..':deposit-forfeit'].credit==20 and ops[id..':deposit-forfeit'].amount==300)
assert(settle(id))
job.returned=899;assert(not settle(id));job.returned=900
funding=false;assert(not settle(id));funding=true
caller='frontier_jobs';assert(not settle(id))
caller='frontier_logistics';local pay=handlers.MarketFreightPayment
assert(pay(id,'fund'))
assert(ops[id..':fund'].debit==20 and ops[id..':fund'].credit==99)
assert(not pay(id,'pay'))
freight.state='pay';goods=false;assert(not pay(id,'pay'));goods=true
assert(pay(id,'pay'));assert(ops[id..':freight-pay'].credit==30 and ops[id..':freight-pay'].amount==700)
assert(pay(id,'pay'))
freight.state='market_refund';assert(pay(id,'refund'));assert(ops[id..':freight-refund'].credit==20)
caller='frontier_trade';assert(not pay(id,'refund'))
print('Commercial partial deposit, verified freight funding and replay passed')
