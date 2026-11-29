dofile('server/testing_rules.lua')
local R=FrontierAdminTestRules
assert(R.money('12.34',10000000)==1234)
assert(R.money('0.01',10000000)==1)
assert(R.money('100000.00',10000000)==10000000)
for _,x in ipairs({'-1','1.001','0','1e3','100000.01','nan','inf',''}) do assert(not R.money(x,10000000)) end
local limits={x=10000,y=10000,zMin=-1000,zMax=3000}
assert(R.coords('12.5','-33','8',limits).x==12.5)
assert(R.coords(1,2,nil,limits,true))
assert(not R.coords(10001,0,0,limits))
assert(not R.coords(1,2,nil,limits))
assert(not R.coords(0/0,2,3,limits))
assert(R.item('farm_wheat','200',10000)==200)
assert(not R.item('farm_wheat','1.5',10000))
assert(not R.item('foo bar',1,10000))
assert(not R.item('bread',10001,10000))
print('Admin testing input validation passed')
