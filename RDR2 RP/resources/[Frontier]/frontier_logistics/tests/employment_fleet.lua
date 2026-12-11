-- Drive the actual employment service with an in-memory lease and mocked SQL.
dofile('config.lua');dofile('shared/rules.lua')
local C,R=LogisticsConfig,LogisticsRules
local shift='11111111-1111-1111-1111-111111111111'
local wid=shift:gsub('-','')
local actor='worker';local clock=100;local phase='none';local returned=0
local active=true;local pooled=false;local exists=false;local lease=nil;local wagon=nil;local paid=0
json={encode=function(v)return v end,decode=function(v)return v end}
local pos=C.Depots[1];local caller='frontier_jobs';local deployed=0;local retired=0
local handlers={};local current
local s={id=shift,worker=actor,employer='freight_valentine',kind='permanent',hourly=120,work_seconds=0,bonus=0,budget=600,units=0,contract_units=0,quota=0,bank_id=42}
function GetResourceState()return 'started' end
function GetInvokingResource()return caller end
function TriggerClientEvent()end
exports=setmetatable({frontier_jobs={LogisticsAssignment=function(_,src)if active and src==1 then return true,s end;return false,'Enter duty' end}},{__call=function(_,name,fn)handlers[name]=fn end})
local L={C=C,R=R,ready=true,busy=false,entities={},leases={},views={},E='test:',I={},K={},Core={GetPlayers=function()return {}end}}
LogisticsRuntime=L
function L.now()return clock end
function L.cid(src)return src==1 and actor or 'outsider' end
function L.check(v,e)if not v then error(e or 'denied',0)end;return v end
function L.id(id)return #id==32 end
function L.route(id)return 'lg_w_'..id end
function L.uuid()return '22222222-2222-2222-2222-222222222222' end
function L.dist(a,b)if not a or not b then return math.huge end;return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2)end
function L.near(src,p,r)return L.dist(pos,p)<=r end
function L.point(w)return w.state=='world' and pos or nil end
function L.stationary()return true end
function L.wagon(id)return wagon and wagon.id==id and wagon or nil end
function L.I:LogisticsEnsure()return true end
function L.I:LogisticsRead()return true,{slots={}} end
function L.K:GrantXP()return true end
function L.tell(_,m)error(m)end
function L.deploy(src,w)assert(src==1 and w.owner_type=='employment' and w.state=='stored');w.state='world';L.entities[w.id]={};deployed=deployed+1 end
function L.retireEmploymentWagon(id)L.entities[id]=nil;retired=retired+1 end
function L.dispatchNext()error('No suitable market freight currently available',0)end
function L.S(q,args)
 if q:find('JOIN frontier_employment_shifts',1,true) then if lease and returned==0 and args[1]==lease.shift_id then return lease end;return nil end
 if q:find('SELECT id FROM fl_wagons',1,true) then if pooled then return {id=wid} end;return nil end
 if q:find('SELECT shift_id FROM fl_employment_leases WHERE wagon_id',1,true) then return lease and returned==0 and {shift_id=shift} or nil end
 if q:find('SELECT * FROM fl_employment_leases',1,true) then return lease end
 if q:find('SELECT * FROM fl_contracts',1,true) then return current end
 error(q)
end
function L.V(q,args)if q:find('information_schema',1,true)then return 1 end;if q:find('SELECT shift_id FROM fl_employment_leases',1,true)then return lease and lease.shift_id==args[1] and lease.shift_id or nil end;error(q)end
function L.U(q,args)
 if q:find("courier_phase='pickup'",1,true) and q:find('SET courier_id=',1,true) then lease.courier_phase='pickup';lease.courier_id=args[1];lease.courier_started=args[2];lease.courier_route=args[3]
 elseif q:find("SET courier_phase='transit'",1,true)then lease.courier_phase='transit';lease.courier_picked=args[1]
 elseif q:find("SET courier_phase='settling'",1,true)then lease.courier_phase='settling';lease.courier_delivered=args[1]
 elseif q:find('UPDATE frontier_employment_shifts',1,true)then
 else error(q)end
 return 1
end
function L.Q(q,args)
 if q:find('CALL frontier_employment_transport_finish',1,true)then assert(args[2]==shift and args[3]=='courier' and lease.courier_phase=='settling');paid=paid+1;lease.courier_phase='none';lease.courier_id=nil;return {{{code='ok'}}} end
 return {}
end
MySQL={ready=function(fn)fn()end,transaction={await=function(tx)
 if tx[1].query:find('INSERT INTO fl_employment_leases',1,true)then
  lease={shift_id=shift,wagon_id=wid,worker=actor,employer=s.employer,returned_at=0,courier_phase='none',bank_id=42,hourly=120,budget=600,bonus=0,work_seconds=0,kind='permanent',quota=0,contract_units=0}
  if pooled then assert(tx[1].query:find('SELECT ?,id',1,true),'Expected reuse of returned fleet wagon') end
  wagon={id=wid,owner_type='employment',owner_id=shift,state='stored'};returned=0;exists=true;pooled=false
 else
  assert(tx[1].query:find('fallback',1,true));returned=clock;lease.returned_at=clock;wagon.owner_id=s.employer;wagon.state='stored';pooled=true
 end
 return true
end}}
dofile('server/employment.lua')
assert(L.employmentReady)
assert(not L.employmentView(1).wagon)
L.employmentAction(1,'checkout');assert(deployed==1 and exists)
assert(L.employmentAuthorized(1,shift,wid));assert(not L.employmentAuthorized(2,shift,wid))
assert(#L.employmentTeam(wid)==2)
L.employmentAction(1,'checkout');assert(deployed==1)
L.employmentAction(1,'nextEmployment');assert(#L.employmentView(1).offers==3)
L.employmentAction(1,'chooseCourier',{index=1});assert(lease.courier_phase=='pickup')
L.employmentAction(1,'employmentPickup');assert(lease.courier_phase=='transit')
pos=L.employmentView(1).task.destination
local ok=pcall(L.employmentAction,1,'employmentDeliver');assert(not ok and paid==0)
clock=clock+math.ceil(L.dist(C.Depots[1],pos)/30)+10
L.employmentAction(1,'employmentDeliver');assert(paid==1 and lease.courier_phase=='none')
assert(not pcall(L.employmentAction,1,'employmentDeliver'))
current={state='pay'};assert(not handlers.CloseEmploymentShift(shift,actor));assert(retired==0)
current=nil;assert(handlers.CloseEmploymentShift(shift,actor));assert(retired==1 and wagon.owner_id==s.employer and wagon.state=='stored')
assert(not L.employmentAuthorized(1,shift,wid));assert(handlers.CloseEmploymentShift(shift,actor));assert(retired==1)
shift='33333333-3333-3333-3333-333333333333';s.id=shift;pos=C.Depots[1]
L.employmentAction(1,'checkout');assert(deployed==2 and wagon.id==wid and wagon.owner_id==shift)
assert(L.employmentAuthorized(1,shift,wid));assert(not L.employmentAuthorized(1,'11111111-1111-1111-1111-111111111111',wid))
print('Company fleet checkout, worker isolation, courier route, settlement, pool return and second shift reuse passed')
