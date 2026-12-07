local calls,handlers,clock=0,{},1000
os.time=function()return clock end
GetGameTimer=function()return 1 end
GetCurrentResourceName=function()return 'test' end
AddEventHandler=function(k,f)handlers[k]=f end
TriggerEvent=function()end
json={encode=function(a)return table.concat(a,':')end}
local rows={}
MySQL={query={await=function()calls=calls+1;return rows end},update={await=function()calls=calls+1;return 1 end}}
dofile('server/state.lua')
local F=FrontierState
local sql='SELECT * FROM fl_jobs WHERE state="pending"'
for i=1,100 do assert(#F.scan(sql)==0)end
assert(calls==1,'empty scan must not poll')
MySQL.update.await('UPDATE fs_members SET active=1')
assert(#F.scan(sql)==0 and calls==2,'unrelated write must not wake scan')
MySQL.update.await('UPDATE fl_jobs SET state="pending"')
rows={{id=1}}
assert(F.scan(sql)[1].id==1 and calls==4)
assert(F.scan(sql)[1].id==1 and calls==5,'positive scan must remain fresh')
rows={};F.scan(sql);clock=clock+301;F.scan(sql)
assert(calls==7,'idle fallback')
rows={{id=2}};local q='SELECT * FROM fp_buildings'
local a=F.snapshot(q);a[1].id=999
assert(F.snapshot(q)[1].id==2,'cached projection must be copied')
MySQL.update.await('UPDATE fp_buildings SET id=3')
rows={{id=3}};assert(F.snapshot(q)[1].id==3,'property invalidation')
assert(F.uuid():match('^%x%x%x%x%x%x%x%x%-%x%x%x%x%-4%x%x%x%-[89ab]%x%x%x%-%x%x%x%x%x%x%x%x%x%x%x%x$'))
print('state cache tests passed')

local time=0
local sched=F.scheduler(function()return time end)
local runs=0
sched.add('jobs',{interval=60000,min=1000,watch='SELECT id FROM frontier_jobs_contracts'},function()runs=runs+1 end)
assert(sched.step()==0 and runs==1)
for i=1,100 do assert(sched.step()>0)end
assert(runs==1,'idle scheduler must not rerun SQL work')
time=1000;F.changed({frontier_jobs_contracts=true});assert(sched.step()==0 and runs==2,'mutation wakes job')
time=2000;F.changed({fs_members=true});assert(sched.step()>0 and runs==2,'unrelated mutation does not wake job')
time=61000;assert(sched.step()==0 and runs==3,'bounded recovery fallback')
local retries=F.scheduler(function()return time end)
retries.add('fault',{interval=1000,min=1000},function()error('injected failure')end)
assert(retries.step()==0 and retries.stats().fault.errors==1)
assert(retries.step()>0,'failed task backs off')
time=time+5000;assert(retries.step()==0 and retries.stats().fault.errors==2)
local baseline=calls
rows={{id=77}}
for i=1,32 do local v=F.memo('query','SELECT id FROM frontier_inventory_containers WHERE id=?',{'p_shared'});assert(v[1].id==77);v[1].id=i end
assert(calls==baseline+1,'32 independent view reads share one immutable cache projection')
print('scheduler recovery and 32-session projection tests passed')

-- Actual cooperative read coalescing: fake the minimal Cfx promise contract.
-- Use a separate query and suspend its SQL leader before the result arrives.
local waiting={}
promise={new=function()
 local p={ready=false,waiters={}}
 function p:resolve(v)self.ready=true;self.value=v;for _,co in ipairs(self.waiters)do waiting[#waiting+1]=co end end
 return p
end}
Citizen={Await=function(p)
 if not p.ready then p.waiters[#p.waiters+1]=coroutine.running();coroutine.yield() end
 return p.value
end}
local sqlReads=0
MySQL.query.await=function()
 sqlReads=sqlReads+1;coroutine.yield()
 return {{id=123}}
end
local received={}
local function session(n)
 local q=F.memo('query','SELECT id FROM frontier_inventory_containers WHERE id=?',{'p_concurrent'})
 received[n]=q[1].id;q[1].id=n
end
local a=coroutine.create(function()session(1)end)
local b=coroutine.create(function()session(2)end)
assert(coroutine.resume(a));assert(coroutine.resume(b));assert(sqlReads==1)
assert(coroutine.resume(a));assert(#waiting==1 and waiting[1]==b)
assert(coroutine.resume(b));assert(received[1]==123 and received[2]==123 and sqlReads==1)
print('cooperative in-flight projection coalescing passed')
