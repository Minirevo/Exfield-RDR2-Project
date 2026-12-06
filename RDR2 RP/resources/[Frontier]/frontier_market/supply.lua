local C,R=MarketConfig,MarketSupplyRules
local I,T=exports.frontier_inventory,exports.frontier_trade
local Q,S,U,V=MySQL.query.await,MySQL.single.await,MySQL.update.await,MySQL.scalar.await
local Scan=FrontierState and FrontierState.scan or Q
local lastCycle,nextRead,snapshot,issue,nextRecovery,retryAt
local P=C.performance
local function need(ok,msg)if not ok then error(tostring(msg),0) end;return ok end
local function uuid()return need(V('SELECT LOWER(UUID())'),'UUID unavailable') end
local function stock(id)local ok,v=I:MarketStock(id);need(ok,v);return v end
local function recipes()
 local out={}
 for id,p in pairs(C.supply.producers) do
  local ok,r=exports.frontier_production:MarketRecipe(p.recipe)
  need(ok and r.output==p.output and type(r.inputs)=='table','Recipe unavailable: '..p.recipe)
  for item in pairs(r.inputs) do need(p.inputs[item],'Missing input procurement config: '..item) end
  out[id]=r
 end
 return out
end
local recoveryCursor=''
local function recovery()
 local rows=need(Scan([[SELECT id,v3_reserved FROM frontier_market_manufacture WHERE state='pending' AND due_at<=UTC_TIMESTAMP() ORDER BY (id<=?),id LIMIT ?]],{recoveryCursor,P.recoveryBatch},60),'Manufacture journal unavailable')
 local started=GetGameTimer()
 for _,v in ipairs(rows) do
  recoveryCursor=v.id
  if v.v3_reserved==true or tonumber(v.v3_reserved)==1 then
   local result=Q('CALL frontier_market_finish_v3(?)',{v.id});local code=result and result[1] and result[1][1] and result[1][1].code
   if code~='ok' and code~='deferred' and code~='unavailable' then
    U("UPDATE frontier_market_manufacture SET due_at=DATE_ADD(UTC_TIMESTAMP(),INTERVAL 60 SECOND),issue=? WHERE id=? AND state='pending'",{tostring(code or 'database_error'),v.id})
   end
  else
   local ok,e=I:MarketManufacture(v.id);need(ok,e)
   need(U("UPDATE frontier_market_manufacture SET state='done' WHERE id=? AND state='pending'",{v.id})~=nil,'Manufacture confirmation failed')
  end
  if GetGameTimer()-started>=P.backgroundBudgetMs then break end
 end
 local ok,e=T:CloseMarketSupplyContracts();need(ok,e)
end
local function age(cycle)
 -- Age only funded unassigned requests. Already accepted player orders are never taken over.
 need(U([[INSERT INTO frontier_market_supply_age(request_id,last_cycle,ticks)
 SELECT r.id,?,0 FROM frontier_trade_requests r JOIN frontier_market_procurement p ON p.request_id=r.id
 WHERE r.state='open' AND r.active_contract IS NULL AND r.expires_at>UTC_TIMESTAMP()
 ON DUPLICATE KEY UPDATE ticks=IF(last_cycle<>VALUES(last_cycle),LEAST(ticks+1,1000000),ticks),last_cycle=VALUES(last_cycle)]],{cycle})~=nil,'Supply age update failed')
end
local function demand(item,merchant)
 return tonumber(V([[SELECT COALESCE(SUM(r.quantity-r.settled_quantity),0)
 FROM frontier_trade_requests r JOIN frontier_market_procurement p ON p.request_id=r.id
 WHERE r.state='open' AND r.active_contract IS NULL AND r.item_id=? AND r.buyer_id<>? AND r.expires_at>UTC_TIMESTAMP()]],{item,merchant})) or 0
end
-- Emergency operating supplies use the existing replay-safe source journal.
-- Only the production resource can request this for a real manufacturer recipe.
-- A genuine physical shortage is required; reserved stock is never replaced.
exports('IndustryEmergencyInputs',function(id,shift)
 if GetInvokingResource()~='frontier_production' then return false,'forbidden' end
 local p=C.supply.producers[id];if not p then return false,'unknown_manufacturer' end
 if not S("SELECT id FROM frontier_employment_shifts WHERE id=? AND employer=? AND state='active'",{shift,'ind_'..id}) then return false,'not_on_duty' end
 local ok,r=exports.frontier_production:MarketRecipe(p.recipe);if not ok then return false,r end
 local counts=stock(id)
 local cycle='industry-buffer:'..math.floor(os.time()/300)
 for item,n in pairs(r.inputs)do
  if (counts[item] or 0)<n then
   local total=tonumber(V('SELECT COALESCE(SUM(quantity),0) FROM frontier_stock_quantities WHERE container_id=? AND item_id=?',{'mkt_'..id,item})) or 0
   local qty,cap=R.emergencyInput(total,n)
   if qty>0 then
    -- Do not stack a new fallback on top of a delayed journal entry.
    local pending=S("SELECT id FROM frontier_market_source_runs WHERE merchant=? AND item_id=? AND state='pending' AND cycle_key LIKE 'industry-buffer:%' LIMIT 1",{id,item})
    if not pending then
     U([[INSERT IGNORE INTO frontier_market_source_runs(id,merchant,item_id,cycle_key,quantity,stock_cap) VALUES(?,?,?,?,?,?)]],{uuid(),id,item,cycle,qty,cap})
     pending=S("SELECT id FROM frontier_market_source_runs WHERE merchant=? AND item_id=? AND cycle_key=? AND state='pending'",{id,item,cycle})
    end
    if pending then
     local applied,why=I:MarketSourceRun(pending.id)
     if applied or ({stock_cap=true,slots=true,weight=true,invalid_item=true})[why] then
      U("UPDATE frontier_market_source_runs SET state=? WHERE id=? AND state='pending'",{applied and 'done' or 'skipped',pending.id})
     end
    end
   end
  end
 end
 return true,stock(id)
end)
local function manufacture(cycle,id,p,r)
 local counts=stock(id)
 local wanted=math.max(R.outputTarget(demand(r.output,id),p),math.min(p.target,p.reserve+240))
 -- Input contracts also use the normal Trade system, including player priority.
 for item,d in pairs(p.inputs) do MarketRetail.procureInput(cycle,id,item,d) end
 if S("SELECT id FROM frontier_market_manufacture WHERE merchant=? AND (cycle_key=? OR state='pending') LIMIT 1",{id,cycle}) then return end
 local capacity=R.capacity(C.tickSeconds,r,p)
 local due=type(cycle)=='string' and tonumber(cycle:match('^v3:(%d+)$'))
 if due and GetResourceState('frontier_jobs')=='started' then
  local output=exports.frontier_jobs:MarketIndustryOutput(id,r.output,due-C.v3.productionSeconds,due) or 0
  capacity=math.max(0,capacity-math.floor(output/r.quantity))
 end
 -- Keep three batches for arriving workers, five while a player is on duty.
 -- No new NPC workers or polling loops; runs on existing production cycles.
 if GetResourceState('frontier_jobs')=='started' then
  local reserve=exports.frontier_jobs:MarketIndustryReserve(id)
  if reserve>0 then counts=R.playerReserve(counts,r,reserve) end
 end
 local batches=R.batches(counts,r,wanted-(counts[r.output] or 0),capacity)
 if batches<1 then return end
 local inputs={}
 for item,n in pairs(r.inputs) do inputs[item]=n*batches end
 local result=Q('CALL frontier_market_plan_v3(?,?,?,?,?,?,?,?,?)',{uuid(),id,cycle,p.recipe,json.encode(inputs),r.output,r.quantity*batches,batches,math.max(1,math.ceil(batches/(p.lines or 1))*r.seconds)})
 local code=result and result[1] and result[1][1] and result[1][1].code
 need(code=='ok' or code=='unavailable' or code=='insufficient_stock','Manufacture plan failed: '..tostring(code))
end
local function dispatch(rows,cycle)
 for _,v in ipairs(rows) do
  local remaining=tonumber(v.remaining);local ticks=tonumber(v.ticks)
  local supplier,kind,quantity
  local urgent=MarketRetail.urgentNeed(v.buyer_id,v.item_id)
  local normalLocal=C.supply.localTicks
  local normalImport=R.importDelay(v.item_id,C.supply.producers,C.supply)
  local localWait=urgent>0 and math.min(normalLocal,C.stockPolicy.emergencyWaitTicks) or normalLocal
  local importWait=urgent>0 and math.min(normalImport,C.stockPolicy.emergencyWaitTicks) or normalImport
  if ticks>=C.commercial.matchTicks and MarketCommercial.match(v,cycle) then goto next_request end
  if ticks>=localWait then
   for id,p in pairs(C.supply.producers) do
    if id~=v.buyer_id and p.output==v.item_id then
     local available=stock(id)[v.item_id] or 0
     -- Subtract stock already assigned to deliveries still waiting for reserve.
     local reserved=tonumber(V([[SELECT COALESCE(SUM(s.quantity),0) FROM frontier_market_supply s
      JOIN frontier_trade_deliveries d ON d.id=s.delivery_id WHERE s.supplier=? AND s.item_id=? AND d.state='stock']],{id,v.item_id})) or 0
     if available>reserved then supplier=id;kind='local';quantity=math.min(remaining,available-reserved,C.supply.maxDelivery,ticks<normalLocal and urgent or C.supply.maxDelivery);break end
    end
   end
  end
  if not supplier and ticks>=localWait then
   for id,p in pairs(C.primary) do
    if id~=v.buyer_id and p.items[v.item_id] then
     local available=MarketExchange.available(id,v.item_id)
     if available>0 then supplier=id;kind='local';quantity=math.min(remaining,available,C.supply.maxDelivery,ticks<normalLocal and urgent or C.supply.maxDelivery);break end
    end
   end
  end
  if not supplier and C.harbour.items[v.item_id] and ticks>=importWait then
   local available=MarketExchange.available(C.harbour.id,v.item_id)
   if available>0 then supplier=C.harbour.id;kind='import';quantity=math.min(remaining,available,C.supply.maxDelivery,ticks<normalImport and urgent or C.supply.maxDelivery) end
  end
  if supplier and quantity>0 then
   local wait=kind=='local' and localWait or importWait
   local ok,e=T:DispatchMarketSupply(v.id,supplier,kind,quantity,wait,cycle);need(ok,e)
  end
  ::next_request::
 end
end
local function read()
 local out={asOf=os.time(),producers={},deliveries={},orders={}}
 for id,p in pairs(C.supply.producers) do
  local counts=stock(id);local ok,r=exports.frontier_production:MarketRecipe(p.recipe)
  out.producers[id]={name=C.merchants[id].name,recipe=p.recipe,output=p.output,stock=counts,inputs=p.inputs,reserve=p.reserve,target=p.target,lines=p.lines,capacity=ok and R.capacity(C.tickSeconds,r,p)*r.quantity*3600/C.tickSeconds or nil}
 end
 out.deliveries=need(Q([[SELECT s.*,d.state,d.claimed_at,r.buyer_id, c.state AS contract_state, GREATEST(0,TIMESTAMPDIFF(SECOND,UTC_TIMESTAMP(),d.retry_at)) AS retry_seconds FROM frontier_market_supply s
 JOIN frontier_trade_deliveries d ON d.id=s.delivery_id JOIN frontier_trade_requests r ON r.id=s.request_id
 JOIN frontier_trade_contracts c ON c.id=s.contract_id
 ORDER BY s.created_at DESC,s.delivery_id LIMIT 40]]),'Supply overview unavailable')
 out.orders=need(Q([[SELECT r.id,r.buyer_id,r.item_id,r.quantity-r.settled_quantity AS remaining,r.state,
 COALESCE(a.ticks,0) AS ticks,r.active_contract,c.seller_id,d.state AS delivery_state,d.id AS delivery_id,r.last_error FROM frontier_market_procurement p JOIN frontier_trade_requests r ON r.id=p.request_id
 LEFT JOIN frontier_market_supply_age a ON a.request_id=r.id
 LEFT JOIN frontier_trade_contracts c ON c.id=r.active_contract LEFT JOIN frontier_trade_deliveries d ON d.id=c.active_delivery WHERE r.state IN ('funding','open','refund')
 ORDER BY r.expires_at LIMIT 50]]),'Order overview unavailable')
 local ok,diag=T:MarketDeliveryDiagnostics();if ok then out.worker=diag end
 local clock=S([[SELECT TIMESTAMPDIFF(SECOND,UTC_TIMESTAMP(),CURRENT_TIMESTAMP()) AS offset_seconds]])
 if clock then out.databaseOffset=tonumber(clock.offset_seconds) end
 local got,claims=T:MarketClaimDiagnostics();if got then out.claimErrors=claims end
 out.jobs=need(Q([[SELECT j.worker,j.merchant,j.item_id,j.quantity,j.unit_minor,d.state,d.claimed_at,j.delivery_id FROM frontier_market_job_deliveries j
 JOIN frontier_trade_deliveries d ON d.id=j.delivery_id ORDER BY j.created_at DESC,j.delivery_id LIMIT 40]]),'Market employment overview unavailable')
 out.manufacture=need(Q([[SELECT merchant,recipe,inputs_json,item_id,quantity,batches,state FROM frontier_market_manufacture ORDER BY created_at DESC,id LIMIT 30]]),'Manufacture overview unavailable')
 return out
end
MarketSupply={}
function MarketSupply.step(cycle,admin)
 local now=os.time()
 if retryAt and now<retryAt then return end
 local ok,e=pcall(function()
  if not nextRecovery or now>=nextRecovery then recovery();nextRecovery=os.time()+P.recoverySeconds end
  local changed=cycle and cycle~=lastCycle
  if cycle and cycle~=lastCycle then
   lastCycle=cycle
  end
  -- Auctions replace automatic offer matching.
  if admin and (not nextRead or now>=nextRead) then
   snapshot=read();nextRead=os.time()+P.adminOverviewSeconds
  end
  if snapshot then snapshot.companyMatching=MarketCommercial.diagnostics() end
 end)
 if ok then issue=nil;retryAt=nil else retryAt=os.time()+P.recoverySeconds;local msg=tostring(e);if msg~=issue then print('[frontier_market/supply] '..msg) end;issue=msg end
end
function MarketSupply.plan(id,cycle)
 local p=C.supply.producers[id];if not p then return end
 local ok,r=exports.frontier_production:MarketRecipe(p.recipe);need(ok,r);manufacture(cycle,id,p,r)
end
function MarketSupply.overview()return {data=snapshot,issue=issue and 'Supply delayed; see server console' or (not snapshot and 'Waiting for supply data' or nil)} end
