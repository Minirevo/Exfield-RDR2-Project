-- Isolate the actual business fixture action function with mocked Cfx/SQL
-- services. Tests authorization, atomic ticket creation, unpaid sentinel,
-- serving only with stock and buyer-scoped cancellation.
local file=assert(io.open('resources/[Frontier]/frontier_business/server/main.lua'))
local code=file:read('*a');file:close()
local from=assert(code:find('fixtureAction=function(src,who,a,d)',1,true))
local to=assert(code:find('local function retailNotice',from,true))
local ctx={}
setmetatable(ctx,{__index=_G})
local f={id='counter',property_id='plot',owner_type='company',owner_id='co',kind='counter'}
local permissions=true;local prepared=0;local txs,updates={},{};local pending=false
ctx.sessions={[7]={fixture='counter',property='plot',tableId='table'}}
ctx.C={storageDistance=6};ctx.hospitalityReady=true;ctx.hospitalityAlcohol={}
ctx.requireThat=function(ok,msg) if not ok then error(msg or 'Denied',0)end end
ctx.str=function(x,n)return type(x)=='string' and #x>0 and #x<=n end
ctx.integer=function(x,a,b)return type(x)=='number' and x%1==0 and x>=a and x<=b end
ctx.fixture=function()return f end;ctx.fixturePosition=function()return {x=0,y=0,z=0}end
ctx.validFixture=function()return true end
ctx.fixtureRight=function(_,who,perm)return who=='staff' and permissions end
ctx.hospitalityRole=function()return nil end
ctx.stock=function()return {saloon_coffee=prepared}end
ctx.bank=function()return 1 end;ctx.company=function()return {}end;ctx.account=function()return 2 end
ctx.uuid=function()return 'orderid' end;ctx.now=function()return 1000 end
ctx.eco={GetAccountBalance=function()return true,{balance_minor=1000}end}
ctx.H3={isReady=function()return true end};ctx.inv={GetTradeItemDefinition=function()return true,{transferable=true,classification='drink'}end,BusinessMoveStock=function()error('Unserved player order must not touch inventory or money')end}
ctx.exports={frontier_property={ValidateHospitalityTable=function()return true end,HospitalityLayout=function()return {kind='cafe',serviceMode='manual',open=true}end}}
ctx.S=function(q,args)
 if q:find('fb_prices',1,true)then return {price=55} end
 if q:find('SELECT h.order_id',1,true)then return pending and {order_id='orderid'} or nil end
 if q:find('SELECT r.* FROM fb_retail',1,true)then return {id='orderid',item_id='saloon_coffee',quantity=2}end
 error(q)
end
ctx.MySQL={scalar={await=function()return pending and 4 or 0 end}}
ctx.sql=function(q,v)return {query=q,values=v}end
ctx.tx=function(stmts)txs=stmts;pending=true end
ctx.U=function(q,args)updates[#updates+1]={query=q,values=args};return 2 end
assert(load(code:sub(from,to-1),'fixtureAction','t',ctx))()
assert(ctx.fixtureAction(7,'buyer','fixtureBuy',{item='saloon_coffee',quantity=2}))
assert(#txs==2 and txs[1].query:find("2147483647",1,true) and txs[2].query:find("fb_hospitality_player_orders",1,true))
assert(txs[2].values[3]=='table' and txs[2].values[4]=='buyer' and txs[2].values[5]==1240)
assert(not pcall(ctx.fixtureAction,7,'buyer','fixtureBuy',{item='saloon_coffee',quantity=2}))
assert(not pcall(ctx.fixtureAction,7,'buyer','hospitalityServe',{id='orderid',source='Player'}))
assert(not pcall(ctx.fixtureAction,7,'staff','hospitalityServe',{id='orderid',source='Player'}))
prepared=2
assert(not pcall(ctx.fixtureAction,7,'staff','hospitalityServe',{id='orderid',source='Player'}),'staff cannot release directly from table')
ctx.sessions[7].tableId=nil;ctx.near=function()return true end
assert(not pcall(ctx.fixtureAction,7,'staff','hospitalityServe',{id='orderid',source='Player'}),'staff cannot release directly from counter')
ctx.sessions[7].tableId='table'
assert(ctx.fixtureAction(7,'buyer','hospitalityCancel',{id='orderid'}))
assert(updates[#updates].query:find('h.buyer=?',1,true) and updates[#updates].values[3]=='buyer')
assert(code:find('retry_at<>2147483647',1,true) and code:find('if tonumber(r.retry_at)==2147483647 then return end',1,true))
print('PASS: player table service creates atomic unpaid tickets, denies duplicate/unauthorized/unstocked releases, and scopes cancellations to buyer')
