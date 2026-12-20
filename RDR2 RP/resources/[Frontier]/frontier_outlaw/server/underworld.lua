-- All authoritative sessions are owned by the server, not NUI/client timers.
Underworld={}
local M=Underworld
local C,R,W=OutlawConfig,UnderworldRules,OutlawWorld
local K=C.underworld
local E='frontier_outlaw:'
local Q,S,U,V=MySQL.query.await,MySQL.single.await,MySQL.update.await,MySQL.scalar.await
local sessions,byActor={},{}
local A
local function count(t)local n=0;for _ in pairs(t)do n=n+1 end;return n end
local function target(id)return C.targets[id] or K.rail[id]end
local function requireThat(x,msg)return A.check(x,msg)end
local function property(src,plot,fixture,observe)
 if GetResourceState('frontier_property')~='started' then return end
 return exports.frontier_property:UnderworldStation(src,plot,fixture,observe==true)
end
local function atPlot(src,id,ownerOnly)
 if GetResourceState('frontier_property')~='started' then return end
 return exports.frontier_property:UnderworldProperty(src,id,ownerOnly==true)
end
local function sheriff(src)
 if GetResourceState('frontier_sheriff')~='started' or not exports.frontier_sheriff:IsOnDuty(src) or exports.frontier_sheriff:IsRestrained(src) then return false end
 if GetResourceState('frontier_medical')=='started' and not exports.frontier_medical:CanAct(src) then return false end
 return true
end
-- The handoff is a separate, named existing contact away from the crime scene.
local function receiver(t,major)
 local chosen,best
 local minimum=major and K.majorEscapeDistance or K.minEscapeDistance
 for _,p in pairs(K.receivers)do
  local metres=math.sqrt((p.x-t.x)^2+(p.y-t.y)^2)
  if metres>=minimum and (not best or metres<best or metres==best and p.name<chosen.name) then chosen,best=p,metres end
 end
 return chosen,best
end
local notify
local function escape(s,now)
 s.phase='escape'
 s.unlockAt=now+(s.major and K.majorEscapeSeconds or K.minEscapeSeconds)
 s.deadline=now+math.max(K.escapeSeconds,math.ceil(s.travel*K.travelSecondsPerMetre)+180)
 A.publish();notify(s)
end
notify=function(s)
 local dest=s.phase=='escape' and s.receiver or s.startPoint
 for _,m in pairs(s.crew)do
  if A.cid(m.src)==m.actor then
   TriggerClientEvent(E..'operation',m.src,{id=s.id,site=s.site,name=s.target.name,phase=s.phase,leader=m.actor==s.leader,major=s.major,count=count(s.crew),deadline=s.deadline,remaining=math.max(0,(s.phase=='work' and s.workUntil or s.deadline)-os.time()),destination=dest.name or s.target.name,unlockIn=s.unlockAt and math.max(0,s.unlockAt-os.time()) or 0,point={x=dest.x,y=dest.y,z=dest.z,reach=s.phase=='escape' and 12 or s.startPoint.reach},cargo=s.phase=='escape'})
  end
 end
end
function M.public(out)
 for _,s in pairs(sessions)do if s.phase~='lobby' then out[s.site]=true end end
 return out
end
function M.hasLive()return next(sessions)~=nil end
function M.busy(town)return sessions[town]~=nil end
function M.lobbyPublic()
 local out={};for _,s in pairs(sessions)do if s.phase=='lobby' then out[s.site]=true end end
 GlobalState.frontierUnderworldLobbies=out
end
local function endSession(s,success)
 if s.phase~='lobby' then
  -- Atomic release of all crew orders. The existing journal handles idempotent
  -- credit after this commit, including reconnect or resource restart.
  U("UPDATE fo_orders SET state=?,active_actor=IF(?='failed',NULL,active_actor) WHERE kind='heist' AND target=? AND state='waiting'",{success and 'credit' or 'failed',success and 'credit' or 'failed',s.id})
 end
 sessions[s.town]=nil
 for _,m in pairs(s.crew)do byActor[m.actor]=nil;if A.cid(m.src)==m.actor then TriggerClientEvent(E..'operationEnd',m.src,s.id,success)end end
 M.lobbyPublic();A.publish()
end
local function valid(m)return A.cid(m.src)==m.actor and A.capable(m.src) end
local function allNear(s,p,r)
 for _,m in pairs(s.crew)do if not valid(m) or not A.near(m.src,p,r) then return false end end
 return true
end
local function add(s,src,silent)
 local who=requireThat(A.cid(src),'Character unavailable')
 requireThat(not byActor[who] and not A.active(who),'Finish your current operation first')
 requireThat(A.capable(src) and A.near(src,s.target,s.target.reach),'Approach '..s.target.name..' to join the crew')
 requireThat(count(s.crew)<K.maxCrew,'Crew is full')
 if who~=s.leader then
  local m=A.membership(who)
  requireThat(s.gang~='' and m and m.gang_id==s.gang,'Only members of the same gang can join')
 end
 s.crew[who]={src=src,actor=who};byActor[who]=s
 if not silent then notify(s)end
end
local begin
function M.start(src,site,major)
 local t=requireThat(target(site),'Invalid operation')
 requireThat(t.kind=='bank' or t.kind=='rail','Invalid operation')
 local destination,travel=receiver(t,major)
 requireThat(destination and A.capable(src) and A.near(src,t,t.reach),'Approach '..t.name..' to start the raid')
 requireThat(GetResourceState('frontier_sheriff')=='started','Law registry unavailable')
 requireThat(not M.busy(t.town) and not A.regionBusy(t.town) and count(sessions)<K.maxLive,'Region already has an active operation')
 local who=requireThat(A.cid(src),'Character unavailable')
 requireThat(not byActor[who] and not A.active(who),'Finish your current operation first')
 local m=A.membership(who)
 requireThat(not major or m and tonumber(m.fame)>=100 and A.police()>=C.majorPolice,'Major operation requires an established gang and active sheriff')
 local cash=requireThat(S('SELECT reserve,next_robbery FROM fo_shop_cash WHERE site=?',{site}),'Reserve unavailable')
 requireThat(tonumber(cash.next_robbery)<=os.time() and OutlawRules.shopReward(t.cash,tonumber(cash.reserve),major),'Reserve unavailable or cooling down')
 local p=requireThat(A.position(src),'Character position unavailable')
 local s={startPoint={x=p.x,y=p.y,z=p.z,reach=t.kind=='bank' and 7 or 12,name=t.name},id=W.uid(),site=site,target=t,town=t.town,receiver=destination,travel=travel,leader=who,gang=m and m.gang_id or '',major=major,crew={},phase='lobby',deadline=os.time()+K.lobbySeconds}
 sessions[t.town]=s
 local ok,err=pcall(function()
  add(s,src,true)
  -- A solo/small raid is already confirmed at the world prompt. Do not
  -- hide a second start interaction behind a bank counter or another menu.
  if not major then begin(s,src)else M.lobbyPublic();A.publish();notify(s)end
 end)
 if not ok then
  sessions[t.town]=nil;for _,member in pairs(s.crew)do byActor[member.actor]=nil end
  M.lobbyPublic();A.publish()
  error(err,0)
 end
end
function M.join(src,site)
 local t=requireThat(target(site),'Invalid operation')
 local s=requireThat(sessions[t.town],'No crew recruiting')
 requireThat(s.site==site and s.phase=='lobby' and os.time()<s.deadline,'Recruitment closed')
 add(s,src)
end
local function reportRow(rows,s,m,id,now)
 local p=A.position(m.src)
 local offence=s.target.kind=='rail' and 'rail_robbery' or s.major and 'bank_robbery' or 'small_bank_robbery'
 rows[#rows+1]=W.sql("INSERT INTO fs_crime_inbox(id,suspect_id,offence,department,model,description,x,y,z,created) VALUES(?,?,?,?,?,?,?,?,?,?)",{id,m.actor,offence,s.town,GetEntityModel(GetPlayerPed(m.src)),s.target.name..' · witnessed in-game robbery.',p.x,p.y,p.z,now})
end
begin=function(s,src)
 requireThat(s.leader==A.cid(src) and s.phase=='lobby' and os.time()<s.deadline,'Only the leader can begin')
 requireThat(R.validCrew(s.major,count(s.crew),A.police(),C.majorPolice),'Major operation requires two crew members and an active sheriff')
 requireThat(allNear(s,s.target,s.target.reach),'All crew members must be at '..s.target.name)
 local cash=requireThat(S('SELECT reserve,next_robbery FROM fo_shop_cash WHERE site=?',{s.site}),'Reserve unavailable')
 local now=os.time();requireThat(tonumber(cash.next_robbery)<=now,'Reserve is cooling down')
 local amount=requireThat(OutlawRules.shopReward(s.target.cash,tonumber(cash.reserve),s.major),'Reserve depleted')
 local rows={W.sql('UPDATE fo_shop_cash SET reserve=reserve-?,next_robbery=? WHERE site=?',{amount,now+C.robberyCooldown,s.site}),W.sql('UPDATE fo_towns SET heat=LEAST(100,heat+?),last_robber=? WHERE id=?',{s.major and 18 or 7,s.gang,s.town})}
 local keys={};for k in pairs(s.crew)do keys[#keys+1]=k end;table.sort(keys)
 for i,who in ipairs(keys)do
  local m=s.crew[who];requireThat(not A.active(who),'A crew member has a pending operation')
  local membership=A.membership(who)
  requireThat((membership and membership.gang_id or '')==s.gang,'Crew membership changed')
  local id=W.uid()
  rows[#rows+1]=W.sql([[INSERT INTO fo_orders(id,actor,active_actor,gang_id,town,kind,state,changes,cash_account,cash_delta,item,quantity,fame,skill,xp,available_at,created,target) VALUES(?,?,?,?,?,?,'waiting','[]',?,?,?,?,?,?,?,?,?,?)]],{id,who,who,s.gang,s.town,'heist',A.wallet(m.src),R.split(amount,#keys,i),'',0,i==1 and (s.major and 14 or 5) or 0,'thievery',s.major and 20 or 8,now,now,s.id})
  reportRow(rows,s,m,id,now)
 end
 W.tx(rows)
 s.phase='work';s.workUntil=now+(s.major and K.majorObjectiveSeconds or K.objectiveSeconds);s.deadline=s.workUntil+15
 M.lobbyPublic();A.publish();notify(s)
end
function M.step(src,id)
 local s=requireThat(byActor[A.cid(src)],'No active operation')
 requireThat(s.id==id and A.capable(src),'Invalid operation')
 if s.phase=='lobby' then return begin(s,src)end
 if s.phase=='work' then
  requireThat(s.leader==A.cid(src) and os.time()>=s.workUntil and os.time()<s.deadline and allNear(s,s.startPoint,s.startPoint.reach),'Wait for the objective and keep all crew nearby')
  escape(s,os.time());return
 end
 requireThat(s.phase=='escape' and os.time()<s.deadline and allNear(s,s.receiver,12),'Bring the entire crew and cargo to '..s.receiver.name)
 requireThat(os.time()>=s.unlockAt,'The cargo receiver is not ready yet')
 for _,m in pairs(s.crew)do
  requireThat(not A.handoffBlocked or not A.handoffBlocked(m.src),'The contact refuses delivery while law enforcement is actively pursuing the crew')
 end
 endSession(s,true)
end
function M.cancel(src,id)
 local s=byActor[A.cid(src)];if s and s.id==id then endSession(s,false)end
end
function M.disconnect(src)
 for _,s in pairs(sessions)do for _,m in pairs(s.crew)do if m.src==src then s.invalid=true end end end
end
function M.isCrew(src)return A~=nil and byActor[A.cid(src)]~=nil end
function M.tick(now)
 for _,s in pairs(sessions)do
  local validCrew=not s.invalid
  for _,m in pairs(s.crew)do if not valid(m) then validCrew=false end end
  if s.phase~='lobby' and s.major and A.police()<C.majorPolice then validCrew=false end
  local nearby=s.phase~='work' or allNear(s,s.startPoint,s.startPoint.reach)
  if R.stage(now,s.deadline,validCrew,nearby,s.phase)=='abort' then endSession(s,false)
  elseif s.phase=='work' and now>=s.workUntil then
   escape(s,now)
  end
 end
end

-- Persistent workshop jobs, evidence and warrants. Hidden activity alone never
-- creates a police report; a nearby witness must actually observe a live job.
function M.init(adapter)
 A=adapter
 Q([[CREATE TABLE IF NOT EXISTS fo_workshops(order_id CHAR(32) PRIMARY KEY,actor VARCHAR(64) NOT NULL,plot CHAR(32) NOT NULL,fixture CHAR(32) NOT NULL,recipe VARCHAR(32) NOT NULL,created BIGINT NOT NULL,INDEX(plot,created)) ENGINE=InnoDB]])
 Q([[CREATE TABLE IF NOT EXISTS fo_property_cases(plot CHAR(32) PRIMARY KEY,plot_name VARCHAR(100) NOT NULL,x DOUBLE NOT NULL,y DOUBLE NOT NULL,z DOUBLE NOT NULL,inspected TINYINT NOT NULL DEFAULT 0,warrant_until BIGINT NOT NULL DEFAULT 0,state VARCHAR(16) NOT NULL DEFAULT 'open',updated BIGINT NOT NULL) ENGINE=InnoDB]])
 Q([[CREATE TABLE IF NOT EXISTS fo_property_evidence(id CHAR(32) PRIMARY KEY,plot CHAR(32) NOT NULL,order_id CHAR(32) NOT NULL,witness VARCHAR(64) NOT NULL,kind VARCHAR(16) NOT NULL,created BIGINT NOT NULL,UNIQUE KEY observation(order_id,witness,kind),INDEX(plot,created)) ENGINE=InnoDB]])
 Q([[CREATE TABLE IF NOT EXISTS fo_gang_hq(gang_id VARCHAR(32) PRIMARY KEY,plot CHAR(32) NOT NULL UNIQUE,registered_by VARCHAR(64) NOT NULL) ENGINE=InnoDB]])
 for id,t in pairs(K.rail)do U('INSERT IGNORE INTO fo_shop_cash(site,reserve) VALUES(?,?)',{id,t.cash.capacity})end
 U("UPDATE fo_orders SET state='failed',active_actor=NULL WHERE kind='heist' AND state='waiting'")
 GlobalState.frontierUnderworldLobbies={}
end
function M.refill(rows)
 for id,t in pairs(K.rail)do rows[#rows+1]=W.sql('UPDATE fo_shop_cash SET reserve=LEAST(?,reserve+?) WHERE site=?',{t.cash.capacity,math.ceil(t.cash.capacity*.25),id})end
end
function M.workshop(src)
 local f=property(src)
 if f and K.stationRecipes[f.kind] then f.recipes=K.stationRecipes[f.kind];return f end
end
function M.work(src,req)
 local f=requireThat(property(src,req.plot,req.fixture),'Approach an authorized property workstation')
 local d=requireThat(K.stationRecipes[f.kind] and K.stationRecipes[f.kind][req.id] and C.recipes[req.id],'Recipe unavailable at this station')
 local n=requireThat(OutlawRules.int(req.quantity,1,3) and req.quantity,'Invalid batches')
 requireThat(not M.isCrew(src),'Finish your current operation first')
 requireThat(d.cost*n<=100,'Batch too large')
 local ok,c=exports.frontier_inventory:GetItemCount(src,'outlaw_material')
 requireThat(ok and c>=d.cost*n,'Insufficient workshop supplies')
 local got,stats=exports.frontier_skills:GetSkill(src,d.skill)
 local wait=math.ceil(d.seconds*n/(got and stats.window or 1))
 local id=W.uid();local town=A.closestTown(A.position(src))
 local rows={W.sql('INSERT INTO fo_workshops(order_id,actor,plot,fixture,recipe,created) VALUES(?,?,?,?,?,?)',{id,A.cid(src),f.plot,f.fixture,req.id,os.time()})}
 A.order(src,town,'craft',{{item='outlaw_material',count=-d.cost*n},{item=d.item,count=d.out*n}},0,{id=id,wait=wait,skill=d.skill,xp=8*n,fame=1},rows)
 A.tell(src,'Workshop job queued. Return to this workstation to collect.')
end
function M.collectAt(src,j)
 local w=S('SELECT plot,fixture,recipe FROM fo_workshops WHERE order_id=?',{j.id})
 if not w then return A.contact(src)==j.town end -- legacy 0.9.4 orders can finish
 local f=property(src,w.plot,w.fixture)
 return f and K.stationRecipes[f.kind] and K.stationRecipes[f.kind][w.recipe] and true or false
end
local function liveWork(src,plot)
 for _,w in ipairs(Q([[SELECT w.* FROM fo_workshops w JOIN fo_orders o ON o.id=w.order_id WHERE o.state='waiting' AND w.created>=? ORDER BY w.created DESC LIMIT 64]],{os.time()-1800}))do
  if (not plot or w.plot==plot) and w.actor~=A.cid(src) then
   local operator=A.online(w.actor)
   if operator and A.capable(operator) and property(operator,w.plot,w.fixture) then
    local f=property(src,w.plot,w.fixture,true)
    if f then return w,f end
   end
  end
 end
end
local function evidence(src,kind,plot)
 local w,f=liveWork(src,plot)
 requireThat(w and f,'No observable illegal workshop activity nearby')
 local now=os.time();local p=exports.frontier_property:GetProperty(f.plot)
 requireThat(p,'Property unavailable')
 local existing=S('SELECT state FROM fo_property_cases WHERE plot=?',{f.plot})
 local rows={}
 if existing and existing.state=='closed' then
  rows[#rows+1]=W.sql('DELETE FROM fo_property_evidence WHERE plot=?',{f.plot})
  rows[#rows+1]=W.sql("UPDATE fo_property_cases SET state='open',inspected=0,warrant_until=0,updated=? WHERE plot=?",{now,f.plot})
 end
 rows[#rows+1]=W.sql([[INSERT IGNORE INTO fo_property_cases(plot,plot_name,x,y,z,updated) VALUES(?,?,?,?,?,?)]],{f.plot,tostring(p.name):sub(1,100),f.x,f.y,f.z,now})
 rows[#rows+1]=W.sql('UPDATE fo_property_cases SET plot_name=?,x=?,y=?,z=?,updated=? WHERE plot=?',{tostring(p.name):sub(1,100),f.x,f.y,f.z,now,f.plot})
 rows[#rows+1]=W.sql('INSERT IGNORE INTO fo_property_evidence(id,plot,order_id,witness,kind,created) VALUES(?,?,?,?,?,?)',{W.uid(),f.plot,w.order_id,A.cid(src),kind,now})
 if kind=='inspection' then rows[#rows+1]=W.sql('UPDATE fo_property_cases SET inspected=1,updated=? WHERE plot=?',{now,f.plot})end
 W.tx(rows);A.tell(src,'Evidence filed with the sheriff registry.')
end
local function scores(plot)
 local now=os.time()
 local n=tonumber(V("SELECT COUNT(DISTINCT witness) FROM fo_property_evidence WHERE plot=? AND kind='witness' AND created>=?",{plot,now-K.witnessSeconds})) or 0
 local inspected=tonumber(V("SELECT COUNT(*) FROM fo_property_evidence WHERE plot=? AND kind='inspection' AND created>=?",{plot,now-K.witnessSeconds}))>0
 return n,inspected
end
local function casePoint(c)
 if GetResourceState('frontier_property')~='started' then return end
 local p=exports.frontier_property:GetProperty(c.plot)
 if not p then return end
 -- Older 0.9.5 reports were saved at the plot centre. Resolve the actual
 -- reported furniture, if it still exists; retain the recorded point otherwise.
 local linked=S([[SELECT w.fixture FROM fo_property_evidence e JOIN fo_workshops w ON w.order_id=e.order_id WHERE e.plot=? ORDER BY e.created DESC LIMIT 1]],{c.plot})
 local f=linked and exports.frontier_property:UnderworldCasePoint(c.plot,linked.fixture) or nil
 return p,f or {x=c.x,y=c.y,z=c.z}
end
local function caseRows(src)
 local out={}
 for _,c in ipairs(Q("SELECT * FROM fo_property_cases WHERE state='open' ORDER BY updated DESC LIMIT 40"))do
  local n,i=scores(c.plot)
  if n>0 or i or tonumber(c.warrant_until)>os.time() then
   c.suspicion=R.suspicion(n,i);c.canWarrant=R.warrant(n,i);c.witnesses=n;c.inspected=i
   local p,point=casePoint(c)
   if p then
    c.x,c.y,c.z=point.x,point.y,point.z;c.plot_name=p.name;c.near=atPlot(src,c.plot,false)~=nil
    local pos=A.position(src)
    if pos then c.distance=math.floor(math.sqrt((pos.x-c.x)^2+(pos.y-c.y)^2+(pos.z-c.z)^2))end
    c.town=A.closestTown and A.closestTown(c) or ''
   else c.unavailable=true end
   out[#out+1]=c
  end
 end
 return out
end
function M.cases(src)return sheriff(src) and caseRows(src) or nil end
function M.isSheriff(src)return sheriff(src)end
function M.observation(src)
 if not A.capable(src) then return nil end
 local w,f=liveWork(src)
 if not w or not f then return nil end
 return {name=f.plotName,station=f.name}
end
local function validCase(plot)
 requireThat(type(plot)=='string' and #plot==32,'Invalid property')
 return requireThat(S("SELECT * FROM fo_property_cases WHERE plot=? AND state='open'",{plot}),'Case unavailable')
end
local function pendingAt(plot)
 return Q([[SELECT w.*,o.state FROM fo_workshops w JOIN fo_orders o ON o.id=w.order_id WHERE w.plot=? AND o.state='waiting' LIMIT 12]],{plot})
end
local function interrupt(c,npc)
 -- No offline storage seizure. Only still-unsettled workshop orders with a
 -- present operator can be stopped; inventory has not been awarded yet.
 local rows,affected={},{}
 for _,w in ipairs(pendingAt(c.plot))do
  local src=A.online(w.actor)
  if src and A.capable(src) and property(src,w.plot,w.fixture) then
   rows[#rows+1]=W.sql("UPDATE fo_orders SET state='failed',active_actor=NULL WHERE id=? AND state='waiting'",{w.order_id})
   affected[#affected+1]=src
  end
 end
 if #affected==0 then return false end
 rows[#rows+1]=W.sql("UPDATE fo_property_cases SET state='closed',warrant_until=0 WHERE plot=?",{c.plot})
 W.tx(rows)
 for _,src in ipairs(affected)do
  A.tell(src,'Warrant executed. Unfinished illicit production stopped.')
  pcall(function()
   if exports.frontier_sheriff:RecordVerifiedOffence(src,'illegal_workshop','Confirmed unlawful workshop under a property warrant') and npc then
    exports.frontier_sheriff:UnderworldWarrantResponse(src)
   end
  end)
 end
 return true
end
function M.caseAction(src,req)
 local op=req.op
 if op=='witness' then
  requireThat(A.capable(src),'Not available while incapacitated');return evidence(src,'witness')
 end
 requireThat(sheriff(src),'Active sheriff duty required')
 if op=='observe' then return evidence(src,'inspection')end
 local c=validCase(req.id)
 if op=='mark' then
  local p,point=casePoint(c);requireThat(p and point,'Property unavailable')
  return {id=c.plot,description='Property investigation: '..p.name,name=p.name,x=point.x,y=point.y,z=point.z,track=true,propertyCase=true}
 elseif op=='inspect' then
  requireThat(atPlot(src,c.plot,false),'Visit the reported property')
  return evidence(src,'inspection',c.plot)
 elseif op=='warrant' then
  local n,i=scores(c.plot);requireThat(R.warrant(n,i),'More independent evidence required')
  requireThat(tonumber(c.warrant_until)<=os.time(),'Warrant already active')
  U('UPDATE fo_property_cases SET warrant_until=?,updated=? WHERE plot=?',{os.time()+K.warrantSeconds,os.time(),c.plot})
  A.tell(src,'Property warrant issued.')
 elseif op=='search' then
  requireThat(tonumber(c.warrant_until)>os.time(),'Active warrant required')
  requireThat(atPlot(src,c.plot,false),'Visit the reported property')
  requireThat(interrupt(c),'No present operator with unfinished illegal production. No offline search performed.')
 else error('Invalid case action',0)end
end
local warned={}
function M.npcTick(now)
 if A.police()>0 or not next(exports.frontier_core:GetPlayers()) then warned={};return end
 -- Only issued, unexpired warrants; bounded scan at a slow cadence. No
 -- omniscient detection, passive tax or offline property damage.
 local cases=Q("SELECT * FROM fo_property_cases WHERE state='open' AND warrant_until>? ORDER BY updated LIMIT 12",{now})
 local present={}
 for _,c in ipairs(cases)do
  for _,w in ipairs(pendingAt(c.plot))do
   local src=A.online(w.actor)
   if R.npcSearch(true,src~=nil,src and A.capable(src) and property(src,w.plot,w.fixture)~=nil or false,0,true) then
    present[c.plot]=true
    if not warned[c.plot] then warned[c.plot]=now+K.npcWarningSeconds;A.tell(src,'NPC law: active warrant. A search will interrupt this workshop in 30 seconds if you remain.')
    elseif now>=warned[c.plot] then interrupt(c,true);warned[c.plot]=nil end
    break
   end
  end
 end
 for plot in pairs(warned)do if not present[plot] then warned[plot]=nil end end
end
function M.setHQ(src)
 local m=requireThat(A.membership(A.cid(src)),'Join a gang first')
 requireThat(m.kind=='player' and tonumber(m.rank_no)==4,'Only gang leaders can register headquarters')
 local p=requireThat(atPlot(src,nil,true),'Stand at your own property camp')
 requireThat(not V('SELECT gang_id FROM fo_gang_hq WHERE plot=? AND gang_id<>?',{p.id,m.gang_id}),'Property already registered')
 U('INSERT INTO fo_gang_hq(gang_id,plot,registered_by) VALUES(?,?,?) ON DUPLICATE KEY UPDATE plot=VALUES(plot),registered_by=VALUES(registered_by)',{m.gang_id,p.id,A.cid(src)})
 A.tell(src,'Gang headquarters registered.')
end
function M.hq(src,m)
 if not m then return end
 local h=S('SELECT * FROM fo_gang_hq WHERE gang_id=?',{m.gang_id})
 if not h or GetResourceState('frontier_property')~='started' then return end
 local p=exports.frontier_property:GetProperty(h.plot)
 if not p or not exports.frontier_property:CanAccessProperty(h.registered_by,h.plot,'work') then return end
 return {name=p.name,id=p.id,x=p.x,y=p.y,z=p.z}
end

local nextSlow=0
function M.slowTick(now)if now>=nextSlow then nextSlow=now+15;M.npcTick(now)end end

function M.atHQ(src,m)
 local p=M.hq(src,m)
 return p and A.near(src,p,C.reach) and exports.frontier_property:CanAccessProperty(A.cid(src),p.id,'storage')==true or false
end
