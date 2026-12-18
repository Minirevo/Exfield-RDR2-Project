-- Gathering professions reuse physical foremen and server-validated harvests.
EmploymentV2={}
local J=EmploymentV2
local Q,S,U,V=MySQL.query.await,MySQL.single.await,MySQL.update.await,MySQL.scalar.await
local core,inv,eco=exports.frontier_core,exports.frontier_inventory,exports.frontier_economy
local C=JobsConfig
local ready,industryReady,farmReady,freightReady=false,false,false,false
local active,bonusCache,hudCache={},{},{}
local nextRecovery=0
local profiles={
 mine={employer='annesburg_mine',name='Annesburg Mining Company',profession='mining',tool='pickaxe',quota=30,reward=150,
  goods={coal={'annesburg_mine',320},iron_ore={'annesburg_mine',240},gather_stone={'annesburg_mine',200},gather_copper_ore={'annesburg_metals',240},gather_gold_ore={'annesburg_metals',240}}},
 timber={employer='strawberry_mill',name='Strawberry Sawmill',profession='logging',tool='axe',quota=25,reward=120,
  goods={wood={'strawberry_mill',320}}},
 butcher={employer='strawberry_hunters',name='Strawberry Hunters and Foragers',profession='hunting',tool='knife',quota=20,reward=150,
  goods={meat={'strawberry_hunters',240},gather_pelt={'strawberry_hunters',240}}},
 fish={employer='blackwater_fish',name='Blackwater Fish Buyer',profession='fishing',tool='rod',quota=8,reward=150,
  goods={gather_fish={'blackwater_fish',160}}},
 quarry={employer='rhodes_quarry',name='Rhodes Clay and Sand Quarry',profession='clay',tool='shovel',quota=30,reward=130,
  goods={gather_clay={'rhodes_quarry',240},gather_sand={'rhodes_quarry',240}}},
 prospect={employer='annesburg_metals',name='Annesburg Metal Mines',profession='prospecting',tool='pan',quota=5,reward=160,
  goods={gather_gold_dust={'annesburg_metals',240},gather_gold_flakes={'annesburg_metals',240},gather_gold_nugget={'annesburg_metals',240}}},
 herbs={employer='valentine_herbalworks',name='Valentine Herbal Workshop',profession='herbalism',tool='sickle',quota=20,reward=120,
  goods={gather_herbs={'valentine_herbalworks',120,12}}}
}
for site,p in pairs(C.industry)do
 profiles[site]={employer=site,merchant=p.merchant,name=p.name,profession=p.profession,recipe=p.recipe,output=p.output,quantity=p.quantity,quota=p.quota,reward=p.reward,goods={[p.output]={p.merchant,180,20}},industrial=true}
end
for site,p in pairs(C.farms)do
 local goods={}
 for _,crop in ipairs(p.crops)do goods['farm_'..crop]={p.merchant,240,12} end
 for _,item in ipairs({'farm_egg','farm_milk','farm_manure','farm_wool','farm_meat'})do goods[item]={p.merchant,240,15} end
 profiles[site]={employer=p.merchant,merchant=p.merchant,name=p.name,profession='farming',quota=12,reward=180,goods=goods,farm=true}
end
for site,p in pairs(C.freight)do profiles[site]={employer=site,name=p.name,profession='transportation',quota=2,reward=800,goods={},freight=true} end
-- Applies to newly accepted/promoted contracts; active agreed contracts are untouched.
for _,p in pairs(profiles)do
 p.reward=p.industrial and EmploymentRules.industrialReward(p.recipe,p.quota,p.quantity) or math.floor(p.reward*1.5+.5)
end
local positions={
 {id='assistant',name='Assistant',level=0,rep=0,hourly=180,quality=30,slots=8},
 {id='worker',name='Worker',level=10,rep=10,hourly=240,quality=55,slots=5},
 {id='specialist',name='Specialist',level=25,rep=30,hourly=330,quality=80,slots=3},
 {id='temporary',name='Temporary assignment',level=0,rep=0,hourly=0,quality=30,slots=12}
}
local function now()return os.time()end
local function who(src)return core:GetPlayerCharacterId(src)end
local function uuid()return FrontierState and FrontierState.uuid and FrontierState.uuid() or V('SELECT LOWER(UUID())')end
local function need(ok,msg)if not ok then error(msg,0)end;return ok end
local function byEmployer(id)for k,p in pairs(profiles)do if p.employer==id then return p,k end end end
local function position(id)for _,p in ipairs(positions)do if p.id==id then return p end end end
local function rep(id,p)return tonumber(V('SELECT rating FROM frontier_employment_reputation WHERE worker=? AND employer=?',{id,p.employer})) or 0 end
local function notice(src,msg)if src and GetPlayerName(src) then TriggerClientEvent('frontier_jobs:notice',src,msg)end end
local function pending(id)
 if FarmWork and FarmWork.busy(id) then return true end
 if GetResourceState('frontier_production')=='started' and exports.frontier_production:EmploymentProductionBusy(id) then return true end
 if GetResourceState('frontier_gathering')~='started' or exports.frontier_gathering:JobsGatheringBusy(id) then return true end
 return tonumber(V('SELECT COUNT(*) FROM frontier_gather_claims WHERE character_id=? AND phase<2',{id}))>0
end
local function openShift(id)return S("SELECT * FROM frontier_employment_shifts WHERE active_worker=?",{id})end
local function activeSession(id)for _,a in pairs(active)do if a.id==id then return true end end;return false end
local function refreshBonuses(p)
 local old=bonusCache[p.employer];if old and old.expires>now() then return old.goods end
 local goods={}
 for item,g in pairs(p.goods)do
  local r=S([[SELECT q.quantity,s.cost_minor FROM frontier_inventory_containers c
  LEFT JOIN frontier_stock_quantities q ON q.container_id=c.id AND q.item_id=?
  LEFT JOIN frontier_market_v3_suppliers s ON s.merchant=? AND s.item_id=?
  WHERE c.id=?]],{item,g[1],item,'mkt_'..g[1]})
  local count=r and tonumber(r.quantity) or 0
  local cost=r and tonumber(r.cost_minor) or g[3] or 1
  goods[item]={merchant=g[1],stock=count,target=g[2],bonus=EmploymentRules.bonus(count,g[2],cost)}
 end
 bonusCache[p.employer]={expires=now()+900,goods=goods};return goods
end
local function toolFor(s,c,p)
 local q=tonumber(c.quality)
 return {employment=s.id,instance='employment:'..s.id,item='gather_'..p.tool..'_job',kind=p.tool,name=p.name..' '..p.tool,
 metadata={quality=q,uses=100,maxUses=100,condition=100,yield=q>=80 and 1.25 or q>=55 and 1.0 or .85,manufacturer=p.name}}
end
local function hudTask(src,s,p)
 if not src or not s or not p then return end
 local quota=tonumber(s.quota) or 0
 local temporary=s.kind=='temporary'
 local data={title=p.name,detail=temporary and 'Contract assignment' or 'On duty',current=temporary and (tonumber(s.contract_units) or 0) or (tonumber(s.units) or 0),total=temporary and quota or nil,earned=not temporary and (math.floor((tonumber(s.work_seconds) or 0)*(tonumber(s.hourly) or 0)/3600)+(tonumber(s.bonus) or 0)) or nil}
 local sig=table.concat({data.title,data.detail,tostring(data.current),tostring(data.total),tostring(data.earned)},'\0')
 if hudCache[src]~=sig then hudCache[src]=sig;TriggerClientEvent('frontier_hud:task',src,data) end
end
local function detach(src)
 if src then
  active[src]=nil;hudCache[src]=nil
  TriggerClientEvent('frontier_hud:task',src,false)
  if FarmWork then FarmWork.stop(src,'Duty ended') end
  if GetResourceState('frontier_inventory')=='started' then inv:EmploymentEquipment(src,false) end
 end
end
local function attach(src,s,c,p)
 hudCache[src]=nil
 active[src]={id=s.id,who=s.worker,contract=c.id,profile=p,tool=not p.industrial and not p.farm and not p.freight and toolFor(s,c,p) or nil}
 inv:EmploymentEquipment(src,not p.industrial and not p.farm and not p.freight)
 s.kind=c.kind;s.quota=c.quota;s.contract_units=c.units;hudTask(src,s,p)
end
local function advance(id)
 local s=S('SELECT * FROM frontier_employment_shifts WHERE id=?',{id})
 if not s then return false,'Shift unavailable' end
 if s.state=='funding' then
  local ok,why=eco:EmploymentPayment(id,'funding')
  if not ok then
   if why=='insufficient_funds' then U("UPDATE frontier_employment_shifts SET state='cancelled' WHERE id=? AND state='funding'",{id}) end
   return false,why
  end
  U("UPDATE frontier_employment_shifts SET state='active',started=?,last_action=? WHERE id=? AND state='funding'",{now(),now(),id})
  return true,'active'
 elseif s.state=='paying' then
  local ok,why=eco:EmploymentPayment(id,'paying');if not ok then return false,why end
  U("UPDATE frontier_employment_shifts SET state='refunding' WHERE id=? AND state='paying'",{id})
  return advance(id)
 elseif s.state=='refunding' then
  local ok,why=eco:EmploymentPayment(id,'refunding');if not ok then return false,why end
  local statements={
   {query=[[INSERT INTO frontier_employment_reputation(worker,employer,rating)
    SELECT worker,employer,LEAST(100,IF(units>0,GREATEST(1,FLOOR(units/10)),0)) FROM frontier_employment_shifts WHERE id=? AND state='refunding'
    ON DUPLICATE KEY UPDATE rating=LEAST(100,rating+VALUES(rating))]],values={id}},
   {query=[[UPDATE frontier_employment_contracts c JOIN frontier_employment_shifts s ON s.contract_id=c.id
    SET c.earned=c.earned+s.payout,c.state=IF(c.kind='temporary' AND c.units>=c.quota,'completed',c.state),s.state='done'
    WHERE s.id=? AND s.state='refunding']],values={id}}
  }
  if not MySQL.transaction.await(statements) then return false,'Settlement pending' end
 if tonumber(s.payout)>0 then if GetResourceState('frontier_character')=='started' then pcall(function()exports.frontier_character:QuestProgress(s.worker,'job_paid')end)end end
  return true,'done'
 end
 return true,s.state
end
local function endShift(s,src)
 local a=src and active[src]
 if a then a.closing=true end
 if pending(s.worker) then if a then a.closing=false end;return false,'Finish current work or /gatherrecover first.' end
 local profile=byEmployer(s.employer)
 if profile and profile.freight then
  if GetResourceState('frontier_logistics')~='started' then if a then a.closing=false end;return false,'Logistics unavailable; duty settlement will retry' end
  local called,ok,msg=pcall(function()return exports.frontier_logistics:CloseEmploymentShift(s.id,s.worker)end)
  if not called or not ok then if a then a.closing=false end;return false,called and msg or tostring(ok) end
 end
 local n=U([[UPDATE frontier_employment_shifts s JOIN frontier_employment_contracts c ON c.id=s.contract_id
 SET s.payout=IF(c.kind='temporary',IF(c.units>=c.quota,c.reward,0),FLOOR(s.work_seconds*s.hourly/3600)+s.bonus),s.state='paying'
 WHERE s.id=? AND s.state='active']],{s.id})
 if n~=1 and n~=2 then if a then a.closing=false end;return false,'Shift changed' end
 detach(src)
 local ok,why=advance(s.id)
 return ok,ok and 'Duty ended. Earned wages paid in cash; unused budget returned.' or 'Duty ended. Payment pending: '..tostring(why)
end
local function resignation(c)
 local amount=tonumber(c.penalty)
 if amount>0 then
  local cash=tonumber(V([[SELECT id FROM frontier_economy_accounts WHERE owner_type='character' AND owner_id=? AND account_type='cash' AND currency='USD']],{c.worker}))
  if not cash then return false,'Cash unavailable' end
  local ok,why=eco:DebitAccount(cash,amount,{key='employment:quit:'..c.id,reason='Early employment termination',reference=c.id})
  if not ok then
   if why=='insufficient_funds' then U("UPDATE frontier_employment_contracts SET state='hired',penalty=0 WHERE id=? AND state='resigning'",{c.id}) end
   return false,why
  end
 end
 U("UPDATE frontier_employment_contracts SET state='resigned' WHERE id=? AND state='resigning'",{c.id})
 return true,'Employment ended.'
end
function J.view(src,v)
 if not ready then return {unavailable=true} end
 local out={contracts={},vacancies={},history={},employers={},active=false}
 for site,p in pairs(profiles)do if (not p.industrial or industryReady) and (not p.farm or farmReady) and (not p.freight or freightReady) then out.employers[#out.employers+1]={site=site,name=p.name,profession=p.profession,location=C.employers[site].name,industrial=p.industrial,farm=p.farm,freight=p.freight} end end
 table.sort(out.employers,function(a,b)return a.name<b.name end)
 local shift=openShift(v.who)
 if shift then
  out.active=shift
  local p,site=byEmployer(shift.employer);if p then shift.name=p.name;shift.site=site;shift.industrial=p.industrial;shift.farm=p.farm;shift.freight=p.freight;shift.recipe=p.recipe;shift.output=p.output;shift.quantity=p.quantity end
  local c=S('SELECT kind,quota,units,reward FROM frontier_employment_contracts WHERE id=?',{shift.contract_id})
  if c then shift.kind=c.kind;shift.quota=c.quota;shift.contract_units=c.units;shift.reward=c.reward end
 end
 local rows=Q("SELECT * FROM frontier_employment_contracts WHERE worker=? AND state IN ('hired','resigning') ORDER BY created",{v.who})
 if #rows>0 then if GetResourceState('frontier_character')=='started' then pcall(function()exports.frontier_character:QuestProgress(v.who,'job_hired')end)end end
 if shift and shift.state=='active' then if GetResourceState('frontier_character')=='started' then pcall(function()exports.frontier_character:QuestProgress(v.who,'job_duty')end)end end
 for _,c in ipairs(rows)do
  local p,site=byEmployer(c.employer)
  if p then
   c.site=site;c.name=p.name;c.industrial=p.industrial;c.farm=p.farm;c.freight=p.freight;c.title=position(c.position_id).name;c.reputation=rep(v.who,p)
   c.demand=(p.farm or p.freight) and {} or refreshBonuses(p);if p.industrial then
    c.batchBonus=EmploymentRules.industryBonus(c.demand[p.output].bonus,p.quantity,40,EmploymentRules.industrialRounds(p.recipe))
    if not shift or shift.contract_id~=c.id then
     if c.kind=='permanent' then c.hourly=math.max(tonumber(c.hourly),EmploymentRules.industrialHourly(c.position_id)) else c.reward=math.max(tonumber(c.reward),p.reward) end
    end
   end
   if p.freight and (not shift or shift.contract_id~=c.id) then if c.kind=='permanent' then c.hourly=math.max(tonumber(c.hourly),EmploymentRules.freightHourly(c.position_id))else c.reward=math.max(tonumber(c.reward),p.reward)end end
   c.fee=c.kind=='permanent' and EmploymentRules.fee(tonumber(c.hourly),tonumber(c.work_seconds)) or 0
   out.contracts[#out.contracts+1]=c
  end
 end
 out.history=Q([[SELECT c.id,c.employer,c.profession,c.kind,c.state,c.units,c.earned,c.penalty,c.work_seconds FROM frontier_employment_contracts c
 WHERE worker=? AND state NOT IN ('hired','resigning') ORDER BY created DESC LIMIT 25]],{v.who})
 if v.mode=='board' or v.mode=='employer' then
  for site,p in pairs(profiles)do if (not p.industrial or industryReady) and (not p.farm or farmReady) and (not p.freight or freightReady) and (v.mode=='board' or v.place==site) then
   local ok,skill=exports.frontier_skills:GetSkill(src,p.profession);local level=ok and tonumber(skill.level) or -1
   local rating=rep(v.who,p)
   for _,pos in ipairs(positions)do
    local occupied=tonumber(V("SELECT COUNT(*) FROM frontier_employment_contracts WHERE employer=? AND position_id=? AND state IN ('hired','resigning')",{p.employer,pos.id})) or pos.slots
    out.vacancies[#out.vacancies+1]={site=site,employer=p.name,profession=p.profession,farm=p.farm,freight=p.freight,id=pos.id,title=pos.name,level=pos.level,reputation=pos.rep,
     hourly=p.freight and EmploymentRules.freightHourly(pos.id) or p.industrial and EmploymentRules.industrialHourly(pos.id) or pos.hourly,industrial=p.industrial,quality=pos.quality,available=math.max(0,pos.slots-occupied),eligible=level>=pos.level and rating>=pos.rep,
     quota=pos.id=='temporary' and p.quota or 0,reward=pos.id=='temporary' and p.reward or 0}
   end
  end end
 end
 return out
end
function J.action(src,v,op,d)
 need(ready,'Employment V2 unavailable; apply migration.')
 local id=v.who
 need(who(src)==id,'Character changed')
 if op=='v2Hire' then
  local p,site=profiles[v.place],v.place
  local pos=position(d.position)
  need(v.mode=='employer' and p and pos,'Visit the hiring foreman.')
  need(not p.industrial or industryReady,'Industrial employment unavailable; apply migration 004.')
  need(not p.farm or farmReady,'Farm employment unavailable; apply migration 005.')
  need(not p.freight or (freightReady and GetResourceState('frontier_logistics')=='started'),'Freight employment unavailable; apply migration 006.')
  local ok,at=inv:GetJobsPosition(src);need(ok and JobsRules.near(at,C.employers[site],C.employerReach),'Visit the hiring foreman.')
  local got,skill=exports.frontier_skills:GetSkill(src,p.profession)
  need(got and skill.level>=pos.level and rep(id,p)>=pos.rep,'Skill or employer reputation too low.')
  local count=tonumber(V("SELECT COUNT(*) FROM frontier_employment_contracts WHERE employer=? AND position_id=? AND state IN ('hired','resigning')",{p.employer,pos.id}))
  need(count and count<pos.slots,'Vacancy filled.')
  local kind=pos.id=='temporary' and 'temporary' or 'permanent'
  local hourly=p.freight and EmploymentRules.freightHourly(pos.id) or p.industrial and EmploymentRules.industrialHourly(pos.id) or pos.hourly
  local existing=S("SELECT id,state,hourly FROM frontier_employment_contracts WHERE worker=? AND employer=? AND kind=? AND state IN ('hired','resigning')",{id,p.employer,kind})
  if existing then
   need(kind=='permanent' and existing.state=='hired' and hourly>tonumber(existing.hourly),'Already employed in this category.')
   need(not openShift(id),'End duty before changing position.')
   U("UPDATE frontier_employment_contracts SET position_id=?,hourly=?,quality=? WHERE id=? AND state='hired'",{pos.id,hourly,pos.quality,existing.id})
   return 'Promoted. No termination fee applies.'
  end
  U([[INSERT INTO frontier_employment_contracts(id,worker,employer,profession,position_id,kind,hourly,quality,quota,reward,created)
   VALUES(?,?,?,?,?,?,?,?,?,?,?)]],{uuid(),id,p.employer,p.profession,pos.id,kind,hourly,pos.quality,kind=='temporary' and p.quota or 0,kind=='temporary' and p.reward or 0,now()})
  if GetResourceState('frontier_character')=='started' then pcall(function()exports.frontier_character:QuestProgress(id,'job_hired')end)end
  return 'Contract accepted. Enter duty from My Jobs anywhere.'
 end
 if op=='v2End' then
  local s=need(openShift(id),'Not on duty.')
  need(s.state=='active','Payment is processing.')
  local ok,msg=endShift(s,src);return msg
 end
 need(JobsRules.uuid(d.id),'Invalid contract')
 local c=need(S("SELECT * FROM frontier_employment_contracts WHERE id=? AND worker=? AND state='hired'",{d.id,id}),'Contract unavailable.')
 if op=='v2Start' then
  need(not openShift(id),'Another duty or payment is active.')
  need(not pending(id),'Finish current work or /gatherrecover first.')
  need(not S("SELECT id FROM frontier_jobs_contracts WHERE worker=? AND state IN ('active','loaning','delivering','paying','returning','submitted') LIMIT 1",{id}),'Finish your existing job first.')
  local p=need(byEmployer(c.employer),'Employer unavailable.')
  need(not p.industrial or (industryReady and GetResourceState('frontier_production')=='started'),'Industrial employment unavailable.')
  need(not p.farm or farmReady,'Farm employment unavailable.')
  need(not p.freight or (freightReady and GetResourceState('frontier_logistics')=='started'),'Freight employment unavailable.')
  local alive=inv:GetJobsPosition(src);need(alive,'Cannot enter duty right now.')
  local got,a=eco:GetCharacterAccounts(src);need(got and a.characterId==id,'Cash account unavailable.')
  local bank=tonumber(V("SELECT id FROM frontier_economy_accounts WHERE owner_type='market_merchant' AND owner_id=? AND account_type='bank' AND currency='USD'",{p.merchant or p.employer}))
  need(bank,'Employer account unavailable.')
  -- Upgrade existing NPC industrial contracts only before a new shift; never rewrite a funded escrow.
  if p.industrial or p.freight then
   local hourly=math.max(tonumber(c.hourly),p.freight and EmploymentRules.freightHourly(c.position_id) or EmploymentRules.industrialHourly(c.position_id));local reward=c.kind=='temporary' and math.max(tonumber(c.reward),p.reward) or tonumber(c.reward)
   need(U("UPDATE frontier_employment_contracts SET hourly=?,reward=? WHERE id=? AND state='hired'",{hourly,reward,c.id})~=nil,'Contract rate update failed.')
   c.hourly=hourly;c.reward=reward
  end
  local sid=uuid();local t=now()
  U([[INSERT INTO frontier_employment_shifts(id,contract_id,worker,employer,bank_id,cash_id,budget,hourly,started,last_action)
   VALUES(?,?,?,?,?,?,?,?,?,?)]],{sid,c.id,id,p.employer,bank,a.cash.id,c.kind=='temporary' and tonumber(c.reward) or (p.freight and EmploymentRules.freightBudget or p.industrial and EmploymentRules.industrialBudget or 900),tonumber(c.hourly),t,t})
  local paid,state=advance(sid);need(paid and state=='active','Employer funding unavailable: '..tostring(state))
  local s=S('SELECT * FROM frontier_employment_shifts WHERE id=?',{sid})
  if who(src)~=id or pending(id) then return 'Duty saved but not equipped. End duty and retry.' end
  attach(src,s,c,p)
  if GetResourceState('frontier_character')=='started' then pcall(function()exports.frontier_character:QuestProgress(id,'job_duty')end)end
  return p.freight and 'On duty. Visit the freight yard and open Company freight work or /freightwork to collect your wagon and team.' or p.farm and 'On duty. Visit the farm foreman and select Start farm work or /farmwork.' or p.industrial and 'On duty. Travel to the workplace and use Start production in My Jobs or /industry.' or 'On duty. Company tool equipped; resources go directly to employer.'
 elseif op=='v2Quit' then
  need(not openShift(id),'End duty before resigning.')
  if c.kind=='temporary' then
   U("UPDATE frontier_employment_contracts SET state='cancelled' WHERE id=? AND state='hired'",{c.id});return 'Assignment cancelled; delivered resources remain with employer.'
  end
  local fee=EmploymentRules.fee(tonumber(c.hourly),tonumber(c.work_seconds))
  U("UPDATE frontier_employment_contracts SET state='resigning',penalty=? WHERE id=? AND state='hired'",{fee,c.id})
  c.penalty=fee
  local ok,msg=resignation(c);return ok and msg or 'Resignation pending or refused: '..tostring(msg)
 end
 error('Unknown employment action.',0)
end
function J.isActive(id)
 return ready and openShift(id)~=nil
end
exports('EmploymentTool',function(src)
 local r=GetInvokingResource()
 if r~='frontier_inventory' and r~='frontier_gathering' then return nil end
 local a=active[src]
 if a and who(src)==a.who then return a.tool end
end)
exports('EmploymentHarvest',function(src,id,d,key,preview)
 if GetInvokingResource()~='frontier_gathering' or not ready or type(d)~='table' or not JobsRules.uuid(d.employment) then return false,'employment_unavailable' end
 if who(src)~=id then return false,'character_changed' end
 local s=S([[SELECT s.*,c.profession,c.kind,c.quota,c.units AS contract_units FROM frontier_employment_shifts s
 JOIN frontier_employment_contracts c ON c.id=s.contract_id WHERE s.id=? AND s.worker=?]],{d.employment,id})
 if not s then return false,'employment_unavailable' end
 local p=byEmployer(s.employer)
 if not p or p.industrial or p.farm or p.freight or d.kind~=p.tool then return false,'invalid_work' end
 if preview then
  local a=active[src]
  if not a or a.closing or a.id~=s.id or s.state~='active' or a.who~=id then return false,'not_on_duty' end
  if s.kind=='temporary' and tonumber(s.contract_units)>=tonumber(s.quota) then return false,'assignment_complete' end
 end
 local claim=type(key)=='string' and key:match('^gather:(.+)$')
 if not preview and not EmploymentRules.claimId(claim) then return false,'invalid_work' end
 -- An empty gold pan is a valid XP claim, but produces no stock or verified wage.
 if EmploymentRules.emptyPan(p.profession,d) then return true,{bonus=0,extraBonus=0,at=now()} end
 local g=p.goods[d.item]
 if not g or not JobsRules.integer(d.count,1,100) or not EmploymentRules.validExtra(p.profession,d) then return false,'invalid_work' end
 local extra=d.extra
 if preview then
  local bonuses=refreshBonuses(p)
  local bonus=s.kind=='permanent' and math.min(100,bonuses[d.item].bonus) or 0
  local extraBonus=extra and s.kind=='permanent' and math.min(100,bonuses[extra.item].bonus) or 0
  local t=now()
  if s.kind=='permanent' and EmploymentRules.payout(tonumber(s.hourly),tonumber(s.work_seconds)+EmploymentRules.elapsed(tonumber(s.last_action),t),tonumber(s.bonus)+bonus*d.count+extraBonus*(extra and extra.count or 0))>tonumber(s.budget) then return false,'Shift budget reached; end duty and start a new shift.' end
  if d.final then
   local stock=S([[SELECT c.id,COALESCE(q.quantity,0) AS quantity,c.weight_limit,
   (SELECT COALESCE(SUM(x.quantity*i.grams),0) FROM frontier_stock_quantities x JOIN frontier_inventory_items i ON i.id=x.item_id WHERE x.container_id=c.id) AS weight,
   (SELECT grams FROM frontier_inventory_items WHERE id=?) AS grams
   FROM frontier_inventory_containers c LEFT JOIN frontier_stock_quantities q ON q.container_id=c.id AND q.item_id=? WHERE c.id=?]],{d.item,d.item,'mkt_'..g[1]})
   if not stock or not stock.grams or tonumber(stock.quantity)+d.count>1000 then return false,'Employer stock full; try again later.' end
   local added=d.count*tonumber(stock.grams)
   if extra then
    local x=S([[SELECT i.grams,COALESCE(q.quantity,0) AS quantity FROM frontier_inventory_items i
     LEFT JOIN frontier_stock_quantities q ON q.item_id=i.id AND q.container_id=? WHERE i.id=?]],{'mkt_'..g[1],extra.item})
    if not x or tonumber(x.quantity)+extra.count>1000 then return false,'Employer stock full; try again later.' end
    added=added+extra.count*tonumber(x.grams)
   end
   if tonumber(stock.weight)+added>tonumber(stock.weight_limit) then return false,'Employer stock full; try again later.' end
  end
  return true,{bonus=bonus,extraBonus=extraBonus,at=t}
 end
 if not JobsRules.integer(d.employment_bonus,0,100) or not JobsRules.integer(d.employment_at,1,now()) or (extra and not JobsRules.integer(d.employment_extra_bonus,0,100)) then return false,'invalid_work' end
 local rows=Q('CALL frontier_employment_harvest_v3(?,?,?,?,?,?,?,?)',{claim,s.id,id,g[1],d.item,d.count,d.employment_bonus,d.employment_at})
 local r=rows and rows[1] and rows[1][1]
 return r and r.code=='ok' or false,r and r.code or 'database_error'
end)
function J.farmAssignment(src)
 if not ready or not farmReady then return false,'Farm employment unavailable' end
 local a=active[src]
 if not a or not a.profile.farm or a.closing or who(src)~=a.who then return false,'Enter farm duty first' end
 local p,site=byEmployer(a.profile.employer)
 local ok,at=inv:GetJobsPosition(src)
 if not ok or not JobsRules.near(at,C.employers[site],C.employerReach) then return false,'Return to your farm foreman' end
 local s=S([[SELECT s.*,c.kind,c.quota,c.units AS contract_units,c.quality FROM frontier_employment_shifts s
 JOIN frontier_employment_contracts c ON c.id=s.contract_id WHERE s.id=? AND s.worker=? AND s.state='active']],{a.id,a.who})
 if not s or active[src]~=a or a.closing or who(src)~=a.who then return false,'Duty unavailable' end
 if s.kind=='temporary' and tonumber(s.contract_units)>=tonumber(s.quota) then return false,'Assignment complete; end duty' end
 local remaining=0
 if s.kind=='permanent' then
  remaining=tonumber(s.budget)-EmploymentRules.payout(tonumber(s.hourly),tonumber(s.work_seconds)+30,tonumber(s.bonus))
  if remaining<1 then return false,'Shift budget reached; end duty and start a new shift' end
 end
 local got,skill=exports.frontier_skills:GetSkill(src,'farming')
 return true,{shift=s.id,worker=a.who,merchant=p.merchant,name=p.name,kind=s.kind,remaining=remaining,quality=tonumber(s.quality),level=got and tonumber(skill.level) or 1}
end
exports('LogisticsAssignment',function(src)
 if GetInvokingResource()~='frontier_logistics' or not ready or not freightReady then return false,'Freight employment unavailable' end
 local a=active[src]
 if not a or not a.profile.freight or a.closing or who(src)~=a.who then return false,'Enter freight company duty in My Jobs first' end
 local s=S([[SELECT s.*,c.kind,c.quota,c.units AS contract_units FROM frontier_employment_shifts s
 JOIN frontier_employment_contracts c ON c.id=s.contract_id WHERE s.id=? AND s.worker=? AND s.state='active' AND c.profession='transportation']],{a.id,a.who})
 if not s or active[src]~=a or a.closing or who(src)~=a.who then return false,'Duty unavailable' end
 return true,s
end)
exports('IndustrialAssignment',function(src)
 if GetInvokingResource()~='frontier_production' or not ready or not industryReady then return false,'Industrial employment unavailable' end
 local a=active[src]
 if not a or not a.profile.industrial or a.closing or who(src)~=a.who then return false,'Enter industrial duty first' end
 local p=a.profile
 local ok,at=inv:GetJobsPosition(src)
 if not ok or not JobsRules.near(at,C.employers[p.employer],C.employerReach) then return false,'Visit your employer workplace first' end
 local s=S([[SELECT s.*,c.kind,c.quota,c.units AS contract_units,c.quality FROM frontier_employment_shifts s
 JOIN frontier_employment_contracts c ON c.id=s.contract_id WHERE s.id=? AND s.worker=? AND s.state='active']],{a.id,a.who})
 if not s or a.closing or active[src]~=a or who(src)~=a.who then return false,'Duty unavailable' end
 if s.kind=='temporary' and tonumber(s.contract_units)>=tonumber(s.quota) then return false,'Assignment complete; end duty' end
 local stock=refreshBonuses(p)[p.output]
 local bonus=0
 if s.kind=='permanent' then
  local base=EmploymentRules.payout(tonumber(s.hourly),tonumber(s.work_seconds)+EmploymentRules.elapsed(tonumber(s.last_action),now()),tonumber(s.bonus))
  local remaining=tonumber(s.budget)-base
  if remaining<1 then return false,'Shift budget reached; end duty and start a new shift' end
  bonus=EmploymentRules.industryBonus(stock.bonus,p.quantity,remaining,EmploymentRules.industrialRounds(p.recipe))
 end
 return true,{shift=s.id,worker=a.who,merchant=p.merchant,recipe=p.recipe,output=p.output,quantity=p.quantity,profession=p.profession,quality=tonumber(s.quality),bonus=bonus}
end)
exports('IndustrialDuty',function(src)
 local r=GetInvokingResource();if r~='frontier_production' and r~='frontier_gathering' then return false end
 local a=active[src];return a and (a.profile.industrial==true or a.profile.farm==true or a.profile.freight==true) and who(src)==a.who or false
end)
AddEventHandler('playerDropped',function()active[source]=nil;hudCache[source]=nil;if FarmWork then FarmWork.stop(source,'Disconnected',true) end end)
AddEventHandler('onResourceStop',function(r)if r==GetCurrentResourceName() then for src in pairs(active)do detach(src)end end end)
exports('MarketEmploymentOutput',function(merchant,from,to)
 if GetInvokingResource()~='frontier_market' or not ready then return {} end
 if not ({strawberry_mill=true,annesburg_mine=true,annesburg_metals=true,strawberry_hunters=true,blackwater_fish=true,rhodes_quarry=true,emerald_ranch_farm=true,rhodes_fields=true})[merchant] then return {} end
 local result={}
 for _,r in ipairs(Q([[SELECT item_id,SUM(quantity) AS quantity FROM frontier_employment_harvests WHERE merchant=? AND created>=? AND created<? GROUP BY item_id]],{merchant,from,to}) or {})do result[r.item_id]=tonumber(r.quantity) or 0 end
 return result
end)
exports('MarketIndustryReserve',function(merchant)
 if GetInvokingResource()~='frontier_market' or not industryReady or type(merchant)~='string' then return 0 end
 if not profiles['ind_'..merchant] then return 0 end
 for _,a in pairs(active)do if a.profile.industrial and a.profile.merchant==merchant and not a.closing then return 5 end end
 return 3
end)
exports('MarketIndustryOutput',function(merchant,item,from,to)
 if GetInvokingResource()~='frontier_market' or not industryReady then return 0 end
 return tonumber(V([[SELECT COALESCE(SUM(h.quantity),0) FROM frontier_employment_harvests h
 JOIN frontier_employment_industry_xp x ON x.id=h.claim_id
 WHERE h.merchant=? AND h.item_id=? AND h.created>=? AND h.created<?]],{merchant,item,from,to})) or 0
end)
function J.tick()
 if not ready or now()<nextRecovery then return end
 nextRecovery=now()+15
 if farmReady and FarmWork then local ok,err=pcall(FarmWork.tick);if not ok then print('[frontier_jobs/farm] Recovery: '..tostring(err)) end end
 -- Only active player sessions and indexed unsettled shifts; no NPC worker simulation.
 local sessions={}
 for src,a in pairs(active)do sessions[#sessions+1]={src=src,session=a} end
 -- Bounded batched active-session reads, not one round trip per employee.
 for first=1,#sessions,32 do
  local ids,marks={},{}
  local last=math.min(#sessions,first+31)
  for i=first,last do ids[#ids+1]=sessions[i].session.id;marks[#marks+1]='?' end
  local rows=assert(Q('SELECT s.*,c.kind,c.quota,c.units AS contract_units FROM frontier_employment_shifts s JOIN frontier_employment_contracts c ON c.id=s.contract_id WHERE s.id IN ('..table.concat(marks,',')..')',ids))
  local byId={};for _,s in ipairs(rows)do byId[s.id]=s end
  for i=first,last do
   local src,a=sessions[i].src,sessions[i].session
   if active[src]==a then
    local s=byId[a.id]
    if not s or s.state~='active' then detach(src)
    elseif who(src)~=a.who or not inv:GetJobsPosition(src) or now()-tonumber(s.last_action)>=(a.profile.freight and 7200 or 900) or (s.kind=='temporary' and tonumber(s.contract_units)>=tonumber(s.quota)) then
     local ok,msg=endShift(s,src);if ok then notice(src,msg) end
    else hudTask(src,s,a.profile) end
   end
  end
 end
 for _,s in ipairs(FrontierState.scan("SELECT * FROM frontier_employment_shifts WHERE state IN ('funding','active','paying','refunding') AND next_attempt<=UNIX_TIMESTAMP() ORDER BY next_attempt,id LIMIT 40",nil,30))do
  if not activeSession(s.id) then
   if s.state=='active' then endShift(s,nil) else advance(s.id) end
  end
  U("UPDATE frontier_employment_shifts SET next_attempt=? WHERE id=? AND state IN ('funding','active','paying','refunding')",{now()+30,s.id})
 end
 for _,c in ipairs(FrontierState.scan("SELECT * FROM frontier_employment_contracts WHERE state='resigning' ORDER BY created LIMIT 10"))do resignation(c) end
 FrontierState.maintenance([[UPDATE frontier_employment_contracts c SET state='cancelled' WHERE kind='temporary' AND state='hired' AND created<UNIX_TIMESTAMP()-86400
 AND NOT EXISTS(SELECT 1 FROM frontier_employment_shifts s WHERE s.contract_id=c.id AND s.state IN ('funding','active','paying','refunding')) LIMIT 20]],nil,300)
end
MySQL.ready(function()
 local ok,e=pcall(function() S('SELECT id FROM frontier_employment_contracts LIMIT 1');S('SELECT id FROM frontier_employment_shifts LIMIT 1');S('SELECT claim_id FROM frontier_employment_harvests LIMIT 1');assert(tonumber(V([[SELECT COUNT(*) FROM information_schema.ROUTINES WHERE ROUTINE_SCHEMA=DATABASE() AND ROUTINE_NAME='frontier_employment_harvest_v3' AND ROUTINE_TYPE='PROCEDURE']]))==1,'Apply sql/003_employment_gathering.sql') end)
 ready=ok
 if ready then local got,n=pcall(V,[[SELECT COUNT(*) FROM information_schema.ROUTINES WHERE ROUTINE_SCHEMA=DATABASE() AND ROUTINE_NAME='frontier_employment_industry_finish' AND ROUTINE_TYPE='PROCEDURE']]);industryReady=got and tonumber(n)==1;if not industryReady then print('[frontier_jobs/v2] Industry disabled: apply sql/004_industrial_employment.sql') end end
 if ready then
  local got,n=pcall(V,[[SELECT COUNT(*) FROM information_schema.ROUTINES WHERE ROUTINE_SCHEMA=DATABASE() AND ROUTINE_NAME='frontier_employment_farm_finish' AND ROUTINE_TYPE='PROCEDURE']])
  farmReady=got and tonumber(n)==1
  if not farmReady then print('[frontier_jobs/v2] Farm employment disabled: apply sql/005_agricultural_employment.sql') end
 end
 if ready then
  local got,n=pcall(V,[[SELECT COUNT(*) FROM information_schema.ROUTINES WHERE ROUTINE_SCHEMA=DATABASE() AND ROUTINE_NAME='frontier_employment_transport_finish']])
  freightReady=got and tonumber(n)==1
  if not freightReady then print('[frontier_jobs/v2] Freight employment disabled: apply sql/006_logistics_employment.sql') end
 end
 if not ok then print('[frontier_jobs/v2] Apply sql/002_employment_v2.sql and 003_employment_gathering.sql: '..tostring(e)) else print('[frontier_jobs/v2] Gathering employment ready; industry='..tostring(industryReady)) end
end)
