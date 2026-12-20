-- Hospitality V3. Existing retail/market/production operations remain the
-- financial and inventory authorities. Only this resource can create dispatch intents.
FrontierHospitalityV3={}
local H,R=FrontierHospitalityV3,FrontierHospitalityRules
local D,Q,S,U,V
local ready,locked=false,false
local shifts,tableCache,lastAction,autoAttempt={},{},{},{}
local function now()return os.time()end
function H.isReady()return ready end
local function vals(x)return type(x)=='table' and x or {}end
local function check(x,msg)if not x then error(msg or 'Denied',0)end;return x end
local function id(s,n)return type(s)=='string' and #s>0 and #s<=(n or 39) and s:match('^[a-f0-9%-]+$')~=nil end
local function tx(statements)check(MySQL.transaction.await(statements),'Hospitality transaction failed')end
local function sql(q,a)return {query=q,values=a}end
local function with(fn)
 if not ready or locked then return false,'Hospitality busy or unavailable' end
 locked=true;local ok,a,b=pcall(fn);locked=false
 if not ok then print('[frontier_business/hospitality] '..tostring(a):sub(1,180));return false,tostring(a)end
 return true,a,b
end
function H.reputationRounds(fid,owner)
 if not ready then return 0 end
 local row=S("SELECT payload FROM fb_hospitality_gaming WHERE fixture_id=? AND owner_id=?",{fid,owner});local v=row and json.decode(row.payload);return v and (v.lifetimeVisits or 0)or 0
end
local function layout(f)
 return f and f.kind=='counter' and D.validFixture(f) and exports.frontier_property:HospitalityLayout(f.property_id,f.id)
end
local function workplace(f,l,who)
 if not l or l.kind=='store' or not who then return nil end
 local role=D.role(f,who)
 if role and D.right(f,who,'stock')then return role end
 if D.right(f,who,'retail') then return 'manager' end
end
local function serves(role)return role=='manager' or role=='waiter' or role=='general' or role=='bartender'end
local function cooks(role)return role=='manager' or role=='cook' or role=='bartender' or role=='general'end
local function drinking(item)
 local ok,d=D.inv:GetTradeItemDefinition(item);return ok and d and d.classification=='drink'
end
local function prepared(item)
 local ok,d=D.inv:GetTradeItemDefinition(item)
 return ok and d and d.transferable and (d.classification=='food' or d.classification=='drink')
end
local function load(f,create)
 local row=S('SELECT * FROM fb_hospitality_gaming WHERE fixture_id=?',{f.id})
 if row and row.owner_id~=f.owner_id then return nil,'Reserve belongs to a different owner' end
 if not row then
  local s=R.new();if create then
   U('INSERT IGNORE INTO fb_hospitality_gaming(fixture_id,owner_id,payload) VALUES(?,?,?)',{f.id,f.owner_id,json.encode(s)})
   row=S('SELECT * FROM fb_hospitality_gaming WHERE fixture_id=?',{f.id});if not row or row.owner_id~=f.owner_id then return nil,'Reserve unavailable' end
  else return s end
 end
 local s=json.decode(row.payload);check(R.valid(s),'Invalid stored gaming ledger');s.settings=s.settings or R.new().settings;s.tables=s.tables or {};s.history=s.history or {}
 R.rollDay(s,math.floor(now()/86400));return s
end
local function stateSql(f,s)
 check(R.valid(s),'Gaming reserve integrity check failed')
 return sql('UPDATE fb_hospitality_gaming SET payload=?,active=?,funding=?,updated=? WHERE fixture_id=? AND owner_id=?',{json.encode(s),next(s.guests) and 1 or 0,s.pending and 1 or 0,now(),f.id,f.owner_id})
end
local function cache(f,s)
 tableCache[f.id]={owner=f.owner_id,tables=s.tables}
end
local function save(f,s,extra)
 local stmt=stateSql(f,s)
 if extra then extra[#extra+1]=stmt;tx(extra)else U(stmt.query,stmt.values)end
 cache(f,s)
end
local function gameView(f,l,who)
 local s=load(f,false);if not s then return nil end
 local out={balance=s.cash,liability=s.liability,available=R.free(s),sales=s.sales,redemptions=s.redemptions,net=s.realized,wagers=s.wagers,visits=s.visits,rounds=s.rounds,
  settings=s.settings,pending=s.pending and s.pending.kind or nil,fundingResult=s.fundingResult,history=s.history,tables={},guestList={},guests=0,finance=f.owner_type=='company' and D.right(f,who,'finance')==true and D.right(f,who,'withdraw')==true}
 for _,g in pairs(s.guests)do out.guests=out.guests+1;out.guestList[#out.guestList+1]={profile=g.profile,chips=g.chips,bought=g.bought,rounds=g.rounds,table=g.table,served=g.served}end
 for _,v in ipairs(vals(l.gamingTables))do local t=R.table(s,v.id);out.tables[#out.tables+1]={id=v.id,name=v.name or 'Card table',open=t.open,min=t.min,max=t.max,game=t.game}end
 return out
end
local function pickup(f,l,s)
 local p=s.settings.pickup
 if p and p~=''then
  for _,link in ipairs(vals(l.links))do if link.id==p and link.active and (link.role=='storage' or link.item=='property_storage')then
   local chest=D.fixture(p)
   if chest and chest.kind=='storage' and chest.owner_type==f.owner_type and chest.owner_id==f.owner_id and chest.property_id==f.property_id and D.validFixture(chest)then return chest end
  end end
 end
 return f
end
local function shiftValid(src,expected)
 local v=shifts[src];if not v or (expected and v.fid~=expected)then return nil end
 local who=D.cid(src);if who~=v.actor then shifts[src]=nil;return nil end
 local f=D.fixture(v.fid);local l=layout(f);local role=workplace(f,l,who)
 if not f or f.owner_id~=v.owner or not role or not l.open or not D.near(src,l.center,45)then shifts[src]=nil;return nil end
 return f,l,role,who
end
local function endShift(src)
 shifts[src]=nil;TriggerClientEvent('frontier_business:hospitalityFeed',src,false)
end
local function order(id_,source)
 if source=='Player'then
  return S([[SELECT r.id,r.fixture_id,r.seller_id AS owner_id,r.item_id,r.quantity,r.price AS amount,r.state,r.buyer,h.table_id,h.status AS ticket_status,h.expires_at AS expires
   FROM fb_retail r JOIN fb_hospitality_player_orders h ON h.order_id=r.id WHERE r.id=?]],{id_})
 elseif source=='NPC'then
  return S([[SELECT id,fixture_id,company AS owner_id,item_id,quantity,amount,state,profile,asset_snapshot,UNIX_TIMESTAMP()+TIMESTAMPDIFF(SECOND,UTC_TIMESTAMP(),deadline) AS expires
   FROM frontier_market_specialty WHERE id=? AND mode='counter' AND category='commodity']],{id_})
 end
end
local function waiting(o,source)
 return o and tonumber(o.expires or 0)>now() and (source=='Player' and o.state=='reserve' and o.ticket_status=='waiting' or source=='NPC' and o.state=='pay' and o.profile=='hospitality:waiting')
end
local function activeOrders()
 return Q([[SELECT r.id,r.fixture_id,r.seller_id AS owner_id,r.item_id,r.quantity,r.price AS amount,r.buyer,h.table_id,h.expires_at AS expires,'Player' AS source
 FROM fb_hospitality_player_orders h JOIN fb_retail r ON r.id=h.order_id WHERE h.status='waiting' AND h.expires_at>? AND r.state='reserve'
 UNION ALL SELECT id,fixture_id,company,item_id,quantity,amount,NULL,NULL,UNIX_TIMESTAMP()+TIMESTAMPDIFF(SECOND,UTC_TIMESTAMP(),deadline),'NPC'
 FROM frontier_market_specialty WHERE mode='counter' AND profile='hospitality:waiting' AND state='pay' AND deadline>UTC_TIMESTAMP()
 ORDER BY expires LIMIT 64]],{now()})or {}
end
local function collectionOrders(f,orders)
 local blocked={}
 for _,v in ipairs(Q("SELECT order_id FROM fb_hospitality_dispatch WHERE fixture_id=? AND state IN ('reserving','held','sent','returning')",{f.id})or {})do blocked[v.order_id]=true end
 local eligible,items,seen={}, {},{}
 for _,o in ipairs(orders)do
  if o.fixture_id==f.id and o.owner_id==f.owner_id and not blocked[o.id] and prepared(o.item_id)then
   eligible[#eligible+1]=o
   if not seen[o.item_id]then seen[o.item_id]=true;items[#items+1]=o.item_id end
  end
 end
 return eligible,items
end
local function carriedFor(fid,items)
 local bags={}
 if #items==0 then return bags end
 for src,v in pairs(shifts)do if v.fid==fid then
  local f,_,role=shiftValid(src,fid)
  if f and serves(role)then
   local got,counts=D.inv:GetItemCounts(src,items);if not got then return nil end
   local bag={};bags[src]=bag;for item,n in pairs(counts)do if role~='bartender' or drinking(item)then bag[item]=n end end
  end
 end end
 return bags
end
local function planFor(src,orders,stock,bags)
 local others={};local keys={};for other in pairs(bags)do if other~=src then keys[#keys+1]=other end end
 table.sort(keys);for _,other in ipairs(keys)do others[#others+1]=bags[other]end
 return R.pickupPlan(orders,stock,bags[src]or {},20,others)
end
local function selectForRole(orders,role)
 local out={};for _,o in ipairs(orders)do if not o.dispatched and (role~='bartender' or drinking(o.item_id))then out[#out+1]=o end end;return out
end
local function playerSource(who)
 for _,p in pairs(D.core:GetPlayers())do if p.frontierCharacterId==who and D.cid(p.source)==who then return p.source end end
end
local function guestTarget(src,f,o,source)
 if source=='NPC'then return exports.frontier_property:ValidateHospitalityVisit(src,f.property_id,f.id,o.id)end
 local target=playerSource(o.buyer)
 return target and target~=src and exports.frontier_property:ValidateHospitalityTable(target,f.property_id,f.id,o.table_id) and D.position(target) and D.near(src,D.position(target),2.6)
end
local function carryStep(row)
 local o=order(row.order_id,row.source)
 if row.state=='reserving'then
  -- Always replay an uncertain inventory commit first. A failed/expired ticket
  -- is returned to the original source, including after a resource interruption.
  local ok,reason=D.inv:HospitalityCarry(row.order_id,'reserve')
  if not ok then
   if reason=='insufficient_stock' or reason=='invalid_item' or reason=='not_found' then
    U("DELETE FROM fb_hospitality_dispatch WHERE order_id=? AND state='reserving'",{row.order_id})
    if row.actor~=''then local src=playerSource(row.actor);if src then D.tell(src,'Prepared item missing from your inventory.')end end
   end
   return false,reason
  end
  U("UPDATE fb_hospitality_dispatch SET state='held' WHERE order_id=? AND state='reserving'",{row.order_id});row.state='held'
 end
 if row.state=='held'then
  -- A prior activation may have succeeded before the dispatch status was saved.
  if o and (row.source=='Player' and o.ticket_status=='served' and o.state~='reserve' or row.source=='NPC' and (json.decode(o.asset_snapshot or '{}')or {}).carry==row.order_id)then
   U("UPDATE fb_hospitality_dispatch SET state='sent' WHERE order_id=? AND state='held'",{row.order_id});return true
  end
  if not waiting(o,row.source) then U("UPDATE fb_hospitality_dispatch SET state='returning' WHERE order_id=? AND state='held'",{row.order_id});return false,'Order expired' end
  if row.actor=='' then
   local paid,reason=D.eco:DebitAccount(tonumber(row.bank),2,{key='hospitality:server:'..row.order_id,reason='NPC server wage',reference=row.order_id})
   if not paid then if reason=='insufficient_funds' or reason=='insufficient_balance' or reason=='balance_limit' then U("UPDATE fb_hospitality_dispatch SET state='returning' WHERE order_id=? AND state='held'",{row.order_id})end;return false,reason end
  end
  local n
  if row.source=='Player'then
   n=U([[UPDATE fb_retail r JOIN fb_hospitality_player_orders h ON h.order_id=r.id
    SET r.retry_at=?,r.state='payment',h.status='served' WHERE r.id=? AND r.fixture_id=? AND r.state='reserve' AND h.status='waiting' AND h.expires_at>?]],{now(),row.order_id,row.fixture_id,now()})
  else
   local snap=json.decode(o.asset_snapshot or '{}')or {};snap.carry=row.order_id;snap.servedBy=row.actor~='' and row.actor or nil
   n=U([[UPDATE frontier_market_specialty SET profile='hospitality:served',asset_snapshot=?,issue=NULL
    WHERE id=? AND fixture_id=? AND state='pay' AND profile='hospitality:waiting' AND deadline>UTC_TIMESTAMP()]],{json.encode(snap),row.order_id,row.fixture_id})
  end
  if n>0 then
   U("UPDATE fb_hospitality_dispatch SET state='sent' WHERE order_id=? AND state='held'",{row.order_id})
   return true
  end
  return false,'Order changed; recovery pending'
 elseif row.state=='sent'then
  if o and (o.state=='done' or o.state=='paid' or o.state=='complete')then
   U("UPDATE fb_hospitality_dispatch SET state='complete' WHERE order_id=? AND state='sent'",{row.order_id})
  elseif not o or o.state=='failed' or o.state=='return'then
   U("UPDATE fb_hospitality_dispatch SET state='returning' WHERE order_id=? AND state='sent'",{row.order_id})
  end
 elseif row.state=='returning'then
  local ok=D.inv:HospitalityCarry(row.order_id,'return')
  if ok then
   if row.source=='Player' then U("UPDATE fb_retail SET state='failed' WHERE id=? AND state='return'",{row.order_id})end
   U("UPDATE fb_hospitality_dispatch SET state='returned' WHERE order_id=? AND state='returning'",{row.order_id})
  end
 end
end
local function dispatch(f,o,source,actor,storage,bank)
 check(waiting(o,source) and o.fixture_id==f.id and o.owner_id==f.owner_id and prepared(o.item_id),'Order unavailable')
 check(not S('SELECT order_id FROM fb_hospitality_dispatch WHERE order_id=? AND state NOT IN (\'returned\')',{o.id}),'Already being served')
 -- A returned reservation must never be reserved again under the same receipt key.
 check(not S('SELECT order_id FROM fb_hospitality_dispatch WHERE order_id=?',{o.id}),'This ticket was returned; ask the guest to order again')
 check(U([[INSERT INTO fb_hospitality_dispatch(order_id,source,fixture_id,actor,container,item_id,quantity,bank,state,created)
 VALUES(?,?,?,?,?,?,?,?,'reserving',?)]],{o.id,source,f.id,actor,storage,o.item_id,tonumber(o.quantity),bank or 0,now()})==1,'Could not reserve order')
 local row=S('SELECT * FROM fb_hospitality_dispatch WHERE order_id=?',{o.id})
 return carryStep(row)
end
function H.action(src,f,l,who,a,d)
 if not ready then error('Hospitality V3 unavailable',0)end
 local ok,result=with(function()
  local role=workplace(f,l,who);check(role,'Venue staff permission required')
  if a=='hospitalityDuty'then
   if d.on==false then endShift(src);return end
   check(l.open,'Open the venue first')
   shifts[src]={actor=who,fid=f.id,owner=f.owner_id,lastReady={}};return
  elseif a=='hospitalityPickup'then
   check(serves(role) or cooks(role),'Kitchen or server role required')
   local s=check(load(f,false),'Venue unavailable');local chest=pickup(f,l,s);check(D.near(src,D.validFixture(chest),3.5),'Approach the kitchen pickup chest')
   check(prepared(d.item) and R.int(d.quantity,1,20),'Choose prepared food or drinks')
   check(D.right(chest,who,'retrieve'),'Stock retrieval permission required')
   local result,err=D.inv:HospitalityPickup(chest.id,who,d.item,d.quantity,D.uuid());check(result,err);return
  end
  check(D.right(f,who,'retail'),'Management permission required')
  local s=check(load(f,true),'Venue reserve unavailable')
  if a=='hospitalityPickupSet'then
   check(type(d.id)=='string','Invalid pickup')
   if d.id~=''then local test={settings={pickup=d.id}};check(pickup(f,l,test).id==d.id,'Link a same-owner storage chest first')end
   s.settings.pickup=d.id
  elseif a=='hospitalityAutomation'then
   check(f.owner_type=='company' and D.right(f,who,'finance'),'Company finance permission required')
   check(type(d.cook)=='boolean' and type(d.server)=='boolean','Invalid automation setting')
   s.settings.npcCook=d.cook;s.settings.npcServer=d.server
  elseif a=='hospitalityGamingFund'then
   check(f.owner_type=='company' and D.right(f,who,'finance') and D.right(f,who,'withdraw') and not s.pending,'Company finance permission or pending settlement')
   local b=D.company(f.owner_id);check(b and D.account(b),'Bank unavailable')
   check(R.int(d.amount,1,100000) and (d.kind=='deposit' or d.kind=='withdraw'),'Choose a positive amount up to $1,000')
   if d.kind=='withdraw'then check(R.free(s)>=d.amount,'Only uncommitted reserve can be withdrawn');s.cash=s.cash-d.amount
   else check(s.cash+d.amount<=R.maxReserve,'Reserve limit reached');local ok,balance=D.eco:GetAccountBalance(D.account(b));check(ok and tonumber(balance.balance_minor)>=d.amount,'Insufficient funds')end
   s.fundingResult=nil;s.pending={id=D.uuid(),kind=d.kind,amount=d.amount,bank=D.account(b)}
  elseif a=='hospitalityGamingTable'then
   local found=false;for _,v in ipairs(vals(l.gamingTables))do if v.id==d.id then found=true;break end end
   check(found and type(d.open)=='boolean' and R.int(d.min,1,500) and R.int(d.max,d.min,1000) and (d.game=='house' or d.game=='poker'),'Invalid table configuration')
   -- Settle existing guests before changing the rules.
   for gid,g in pairs(s.guests)do if g.table==d.id then R.cashOut(s,gid,'table_changed')end end
   s.tables[d.id]={open=d.open,min=d.min,max=d.max,game=d.game}
  else error('Invalid hospitality action',0)end
  save(f,s)
 end);check(ok,result);return true
end
function H.view(f,l,who)
 if not ready then return nil end
 local s=load(f,false);if not s then return nil end
 local out={shift=false,role=workplace(f,l,who),settings=s.settings,pickups={},items={},gaming=nil}
 for src,v in pairs(shifts)do if v.actor==who and v.fid==f.id then out.shift=true end end
 for _,link in ipairs(vals(l.links))do if link.active and (link.role=='storage' or link.item=='property_storage')then local v=D.fixture(link.id);if v and v.owner_id==f.owner_id and v.owner_type==f.owner_type and D.validFixture(v)then out.pickups[#out.pickups+1]={id=v.id,name=v.name}end end end
 local chest=pickup(f,l,s);out.pickupName=chest.name;out.pickupId=chest.id
 if D.right(chest,who,'stock')then for item,count in pairs(D.stock(chest))do if count>0 and prepared(item)then out.items[#out.items+1]={id=item,count=count}end end end
 if D.right(f,who,'retail')then out.gaming=gameView(f,l,who)end
 return out
end
function H.blockRemoval(f)
 if not ready then return true end
 if S("SELECT order_id FROM fb_hospitality_dispatch WHERE container=? AND state IN ('reserving','held','sent','returning') LIMIT 1",{'s_business_'..f.id})then return true end
 if f.kind~='counter'then return false end
 local s=load(f,false);if not s then return true end
 return s.cash>0 or s.pending~=nil or next(s.guests)~=nil or S("SELECT order_id FROM fb_hospitality_dispatch WHERE fixture_id=? AND state IN ('reserving','held','sent','returning') LIMIT 1",{f.id})~=nil
end
-- Per-company daily demand, independent of how many tables or venues are owned.
local function budget(owner,t)
 local day=math.floor(t/86400);local b=S('SELECT spent,premium FROM fb_hospitality_budget WHERE owner_id=? AND day=?',{owner,day})or {}
 return {remaining=math.max(0,R.dailyCap-(tonumber(b.spent)or 0)),premium=math.max(0,R.premiumCap-(tonumber(b.premium)or 0))},day
end
local function gamingStart(sid,fid,tableId,seats,quality,reputation)
 return with(function()
  local f=D.fixture(fid);local l=layout(f);check(f and f.owner_type=='company' and f.property_id==sid and l and l.open and l.gambling and l.entrance,'Registered open company venue required')
  local found=false;for _,v in ipairs(vals(l.gamingTables))do if v.id==tableId then found=true;break end end;check(found and R.int(seats,2,4),'Invalid gaming table')
  local s=check(load(f,true),'Reserve unavailable');local cfg=R.table(s,tableId)
  check(cfg.open and not s.pending and R.free(s)>=cfg.min,'Fund the gambling reserve')
  for _,g in pairs(s.guests)do check(g.table~=tableId,'Table occupied')end
  local t=now();local b,day=budget(f.owner_id,t);local before,premium=b.remaining,b.premium
  local group,profile={},'regular'
  local cool=s.vipAt or 0
  for n=1,seats do
   local p=R.choose(tonumber(reputation)or 0,tonumber(quality)or 0,math.random,n==1 and t>=cool and b.premium>=400)
   local amt=math.min(p.maximum,b.remaining,(p.id=='wealthy' or p.id=='high_roller' or p.id=='vip') and b.premium or 99999)
   if amt>=p.minimum and amt>=cfg.min then
    amt=math.random(math.max(p.minimum,cfg.min),amt);local gid=D.uuid()
    if R.buy(s,b,gid,tableId,p,amt,t)then group[#group+1]={id=gid,profile=p.id,chips=amt,untilAt=s.guests[gid].expires,drink=p.drink};if n==1 then profile=p.id end
     if p.id=='wealthy' or p.id=='high_roller' or p.id=='vip'then s.vipAt=t+3600 end
    end
   end
  end
  check(#group>=2,'NPC daily budget reached')
  local spent=before-b.remaining;local vip=premium-b.premium
  save(f,s,{sql([[INSERT INTO fb_hospitality_budget(owner_id,day,spent,premium) VALUES(?,?,?,?) ON DUPLICATE KEY UPDATE spent=spent+VALUES(spent),premium=premium+VALUES(premium)]],{f.owner_id,day,spent,vip})})
  return {slot=t,nextAt=t+150,commission=0,patrons=#group,profile=profile,guests=group,remaining=b.remaining}
 end)
end
local function gamingTick(fid,visible)
 return with(function()
  local f=D.fixture(fid);local l=layout(f);if not f then return {}end
  local s=check(load(f,false),'Reserve unavailable');local t=now();local groups={};local changed=false
  for gid,g in pairs(s.guests)do
   if not l or not l.open or not l.gambling or not visible[gid] or t>=g.expires then R.cashOut(s,gid,'left');changed=true
   else groups[g.table]=groups[g.table]or {};groups[g.table][#groups[g.table]+1]=gid end
  end
  for tableId,ids in pairs(groups)do
   if R.table(s,tableId).game=='poker'then
    local due=false;for _,gid in ipairs(ids)do if s.guests[gid] and s.guests[gid].nextRound<=t then due=true;break end end
    if due then R.stepPoker(s,ids,t,math.random);changed=true end
   else for _,gid in ipairs(ids)do if R.stepHouse(s,gid,t,math.random)then changed=true end end end
  end
  if changed then save(f,s)end
  local out={};for gid,g in pairs(s.guests)do out[gid]={chips=g.chips,untilAt=g.expires,served=g.served,drink=g.drink}end;return out
 end)
end
function H.releaseCompany(owner,bank)
 if not ready or locked then return false end
 local ok,clear=with(function()
  local pending=false
  for _,row in ipairs(Q('SELECT * FROM fb_hospitality_gaming WHERE owner_id=?',{owner})or {})do
   local s=json.decode(row.payload);check(R.valid(s),'Invalid reserve')
   local f={id=row.fixture_id,owner_id=owner}
   if s.pending then pending=true
   elseif s.cash>0 or next(s.guests) then
    for gid in pairs(s.guests)do R.cashOut(s,gid,'venue_closed')end
    if s.cash>0 then s.pending={id=D.uuid(),kind='withdraw',amount=s.cash,bank=bank};s.cash=0;pending=true end
    save(f,s)
   end
  end
  if S([[SELECT d.order_id FROM fb_hospitality_dispatch d JOIN fb_fixtures f ON f.id=d.fixture_id WHERE f.owner_id=? AND d.state IN ('reserving','held','sent','returning') LIMIT 1]],{owner})then pending=true end
  return not pending
 end)
 return ok and clear
end
local function fundingTick(row)
 local s=json.decode(row.payload);if not R.valid(s)then return end
 local f={id=row.fixture_id,owner_id=row.owner_id}
 R.rollDay(s,math.floor(now()/86400))
 local changed=false
 if row.funding==1 or row.funding==true then
  local p=s.pending
  if p then
   local ok,reason
   if p.kind=='deposit'then ok,reason=D.eco:DebitAccount(p.bank,p.amount,{key='gaming:fund:'..p.id,reason='Gambling reserve deposit',reference=f.id})
   else ok,reason=D.eco:CreditAccount(p.bank,p.amount,{key='gaming:fund:'..p.id,reason='Gambling reserve withdrawal',reference=f.id})end
   if ok then if p.kind=='deposit'then s.cash=s.cash+p.amount end;s.pending=nil;s.fundingResult='complete';changed=true
   elseif reason=='insufficient_funds' or reason=='insufficient_balance' or reason=='balance_limit' or reason=='forbidden'then
    if p.kind=='withdraw'then s.cash=s.cash+p.amount end;s.pending=nil;s.fundingResult='failed';changed=true
   end
  end
 end
 for gid,g in pairs(s.guests)do if now()>=g.expires then R.cashOut(s,gid,'timeout');changed=true end end
 if changed then save(f,s)end
end
function H.init(deps)
 D=deps;Q,S,U,V=MySQL.query.await,MySQL.single.await,MySQL.update.await,MySQL.scalar.await
 MySQL.ready(function()
  local ok,err=pcall(function()
   Q([[CREATE TABLE IF NOT EXISTS fb_hospitality_gaming(
    fixture_id VARCHAR(39) PRIMARY KEY,owner_id VARCHAR(100) NOT NULL,payload MEDIUMTEXT NOT NULL,active TINYINT NOT NULL DEFAULT 0,funding TINYINT NOT NULL DEFAULT 0,updated BIGINT NOT NULL DEFAULT 0,
    KEY hosp_active(active,updated),KEY hosp_funding(funding,updated)) ENGINE=InnoDB]])
   Q([[CREATE TABLE IF NOT EXISTS fb_hospitality_budget(owner_id VARCHAR(100) NOT NULL,day INT NOT NULL,spent INT NOT NULL,premium INT NOT NULL,PRIMARY KEY(owner_id,day)) ENGINE=InnoDB]])
   Q([[CREATE TABLE IF NOT EXISTS fb_hospitality_dispatch(
    order_id VARCHAR(36) PRIMARY KEY,source VARCHAR(8) NOT NULL,fixture_id VARCHAR(39) NOT NULL,actor VARCHAR(100) NOT NULL,container VARCHAR(150) NOT NULL,item_id VARCHAR(48) NOT NULL,quantity INT NOT NULL,bank BIGINT NOT NULL DEFAULT 0,state VARCHAR(16) NOT NULL,created BIGINT NOT NULL,
    KEY hosp_dispatch_state(state,created),KEY hosp_dispatch_fixture(fixture_id,state)) ENGINE=InnoDB]])
   for _,row in ipairs(Q('SELECT fixture_id,owner_id,payload FROM fb_hospitality_gaming')or {})do
    local s=json.decode(row.payload);check(R.valid(s),'Invalid reserve at startup')
    R.rollDay(s,math.floor(now()/86400));local changed=false
    for gid in pairs(s.guests)do R.cashOut(s,gid,'restart');changed=true end
    local f={id=row.fixture_id,owner_id=row.owner_id};if changed then save(f,s)else cache(f,s)end
   end
  end);ready=ok;if not ok then print('[frontier_business/hospitality] schema: '..tostring(err))end
 end)
end
exports('HospitalityGamingStart',function(sid,fid,tid,n,q,r)
 if GetInvokingResource()~='frontier_property' or not D then return false,'Denied' end
 return gamingStart(sid,fid,tid,n,q,r)
end)
exports('HospitalityGamingTick',function(fid,visible)
 if GetInvokingResource()~='frontier_property' or not D or type(visible)~='table'then return false end
 return gamingTick(fid,visible)
end)
exports('HospitalityGamingService',function(fid,gid)
 if GetInvokingResource()~='frontier_property' or not D then return false end
 return with(function()local f=D.fixture(fid);local s=f and load(f,false);if s and R.service(s,gid,now())then save(f,s);return s.guests[gid].expires end end)
end)
exports('HospitalityGamingTableOpen',function(fid,tid)
 if GetInvokingResource()~='frontier_property' then return false end
 local c=tableCache[fid];return not c or not c.tables[tid] or c.tables[tid].open==true
end)
RegisterNetEvent('frontier_business:hospitalityServeWorld',function(fid,orderId,sourceType)
 local src=source;if not ready or not D.ready() or D.busy() or not id(fid) or not id(orderId,36) or (sourceType~='NPC' and sourceType~='Player')then return end
 if (lastAction[src]or 0)>GetGameTimer()then return end;lastAction[src]=GetGameTimer()+700
 local ok,result,reason=with(function()
  local f,l,role,who=shiftValid(src,fid);check(f and serves(role),'Start service duty at the venue')
  local o=order(orderId,sourceType)
  check(waiting(o,sourceType) and o.fixture_id==fid and guestTarget(src,f,o,sourceType),'Approach the waiting customer')
  if role=='bartender'then check(drinking(o.item_id),'Bartenders serve drinks only')end
  return dispatch(f,o,sourceType,who,'p_'..who,0)
 end)
 D.tell(src,ok and result and 'Order served; payment settling.' or ok and tostring(reason or 'Order unavailable') or tostring(result))
end)
RegisterNetEvent('frontier_business:hospitalityCollect',function(fid,chestId)
 local src=source;if not ready or not D.ready() or D.busy() or not id(fid) or not id(chestId)then return end
 if (lastAction[src]or 0)>GetGameTimer()then return end;lastAction[src]=GetGameTimer()+700
 local ok,result=with(function()
  local f,l,role,who=shiftValid(src,fid);check(f and serves(role),'Start service duty at the venue')
  local s=check(load(f,false),'Venue unavailable');local chest=pickup(f,l,s);local point=D.validFixture(chest)
  check(chest.id==chestId and point and D.near(src,point,3.5),'Approach the kitchen pickup chest')
  check(D.right(chest,who,'retrieve'),'Stock retrieval permission required')
  local orders,items=collectionOrders(f,activeOrders());orders=selectForRole(orders,role)
  if #orders==0 then return 'No outstanding orders to collect.'end
  local bags=check(carriedFor(fid,items),'Inventory unavailable')
  local plan,n=planFor(src,orders,D.stock(chest),bags)
  if n==0 then return 'No additional prepared items needed for current orders.'end
  local moved,issue=D.inv:HospitalityPickupBatch(chest.id,who,plan,D.uuid());check(moved,issue)
  return 'Ready orders collected: '..n
 end)
 if ok then TriggerClientEvent('frontier_business:hospitalityPickedUp',src,fid)end
 D.tell(src,tostring(result or (ok and 'Ready orders collected' or 'Pickup unavailable')))
end)
RegisterNetEvent('frontier_business:hospitalityDismissGuest',function(fid,guestId)
 local src=source;if not ready or not D.ready() or D.busy() or not id(fid) or type(guestId)~='string' or #guestId>100 then return end
 if (lastAction[src]or 0)>GetGameTimer()then return end;lastAction[src]=GetGameTimer()+700
 local ok,reason=with(function()
  local f,l,role=shiftValid(src,fid);check(f and role=='manager','Manager on duty required')
  local guest=exports.frontier_property:HospitalityGuest(src,f.property_id,fid,guestId);check(guest,'Approach the guest')
  local s=load(f,false)
  if s and s.guests[guestId]then R.cashOut(s,guestId,'dismissed');save(f,s)end
  if guest.order then U([[UPDATE frontier_market_specialty SET state='failed',issue='Guest dismissed',completed_at=UTC_TIMESTAMP() WHERE id=? AND fixture_id=? AND state='pay' AND profile='hospitality:waiting']],{guest.order,fid})end
  exports.frontier_property:DismissHospitalityGuest(f.property_id,fid,guestId)
 end);D.tell(src,ok and 'Guest asked to leave; chips redeemed.' or reason)
end)
AddEventHandler('playerDropped',function()shifts[source]=nil;lastAction[source]=nil end)
AddEventHandler('frontier:playerUnloaded',function(p)if p and p.source then endShift(p.source)end end)
-- Business retail recovery must not return a carried player order through the
-- old counter escrow path: it belongs to its original carrier.
function H.carriedReturn(id_)
 return not ready or S("SELECT order_id FROM fb_hospitality_dispatch WHERE order_id=? AND source='Player' AND state IN ('reserving','held','sent','returning')",{id_})~=nil
end
-- Used by the cook's existing production station authority.
function H.cookAccess(who,sid,company,station)
 if not ready then return false end
 for src,v in pairs(shifts)do if v.actor==who and v.owner==company then
  local f,l,role=shiftValid(src,v.fid);if f and f.property_id==sid and cooks(role)then
   for _,link in ipairs(vals(l.links))do if link.id==station and link.active and (link.station or link.role=='station')then return true end end
  end
 end end
 return false
end
-- Only active shifts receive local order IDs / target identities. No polling
-- requests from NUI; the bounded worker shares one restaurant order scan.
local function serviceTick()
 local orders=activeOrders();local venues={}
 for _,o in ipairs(orders)do
  local a=venues[o.fixture_id]or {orders={}};venues[o.fixture_id]=a;a.orders[#a.orders+1]=o
 end
 for src,v in pairs(shifts)do if not venues[v.fid]then venues[v.fid]={orders={}}end end
 local autoBudget=2
 for fid,a in pairs(venues)do
  local f=D.fixture(fid);local l=layout(f)
  if f and l and l.open and l.kind~='store' then
   local s=load(f,false)
   if s then
    local chest=pickup(f,l,s);local stock=D.stock(chest);a.readyItems=stock;a.f=f;a.l=l;a.pickup=chest
    local onDutyCook,onDutyServer=false,false
    for src,v in pairs(shifts)do if v.fid==fid then local _,_,role,who=shiftValid(src,fid);if role then
     if cooks(role) and role~='manager'then onDutyCook=true end
     if serves(role) and D.right(chest,who,'retrieve')then onDutyServer=true end
    end end end
    local hasPrepared=false
    if onDutyServer then for _,o in ipairs(a.orders)do if (stock[o.item_id]or 0)>0 then hasPrepared=true;break end end end
    if hasPrepared then
     local eligible,items=collectionOrders(f,a.orders)
     local carried=carriedFor(fid,items)
     if carried then a.collectOrders=eligible;a.bags=carried end
    end
    for _,o in ipairs(a.orders)do
     if o.source=='NPC' and not exports.frontier_property:HospitalityVisitExists(f.property_id,fid,o.id)then
      local nearPlayer=false;for _,p in pairs(D.core:GetPlayers())do if D.near(p.source,l.center,45)then nearPlayer=true;break end end
      if nearPlayer then exports.frontier_property:QueueHospitalityVisit(f.property_id,fid,o.id,o.item_id,true,nil,tonumber(o.quantity),math.max(0,tonumber(o.expires)-now()))end
     end
     o.ready=(stock[o.item_id]or 0)>=tonumber(o.quantity);o.target=o.source=='Player' and playerSource(o.buyer)or nil
     o.buyer=nil;o.owner_id=nil
     if autoBudget>0 and f.owner_type=='company' and not S('SELECT order_id FROM fb_hospitality_dispatch WHERE order_id=?',{o.id})then
      if o.ready and s.settings.npcServer and D.account(D.company(f.owner_id)) and (o.source=='NPC' and exports.frontier_property:HospitalityVisitExists(f.property_id,fid,o.id) or o.source=='Player' and o.target and exports.frontier_property:ValidateHospitalityTable(o.target,f.property_id,fid,o.table_id))then
       local original=order(o.id,o.source);if original then local ok,result=pcall(dispatch,f,original,o.source,'','s_business_'..chest.id,D.account(D.company(f.owner_id)));if ok and result then o.dispatched=true;autoBudget=autoBudget-1;stock[o.item_id]=math.max(0,(stock[o.item_id]or 0)-tonumber(o.quantity))end end
      elseif not o.ready and s.settings.npcCook and not onDutyCook and GetResourceState('frontier_production')=='started' and (autoAttempt[o.id]or 0)<=now()then
       autoAttempt[o.id]=now()+30
       for _,link in ipairs(vals(l.links))do if link.active and link.station then
        local ok=exports.frontier_production:QueueHospitalityNPC(f.property_id,link.id,f.owner_id,o.id,o.item_id,tonumber(o.quantity),'business_'..chest.id)
        if ok then autoBudget=autoBudget-1;break end
       end end
      end
     end
    end
   end
  end
 end
 for src,v in pairs(shifts)do
  local f,l,role=shiftValid(src,v.fid);local a=venues[v.fid]
  if not f or not a or not a.f then endShift(src)
  else
   local feed={venue=f.id,name=f.name,role=role,orders={}}
   local fresh={}
   local point=a.pickup and D.validFixture(a.pickup)
   if serves(role) and point and D.right(a.pickup,v.actor,'retrieve')then
    local _,n=planFor(src,selectForRole(a.collectOrders or {},role),a.readyItems,a.bags or {})
    if n>0 then feed.pickup={id=a.pickup.id,x=point.x,y=point.y,z=point.z}end
   end
   for _,o in ipairs(a.orders)do
    if role~='bartender' or drinking(o.item_id)then
     feed.orders[#feed.orders+1]={id=o.id,item=o.item_id,quantity=tonumber(o.quantity),source=o.source,target=o.target,ready=o.ready,expires=o.expires}
     if o.ready then fresh[o.id]=true;if not v.lastReady[o.id] and serves(role)then TriggerClientEvent('frontier_business:hospitalityReady',src,o.item_id,tonumber(o.quantity))end end
    end
   end
   v.lastReady=fresh;TriggerClientEvent('frontier_business:hospitalityFeed',src,feed)
  end
 end
 for oid,t in pairs(autoAttempt)do if t<now()-180 then autoAttempt[oid]=nil end end
end
CreateThread(function()
 while true do
  Wait(6000)
  if D and D.ready() and ready and not D.busy()then
   with(function()
    for _,row in ipairs(Q("SELECT * FROM fb_hospitality_dispatch WHERE state IN ('reserving','held','sent','returning') ORDER BY created LIMIT 12")or {})do local ok,e=pcall(carryStep,row);if not ok then print('[frontier_business/dispatch] '..tostring(e))end end
    for _,row in ipairs(Q("SELECT * FROM fb_hospitality_gaming WHERE active=1 OR funding=1 ORDER BY funding DESC,updated LIMIT 12")or {})do fundingTick(row)end
    if next(D.core:GetPlayers()) or next(shifts)then serviceTick()end
   end)
  end
 end
end)
