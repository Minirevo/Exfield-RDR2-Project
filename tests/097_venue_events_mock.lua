-- Load the actual event implementation in isolation, using an in-memory SQL/economy boundary.
local path='resources/[Frontier]/frontier_business/server/main.lua'
local f=assert(io.open(path));local source=f:read('*a');f:close()
local start=assert(source:find('-- Event host funding',1,true))
local finish=assert(source:find('local function stock(f)',start,true))
local clock=1700000000
local event,visits,ops,credits,charges=nil,{}, {},0,0
local companyId='0123456789abcdef0123456789abcdef'
local fixtureData={id='fixture1',property_id='plot',owner_type='company',owner_id=companyId,name='Test saloon'}
local layout={open=true,gambling=true,entrance={},quality=80,gameSeats={{table='a'},{table='a'},{table='a'},{table='a'}},gamingTables={{id='a'}}}
local funcs,env={},setmetatable({},{__index=_G})
env.now=function()return clock end
env.str=function(s,n)return type(s)=='string' and #s<=n end;env.integer=function(n,a,b)return type(n)=='number' and n>=a and n<=b and n%1==0 end
env.requireThat=function(ok,msg)assert(ok,msg)end
env.fixture=function()return fixtureData end;env.validFixture=function()return true end
env.fixtureRight=function(_,who)return who=='owner' end
env.company=function()return {name='Test',account_id=42}end;env.account=function(b)return b.account_id end
env.uuid=function()return ('a'):rep(32)end;env.fixturePosition=function()return {x=1,y=2}end
env.GetResourceState=function()return 'started'end;env.GetInvokingResource=function()return 'frontier_property'end
env.H3={reputationRounds=function()return 0 end};env.ready=true;env.businessBusy=function()return false end;env.run=function(fn)fn()end
env.CreateThread=function()end;env.MySQL={ready=function(fn)fn()end}
env.exports=setmetatable({frontier_character={PublishNews=function()return true end,VenueGamingLedger=function()return {}end},frontier_property={HospitalityLayout=function()return layout end}},{__call=function(_,name,fn)funcs[name]=fn end})
env.eco={DebitAccount=function(_,bank,amount,opts)assert(bank==42);if not ops[opts.key]then ops[opts.key]=true;charges=charges+amount end;return true end,CreditAccount=function(_,bank,amount,opts)assert(bank==42);if not ops[opts.key]then ops[opts.key]=true;credits=credits+amount end;return true end}
env.Q=function()return {}end
env.S=function(sql,args)
 if sql:find("AS good",1,true)then return {good=0,bad=0}end
 if sql:find("AS wins",1,true)then return {wins=0,losses=0}end
 if sql:find("SUM(admission)",1,true)then local n=0;for _,v in pairs(visits)do n=n+v end;return {revenue=n}end
 if sql:find("fb_venue_events",1,true)then if event and event.state~='complete' and event.state~='failed'then return event end;return nil end
 error(sql)
end
env.U=function(sql,a)
 if sql:find('INSERT INTO fb_venue_events',1,true)then event={id=a[1],fixture_id=a[2],company_id=a[3],bank=a[4],kind=a[5],cost=a[6],state='funding',created_at=a[7],starts_at=0,ends_at=0,revenue=0};return 1 end
 if sql:find("state='scheduled'",1,true) and sql:find('starts_at=?',1,true)then event.state='scheduled';event.starts_at=a[1];event.ends_at=a[2];return 1 end
 if sql:find("SET state='active'",1,true)then event.state='active';return 1 end
 if sql:find("INSERT IGNORE",1,true)then if visits[a[1]]then return 0 end;visits[a[1]]=a[3];return 1 end
 if sql:find("SET state='settling'",1,true)then event.state='settling';event.revenue=a[1];return 1 end
 if sql:find("SET state='complete'",1,true)then event.state='complete';return 1 end
 error(sql)
end
local api=assert(load(source:sub(start,finish-1)..'\nreturn {start=startVenueEvent,step=eventStep,view=eventView}',path,'t',env))()
assert(not pcall(api.start,fixtureData,layout,'stranger','dice'))
assert(not pcall(api.start,fixtureData,layout,'owner','grand'))
api.start(fixtureData,layout,'owner','dice');assert(event.state=='funding' and charges==0)
assert(not pcall(api.start,fixtureData,layout,'owner','dice'))
api.step(event);assert(event.state=='scheduled' and charges==300)
assert(not funcs.RecordVenueEventVisit('fixture1','before',4,'regular'))
clock=event.starts_at;api.step(event);assert(event.state=='active')
assert(funcs.RecordVenueEventVisit('fixture1','group1',4,'wealthy'))
assert(not funcs.RecordVenueEventVisit('fixture1','group1',4,'wealthy'))
clock=event.ends_at;assert(not funcs.RecordVenueEventVisit('fixture1','too-late',4,'regular'))
api.step(event);assert(event.state=='settling' and event.revenue>0 and event.revenue<=900)
local amount=event.revenue
-- Simulate credit success then retry (same idempotency key).
env.eco:CreditAccount(42,amount,{key='venue:event:'..event.id..':income'})
api.step(event);assert(event.state=='complete' and credits==amount and charges==300)
print('0.9.7 funded event state machine, permissions, quality gates, deduplicated attendance, fixed settlement and idempotent retry PASS')
