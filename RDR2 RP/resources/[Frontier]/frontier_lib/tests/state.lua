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
