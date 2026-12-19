local root='resources/[Frontier]/frontier_outlaw/'
dofile(root..'config.lua');dofile(root..'rules.lua');dofile(root..'underworld_rules.lua')
local now=1000;os.time=function()return now end
local ids,orders,cash,events,settlements={}, {}, {}, {}, {}
local actual={};local point={};local police=1;local pursuit=false
local function sql(q,v)
 v=v or {};local _,n=q:gsub('%?','');assert(n==#v,'SQL placeholder mismatch: '..q)
 return {query=q,values=v}
end
local function update(q,v)
 sql(q,v)
 if q:find('UPDATE fo_orders SET state=') and q:find("kind='heist'") and q:find('target=') then
  settlements[#settlements+1]=v[1]
  for _,o in pairs(orders)do if o.target==v[3] and o.state=='waiting' then o.state=v[1]end end
 end
 return 1
end
local function tx(rows)
 for _,r in ipairs(rows)do
  local q,v=r.query,r.values
  if q:find('INSERT INTO fo_orders') then
   assert(not orders[v[1]]);orders[v[1]]={actor=v[2],amount=v[8],target=v[16],state='waiting'}
  elseif q:find('UPDATE fo_shop_cash SET reserve=reserve-') then
   assert(cash[v[3]]>=v[1]);cash[v[3]]=cash[v[3]]-v[1]
  end
 end
end
MySQL={query={await=function(q,v)sql(q,v);return {}end},single={await=function(q,v)sql(q,v);if q:find('fo_shop_cash')then return {reserve=cash[v[1]],next_robbery=0}end end},scalar={await=function(q,v)sql(q,v);return 0 end},update={await=update}}
OutlawWorld={sql=sql,tx=tx,uid=function()local id=string.format('%032x',#ids+1);ids[#ids+1]=id;return id end}
GlobalState={};function TriggerClientEvent(e,src,d)events[#events+1]={event=e,src=src,data=d}end
function GetResourceState()return 'started'end
function GetPlayerPed(s)return s end;function GetEntityModel()return 1 end
exports={frontier_core={GetPlayers=function()return {{source=1},{source=2}}end}}
dofile(root..'server/underworld.lua')
local H=Underworld
local function cid(src)return actual[src]end
local function near(src,p,r)local q=point[src];return q and p and (p.x-q.x)^2+(p.y-q.y)^2+(p.z-q.z)^2<=r*r end
H.init({check=function(x,m)assert(x,m);return x end,cid=cid,active=function(who)for _,o in pairs(orders)do if o.actor==who and o.state=='waiting' then return o end end end,
 capable=function(src)return actual[src]~=nil end,near=near,position=function(src)return point[src]end,online=function(who)for src,id in pairs(actual)do if id==who then return src end end end,
 membership=function(who)return who and {gang_id='gang',fame=150}end,police=function()return police end,wallet=function(src)return src+100 end,regionBusy=function()return false end,publish=function()end,handoffBlocked=function()return pursuit end})
local bank=OutlawConfig.targets.bank_valentine;local rail=OutlawConfig.underworld.rail.rail_emerald
cash.bank_valentine=25000;cash.rail_emerald=14000
actual[1]='alice';actual[2]='bob';point[1]=bank;point[2]=bank
H.start(1,'bank_valentine',true)
local id=events[#events].data.id
assert(GlobalState.frontierUnderworldLobbies.bank_valentine)
assert(not pcall(H.step,1,id),'solo major should fail')
H.join(2,'bank_valentine');police=0;assert(not pcall(H.step,1,id),'no sheriff should fail');police=1
H.step(1,id);assert(not GlobalState.frontierUnderworldLobbies.bank_valentine)
assert(H.public({}).bank_valentine)
local total,n=0,0;for _,o in pairs(orders)do n=n+1;total=total+o.amount;assert(o.state=='waiting')end
assert(n==2 and total==25000-cash.bank_valentine)
assert(not pcall(H.step,1,id),'early claim should fail')
now=now+OutlawConfig.underworld.majorObjectiveSeconds+1;H.tick(now)
local op=events[#events].data;assert(op.phase=='escape')
local receiver=op.point
assert((receiver.x-bank.x)^2+(receiver.y-bank.y)^2>=OutlawConfig.underworld.majorEscapeDistance^2,'receiver too close')
point[1]=receiver
assert(not pcall(H.step,1,id),'one crew member absent')
point[2]=receiver
assert(not pcall(H.step,1,id),'early handoff cannot settle')
now=now+OutlawConfig.underworld.majorEscapeSeconds
pursuit=true;assert(not pcall(H.step,1,id),'active NPC law pursuit must prevent settlement')
pursuit=false;H.step(1,id);assert(settlements[#settlements]=='credit' and not H.busy('valentine'))
assert(not pcall(H.step,1,id),'replay rejected')
point[1]=rail;H.start(1,'rail_emerald',false);local sid=events[#events].data.id;assert(events[#events].data.phase=='work' and not GlobalState.frontierUnderworldLobbies.rail_emerald);assert(not pcall(H.step,1,sid),'small operation cannot skip timer');actual[1]=nil;H.disconnect(1);H.tick(now+1);assert(settlements[#settlements]=='failed')
local R=UnderworldRules
assert(R.split(100,3,1)+R.split(100,3,2)+R.split(100,3,3)==100)
assert(R.suspicion(1,false)==25 and R.suspicion(1,true)==75 and not R.warrant(1,false) and R.warrant(1,true) and R.warrant(3,false))
assert(R.npcSearch(true,true,true,0,true) and not R.npcSearch(true,false,true,0,true) and not R.npcSearch(true,true,true,1,true))
print('0.9.5 underworld: atomic crew reserve/share, sheriff gates, escape delivery, disconnect and evidence rules PASS')
