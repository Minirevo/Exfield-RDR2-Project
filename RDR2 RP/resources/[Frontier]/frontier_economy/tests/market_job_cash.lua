-- Mock the database/ledger adapter; exercise the actual restricted export.
local handlers,prior,transfers={},nil,0
local worker='f_'..string.rep('a',32)
local request='11111111-1111-1111-1111-111111111111'
local delivery='22222222-2222-2222-2222-222222222222'
Economy={MaxId=1000000,MaxMinor=1000000}
function Economy.PositiveInteger(v,max)return type(v)=='number' and v%1==0 and v>0 and v<=max end
function Economy.Export(name,fn)handlers[name]=fn end
function exports(name,fn)handlers[name]=fn end
function Economy.Db(method,sql,args)
 if sql:find('FROM frontier_market_job_deliveries j',1,true) then
  assert(args[1]==delivery and args[2]==request)
  return true,{worker=worker,quantity=10,unit_minor=14,seller_bank=12}
 elseif sql:find('FROM frontier_economy_operations o',1,true) then return true,prior
 elseif sql:find("owner_type = 'trade_hold'",1,true) then return true,99
 elseif sql:find("account_type='cash'",1,true) then return true,13
 end
 error('Unexpected SQL: '..sql)
end
function Economy.Apply(actor,kind,debit,credit,amount,opts)
 assert(actor=='trade:escrow' and kind=='transfer' and debit==99 and credit==13 and amount==140 and opts.key==delivery..':delivery')
 transfers=transfers+1;return true,{operationId='1'}
end
dofile('server/trade_holds.lua')
local pay=handlers.PayMarketJobCash
assert(not pay('frontier_jobs',request,delivery,worker,12,140))
assert(not pay('frontier_trade',request,delivery,worker,12,141))
local ok,r=pay('frontier_trade',request,delivery,worker,12,140)
assert(ok and r.paidTo=='cash' and transfers==1)
prior={operation_id='2',owner_type='character',owner_id=worker,account_type='bank',currency='USD',account_id=12,amount_minor=140,debit_id=99,debit_amount=140}
ok,r=pay('frontier_trade',request,delivery,worker,12,140)
assert(ok and r.paidTo=='bank' and r.replayed and transfers==1)
prior.account_type='cash';prior.account_id=13
ok,r=pay('frontier_trade',request,delivery,worker,12,140)
assert(ok and r.paidTo=='cash' and r.replayed and transfers==1)
prior.debit_id=100
assert(not pay('frontier_trade',request,delivery,worker,12,140))
assert(transfers==1)
print('Market employment cash settlement and legacy receipt replay passed')
