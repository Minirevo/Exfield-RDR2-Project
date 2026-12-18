local L=LogisticsRuntime
local C,R=L.C,L.R
local function selectOwner(src,company)
 local who=L.cid(src)
 if type(company)=='string' and company~='' then
  L.check(L.id(company) and L.licensed('company',company) and L.B:HasCompanyPermission(company,who,'trade'),'Company transport license and trade permission required')
  return 'company',company
 end
 return 'character',who
end
local function needs(dict)
 local out={};for id,count in pairs(dict) do out[#out+1]={id=id,count=count} end
 table.sort(out,function(a,b)return a.id<b.id end);return out
end
local function newWagon(j,d)
 local def=C.Wagons[d.model];L.check(def,'Unknown wagon model')
 L.check(L.I:LogisticsEnsure(L.route(j.wagon_id),def.slots,def.grams),'Cargo container unavailable')
 local tx={{query="INSERT IGNORE INTO fl_wagons(id,owner_type,owner_id,name,model,state,quality,condition_value,updated_at,stable_id,rental_id) VALUES(?,?,?,?,?,'stored',?,100,?,?,?)",values={j.wagon_id,d.rental and 'character' or d.ownerType,d.rental and 'npc_rental' or d.ownerId,d.name,d.model,d.quality or 50,L.now(),d.stable or '',d.rental and j.id or ''}}}
 for i,h in ipairs(d.team or {}) do
  local record={id=h,breed='shire',sex=i%2==1 and 'male' or 'female',age=345600,genes={speed=40,stamina=65,health=75},health=100,care=100,training=0,trainedAt=0,neglectSeconds=0,gear={}}
  tx[#tx+1]={query="INSERT INTO frontier_horses(id,owner_type,owner_id,stable,status,model,name,record,updated) VALUES(?,?,?,?,'stored',?,?,?,?)",values={h,d.rental and 'rental' or d.ownerType,d.rental and j.id or d.ownerId,d.stable,C.HorseModel,'Dark Bay Shire',json.encode(record),L.now()}}
  tx[#tx+1]={query='INSERT INTO fl_harnesses(horse_id,wagon_id,slot_no,character_id,provider_id,model) VALUES(?,?,?,?,?,?)',values={h,j.wagon_id,i-1,j.actor,'frontier',C.HorseModel}}
 end
 if d.rental then L.rentalInsert(tx,j,d,0,100) end
 tx[#tx+1]={query="UPDATE fl_jobs SET state='complete',issue='' WHERE id=? AND state=?",values={j.id,j.state}}
 L.check(MySQL.transaction.await(tx),'Wagon registration pending')
end
local function jobStep(j)
 local d=json.decode(j.payload)
 if j.kind=='buy' or j.kind=='rent' then
  local paid,why
  if j.kind=='buy' and not d.transportV2 then paid,why=L.ECO:DebitAccount(d.bank,d.price,{key='lg:'..j.id..':buy',reason='Purchase freight wagon',reference=j.wagon_id})
  else paid,why=L.ECO:TransportPayment(j.id,'job') end
  if paid then newWagon(j,d) elseif why=='insufficient_funds' then L.jobState(j,'failed',why) else L.check(false,why) end
 elseif j.kind=='privateRent' or j.kind=='rentExtend' or j.kind=='publicRepair' or j.kind=='transfer' then L.transportJob(j,d)
 elseif j.kind=='assemble' or j.kind=='repair' then
  -- Receipt check happens before expected revision validation in inventory.
  local consumed,why=L.I:LogisticsConsume('lg:'..j.id..':parts',d.route,d.needs,false,d.revision)
  if not consumed then
   if why=='database_error' then L.check(false,why) else L.jobState(j,'failed',why) end
  elseif j.kind=='assemble' then newWagon(j,d)
  else
   L.U('UPDATE fl_wagons SET condition_value=? WHERE id=?',{d.condition,j.wagon_id});L.jobState(j,'complete')
  end
 elseif j.kind=='wreck' then L.wreckStep(j)
 elseif j.kind=='cargo' and j.state=='commit' then
  local ok,why=L.I:LogisticsPlan('lg:'..j.id,d.plan,false)
  if ok then
   L.jobState(j,'complete')
   local w=L.wagon(j.wagon_id);if w then L.broadcastWagon(w) end
   if d.crate then local found,b=L.I:LogisticsRead(L.crateRoute(d.crate));if found and #b.slots==0 then L.U("UPDATE fl_crates SET state='empty' WHERE id=?",{d.crate}) end end
  elseif why~='database_error' then L.jobState(j,'cancelled',why) else L.check(false,why) end
 end
end
local function benchStocks(src,p)
 local out={};local bag=L.bag(src);if bag then out[#out+1]={id=bag,name='Personal inventory'} end
 for _,s in ipairs(L.P:LogisticsNearbyStorage(src)) do if L.dist(s,p)<=C.LoadDistance then out[#out+1]={id='s_'..s.id,name=s.name} end end
 for _,s in ipairs(L.B:LogisticsStock(src,false)) do if s.retrieve and L.dist(s,p)<=C.LoadDistance then out[#out+1]={id='s_'..s.id,name=s.name} end end
 return out
end
local function workshop(src,v,d,repair)
 local p=L.P:LogisticsBench(src,v.sid,v.fid);L.check(p,'Approach construction bench')
 local model=d.model or 'supplywagon'
 L.check(C.EnabledModels[model],'Model not enabled')
 local route;for _,s in ipairs(benchStocks(src,p)) do if s.id==d.route then route=s.id end end
 L.check(route,'Select accessible component storage')
 local requirements=C.Assembly
 local wagon,typ,owner,stable
 if repair then
  local w=L.wagon(d.wagon)
  L.check(w and not w.rental and not L.transportListed(w.id) and L.right(src,w,'trade') and w.state=='world' and L.stationary(w) and L.dist(L.point(w),p)<=C.LoadDistance and not L.wagonBusy(w.id),'Bring your wagon to the construction bench')
  requirements=R.repairQuote(w.condition_value)
  L.check(requirements,'Wagon is at full condition or cannot be serviced')
  wagon=w.id;typ=w.owner_type;owner=w.owner_id;model=w.model
 else
  typ,owner=selectOwner(src,d.company);wagon=L.uuid()
  for _,s in ipairs(L.P:TransportStables(src,v.sid)) do if s.id==d.stable then stable=s;break end end
  L.check(stable and stable.work and L.stableSpace(stable,wagon),'Select a completed private stable with a free wagon space on this property')
 end
 local items=needs(requirements)
 local key=L.uuid();local ok,preview=L.I:LogisticsConsume('lg:'..key..':parts',route,items,true)
 L.check(ok,preview)
 local data={ownerType=typ,ownerId=owner,model=model,name=C.Wagons[model].name,quality=preview.quality,route=route,needs=items,revision=preview.revision,condition=100,stable=stable and stable.id or nil}
 L.U('INSERT INTO fl_jobs(id,kind,actor,wagon_id,state,payload,created_at) VALUES(?,?,?,?,?,?,?)',{key,repair and 'repair' or 'assemble',L.cid(src),wagon,repair and 'repair' or 'assemble',json.encode(data),L.now()})
end
local function inventoryView(src,v)
 local w=v.wagon and L.wagon(v.wagon)
 if v.mode=='employment' then return L.employmentView(src) end
 if v.mode=='cargo' then
  if v.crate then
   local c=L.S('SELECT * FROM fl_crates WHERE id=?',{v.crate})
   L.check(c and c.state=='available' and L.near(src,c,C.InteractionDistance),'Recovery crate unavailable')
   return L.cargoSnapshot(src,nil,c)
  end
  L.check(w and L.access(src,w,'trade'),'Cargo locked or wagon unavailable')
  local snap=L.cargoSnapshot(src,w);snap.contracts=L.contractView(src,w);snap.tradeContracts=L.tradeView(src,w);return snap
 elseif v.mode=='locked' then
  L.check(w and w.state=='world' and L.near(src,L.point(w),C.InteractionDistance) and L.stationary(w),'Approach stationary wagon')
  if L.access(src,w,'trade') then
   v.mode='cargo';local snap=L.cargoSnapshot(src,w);snap.contracts=L.contractView(src,w);snap.tradeContracts=L.tradeView(src,w);return snap
  end
  return {mode='locked',wagon=w,manage=L.right(src,w,'trade')}
 elseif v.mode=='bench' then
  local p=L.P:LogisticsBench(src,v.sid,v.fid);L.check(p,'Approach construction bench')
  local wagons=L.ownerWagons(src)
  for _,w in ipairs(wagons) do
   if w.state=='world' then w.repairQuote=R.repairQuote(w.condition_value) end
  end
  return {mode='bench',wagons=wagons,companies=L.B:LogisticsCompanies(L.cid(src)),assembly=C.Assembly,stocks=benchStocks(src,p),stables=L.P:TransportStables(src,v.sid)}
 else
  local stock=L.B:LogisticsStock(src,true);local origins={}
  for _,s in ipairs(stock) do
   if s.retrieve and L.near(src,s,C.InteractionDistance) then
    local ok,box=L.I:LogisticsRead('s_'..s.id);if ok then s.box=box;origins[#origins+1]=s end
   end
  end
  local yard=L.storageYard(src)
  L.check(yard or #origins>0,'Approach a transport stable, freight yard or authorized warehouse')
  return {mode='registry',dealer=yard~=nil,publicDealer=L.dealer(src)~=nil,stable=yard,teamPrice=6500,rentalPrices=C.Rental,rentalHours=C.RentalHours,transport=yard and L.transportView(src,yard) or nil,wagons=L.ownerWagons(src),horses=L.horses(src),companies=L.B:LogisticsCompanies(L.cid(src)),models=C.EnabledModels,prices=C.PriceMinor,definitions=C.Wagons,contracts=L.contractView(src),stock=stock,origins=origins}
 end
end
local function open(src,v)
 local snap=inventoryView(src,v);v.ticket=L.uuid();v.actor=L.cid(src);v.seq=0;L.views[src]=v
 TriggerClientEvent(L.E..'view',src,v.ticket,snap)
 if v.mode=='registry' then if GetResourceState('frontier_character')=='started' then pcall(function()exports.frontier_character:QuestProgress(v.actor,'freight_visit')end)end end
end
RegisterNetEvent(L.E..'open',function(mode,id,sid)
 local src=source
 L.run(src,function()
  L.check(L.pos(src),'Character unavailable')
  L.check(not L.loads[src] and not L.lockTests[src],'Finish current work')
  if mode=='employment' then open(src,{mode='employment'});return end
  if mode=='wagon' then
   local w=L.wagon(id)
   L.check(w and w.state=='world' and L.near(src,L.point(w),C.InteractionDistance) and L.stationary(w),'Approach a stationary registered wagon')
   if w.owner_type=='employment' then L.check(L.right(src,w,'trade'),'Company wagon assigned to another employee');open(src,{mode='employment'});return end
   open(src,{mode=L.access(src,w,'trade') and 'cargo' or 'locked',wagon=id})
  elseif mode=='crate' then L.check(L.id(id),'Invalid crate');open(src,{mode='cargo',crate=id})
  elseif mode=='bench' then L.check(L.id(id) and L.id(sid),'Invalid bench');open(src,{mode='bench',fid=id,sid=sid})
  else open(src,{mode='registry'}) end
 end)
end)
RegisterNetEvent(L.E..'request',function(ticket,seq,a,d)
 local src=source;local v=L.views[src]
 if not v or v.ticket~=ticket or v.actor~=L.cid(src) or type(seq)~='number' or seq%1~=0 or seq<=0 or seq>2147483647 or type(a)~='string' or type(d)~='table' then return end
 if seq==v.seq and v.response then return TriggerClientEvent(L.E..'result',src,ticket,seq,v.response) end
 if seq<=v.seq then return end
 if L.busy then return TriggerClientEvent(L.E..'result',src,ticket,seq,{ok=false,message='Logistics busy; retry'}) end
 L.run(src,function()
  local ok,msg=pcall(function()
   local snapshot=inventoryView(src,v)
   local w=v.wagon and L.wagon(v.wagon) or L.wagon(d.wagon)
   if a=='refresh' then return 'Updated'
   elseif v.mode=='employment' then return L.employmentAction(src,a,d)
   elseif w and w.owner_type=='employment' then error('Use Company freight work for employer equipment',0)
   elseif v.mode=='registry' and L.transportActions[a] then
    local typ,id='character',L.cid(src)
    if a=='rent' or a=='buyOffer' or a=='settleRental' then typ,id=selectOwner(src,d.company) end
    return L.transportActions[a](src,w,d,typ,id)
   elseif a=='buy' and v.mode=='registry' and L.dealer(src) then
    local model=d.model;L.check(C.EnabledModels[model],'Model not enabled')
    local typ,id=selectOwner(src,d.company);local bank=L.account(src,typ,id,'finance');L.check(bank,'Bank account unavailable')
    local wagon=L.uuid();local yard=L.dealer(src);local team={}
    if d.team==true then for i=1,C.Wagons[model].horses do team[i]=L.uuid() end end
    L.newJob('buy',L.cid(src),wagon,{ownerType=typ,ownerId=id,model=model,name=C.Wagons[model].name,bank=bank,price=C.PriceMinor[model]+#team*6500,quality=50,stable=yard.id,team=team,transportV2=true},'purchase')
    return 'Purchase queued'
   elseif a=='assign' and v.mode=='registry' then L.assign(src,w,d.horses);return 'Harnesses updated'
   elseif a=='deploy' and v.mode=='registry' then L.deploy(src,w);return 'Deployment requested'
   elseif a=='retrySpawn' and v.mode=='registry' then return L.retrySpawn(src,w)
   elseif a=='store' and v.mode=='cargo' then L.store(src,w);L.views[src]=nil;TriggerClientEvent(L.E..'close',src);return 'Wagon stored'
   elseif a=='lock' and (v.mode=='cargo' or v.mode=='locked') then
    L.check(w and w.state=='world' and L.right(src,w,'trade') and L.near(src,L.point(w),C.InteractionDistance) and L.stationary(w) and not L.wagonBusy(w.id),'Approach your stationary wagon; management permission required')
    for player,t in pairs(L.lockTests) do if t.wagon==w.id then L.lockTests[player]=nil;TriggerClientEvent(L.E..'loadingEnd',player,'Lock state changed; attempt ended') end end
    L.U('UPDATE fl_wagons SET locked=? WHERE id=?',{tonumber(w.locked)==1 and 0 or 1,w.id});L.broadcastWagon(L.wagon(w.id));return 'Lock updated'
   elseif a=='pick' and v.mode=='locked' then L.lockStart(src,w);return 'Lockpick started'
   elseif a=='load' and v.mode=='cargo' then
    local crate=v.crate and L.S('SELECT * FROM fl_crates WHERE id=?',{v.crate}) or nil
    L.startLoad(src,w,crate,d);return 'Loading started'
   elseif a=='report' and v.mode=='registry' then
    L.check(w and not L.transportListed(w.id) and L.right(src,w,'trade'),'Not your wagon or listed')
    local stolen=tonumber(w.stolen)==1 and 0 or 1;L.U('UPDATE fl_wagons SET stolen=? WHERE id=?',{stolen,w.id});L.broadcastWagon(L.wagon(w.id))
    if stolen==1 and GetResourceState('frontier_sheriff')=='started' then local p=L.point(w) or {x=w.x,y=w.y,z=w.z};if tonumber(p.x) and tonumber(p.y) and tonumber(p.z) then pcall(function()exports.frontier_sheriff:ReportCrime('wagon_theft',('Wagon reported stolen: %s (%s)'):format(w.name,w.id),{x=tonumber(p.x),y=tonumber(p.y),z=tonumber(p.z)})end)end end
    return 'Registration report updated'
   elseif a=='assemble' and v.mode=='bench' then workshop(src,v,d,false);return 'Assembly queued'
   elseif a=='repair' and v.mode=='bench' then workshop(src,v,d,true);return 'Repair queued'
   elseif a=='tradeDeliver' and v.mode=='cargo' and v.wagon then return L.tradeDeliver(src,w,d.contract,d.quantity)
   elseif a=='createContract' and v.mode=='registry' then L.createContract(src,d);return 'Freight request queued'
   elseif a=='dispatchNext' and v.mode=='cargo' and v.wagon then return L.dispatchNext(src,w)
    elseif a=='acceptContract' and v.mode=='cargo' then L.acceptContract(src,w,d.contract);return 'Contract accepted'
   elseif (a=='pickup' or a=='deliver' or a=='returnFreight' or a=='abandonContract' or a=='stealFreight') and v.mode=='cargo' or a=='cancelContract' and v.mode=='registry' then L.contractAction(src,w,d.contract,a);return 'Contract updated'
   end
   error('Action unavailable',0)
  end)
  if L.views[src]~=v then return end
  local snapshot;local fresh,s=pcall(inventoryView,src,v);if fresh then snapshot=s end
  v.seq=seq;v.response={ok=ok,message=tostring(msg),snapshot=snapshot}
  TriggerClientEvent(L.E..'result',src,ticket,seq,v.response)
 end)
end)
RegisterNetEvent(L.E..'stableSpawn',function(id)
 local src=source;L.run(src,function()L.check(L.id(id),'Invalid stable');local ok,why=L.P:ConfigureTransportStable(src,id,'spawn');L.check(ok,why);L.tell(src,why)end)
end)
RegisterNetEvent(L.E..'close',function(ticket)local src=source;if L.views[src] and L.views[src].ticket==ticket then L.views[src]=nil end end)
RegisterNetEvent(L.E..'cancelLoad',function(id)local src=source;L.run(src,function()L.cancelLoad(src,id)end)end)
RegisterNetEvent(L.E..'lockStrike',function(id)local src=source;L.run(src,function()L.lockStrike(src,id)end)end)
local function clearSession(src)
 local a=L.loads[src];if a then L.orphanLoads[a.id]=true end
 L.views[src]=nil;L.loads[src]=nil;L.lockTests[src]=nil
end
AddEventHandler('frontier:playerUnloaded',function(p)clearSession(p.source);L.flushPending=true end)
AddEventHandler('playerDropped',function()clearSession(source);L.flushPending=true end)
AddEventHandler('frontier:state:flush',function()L.flushPending=true end)
RegisterCommand('wagoninspect',function(src,args)
 L.run(src,function()
  local w=L.wagon(args[1]);L.check(w and L.near(src,L.point(w),C.InteractionDistance),'Approach wagon')
  L.tell(src,('Registration %s | %s | %s'):format(w.id,w.name,tonumber(w.stolen)==1 and 'REPORTED STOLEN' or 'No active stolen report'))
  if L.Core:HasPermission(src,'frontier.logistics.police') then L.tell(src,'Legal owner: '..w.owner_type..' '..w.owner_id) end
 end)
end,false)
RegisterCommand('logisticsdiagnostics',function(src)
 if src~=0 and not L.Core:HasPermission(src,'frontier.logistics.admin') then return end
 L.run(src==0 and nil or src,function()
  for _,w in ipairs(L.Q("SELECT * FROM fl_wagons WHERE state='world' ORDER BY id LIMIT 100")) do
   local a=L.assignments(w.id,w);L.tell(src==0 and nil or src,('%s wagon=%s horses=%d at %.1f %.1f %.1f | %s'):format(w.id,w.model,#a,w.x,w.y,w.z,(L.spawnStatus or {})[w.id] or (L.entities[w.id] and 'registered' or 'waiting for nearby player')))
  end
  for _,j in ipairs(L.Q("SELECT id,kind,state,issue FROM fl_jobs WHERE state NOT IN ('complete','cancelled','failed') LIMIT 100")) do L.tell(src==0 and nil or src,j.id..' '..j.kind..' '..j.state..' '..j.issue) end
  for _,c in ipairs(L.Q("SELECT id,state,issue FROM fl_contracts WHERE state NOT IN ('complete','cancelled','failed') LIMIT 100")) do L.tell(src==0 and nil or src,c.id..' freight '..c.state..' '..c.issue) end
 end)
end,false)
MySQL.ready(function()
 while not L.ready do
  local ok,err=pcall(function()
   L.Q('SELECT rental_id FROM fl_wagons LIMIT 1');L.Q('SELECT id FROM fl_transport_rentals LIMIT 1');L.Q('SELECT id FROM fl_transport_offers LIMIT 1');L.Q('SELECT id FROM fl_jobs LIMIT 1');L.Q('SELECT id FROM fl_contracts LIMIT 1');L.Q('SELECT delivery_id FROM ft_wagon_deliveries LIMIT 1')
   L.check(L.V("SELECT COUNT(*) FROM information_schema.ROUTINES WHERE ROUTINE_SCHEMA=DATABASE() AND ROUTINE_NAME='frontier_inventory_logistics_commit_v1'" )==1 or tonumber(L.V("SELECT COUNT(*) FROM information_schema.ROUTINES WHERE ROUTINE_SCHEMA=DATABASE() AND ROUTINE_NAME='frontier_inventory_logistics_commit_v1'"))==1,'Apply 002_inventory_atomic.sql')
   L.U("UPDATE fl_jobs SET state='cancelled',issue='Loading interrupted by restart' WHERE state='loading'")
   L.assignmentState()
  end)
  if ok then L.ready=true;print('[frontier_logistics] ready') else L.tell(nil,err);Wait(5000) end
 end
 local lastWorld,lastAssignments=0,0
 while true do
  Wait(1000)
  L.run(nil,function()
   L.loadTick();L.cleanupLockTests()
   -- Only an interrupted in-memory loading session needs cancellation.
   for id in pairs(L.orphanLoads)do
    local n=L.U("UPDATE fl_jobs SET state='cancelled',issue='Player disconnected' WHERE id=? AND state='loading'",{id})
    if n~=nil then L.orphanLoads[id]=nil end
   end
   if L.flushPending then L.flushWorld();L.flushPending=nil;print('[frontier_logistics] World checkpoint complete') end
   for _,j in ipairs(L.Scan("SELECT * FROM fl_jobs WHERE state IN ('purchase','assemble','repair','wreck','commit','transport_service','rent_extend') ORDER BY created_at,id LIMIT 30")) do
    local ok,err=pcall(jobStep,j);if not ok then L.U('UPDATE fl_jobs SET issue=? WHERE id=?',{tostring(err):sub(1,255),j.id}) end
   end
   L.contractTick()
   L.transportTick()
   if L.employmentTick then local ok,e=pcall(L.employmentTick);if not ok then L.tell(nil,e) end end
   -- Trade can reserve wagon cargo in its own worker; refresh visual state after that stock step.
   for wid,e in pairs(L.entities) do
    if e.tradeRefresh and not L.wagonBusy(wid) then local w=L.wagon(wid);if w then L.broadcastWagon(w) end;e.tradeRefresh=nil end
   end
   if L.now()-lastWorld>=3 then L.worldTick();lastWorld=L.now() end
   if L.now()-lastAssignments>=15 then L.assignmentState();lastAssignments=L.now() end
  end)
 end
end)
AddEventHandler('onResourceStop',function(name)if name==GetCurrentResourceName() then L.stopWorld() end end)
