dofile('config.lua');dofile('rules.lua')
local R=FrontierBankRules
assert(R.amount('12.50')==1250 and R.amount('1')==100 and not R.amount('1.001') and not R.amount('-2'))
assert(R.parseNumber(R.number(482))==482 and not R.parseNumber('482'))
local total,daily=R.quote(10000,10,7);assert(total==11000 and daily==1572)
local state,due=R.status({state='active',days=7,started=1000,total=total,installment=daily,paid=0},1000+86400)
assert(state=='overdue' and due==1572)
local final,remaining=R.status({state='active',days=7,started=1000,total=total,installment=daily,paid=10999},1000+7*86400)
assert(final=='overdue' and remaining==1)
assert(select(2,R.credit(0,0))==0.6 and select(2,R.credit(1,0))==1 and select(2,R.credit(2,1))==0)
print('Bank amount, account number, repayment and credit rules passed')

assert(select(2,R.credit(0,0,5000,10000))==1 and select(2,R.credit(0,0,2500,10000))==.85 and select(2,R.credit(0,1,10000,10000))==0)
