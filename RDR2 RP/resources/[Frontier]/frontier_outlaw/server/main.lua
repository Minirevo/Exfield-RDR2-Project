local C,R,W,H=OutlawConfig,OutlawRules,OutlawWorld,Underworld
local E='frontier_outlaw:'
local core,eco,inv,skills=exports.frontier_core,exports.frontier_economy,exports.frontier_inventory,exports.frontier_skills
local Q,S,U,V=MySQL.query.await,MySQL.single.await,MySQL.update.await,MySQL.scalar.await
local ready,busy=false,false
local views,last={},{}
local raids={} -- in-memory live sessions; financial orders remain durable
local threats,threatLast={},{}
local I=C.intimidation
-- Shared shop fear progression, consumed by the server-owned event registry.
exports('EventFearStep',function(fear,aim,shot)
 if GetInvokingResource()~='frontier_events' or type(fear)~='number' then return nil end
 return R.fearStep(math.max(0,math.min(100,fear)),aim==true,shot==true,I)
end)
local threatSignature=''
local function publishThreats()
 local public={}
 for _,v in pairs(threats)do
  local stage=R.fearStage(v.fear,v.threshold)
  if stage=='frightened' or stage=='complying' then public[v.town]=true end
 end
 local ids={};for id in pairs(public)do ids[#ids+1]=id end;table.sort(ids)
 local sig=table.concat(ids,':')
 if sig~=threatSignature then threatSignature=sig;GlobalState.frontierOutlawThreats=public end
end
local function clearThreat(src)
 local v=threats[src];if not v then return end
 threats[src]=nil;publishThreats()
 TriggerClientEvent(E..'fear',src,{town=v.town,fear=0,stage='calm',threshold=v.threshold})
end
local function armed(src)
 local ok,yes=pcall(function()return inv:HasIntimidationWeapon(src)end)
 return ok and yes==true
end
local function eventRaid(site)
 local active=GlobalState.frontierEventShopRaids or {}
 return GetResourceState('frontier_events')=='started' and active[site]==true
end
exports('CanStartEventRobbery',function(site)
 if GetInvokingResource()~='frontier_events' or not ready then return false end
 local t=C.targets[site];if not t or not t.robbery or t.kind=='bank' or raids[t.town] or H.busy(t.town) or eventRaid(site) then return false end
 local cash=S('SELECT reserve,next_robbery FROM fo_shop_cash WHERE site=?',{site})
 return cash~=nil and tonumber(cash.next_robbery)<=os.time() and R.shopReward(t.cash,tonumber(cash.reserve),false)~=nil
end)
local function eventReserved(site)
 local active=GlobalState.frontierEventShopReservations or {}
 return GetResourceState('frontier_events')=='started' and active[site]==true
end
exports('EventRobberyLoot',function(id,site)
 if GetInvokingResource()~='frontier_events' or not ready or type(id)~='string' or #id~=32 or type(site)~='string' or not C.targets[site] or not C.targets[site].robbery or C.targets[site].kind=='bank' then return false,'invalid_event' end
 local event=S("SELECT template,state FROM frontier_world_events WHERE id=?",{id})
 if not event or event.template~='robbery_report' or event.state~='open' then return false,'invalid_event' end
 local old=S('SELECT amount,applied FROM fo_event_robberies WHERE event_id=?',{id})
 if old and tonumber(old.applied)==1 then return true,tonumber(old.amount)end
 local t=C.targets[site];local cash=S('SELECT reserve,next_robbery FROM fo_shop_cash WHERE site=?',{site})
 if not cash or raids[t.town] or H.busy(t.town) or tonumber(cash.next_robbery)>os.time() then return false,'shop unavailable' end
 local amount=R.shopReward(t.cash,tonumber(cash.reserve),false)
 if not amount then return false,'depleted' end
 local now=os.time()
 W.tx({
  W.sql('INSERT IGNORE INTO fo_event_robberies(event_id,site,amount) VALUES(?,?,?)',{id,site,amount}),
  W.sql([[UPDATE fo_shop_cash c JOIN fo_event_robberies r ON r.site=c.site SET c.reserve=c.reserve-r.amount,c.next_robbery=?,r.applied=1
   WHERE r.event_id=? AND r.site=? AND r.applied=0 AND c.reserve>=r.amount AND c.next_robbery<=?]],{now+C.robberyCooldown,id,site,now})
 })
 local row=S('SELECT amount,applied FROM fo_event_robberies WHERE event_id=?',{id})
 return row and tonumber(row.applied)==1 or false,row and tonumber(row.amount) or 'unconfirmed'
end)
exports('EventGangOutcome',function(id)
 if GetInvokingResource()~='frontier_events' or not ready or type(id)~='string' or #id~=32 then return false,'invalid_event' end
 local e=S("SELECT actor,town,template,state FROM frontier_world_events WHERE id=?",{id})
 if not e or e.state~='paying' or not ({contraband=true,rival_contact=true,stolen_cargo=true})[e.template] then return false,'invalid_event' end
 local town=e.town;local gain=e.template=='contraband' and 3 or e.template=='rival_contact' and 5 or 7
 W.tx({
  W.sql([[INSERT IGNORE INTO fo_event_outcomes(event_id,gang_id,town,gain) SELECT ?,gang_id,?,? FROM fo_members WHERE character_id=?]],{id,town,gain,e.actor}),
  W.sql([[UPDATE fo_gangs g JOIN fo_event_outcomes o ON o.gang_id=g.id SET g.fame=LEAST(10000,g.fame+o.gain) WHERE o.event_id=? AND o.applied=0]],{id}),
  W.sql([[INSERT INTO fo_influence(town,gang_id,points) SELECT town,gang_id,gain FROM fo_event_outcomes WHERE event_id=? AND applied=0 ON DUPLICATE KEY UPDATE points=LEAST(100,points+VALUES(points))]],{id}),
  W.sql([[UPDATE fo_towns t JOIN fo_event_outcomes o ON o.town=t.id SET t.heat=LEAST(100,t.heat+o.gain) WHERE o.event_id=? AND o.applied=0]],{id}),
  W.sql([[INSERT INTO fo_history(gang_id,town,npc_id,kind,detail,created) SELECT gang_id,town,'','world_event',?,? FROM fo_event_outcomes WHERE event_id=? AND applied=0]],{'Completed '..e.template,os.time(),id}),
  W.sql('UPDATE fo_event_outcomes SET applied=1 WHERE event_id=?',{id})
 })
 -- A former member has no gang to credit; the completed personal reward is not held.
 return true
end)
local function publishRaids()
 local public={};for _,a in pairs(raids)do public[a.site]=true end
 GlobalState.frontierOutlawRaids=H.public(public)
end
local function endRaid(town,id,success)
 local a=raids[town];if not a or a.id~=id then return end
 raids[town]=nil;publishRaids()
 TriggerClientEvent(E..'raidEnd',a.src,id,success==true)
end
exports('IsStoreUnderRaid',function(site)
 local t=C.targets[site];local a=t and raids[t.town];return eventRaid(site) or (GlobalState.frontierOutlawRaids or {})[site]==true or a~=nil and a.site==site
end)
exports('IsNpcThreatened',function(site)
 for _,v in pairs(threats)do if v.town==site and (R.fearStage(v.fear,v.threshold)=='frightened' or R.fearStage(v.fear,v.threshold)=='complying') then return true end end
 return false
end)
local function check(x,msg)if not x then error(msg or 'Denied',0)end;return x end
local function tell(src,msg)if src and src>0 then TriggerClientEvent(E..'notice',src,tostring(msg))else print('[frontier_outlaw] '..tostring(msg))end end
local function cid(src)return core:GetPlayerCharacterId(src)end
local function name(src)local p=core:GetPlayer(src);return p and p.name or 'Unknown'end
local function online(who)for _,p in pairs(core:GetPlayers())do if p.frontierCharacterId==who then return p.source end end end
local function position(src)
 local ped=GetPlayerPed(src);if ped==0 or GetPlayerRoutingBucket(src)~=0 then return end
 return GetEntityCoords(ped)
end
local function near(src,p,r)
 local v=position(src);return v and p and (v.x-p.x)^2+(v.y-p.y)^2+(v.z-p.z)^2<=(r or C.reach)^2
end
local function contact(src)
 local p=position(src)
 if not p then return end
 for id,t in pairs(C.towns)do
  if near(src,t.contact) then return id end
  local c=C.underworld.camps[id]
  if c and (p.x-c.x)^2+(p.y-c.y)^2<=C.reach^2 and math.abs(p.z-c.z)<=C.campGroundTolerance then return id end
 end
end
local function nearbyTarget(src,id)
 local t=C.targets[id]
 return t and GetResourceState(t.resource)=='started' and near(src,t,t.reach)
end
local function shop(src)
 for id,t in pairs(C.targets)do if t.robbery and nearbyTarget(src,id) then return id end end
end
local function atRaid(src,town)
 local a=raids[town];return a and nearbyTarget(src,a.site)
end
local function police()
 if GetResourceState('frontier_sheriff')~='started' then return 0 end
 local ok,n=pcall(function()return exports.frontier_sheriff:OnDutyCount()end);return ok and tonumber(n) or 0
end
local function capable(src)
 if not cid(src) or not position(src) then return false end
 if GetResourceState('frontier_sheriff')=='started' then
  local ok,blocked=pcall(function()return exports.frontier_sheriff:IsOnDuty(src) or exports.frontier_sheriff:IsRestrained(src) or exports.frontier_sheriff:IsLoadoutTransition(src)end)
  if not ok or blocked then return false end
 end
 if GetResourceState('frontier_medical')=='started' then
  local ok,can=pcall(function()return exports.frontier_medical:CanAct(src)end);if not ok or can~=true then return false end
 end
 if GetResourceState('frontier_bank')=='started' then
  -- Bank employees cannot act as bankers while using a criminal contact if the export exists.
  local ok,on=pcall(function()return exports.frontier_bank:IsOnDuty(src)end);if ok and on then return false end
 end
 return true
end
local function run(src,fn)
 if not ready then return tell(src,'Underworld registry is starting')end
 if busy then return tell(src,'Registry busy; try again shortly')end
 if src and src>0 then local n=GetGameTimer();if last[src] and n-last[src]<180 then return end;last[src]=n end
 busy=true;local ok,e=pcall(fn);busy=false
 if not ok then tell(src,e);print('[frontier_outlaw] '..tostring(e))end
end
local function gang(id)return type(id)=='string' and S('SELECT * FROM fo_gangs WHERE id=?',{id})end
local function membership(who)return S('SELECT m.*,g.name AS gang_name,g.kind,g.fame,g.treasury,g.home,g.specialty FROM fo_members m JOIN fo_gangs g ON g.id=m.gang_id WHERE m.character_id=?',{who})end
exports('CanTakeWorldEvent',function(src)return capable(src) and not H.isCrew(src) end)
local function rank(who,min)
 local m=check(membership(who),'Join or form a gang first');check(tonumber(m.rank_no)>=min,'Insufficient gang rank');return m
end
local function active(who)return S('SELECT * FROM fo_orders WHERE active_actor=?',{who})end
local function wallet(src)
 local ok,a=eco:GetCharacterAccounts(src);check(ok and a.characterId==cid(src),'Cash account unavailable');return a.cash.id
end
local function order(src,town,kind,changes,delta,opts,extra)
 local who=check(cid(src),'Character unavailable');check(not active(who) and not H.isCrew(src),'Finish or collect your existing operation first')
 opts=opts or {};local m=membership(who);local g=m and m.gang_id or ''
 local id=opts.id or W.uid();local now=os.time();local state=opts.wait and 'waiting' or delta<0 and 'debit' or #changes>0 and 'items' or delta>0 and 'credit' or 'finalize'
 local rows=extra or {}
 rows[#rows+1]=W.sql([[INSERT INTO fo_orders(id,actor,active_actor,gang_id,town,kind,state,changes,cash_account,cash_delta,item,quantity,fame,skill,xp,available_at,created,target)
 VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)]],{id,who,who,g,town,kind,state,json.encode(changes),wallet(src),delta,opts.item or '',opts.quantity or 0,opts.fame or 0,opts.skill or '',opts.xp or 0,now+(opts.wait or 0),now,opts.target or ''})
 W.tx(rows);return id
end
local function money(j)
 local opts={key='outlaw:'..j.id,reason='Underworld '..j.kind,reference=j.id}
 local n=tonumber(j.cash_delta)
 if n<0 then return eco:DebitAccount(tonumber(j.cash_account),-n,opts)end
 return eco:CreditAccount(tonumber(j.cash_account),n,opts)
end
local function quest(actor,key)
 if GetResourceState('frontier_character')=='started' then pcall(function()exports.frontier_character:QuestProgress(actor,key)end)end
end
local function finish(j,success,reason)
 local rows={W.sql("UPDATE fo_orders SET state=?,active_actor=NULL WHERE id=? AND active_actor IS NOT NULL",{success and 'done' or 'failed',j.id})}
 if not success then
  if j.kind=='buy' then rows[#rows+1]=W.sql('UPDATE fo_market SET stock=LEAST(?,stock+?) WHERE town=? AND item=?',{C.goods[j.item].max,j.quantity,j.town,j.item})
  elseif j.kind=='sell' then rows[#rows+1]=W.sql('UPDATE fo_market SET demand=LEAST(?,demand+?) WHERE town=? AND item=?',{C.goods[j.item].max,j.quantity,j.town,j.item})
  elseif j.kind=='contract' then rows[#rows+1]=W.sql("UPDATE fo_contracts SET state=IF(expires>?,'accepted','expired') WHERE id=? AND state='settling'",{os.time(),j.target})
  elseif j.kind=='withdraw' then rows[#rows+1]=W.sql('UPDATE fo_gangs SET treasury=LEAST(?,treasury+?) WHERE id=?',{C.maxTreasury,tonumber(j.cash_delta),j.gang_id})end
 elseif j.kind=='create' then
  local info=json.decode(j.changes)
  rows[#rows+1]=W.sql("INSERT INTO fo_gangs(id,name,kind,specialty,leader,home,created) VALUES(?,?,'player',?,?,?,?)",{j.target,info[1].name,info[1].specialty,j.actor,j.town,os.time()})
  rows[#rows+1]=W.sql('INSERT INTO fo_members(character_id,gang_id,name,rank_no,joined) VALUES(?,?,?,?,?)',{j.actor,j.target,info[1].leader,4,os.time()})
 elseif j.kind=='depositGang' then
  rows[#rows+1]=W.sql('UPDATE fo_gangs SET treasury=LEAST(?,treasury+?) WHERE id=?',{C.maxTreasury,-tonumber(j.cash_delta),j.gang_id})
 elseif j.kind=='bounty' then
  rows[#rows+1]=W.sql("UPDATE fo_bounties SET state='claimed' WHERE id=? AND state='settling'",{j.target})
 elseif j.kind=='sell' then
  rows[#rows+1]=W.sql('UPDATE fo_market SET stock=LEAST(?,stock+?) WHERE town=? AND item=?',{C.goods[j.item].max,j.quantity,j.town,j.item})
 elseif j.kind=='contract' then
  rows[#rows+1]=W.sql("UPDATE fo_contracts SET state='done' WHERE id=? AND state='settling'",{j.target})
 end
 if success and j.gang_id~='' and tonumber(j.fame)>0 then
  rows[#rows+1]=W.sql('UPDATE fo_gangs SET fame=LEAST(10000,fame+?) WHERE id=?',{j.fame,j.gang_id})
  W.influence(rows,j.town,j.gang_id,math.max(1,math.floor(tonumber(j.fame)/2)))
  local rival=S('SELECT gang_id FROM fo_influence WHERE town=? AND gang_id<>? AND points>0 ORDER BY points DESC LIMIT 1',{j.town,j.gang_id})
  if rival then W.influence(rows,j.town,rival.gang_id,-1);W.feud(rows,j.gang_id,rival.gang_id,2)end
  W.log(rows,j.gang_id,j.town,nil,j.kind,'Operation completed: '..j.kind)
 end
 if success and j.skill~='' and tonumber(j.xp)>0 then
  local ok=skills:GrantXP(j.actor,j.skill,tonumber(j.xp),j.id)
  if not ok then return false,'Skill journal pending' end
 end
 W.tx(rows)
 if success then
  if j.kind=='buy' or j.kind=='sell' then quest(j.actor,'outlaw_trade')
  elseif j.kind=='heist' then quest(j.actor,'outlaw_raid')
  elseif j.kind=='craft' then quest(j.actor,'outlaw_workshop_collect') end
 end
 if j.kind=='robbery' then endRaid(j.town,j.id,success)end
 local src=online(j.actor);if src then
  if j.kind=='robbery' then tell(src,success and ('Robbery complete. Received $%.2f.'):format(tonumber(j.cash_delta)/100) or ('Robbery interrupted: '..tostring(reason)))
  else tell(src,success and 'Operation completed.' or ('Operation failed: '..tostring(reason)))end
 end
 return true
end
local function advance(j,src)
 if j.state=='waiting' then
  if j.kind=='heist' then return false,'Complete the world operation first' end
  if j.kind=='craft' and (not src or not H.collectAt(src,j)) then return false,'Collect at the original workstation or contact' end
  if os.time()<tonumber(j.available_at) then return false,'Operation still in progress' end
  if j.kind=='robbery' then
   if not src or not capable(src) or not atRaid(src,j.town) then return false,'Return to the location to finish' end
   if j.target=='major' and police()<C.majorPolice then return finish(j,false,'No active law enforcement')end
   if os.time()>tonumber(j.available_at)+90 then return finish(j,false,'Robbery window expired')end
  end
  local changes=json.decode(j.changes)
  local nextState=tonumber(j.cash_delta)<0 and 'debit' or #changes>0 and 'items' or tonumber(j.cash_delta)>0 and 'credit' or 'finalize'
  U('UPDATE fo_orders SET state=? WHERE id=? AND state=?',{nextState,j.id,j.state});j.state=nextState
 end
 if j.state=='debit' or j.state=='credit' then
  local ok,r=money(j)
  if not ok then
   if j.state=='debit' and (r=='insufficient_funds' or r=='insufficient_balance') then return finish(j,false,r)end
   return false,'Payment pending'
  end
  local changes=json.decode(j.changes)
  local nextState=j.state=='debit' and j.kind~='create' and #changes>0 and 'items' or 'finalize'
  U('UPDATE fo_orders SET state=?,receipt=? WHERE id=?',{nextState,r.operationId,j.id});j.state=nextState
 end
 if j.state=='items' then
  if not src or not capable(src) or (j.kind=='craft' and not H.collectAt(src,j) or j.kind~='craft' and contact(src)~=j.town) then return false,'Collect at the original workstation or contact' end
  local ok,why=inv:OutlawInventory(src,j.id)
  if not ok then
   if tonumber(j.cash_delta)>=0 and why=='quantity' then return finish(j,false,'Required goods missing')end
   return false,why
  end
  local nextState=tonumber(j.cash_delta)>0 and 'credit' or 'finalize'
  U('UPDATE fo_orders SET state=? WHERE id=?',{nextState,j.id});j.state=nextState
  if nextState=='credit' then return advance(j,src)end
 end
 if j.state=='finalize' then return finish(j,true)end
 return false,'Operation pending'
end
local function collect(src)
 local j=check(active(cid(src)),'No outstanding operation')
 check(j.kind~='robbery' and j.kind~='heist','Raids finish only in the world')
 local ok,why=advance(j,src);if not ok then tell(src,why)end
end
local function view(src)
 local who=check(cid(src),'Character unavailable');local town=contact(src);local raid=shop(src);local m=membership(who)
 if town then quest(who,'outlaw_contact')end
 local ticket=W.uid();views[src]={ticket=ticket,actor=who}
 local gangs=Q('SELECT * FROM fo_gangs ORDER BY fame DESC,name')
 local influence=Q('SELECT * FROM fo_influence ORDER BY town,points DESC')
 local towns=Q('SELECT * FROM fo_towns ORDER BY id')
 local rel=Q('SELECT * FROM fo_relations ORDER BY feud DESC')
 local nem=Q('SELECT * FROM fo_nemeses ORDER BY gang_id,rank_no DESC,leadership DESC')
 local data={ticket=ticket,town=town or false,raid=raid or false,now=os.time(),towns=towns,townConfig=C.towns,gangs=gangs,influence=influence,relations=rel,nemeses=nem,member=m or false,fee=C.gangFee,ranks=C.ranks,police=police(),majorPolice=C.majorPolice,goods=C.goods,recipes=C.recipes,order=active(who) or false}
 if raid then
  local t=C.targets[raid];local cash=S('SELECT reserve,next_robbery FROM fo_shop_cash WHERE site=?',{raid})
  if cash then data.raidCash={name=t.name,reserve=cash.reserve,next_robbery=cash.next_robbery,minorMin=t.cash.minorMin,minorMax=t.cash.minorMax,majorMin=t.cash.majorMin,majorMax=t.cash.majorMax}end
 end
 -- Never reveal player identities or personal crime history to the general public.
 for _,g in ipairs(gangs)do if not m or g.id~=m.gang_id then g.leader=nil;g.treasury=nil end end
 data.history=Q("SELECT CASE WHEN LEFT(gang_id,2)='f_' THEN '' ELSE gang_id END AS gang_id,town,npc_id,kind,detail,created FROM fo_history ORDER BY id DESC LIMIT 80")
 data.contracts=Q("SELECT id,gang_id,origin,destination,item,quantity,reward,state,expires,IF(actor=?,'self','') AS assigned FROM fo_contracts WHERE state='open' OR (actor=? AND state IN ('accepted','settling')) ORDER BY created DESC LIMIT 30",{who,who})
 data.invite=S('SELECT i.*,g.name FROM fo_invites i JOIN fo_gangs g ON g.id=i.gang_id WHERE i.character_id=? AND i.expires>?',{who,os.time()}) or false
 data.bounties=Q("SELECT * FROM fo_bounties WHERE state='open' ORDER BY created DESC LIMIT 30")
 data.rail={};for id,t in pairs(C.underworld.rail)do
  local q={};for k,v in pairs(t)do q[k]=v end;q.id=id;q.near=near(src,t,t.reach) and true or false
  data.rail[id]=q
 end;data.camps=C.underworld.camps;data.workshop=H.workshop(src) or false;data.hq=H.hq(src,m) or false;data.hqAccess=m and H.atHQ(src,m) or false;data.lawInvestigator=H.isSheriff(src);data.observation=not data.lawInvestigator and H.observation(src) or false
 if data.workshop then quest(who,'outlaw_workshop_visit')end
 if data.workshop and not town then local ok,n=inv:GetItemCount(src,'outlaw_material');data.counts={outlaw_material=ok and n or 0}end
 if town then
  data.market=Q('SELECT * FROM fo_market WHERE town=? ORDER BY item',{town})
  for _,x in ipairs(data.market)do x.buy,x.sell=R.price(C.goods[x.item].price,tonumber(x.stock),tonumber(x.demand),C.goods[x.item].max)end
  data.counts={};local ok,box=inv:GetInventory(src);if ok then for _,v in pairs(box.slots or {})do if C.goods[v.item] then data.counts[v.item]=(data.counts[v.item] or 0)+v.quantity end end end
  data.nearby={}
  for _,p in pairs(core:GetPlayers())do if p.source~=src and near(p.source,position(src),4) then data.nearby[#data.nearby+1]={source=p.source,name=p.name}end end
 end
 if m then
  data.members=Q('SELECT character_id,name,rank_no FROM fo_members WHERE gang_id=? ORDER BY rank_no DESC,name',{m.gang_id})
  data.challenges=Q("SELECT * FROM fo_challenges WHERE (challenger=? OR rival=?) AND state='pending' ORDER BY created DESC LIMIT 20",{m.gang_id,m.gang_id})
 end
 TriggerClientEvent(E..'view',src,data)
end
local function at(src)return check(contact(src),'Visit an underworld contact')end
local function item(id)return check(type(id)=='string' and C.goods[id],'Invalid commodity')end
local function market(src,req,town,buy)
 local d=item(req.item);local n=check(R.int(req.quantity,1,20) and req.quantity,'Invalid quantity')
 local x=check(S('SELECT * FROM fo_market WHERE town=? AND item=?',{town,req.item}),'Market unavailable')
 local b,s=R.price(d.price,tonumber(x.stock),tonumber(x.demand),d.max)
 check(buy and tonumber(x.stock)>=n or not buy and tonumber(x.demand)>=n,'Not enough supply or demand')
 if not buy then local ok,count=inv:GetItemCount(src,req.item);check(ok and count>=n,'Required goods missing')end
 local rows={W.sql(buy and 'UPDATE fo_market SET stock=stock-? WHERE town=? AND item=?' or 'UPDATE fo_market SET demand=demand-? WHERE town=? AND item=?',{n,town,req.item})}
 order(src,town,buy and 'buy' or 'sell',{{item=req.item,count=buy and n or -n}},buy and -n*b or n*s,{item=req.item,quantity=n},rows)
 collect(src)
end
local function createGang(src,req,town)
 check(not membership(cid(src)) and not active(cid(src)),'Already in a gang or active operation')
 check(R.text(req.name,3,48),'Invalid gang name')
 check(({theft=true,arms=true,smuggling=true,forgery=true,bootlegging=true})[req.specialty],'Choose a specialty')
 check(tonumber(V("SELECT COUNT(*) FROM fo_gangs WHERE kind='player'"))<C.maxGangs,'Gang registry is full')
 check(not V('SELECT id FROM fo_gangs WHERE name=?',{req.name}),'Name already taken')
 check(not V("SELECT id FROM fo_orders WHERE kind='create' AND active_actor IS NOT NULL LIMIT 1"),'Another gang registration is pending')
 order(src,town,'create',{{name=req.name,specialty=req.specialty,leader=name(src)}},-C.gangFee,{target=W.uid()});collect(src)
end
local function robbery(src,req)
 check(not H.isCrew(src),'Finish your current operation first')
 local site=req.town;local target=check(C.targets[site],'Invalid shop')
 check(target.robbery,'Robbery unavailable')
 check(nearbyTarget(src,site),'Move to the selected counter')
 local town=target.town
 check(not raids[town] and not H.busy(town) and not eventRaid(site) and not eventReserved(site),'A robbery is already underway in this region')
 local t=check(S('SELECT * FROM fo_shop_cash WHERE site=?',{site}),'Shop unavailable')
 local threat=threats[src]
 check(threat and threat.actor==cid(src) and threat.town==site and R.canDemand(threat.fear,threat.threshold,GetGameTimer()-threat.seen,I.expiryMs,armed(src)),'The shopkeeper is not intimidated yet.')
 local now=os.time();local status,seconds=R.raidStatus(tonumber(t.reserve),tonumber(t.next_robbery),now)
 check(status~='cooldown',('Store recovering after player raid. Try again in %d min %02d sec.'):format(math.floor(seconds/60),seconds%60))
 check(status~='depleted','Shop cash depleted. Restocks every 15 minutes.')
 if target.kind=='bank' then H.start(src,site,req.major==true);clearThreat(src);return end
 local major=req.major==true
 check(R.policeAllowed(major,police(),C.majorPolice),'A real sheriff must be on duty for major raids')
 local m=membership(cid(src));check(not major or m and tonumber(m.fame)>=100,'Major raids require an established gang')
 local amount=check(R.shopReward(target.cash,tonumber(t.reserve),major),'Not enough cash for this raid. Restocks every 15 minutes.')
 local rows={W.sql('UPDATE fo_shop_cash SET reserve=reserve-?,next_robbery=? WHERE site=?',{amount,now+C.robberyCooldown,site}),W.sql('UPDATE fo_towns SET last_robber=?,heat=LEAST(100,heat+?) WHERE id=?',{m and m.gang_id or '',major and 18 or 7,town})}
 local duration=major and C.majorRobberySeconds or C.robberySeconds
 local crimeId=W.uid()
 -- The shopkeeper directly witnesses a validated robbery. Persist the report in the raid transaction.
 local p=position(src)
 rows[#rows+1]=W.sql("INSERT INTO fs_crime_inbox(id,suspect_id,offence,department,model,description,x,y,z,created) VALUES(?,?,?,?,?,?,?,?,?,?)",{crimeId,cid(src),target.kind=='bank' and 'bank_robbery' or major and 'major_robbery' or 'store_robbery',town=='vanhorn' and 'annesburg' or town,GetEntityModel(GetPlayerPed(src)),('Shopkeeper report at '..target.name..'; identity unconfirmed.'):sub(1,255),p.x,p.y,p.z,now})
 local id=order(src,town,'robbery',{},amount,{id=crimeId,wait=duration,target=major and 'major' or 'minor',fame=major and 14 or 5,skill='thievery',xp=major and 20 or 8},rows)
 raids[town]={id=id,src=src,actor=cid(src),site=site,major=major,ends=os.time()+duration}
 publishRaids()
 clearThreat(src)
 TriggerClientEvent(E..'raidStart',src,{id=id,town=town,name=target.name,duration=duration,major=major})
 -- Sheriff drains the durable witness inbox; do not generate a second dispatch.
 tell(src,'The shopkeeper is handing over the money. Stay nearby.')
end
local function resolveChallenge(src,m,rival,town,id)
 local relation=W.relation(m.gang_id,rival.id);check(tonumber(relation.feud)>=90,'Feud is not high enough')
 local npc=S("SELECT * FROM fo_nemeses WHERE gang_id=? AND state='active' ORDER BY rank_no DESC,leadership DESC LIMIT 1",{rival.id})
 local ours=gang(m.gang_id)
 local left=R.challengePower(tonumber(ours.fame),W.points(town,ours.id),50)
 local right=R.challengePower(tonumber(rival.fame),W.points(town,rival.id),npc and tonumber(npc.combat) or 50)
 local win=math.random(100)<=R.clamp(math.floor(100*left/math.max(1,left+right)),25,75)
 local winner,loser=win and ours or rival,win and rival or ours
 local rows={};W.influence(rows,town,winner.id,12);W.influence(rows,town,loser.id,-12)
 local a,b=R.feud(ours.id,rival.id)
 rows[#rows+1]=W.sql('UPDATE fo_relations SET feud=45,pact_until=?,updated=? WHERE gang_a=? AND gang_b=?',{os.time()+C.protectionSeconds,os.time(),a,b})
 if id then rows[#rows+1]=W.sql("UPDATE fo_challenges SET state='resolved' WHERE id=?",{id})end
 W.log(rows,winner.id,town,npc and npc.id,'challenge',winner.name..' prevailed in an abstract leadership contest against '..loser.name..'.')
 if npc then
  rows[#rows+1]=W.sql('UPDATE fo_nemeses SET grudge=LEAST(100,grudge+15),rival=?,encounters=encounters+1 WHERE id=?',{ours.id,npc.id})
  if win and math.random(100)<=30 then
   local replacement=S("SELECT * FROM fo_nemeses WHERE gang_id=? AND state='active' AND id<>? ORDER BY rank_no DESC,leadership DESC LIMIT 1",{rival.id,npc.id})
   if replacement then
    rows[#rows+1]=W.sql("UPDATE fo_nemeses SET state='retired' WHERE id=?",{npc.id})
    rows[#rows+1]=W.sql('UPDATE fo_nemeses SET rank_no=4 WHERE id=?',{replacement.id})
    W.npc(rows,rival.id,2);W.log(rows,rival.id,town,replacement.id,'succession',replacement.name..' succeeded '..npc.name..'.')
   end
  end
 end
 W.tx(rows);tell(src,winner.name..' prevailed. A temporary ceasefire is in effect.')
end
exports('CanAccessHideout',function(src,id)
 if not ready or type(id)~='string' or not id:match('^gang_[a-f0-9]+$') or #id~=37 then return false end
 local who=cid(src);local m=who and membership(who);return m and m.kind=='player' and tonumber(m.rank_no)>=2 and m.gang_id==id:sub(6) and ((C.towns[m.home] and contact(src)==m.home) or H.atHQ(src,m)) and capable(src) or false
end)
RegisterNetEvent(E..'open',function()local src=source;run(src,function()view(src)end)end)
RegisterNetEvent(E..'close',function(ticket)local v=views[source];if v and v.ticket==ticket then views[source]=nil end end)
RegisterNetEvent(E..'action',function(ticket,req)
 local src=source;run(src,function()
  local v=views[src];check(v and v.ticket==ticket and v.actor==cid(src) and type(req)=='table','Session expired')
  local op=req.op
  if op=='refresh' then return view(src)end
  if op=='witness' then H.caseAction(src,req);return view(src)end
  if op=='inspect' or op=='warrant' or op=='search' then error('Open Sheriff > Property investigations while on duty.',0)end
  check(capable(src),'Not available while in service or incapacitated')
  local who=v.actor
  if op=='freightRaid' then
   check(C.underworld.rail[req.id] and type(req.major)=='boolean','Invalid freight raid')
   H.start(src,req.id,req.major);views[src]=nil;return
  elseif op=='collect' then collect(src)
  elseif op=='craft' then H.work(src,req)
  elseif op=='setHQ' then H.setHQ(src)
  elseif op=='hideout' then
   local m=rank(who,2);check(m.kind=='player' and (contact(src)==m.home or H.atHQ(src,m)),'Visit the gang home contact or authorized headquarters')
   local storage='gang_'..m.gang_id
   local ok,why=inv:CreateStorage({id=storage,name=m.gang_name..' hideout',slots=80,grams=150000,ace=''});check(ok,why)
   views[src]=nil;TriggerClientEvent(E..'close',src);Wait(150)
   check(cid(src)==who and (contact(src)==m.home or H.atHQ(src,m)),'Position changed');local opened,err=inv:OpenStorage(src,storage);check(opened,err);return

  elseif op=='robbery' then error('Use the world interaction at the store counter.',0)
  else
   local town=at(src)
   if op=='buy' or op=='sell' then market(src,req,town,op=='buy')
   elseif op=='create' then createGang(src,req,town)
   elseif op=='join' then
    check(not membership(who) and not active(who),'Already in a gang or active operation')
    local g=check(gang(req.id),'Gang unavailable')
    check(g.kind=='npc','Player gangs require an invitation')
    check(tonumber(V('SELECT COUNT(*) FROM fo_members WHERE gang_id=?',{g.id}))<C.maxMembers,'Gang is full')
    U('INSERT INTO fo_members(character_id,gang_id,name,rank_no,joined) VALUES(?,?,?,1,?)',{who,g.id,name(src),os.time()});tell(src,'Joined '..g.name..' as an associate.')
   elseif op=='invite' then
    local m=rank(who,3);check(m.kind=='player','NPC personnel are managed by their leaders')
    local target=check(R.int(req.target,1,2147483647) and req.target,'Invalid player');local id=check(cid(target),'Character unavailable')
    check(id~=who and near(target,position(src),4) and not membership(id),'Approach an unaffiliated player')
    U('INSERT INTO fo_invites(character_id,gang_id,inviter,expires) VALUES(?,?,?,?) ON DUPLICATE KEY UPDATE gang_id=VALUES(gang_id),inviter=VALUES(inviter),expires=VALUES(expires)',{id,m.gang_id,who,os.time()+300});tell(target,'Gang invitation received.')
   elseif op=='acceptInvite' then
    check(not membership(who) and not active(who),'Already affiliated')
    local i=check(S('SELECT * FROM fo_invites WHERE character_id=? AND expires>?',{who,os.time()}),'Invitation expired')
    check(tonumber(V('SELECT COUNT(*) FROM fo_members WHERE gang_id=?',{i.gang_id}))<C.maxMembers,'Gang is full')
    W.tx({W.sql('INSERT INTO fo_members(character_id,gang_id,name,rank_no,joined) VALUES(?,?,?,2,?)',{who,i.gang_id,name(src),os.time()}),W.sql('DELETE FROM fo_invites WHERE character_id=?',{who})})
   elseif op=='rank' or op=='kick' then
    local m=rank(who,4);local target=check(S('SELECT * FROM fo_members WHERE character_id=? AND gang_id=?',{req.id,m.gang_id}),'Member unavailable')
    check(target.character_id~=who and tonumber(target.rank_no)<4 and not active(target.character_id),'Cannot modify that member')
    if op=='kick' then U('DELETE FROM fo_members WHERE character_id=?',{target.character_id})
    else check(R.int(req.rank,1,3),'Invalid rank');U('UPDATE fo_members SET rank_no=? WHERE character_id=?',{req.rank,target.character_id})end
   elseif op=='transferLeadership' then
    local m=rank(who,4);check(m.kind=='player' and not active(who),'Finish outstanding operations first')
    local t=check(S('SELECT * FROM fo_members WHERE character_id=? AND gang_id=? AND rank_no>=2 AND rank_no<4',{req.id,m.gang_id}),'Choose an established member')
    check(not active(t.character_id),'Member has a pending operation')
    W.tx({W.sql('UPDATE fo_members SET rank_no=3 WHERE character_id=?',{who}),W.sql('UPDATE fo_members SET rank_no=4 WHERE character_id=?',{t.character_id}),W.sql('UPDATE fo_gangs SET leader=? WHERE id=?',{t.character_id,m.gang_id})})
   elseif op=='leave' then
    local m=rank(who,1);check(tonumber(m.rank_no)<4 and not active(who),'Leader cannot abandon a gang; finish operations first')
    U('DELETE FROM fo_members WHERE character_id=?',{who})
   elseif op=='protection' then
    local m=rank(who,4);local t=check(S('SELECT * FROM fo_towns WHERE id=?',{town}),'Town unavailable')
    check(t.protection=='' and R.protection(W.share(town,m.gang_id),tonumber(m.fame),tonumber(t.heat)),'Need 60% influence, 100 fame, low heat and an unclaimed town')
    local rows={W.sql('UPDATE fo_towns SET protection=?,next_protection=? WHERE id=?',{m.gang_id,os.time()+C.protectionSeconds,town})}
    W.log(rows,m.gang_id,town,nil,'protection','Protection arrangement established.');W.tx(rows)
   elseif op=='depositGang' then
    local m=rank(who,2);check(m.kind=='player','Player gang required')
    local n=check(R.int(req.amount,1,10000) and req.amount,'Invalid amount');check(tonumber(m.treasury)+n<=C.maxTreasury,'Treasury capacity exceeded')
    order(src,town,'depositGang',{},-n);collect(src)
   elseif op=='withdraw' then
    local m=rank(who,4);check(m.kind=='player','NPC treasury is not yours')
    local n=check(R.int(req.amount,1,10000) and req.amount,'Invalid amount');check(tonumber(m.treasury)>=n,'Insufficient gang funds')
    order(src,town,'withdraw',{},n,{}, {W.sql('UPDATE fo_gangs SET treasury=treasury-? WHERE id=?',{n,m.gang_id})});collect(src)
   elseif op=='acceptContract' then
    local j=check(S("SELECT * FROM fo_contracts WHERE id=? AND state='open' AND expires>?",{req.id,os.time()}),'Contract unavailable')
    check(j.origin==town,'Visit the issuing contact')
    check(not V("SELECT id FROM fo_contracts WHERE actor=? AND state IN ('accepted','settling') LIMIT 1",{who}),'Finish existing contract first')
    U("UPDATE fo_contracts SET state='accepted',actor=? WHERE id=? AND state='open'",{who,j.id});tell(src,'Contract accepted; deliver the specified goods to '..C.towns[j.destination].name)
   elseif op=='deliverContract' then
    local j=check(S("SELECT * FROM fo_contracts WHERE id=? AND actor=? AND state='accepted' AND expires>?",{req.id,who,os.time()}),'Contract unavailable')
    check(j.destination==town,'Visit the destination contact')
    order(src,town,'contract',{{item=j.item,count=-tonumber(j.quantity)}},tonumber(j.reward),{target=j.id,fame=8,skill='smuggling',xp=15},{W.sql("UPDATE fo_contracts SET state='settling' WHERE id=? AND state='accepted'",{j.id})});collect(src)
   elseif op=='rivalry' or op=='tip' or op=='truce' or op=='bounty' or op=='challenge' then
    local m=rank(who,4);local r=check(gang(req.id),'Rival unavailable');check(r.id~=m.gang_id,'Choose a rival')
    local relation=W.relation(m.gang_id,r.id)
    if op=='rivalry' then
     check(tonumber(relation.pact_until)<=os.time(),'Ceasefire active')
     check(not V("SELECT id FROM fo_history WHERE gang_id=? AND kind='rivalry' AND created>? LIMIT 1",{m.gang_id,os.time()-600}),'Strategic action on cooldown')
     check(tonumber(m.treasury)>=100,'Rival operation costs $1.00')
     local rows={W.sql('UPDATE fo_gangs SET treasury=treasury-100 WHERE id=?',{m.gang_id})};W.feud(rows,m.gang_id,r.id,8);W.influence(rows,town,m.gang_id,3);W.influence(rows,town,r.id,-2);W.log(rows,m.gang_id,town,nil,'rivalry','Pressured rival influence.');W.tx(rows)
    elseif op=='tip' then
     check(tonumber(relation.feud)>=25 and W.points(town,r.id)>0,'No known local rival activity')
     check(not V("SELECT id FROM fo_history WHERE gang_id=? AND kind='tip' AND created>? LIMIT 1",{m.gang_id,os.time()-900}),'Tip on cooldown')
     local rows={};W.log(rows,m.gang_id,town,nil,'tip','Shared a location-only tip about rival activity.');W.tx(rows);W.dispatch(town,'Anonymous tip: possible gang activity in '..C.towns[town].name..'.')
    elseif op=='truce' then
     check(r.kind=='npc','Player truces require bilateral agreement; not yet available')
     check(tonumber(relation.feud)>0 and tonumber(m.treasury)>=200,'Ceasefire costs $2.00')
     local a,b=R.feud(m.gang_id,r.id)
     W.tx({W.sql('UPDATE fo_gangs SET treasury=treasury-200 WHERE id=?',{m.gang_id}),W.sql('UPDATE fo_relations SET feud=GREATEST(0,CAST(feud AS SIGNED)-25),pact_until=?,updated=? WHERE gang_a=? AND gang_b=?',{os.time()+3600,os.time(),a,b})})
    elseif op=='bounty' then
     check(r.kind=='npc' and tonumber(relation.feud)>=50 and m.kind=='player','Bounties target NPC rival organisations only')
     local n=check(R.int(req.amount,100,5000) and req.amount,'Invalid bounty');check(tonumber(m.treasury)>=n,'Insufficient treasury')
     check(not V("SELECT id FROM fo_bounties WHERE issuer=? AND target=? AND state='open'",{m.gang_id,r.id}),'Bounty already posted')
     W.tx({W.sql('UPDATE fo_gangs SET treasury=treasury-? WHERE id=?',{n,m.gang_id}),W.sql('INSERT INTO fo_bounties(id,issuer,target,amount,created) VALUES(?,?,?,?,?)',{W.uid(),m.gang_id,r.id,n,os.time()})})
    else
     check(tonumber(relation.feud)>=90 and tonumber(relation.pact_until)<=os.time(),'Leadership challenge requires 90 feud and no ceasefire')
     if r.kind=='npc' then resolveChallenge(src,m,r,town)
     else check(not V("SELECT id FROM fo_challenges WHERE ((challenger=? AND rival=?) OR (challenger=? AND rival=?)) AND state='pending'",{m.gang_id,r.id,r.id,m.gang_id}),'Challenge already pending')
      U('INSERT INTO fo_challenges(id,challenger,rival,town,expires,created) VALUES(?,?,?,?,?,?)',{W.uid(),m.gang_id,r.id,town,os.time()+3600,os.time()});tell(src,'Challenge sent; rival leader must accept.')
     end
    end
   elseif op=='claimBounty' then
    local m=membership(who);local b=check(S("SELECT * FROM fo_bounties WHERE id=? AND state='open'",{req.id}),'Bounty unavailable')
    check(not active(who) and (not m or m.gang_id~=b.target),'Cannot claim against your own gang')
    check(W.points(town,b.target)>=10,'Visit a territory where the rival operates')
    check(not V("SELECT id FROM fo_history WHERE gang_id=? AND kind='bounty_attempt' AND created>? LIMIT 1",{m and m.gang_id or who,os.time()-900}),'Rival encounter on cooldown')
    local npc=check(S("SELECT * FROM fo_nemeses WHERE gang_id=? AND state='active' ORDER BY rank_no DESC,combat DESC LIMIT 1",{b.target}),'Rival captain unavailable')
    local got,stats=skills:GetSkill(src,'thievery');local win=math.random(100)<=R.clamp(80-tonumber(npc.combat)/2+(got and stats.level/5 or 0),30,80)
    local rows={W.sql('UPDATE fo_nemeses SET grudge=LEAST(100,grudge+8),encounters=encounters+1,rival=? WHERE id=?',{m and m.gang_id or '',npc.id})}
    W.log(rows,m and m.gang_id or who,town,npc.id,'bounty_attempt',win and 'Rival captain defeated in abstract encounter.' or 'Rival captain escaped abstract encounter.')
    if win then
     rows[#rows+1]=W.sql("UPDATE fo_bounties SET state='settling' WHERE id=? AND state='open'",{b.id})
     order(src,town,'bounty',{},tonumber(b.amount),{target=b.id,fame=6,skill='thievery',xp=12},rows);collect(src)
    else W.tx(rows);tell(src,'Rival captain escaped. Try again after the cooldown.')end
   elseif op=='acceptChallenge' or op=='declineChallenge' then
    local m=rank(who,4);local j=check(S("SELECT * FROM fo_challenges WHERE id=? AND rival=? AND state='pending' AND expires>?",{req.id,m.gang_id,os.time()}),'Challenge unavailable')
    if op=='declineChallenge' then U("UPDATE fo_challenges SET state='declined' WHERE id=?",{j.id})
    else check(j.town==town,'Visit the contested town');resolveChallenge(src,m,check(gang(j.challenger),'Rival unavailable'),town,j.id)end
   else error('Unknown action',0)end
  end
  if cid(src)==who then view(src)end
 end)
end)
-- Samples are UX observations from the local shop NPC. They are never proof of a hit or a payout.
RegisterNetEvent(E..'intimidate',function(town,aim,shot)
 local src=source
 if not ready or type(town)~='string' or not C.targets[town] or type(aim)~='boolean' or type(shot)~='boolean' then return end
 local now=GetGameTimer()
 if threatLast[src] and now-threatLast[src]<I.sampleMs-40 then return end
 threatLast[src]=now
 local who=cid(src)
 local target=C.targets[town]
 if not who or (target.robbery and (raids[target.town] or H.busy(target.town) or eventRaid(town))) or not nearbyTarget(src,town) or not capable(src) or not armed(src) then clearThreat(src);return end
 local v=threats[src];local profile=target
 if not v or v.actor~=who or v.town~=town or now-v.seen>I.expiryMs then
  if not aim and not shot then clearThreat(src);return end
  v={actor=who,town=town,fear=0,threshold=profile.threshold,seen=now,lastShot=now-I.shotCooldownMs}
 end
 local shotAccepted=shot and now-v.lastShot>=I.shotCooldownMs
 if shotAccepted then v.lastShot=now end
 v.fear=R.fearStep(v.fear,aim,shotAccepted,I);v.seen=now
 if v.fear==0 then clearThreat(src);return end
 threats[src]=v;publishThreats()
 TriggerClientEvent(E..'fear',src,{town=town,fear=v.fear,threshold=v.threshold,stage=R.fearStage(v.fear,v.threshold)})
end)
RegisterNetEvent(E..'startRaid',function(town,major)
 local src=source;run(src,function()
  check(type(town)=='string' and C.targets[town] and C.targets[town].robbery and type(major)=='boolean','Invalid store')
  check(capable(src),'Not available while in service or incapacitated')
  robbery(src,{town=town,major=major})
 end)
end)
RegisterNetEvent(E..'cancelRaid',function(id)
 local src=source;run(src,function()
  local j=active(cid(src))
  if j and j.id==id and j.kind=='robbery' and j.state=='waiting' then finish(j,false,'Cancelled')end
 end)
end)
RegisterNetEvent(E..'reportWorkshop',function()
 local src=source;run(src,function()H.caseAction(src,{op='witness'})end)
end)
exports('PropertyInvestigations',function(src)
 if GetInvokingResource()~='frontier_sheriff' or not ready then return nil end
 return H.cases(src)
end)
exports('PropertyInvestigationAction',function(src,op,id)
 if GetInvokingResource()~='frontier_sheriff' or not ready then return false,'Underworld registry unavailable' end
 if busy then return false,'Registry busy; try again shortly' end
 if not ({mark=true,inspect=true,warrant=true,search=true,observe=true})[op] then return false,'Invalid case action' end
 busy=true;local ok,result=pcall(H.caseAction,src,{op=op,id=id});busy=false
 return ok,result
end)
RegisterNetEvent(E..'underworldAction',function(op,id,major)
 local src=source;run(src,function()
  check(type(op)=='string' and type(id)=='string' and #id<=48,'Invalid operation')
  if op=='rail' then check(C.underworld.rail[id] and type(major)=='boolean','Invalid railway freight');H.start(src,id,major)
  elseif op=='join' then H.join(src,id)
  elseif op=='step' then H.step(src,id)
  elseif op=='cancel' then H.cancel(src,id)
  else error('Invalid operation',0)end
 end)
end)
local function disconnect(src)
 H.disconnect(src)
 views[src]=nil;last[src]=nil;threatLast[src]=nil;clearThreat(src)
 for _,a in pairs(raids)do if a.src==src then a.disconnected=true end end
end
AddEventHandler('onResourceStop',function(resource)
 if resource==GetCurrentResourceName() then GlobalState.frontierOutlawRaids={};GlobalState.frontierOutlawThreats={};GlobalState.frontierUnderworldLobbies={} end
end)
AddEventHandler('playerDropped',function()disconnect(source)end)
AddEventHandler('frontier:playerUnloaded',function(p)disconnect(p.source)end)
MySQL.ready(function()
 while not ready do
  local ok,e=pcall(function()
   Q('SELECT id FROM fo_orders LIMIT 0');W.seed()
   H.init({check=check,cid=cid,active=active,capable=capable,near=near,position=position,online=online,membership=membership,police=police,wallet=wallet,order=order,tell=tell,contact=contact,publish=publishRaids,
    handoffBlocked=function(src)
     if GetResourceState('frontier_sheriff')~='started' then return true end
     return exports.frontier_sheriff:UnderworldHandoffBlocked(src)
    end,
    regionBusy=function(town) if raids[town] then return true end;for site,t in pairs(C.targets)do if t.town==town and (eventRaid(site) or eventReserved(site)) then return true end end;return false end,
    closestTown=function(p)local best,d;for id,t in pairs(C.towns)do local v=(p.x-t.x)^2+(p.y-t.y)^2+(p.z-t.z)^2;if not d or v<d then best,d=id,v end end;return best end})

   for id,d in pairs(C.goods)do
    local got,why=inv:RegisterItem(id,{name=d.name,description='Fictional underworld commodity; restricted trading.',category='Contraband',grams=d.grams,maxStack=math.max(10,d.max),metadata='{"contraband":true}',usable=false,store=true,transfer=true,drop=true})
    check(got,why)
   end
   -- Fail only uncompleted robbery timers; preserve durable credit/finalization orders.
   U("UPDATE fo_orders SET state='failed',active_actor=NULL WHERE kind='robbery' AND state='waiting'")
   publishRaids();GlobalState.frontierOutlawThreats={}
   ready=true
  end)
  if not ok then print('[frontier_outlaw] Startup: '..tostring(e));Wait(5000)end
 end
 print('[frontier_outlaw] Ready')
 CreateThread(function()
  while true do Wait(500);local now=GetGameTimer()
   for src,v in pairs(threats)do if now-v.seen>I.expiryMs or cid(src)~=v.actor or not nearbyTarget(src,v.town) then clearThreat(src)end end
  end
 end)
 CreateThread(function()
  while true do Wait(1000);if ready and not busy and (next(raids) or H.hasLive()) then run(nil,function()
   local now=os.time();H.tick(now)
   for town,a in pairs(raids)do
    local j=S('SELECT * FROM fo_orders WHERE id=?',{a.id})
    if not j or j.state~='waiting' then endRaid(town,a.id,j and j.state~='failed')
    else
     local connected=not a.disconnected and cid(a.src)==a.actor
     local step=R.raidStep(now,tonumber(j.available_at),connected,connected and atRaid(a.src,town),connected and capable(a.src),not a.major or police()>=C.majorPolice)
     if step=='abort' then finish(j,false,'Left the area, incapacitated, disconnected or law requirement lost')
     elseif step=='complete' then
      local ok,why=advance(j,a.src)
      -- Payment is idempotent and can finish later if the database is temporarily unavailable.
      if j.state~='waiting' then endRaid(town,a.id,true);if not ok then tell(a.src,'Raid complete. Payment journal pending.')end end
     end
    end
   end
  end)end end
 end)
 while true do Wait(5000);if not busy then run(nil,function()
  local now=os.time();W.tick(now);H.slowTick(now)
  for _,j in ipairs(FrontierState.scan("SELECT * FROM fo_orders WHERE active_actor IS NOT NULL AND state IN ('debit','credit','finalize') ORDER BY created LIMIT 20"))do
   local ok,e=pcall(advance,j,online(j.actor));if not ok then print('[frontier_outlaw] Journal: '..tostring(e))end
  end
  -- Live robberies are handled by the one-second world session worker above.
 end)end end
end)
