local C=BusinessConfig
local core,eco,inv=exports.frontier_core,exports.frontier_economy,exports.frontier_inventory
local Q,U,S=MySQL.query.await,MySQL.update.await,MySQL.single.await
local Scan=FrontierState and FrontierState.scan or Q
local Snapshot=FrontierState and FrontierState.snapshot or Q
local ready,busy=false,false
local licenseLocks,licenseActive={},0
local function businessBusy() return busy or licenseActive>0 end
local workplaceReady=false
local commerceReady=false
local hospitalityReady=false
local companyDuty={}
local WR=BusinessWorkplaceRules
local H3=FrontierHospitalityV3
local productionGrant
local sessions={}
local specialtyWanted,sectionWanted={},{}
local fixtureAction,fixtureView,retailStep,fixtureInfo,receipt,tradeReceipts,tradeAction,tradeView,liquidate,stockView,historyView,venueDirectory,openDirectoryVenue
local function now() return os.time() end
local function uuid()
 -- Keep UUID() as text across oxmysql's MySQL driver; CHAR()/SPACE() in
 -- the previous SQL expression produced a binary Buffer instead of a string.
 local raw=FrontierState and FrontierState.uuid() or MySQL.scalar.await('SELECT UUID()')
 if type(raw)~='string' then error('Business UUID unavailable: expected SQL text',0) end
 local id=raw:gsub('-',''):lower()
 if #id~=32 or not id:match('^[a-f0-9]+$') then error('Invalid business UUID',0) end
 return id
end
local function encode(v) return json.encode(v) end
local function decode(v) return json.decode(v) end
local function cid(src) return core:GetPlayerCharacterId(src) end
local function integer(n,lo,hi) return type(n)=='number' and n==n and n%1==0 and n>=lo and n<=hi end
local function str(v,n) return type(v)=='string' and #v>0 and #v<=n and utf8.len(v) and not v:find('%c') end
local function company(id) if type(id)=='string' then return S('SELECT * FROM fb_companies WHERE id=?',{id}) end end
local function shares(id) return Q('SELECT character_id,units FROM fb_shares WHERE company_id=? ORDER BY character_id',{id}) end
local function isOwner(id,who) return MySQL.scalar.await('SELECT units FROM fb_shares WHERE company_id=? AND character_id=?',{id,who}) end
local function employee(who) return S('SELECT e.*,r.level_no,r.wage,r.rights,r.name AS rank_name FROM fb_employees e JOIN fb_ranks r ON r.id=e.rank_id WHERE e.character_id=?',{who}) end
local function allowed(b,who,perm)
 if not b or b.status~='active' or not who then return false end
 if isOwner(b.id,who) then return true end
 local e=employee(who);return e and e.company_id==b.id and decode(e.rights)[perm]==true or false
end
local function log(id,who,a,d) Q('INSERT INTO fb_logs(company_id,actor,action,detail,created) VALUES(?,?,?,?,?)',{id,who,a,encode(d),now()}) end
local function tell(src,msg) TriggerClientEvent('frontier_business:notice',src,msg) end
local function requireThat(ok,msg) if not ok then error(msg or 'Denied',0) end end
local function bank(who) return tonumber(MySQL.scalar.await("SELECT id FROM frontier_economy_accounts WHERE owner_type='character' AND owner_id=? AND account_type='bank' AND currency='USD'",{who})) end
local function account(b) return tonumber(b.account_id) end
local function position(src) local p=GetPlayerPed(src);if p==0 or GetPlayerRoutingBucket(src)~=0 then return end;return GetEntityCoords(p) end
local function near(src,p,r) local v=position(src);return v and (v.x-p.x)^2+(v.y-p.y)^2+(v.z-p.z)^2<=r*r end
local function office(src) for _,p in ipairs(C.offices) do if near(src,p,C.officeDistance) then return true end end end
local function job(kind,p,extra)
 local id=uuid();local statements={{query='INSERT INTO fb_jobs(id,kind,payload,created) VALUES(?,?,?,?)',values={id,kind,encode(p),now()}}}
 if p.proposal then statements[#statements+1]={query="UPDATE fb_proposals SET status='executing' WHERE id=? AND status='open'",values={p.proposal}} end
 for _,v in ipairs(extra or {}) do statements[#statements+1]=v end
 requireThat(MySQL.transaction.await(statements),'Could not persist operation');return id
end
local function transfer(j,from,to,amount,suffix)
 local opts={key='business:'..j..':'..(suffix or 'pay'),reason='Frontier business',reference=j}
 if to then return eco:TransferAccounts(from,to,amount,opts) end
 return eco:DebitAccount(from,amount,opts)
end
local function finish(j) U('DELETE FROM fb_jobs WHERE id=?',{j}) end
local function definite(e) return e=='insufficient_funds' end
local function tx(statements) requireThat(MySQL.transaction.await(statements),'Database transaction failed') end
local function sql(q,v) return {query=q,values=v} end
local function archiveStatements(id)
 return {sql("UPDATE fb_companies SET status='archived',archived_at=? WHERE id=? AND status='liquidating'",{now(),id}),sql("DELETE p FROM fb_prices p JOIN fb_fixtures f ON f.id=p.fixture_id WHERE f.owner_type='company' AND f.owner_id=?",{id}),sql("DELETE FROM fb_fixtures WHERE owner_type='company' AND owner_id=?",{id}),sql('DELETE FROM fb_locations WHERE company_id=?',{id}),sql('DELETE FROM fb_invites WHERE company_id=?',{id}),sql("UPDATE fb_proposals SET status='expired' WHERE company_id=? AND status='open'",{id})}
end
local function process(j)
 local p=decode(j.payload);local b=p.company and company(p.company)
 if j.kind=='register' then
  local ok,e=transfer(j.id,p.bank,nil,p.fee or C.registration)
  if not ok then if definite(e) then finish(j.id) end;return end
  Q("INSERT IGNORE INTO frontier_economy_accounts(owner_type,owner_id,account_type,currency) VALUES('business',?,'bank','USD')",{p.id})
  local a=tonumber(MySQL.scalar.await("SELECT id FROM frontier_economy_accounts WHERE owner_type='business' AND owner_id=? AND account_type='bank'",{p.id}))
  tx({sql("INSERT INTO fb_companies(id,name,description,account_id,status,created,next_tax,next_dividend) VALUES(?,?,?,?,'active',?,?,?)",{p.id,p.name,p.description,a,j.created,j.created+C.week,j.created+C.week}),sql('INSERT INTO fb_shares VALUES(?,?,10000)',{p.id,p.actor}),sql('DELETE FROM fb_jobs WHERE id=?',{j.id})})
 if GetResourceState('frontier_character')=='started' then pcall(function()exports.frontier_character:QuestProgress(p.actor,'company_register')end)end
 elseif j.kind=='payroll' then
  local ok,e=eco:TransferBusinessBatch(j.id,p.from,{{to=p.to,amount=p.amount}},0,true)
  if not ok and not definite(e) and e~='balance_limit' then return end
  tx({sql('INSERT INTO fb_logs(company_id,actor,action,detail,created) VALUES(?,?,?,?,?)',{p.company,p.actor,ok and 'paycheck' or 'paycheck_skipped',encode({amount=p.amount,reason=not ok and e or nil,operation=j.id}),now()}),sql('DELETE FROM fb_jobs WHERE id=?',{j.id})})
  for src,s in pairs(core:GetPlayers()) do if s.frontierCharacterId==p.actor then tell(s.source or src,ok and ('Paycheck received: '..string.format('%.2f USD',p.amount/100)) or ('Paycheck skipped: '..tostring(e))) end end
 elseif j.kind=='transfer' or j.kind=='tax' or j.kind=='license' or j.kind=='share' or j.kind=='distribution' or j.kind=='finalTax' then
  if j.kind=='distribution' then
   local ok,e=eco:TransferBusinessBatch(j.id,p.from,p.payments,p.reserve or 0,false)
   if not ok then
    if not p.closing and (definite(e) or e=='balance_limit') then
     local failed={sql('INSERT INTO fb_logs(company_id,actor,action,detail,created) VALUES(?,?,?,?,?)',{p.company,'system','distribution_failed',encode({operation=j.id,reason=e}),now()}),sql('DELETE FROM fb_jobs WHERE id=?',{j.id})}
     if p.proposal then failed[#failed+1]=sql("UPDATE fb_proposals SET status='failed' WHERE id=?",{p.proposal}) end
     tx(failed)
    end
    return
   end
  else
   local ok,e=transfer(j.id,p.from,p.to,p.amount)
   if not ok then
    if definite(e) or e=='balance_limit' then
     local failed={sql('DELETE FROM fb_jobs WHERE id=?',{j.id})}
     if p.proposal then failed[#failed+1]=sql("UPDATE fb_proposals SET status='failed' WHERE id=?",{p.proposal}) end
     if p.company then failed[#failed+1]=sql('INSERT INTO fb_logs(company_id,actor,action,detail,created) VALUES(?,?,?,?,?)',{p.company,p.actor or 'system',j.kind..'_failed',encode({operation=j.id,reason=e}),now()}) end
     tx(failed)
    end
    return
   end
  end
  local stm={}
  if j.kind=='finalTax' then
   stm[#stm+1]=sql('UPDATE fb_companies SET final_tax_settled=1,final_tax_paid=? WHERE id=?',{p.amount,p.company})
  elseif j.kind=='distribution' and p.closing then
   for _,v in ipairs(archiveStatements(p.company)) do stm[#stm+1]=v end
  elseif j.kind=='license' then
   stm[#stm+1]=sql('INSERT INTO fb_licenses(owner_type,owner_id,category,active,next_tax) VALUES(?,?,?,1,?) ON DUPLICATE KEY UPDATE active=1,next_tax=VALUES(next_tax)',{p.ownerType,p.owner,p.category,now()+C.week})
  elseif j.kind=='tax' then
   if p.category then stm[#stm+1]=sql('UPDATE fb_licenses SET debt=0,overdue=NULL WHERE owner_type=? AND owner_id=? AND category=?',{p.ownerType,p.owner,p.category})
   else stm[#stm+1]=sql('UPDATE fb_companies SET debt=0,overdue=NULL WHERE id=?',{p.company}) end
  elseif j.kind=='share' then
   stm[#stm+1]=sql('UPDATE fb_shares SET units=units-? WHERE company_id=? AND character_id=? AND units>?',{p.units,p.company,p.actor,p.units})
   -- Full transfers delete the original row instead of writing zero against CHECK.
   stm[#stm+1]=sql('DELETE FROM fb_shares WHERE company_id=? AND character_id=? AND units=? AND ?=1',{p.company,p.actor,p.units,p.full and 1 or 0})
   stm[#stm+1]=sql('INSERT INTO fb_shares VALUES(?,?,?) ON DUPLICATE KEY UPDATE units=units+VALUES(units)',{p.company,p.target,p.units})
  end
  if p.withdrawal then stm[#stm+1]=sql('INSERT IGNORE INTO fb_withdrawals VALUES(?,?,?,?)',{j.id,p.company,p.day,p.amount}) end
  if j.kind=='distribution' and p.closing then stm[#stm+1]=sql('INSERT INTO fb_logs(company_id,actor,action,detail,created) VALUES(?,?,?,?,?)',{p.company,'government','archived',encode({taxPaid=tonumber(b.final_tax_paid),uncollectedTax=math.max(0,tonumber(b.debt)+tonumber(MySQL.scalar.await("SELECT COALESCE(SUM(debt),0) FROM fb_licenses WHERE owner_type=\'company\' AND owner_id=?",{p.company}) or 0)-tonumber(b.final_tax_paid))}),now()}) end
  if p.proposal then stm[#stm+1]=sql("UPDATE fb_proposals SET status='complete' WHERE id=?",{p.proposal}) end
  if p.company then stm[#stm+1]=sql('INSERT INTO fb_logs(company_id,actor,action,detail,created) VALUES(?,?,?,?,?)',{p.company,p.actor or 'system',j.kind,encode(p),now()}) end
  stm[#stm+1]=sql('DELETE FROM fb_jobs WHERE id=?',{j.id});tx(stm)
 if j.kind=='license' and p.category=='commerce' then if GetResourceState('frontier_character')=='started' then pcall(function()exports.frontier_character:QuestProgress(p.actor,'license')end)end end
 end
end
local function proposal(b,kind,p,actor)
 local voters={};for _,v in ipairs(shares(b.id)) do voters[v.character_id]=tonumber(v.units) end
 local id=uuid();Q('INSERT INTO fb_proposals VALUES(?,?,?,?,?,?,?,?,?)',{id,b.id,kind,encode(p),encode(voters),encode({}),'open',now(),now()+C.week});return id
end
local function totalDebt(b)
 return tonumber(b.debt)+tonumber(MySQL.scalar.await("SELECT COALESCE(SUM(debt),0) FROM fb_licenses WHERE owner_type='company' AND owner_id=?",{b.id}) or 0)
end
local function distribution(b,amount,pid,schedule,closing)
 local reserve=closing and 0 or tonumber(b.reserve_minor)
 local ok,a=eco:GetAccountBalance(account(b));requireThat(ok and integer(amount,1,9000000000000) and amount<=a.balance_minor-reserve and (closing or totalDebt(b)==0),'Insufficient distributable funds or unpaid tax')
 local list=shares(b.id);local payments={};local remaining=amount;local units=0
 for _,v in ipairs(list) do units=units+tonumber(v.units) end
 requireThat(units==10000,'Invalid share ledger')
 for i,v in ipairs(list) do
  local n=i==#list and remaining or (math.tointeger(amount)*math.tointeger(v.units))//10000;remaining=remaining-n
  if n>0 then local target=bank(v.character_id);requireThat(target,'Shareholder account unavailable');payments[#payments+1]={to=target,amount=n} end
 end
 local extra=schedule and {sql('UPDATE fb_companies SET next_dividend=? WHERE id=?',{schedule,b.id})} or nil
 job('distribution',{company=b.id,from=account(b),payments=payments,reserve=reserve,proposal=pid,actor='system',closing=closing==true},extra)
end
local function vote(b,who,id)
 local v=S("SELECT * FROM fb_proposals WHERE id=? AND company_id=? AND status='open'",{id,b.id});requireThat(v and tonumber(v.expires)>now(),'Proposal unavailable')
 local voters,approvals,p=decode(v.voters),decode(v.approvals),decode(v.payload)
 if v.kind=='share' then requireThat(who==p.target,'Only recipient can accept');requireThat(tonumber(isOwner(b.id,p.actor) or 0)>=p.units,'Shares changed')
  local from,to=bank(who),bank(p.actor);requireThat(from and to,'Bank unavailable');p.from,p.to,p.company,p.proposal,p.full=from,to,b.id,id,tonumber(isOwner(b.id,p.actor))==p.units
  job('share',p);return
 end
 requireThat(voters[who] and tonumber(isOwner(b.id,who))==voters[who],'Not an eligible voter')
 local current=shares(b.id);local count=0;for _,s in ipairs(current) do requireThat(voters[s.character_id]==tonumber(s.units),'Ownership changed');count=count+1 end
 local expected=0;for _ in pairs(voters) do expected=expected+1 end;requireThat(count==expected,'Ownership changed')
 approvals[who]=true;U('UPDATE fb_proposals SET approvals=? WHERE id=?',{encode(approvals),id})
 local units=0;for k,n in pairs(voters) do if approvals[k] then units=units+n end end
 local threshold=(v.kind=='withdraw' or v.kind=='policy' or v.kind=='dividendPolicy') and 10000 or v.kind=='close' and 7500 or 5001
 if units<threshold then return end
 if v.kind=='withdraw' then p.proposal=id;p.day=math.floor(now()/86400);job('transfer',p);return
 elseif v.kind=='dividend' then distribution(b,p.amount,id);return
 end
 local update
 if v.kind=='policy' then update=sql('UPDATE fb_companies SET withdrawal_limit=?,daily_limit=? WHERE id=?',{p.limit,p.daily,b.id})
 elseif v.kind=='dividendPolicy' then update=sql('UPDATE fb_companies SET dividend_mode=?,dividend_amount=?,reserve_minor=? WHERE id=?',{p.mode,p.amount,p.reserve,b.id})
 elseif v.kind=='close' then update=sql("UPDATE fb_companies SET status='liquidating',liquidate_until=? WHERE id=?",{now()+C.liquidation,b.id}) end
 requireThat(update,'Unknown proposal')
 tx({update,sql("UPDATE fb_proposals SET status='complete' WHERE id=?",{id})})
end
local function rights(input)
 local out={};for _,k in ipairs(C.permissions) do if type(input)=='table' and input[k]==true then out[k]=true end end;return out
end
local function propertyOwner(who,sid) return tonumber(MySQL.scalar.await("SELECT COUNT(*) FROM fp_owners o JOIN fp_settlements s ON s.id=o.settlement_id WHERE o.character_id=? AND o.settlement_id=? AND s.status='active'",{who,sid}))==1 end
-- Rank policies are opt-in for existing ranks. Once enabled, omitted facilities are denied.
local function rankPolicy(rank)
 if not workplaceReady then return nil end
 local r=S('SELECT policy FROM fb_workplace_policies WHERE rank_id=?',{rank})
 return r and decode(r.policy) or nil
end
local function farmGrant(id,who,plot)
 if not ready or not allowed(company(id),who,'farm') then return false end
 local g=S('SELECT * FROM fb_locations WHERE company_id=? AND property_id=?',{id,plot})
 return g and propertyOwner(g.grantor,plot) and decode(g.rights).farm==true or false
end
local function productionOrder(companyId,station)
 local o=S([[SELECT * FROM fb_production_orders WHERE company_id=? AND station_id=? AND state='open']],{companyId,station})
 if not o then return nil end
 local totals=S([[SELECT COALESCE(SUM(CASE WHEN state IN ('xp','complete') THEN company_order_units ELSE 0 END),0) AS completed,
 COALESCE(SUM(CASE WHEN state IN ('queued','reserve','manual','running','output','wage','return') THEN company_order_units ELSE 0 END),0) AS reserved
 FROM frontier_production_station_jobs WHERE company_order_id=?]],{o.id})
 o.completed=tonumber(totals.completed) or 0;o.reserved=tonumber(totals.reserved) or 0;o.remaining=math.max(0,tonumber(o.target_units)-o.completed-o.reserved)
 return o
end
local function workplaceCatalog(b,includeRecipes)
 if not workplaceReady or not b or b.status~='active' then return {} end
 local out={};local grantCache={}
 local function ownsPlot(grantor,plot)
  local key=grantor..':'..plot;if grantCache[key]==nil then grantCache[key]=propertyOwner(grantor,plot) end;return grantCache[key]
 end
 if GetResourceState('frontier_farming')=='started' then
 for _,f in ipairs(Q([[SELECT f.id,f.plot,f.kind,f.size,f.state,f.storage,g.grantor,g.rights AS grant_rights,n.label
 FROM ff_facilities f JOIN fb_locations g ON g.company_id=f.owner_id AND g.property_id=f.plot
 LEFT JOIN fb_workplace_names n ON n.company_id=f.owner_id AND n.facility_id=f.id
 WHERE f.owner_type='company' AND f.owner_id=? ORDER BY f.plot,f.id]],{b.id}) or {})do
  local point=decode(f.grant_rights).farm==true and ownsPlot(f.grantor,f.plot) and exports.frontier_property:CompanyWorkplace(f.plot,f.id,f.grantor)
  if point then
   local st=decode(f.state)
   local label=f.label or ((point.plotName or 'Settlement')..' · '..f.size..' '..f.kind..' '..f.id:sub(1,6))
   out[#out+1]={id=f.id,plot=f.plot,kind=f.kind,size=f.size,name=label,point=point,storage=f.storage~=nil,
    crop=st.crop,species=st.species,growth=st.growth,water=st.water,feed=st.feed,health=st.health,
    dead=st.dead,fertilized=st.fertilized,products=st.products,manure=st.manure,animals=(st.male or 0)+(st.female or 0)+(st.young or 0)}
  end
 end
 end
 if GetResourceState('frontier_production')=='started' then
  for _,f in ipairs(Q("SELECT * FROM frontier_production_stations WHERE owner_type='company' AND owner_id=? ORDER BY plot_id,id",{b.id}) or {})do
   local g=S('SELECT * FROM fb_locations WHERE company_id=? AND property_id=?',{b.id,f.plot_id})
   local point=g and decode(g.rights).production==true and ownsPlot(g.grantor,f.plot_id) and exports.frontier_property:CompanyWorkplace(f.plot_id,f.id,f.grantor)
   if point and point.kind=='production' then
    local n=S('SELECT label FROM fb_workplace_names WHERE company_id=? AND facility_id=?',{b.id,f.id})
    local recipes=includeRecipes and exports.frontier_production:CompanyStationRecipes(point.stationKind) or nil
    out[#out+1]={id=f.id,plot=f.plot_id,kind='production',size=point.stationKind,name=n and n.label or ((point.plotName or 'Settlement')..' · '..point.name..' '..f.id:sub(1,6)),
     point=point,storage=f.input_stock~='' and f.output_stock~='',recipes=recipes,order=productionOrder(b.id,f.id)}
   end
  end
 end
 return out
end
local function ownWorkplace(b,id)
 for _,f in ipairs(workplaceCatalog(b,true))do if f.id==id then return f end end
end
local function dutyActive(who,e)
 local a=companyDuty[who]
 return a and e and a.company==e.company_id and a.rank==e.rank_id and cid(a.src)==who and true or false
end
local function farmAccess(id,who,plot,fid,op,crop)
 if not farmGrant(id,who,plot) then return false,'Company farm or plot permission missing' end
 if isOwner(id,who) then return true,nil,false end
 local e=employee(who)
 if not e or e.company_id~=id then return false,'Employment unavailable' end
 if not workplaceReady then return false,'Workplace permissions unavailable; apply migration 005' end
 local policy=rankPolicy(e.rank_id)
 if not policy then return true,nil,false end
 local a=policy.facilities and policy.facilities[fid]
 local ok,reason=WR.authorize(a,op,crop,dutyActive(who,e))
 return ok,reason,true
end
local function workplaceAction(src,who,b,a,d)
 requireThat(workplaceReady,'Apply business migration 005_workplaces.sql')
 requireThat(b and b.status=='active' and isOwner(b.id,who),'Company shareholder permission required')
 if a=='workplaceName' then
  requireThat(ownWorkplace(b,d.facility) and str(d.name,60),'Select a registered company workplace and valid name')
  U('INSERT INTO fb_workplace_names(company_id,facility_id,label) VALUES(?,?,?) ON DUPLICATE KEY UPDATE label=VALUES(label)',{b.id,d.facility,d.name})
  log(b.id,who,'workplace_named',{facility=d.facility,name=d.name});return 'Workplace name saved.'
 end
 if a=='productionOrderCreate' or a=='productionOrderClose' then
  local f=ownWorkplace(b,d.facility);requireThat(f and f.kind=='production','Select a registered company production station')
  if a=='productionOrderClose' then
   local o=f.order;requireThat(o and o.reserved==0,'Finish or cancel outstanding station jobs before closing')
   requireThat(U([[UPDATE fb_production_orders o SET state='closed' WHERE id=? AND state='open'
    AND NOT EXISTS(SELECT 1 FROM frontier_production_station_jobs j WHERE j.company_order_id=o.id AND j.state IN ('queued','reserve','manual','running','output','wage','return'))]],{o.id})==1,'Station order changed; refresh')
   log(b.id,who,'production_order_closed',{id=o.id});return 'Production order closed.'
  end
  requireThat(not f.order,'Close the previous production order first')
  local recipe
  for _,r in ipairs(f.recipes or {})do if r.id==d.recipe then recipe=r;break end end
  requireThat(recipe and integer(d.batches,1,10000),'Choose a valid recipe and number of batches')
  local orderId=uuid()
  U("INSERT INTO fb_production_orders(id,company_id,station_id,recipe,recipe_name,output_item,target_units,units_per_batch,state,created) VALUES(?,?,?,?,?,?,?,?,'open',?)",
   {orderId,b.id,f.id,recipe.id,recipe.name,recipe.output,d.batches*recipe.quantity,recipe.quantity,now()})
  log(b.id,who,'production_order_created',{id=orderId,facility=f.id,target=d.batches*recipe.quantity})
  return 'Production order created.'
 end
 local r=S('SELECT * FROM fb_ranks WHERE id=? AND company_id=?',{d.rank,b.id})
 requireThat(r,'Select a company rank')
 if a=='workplaceEnable' then
  U('INSERT IGNORE INTO fb_workplace_policies(rank_id,policy) VALUES(?,?)',{r.id,encode({facilities={}})})
  log(b.id,who,'workplace_scope_enabled',{rank=r.id});return 'Scoped access enabled. Assign the fields and actions this rank may use.'
 elseif a=='workplaceSave' then
  local old=rankPolicy(r.id);requireThat(old,'Enable workplace access control first')
  local f=ownWorkplace(b,d.facility);requireThat(f,'Workplace no longer belongs to this company or property grant')
  local entry,err=WR.entry(f.kind,d);requireThat(entry,err)
  if entry.crop then local crops=exports.frontier_farming:CompanyCropOptions();requireThat(crops[entry.crop],'Select a valid crop') end
  old.facilities=old.facilities or {}
  old.facilities[f.id]=entry.allowed and entry or nil
  U('UPDATE fb_workplace_policies SET policy=? WHERE rank_id=?',{encode(old),r.id})
  log(b.id,who,'workplace_policy_saved',{rank=r.id,facility=f.id,entry=entry})
  return 'Workplace permissions and instructions saved.'
 end
 error('Unknown workplace action',0)
end
exports('FarmWorkplaceAccess',function(id,who,plot,fid,op,crop)
 if GetInvokingResource()~='frontier_farming' then return false,'Forbidden' end
 return farmAccess(id,who,plot,fid,op,crop)
end)
exports('FarmWorkplaceView',function(id,who,plot,fid)
 if GetInvokingResource()~='frontier_farming' then return nil end
 local ok,_,scoped=farmAccess(id,who,plot,fid)
 if not ok then return nil end
 local n=workplaceReady and S('SELECT label FROM fb_workplace_names WHERE company_id=? AND facility_id=?',{id,fid})
 local e=scoped and employee(who)
 local policy=e and rankPolicy(e.rank_id)
 local entry=policy and policy.facilities and policy.facilities[fid]
 return {name=n and n.label,scoped=scoped,entry=entry,onDuty=e and dutyActive(who,e) or false}
end)
exports('ConstructionCompanies',function()
 if GetInvokingResource()~='frontier_property' or not ready then return {} end
 return Q("SELECT id,name FROM fb_companies WHERE status='active' ORDER BY name LIMIT 200") or {}
end)
exports('ConstructionCompany',function(id)
 if GetInvokingResource()~='frontier_property' or not ready then return nil end
 local b=company(id);if b and b.status=='active' and account(b) then return {id=b.id,name=b.name,bank=account(b)} end
end)
exports('ConstructionAccess',function(id,who,manage)
 if GetInvokingResource()~='frontier_property' or not ready then return false end
 local b=company(id);if not b or b.status~='active' then return false end
 if isOwner(id,who) then return true end
 if manage then return false end
 local e=employee(who);return e and e.company_id==id and decode(e.rights).construction==true and dutyActive(who,e) or false
end)
exports('CompanyDutyActive',function(who)
 if GetInvokingResource()~='frontier_jobs' then return false end
 return ready and workplaceReady and dutyActive(who,employee(who))==true
end)
exports('CompanyWorkView',function(src)
 if GetInvokingResource()~='frontier_jobs' or not ready or not workplaceReady then return nil end
 local who=cid(src);local e=who and employee(who)
 local b=e and company(e.company_id);if not b or b.status~='active' then return nil end
 local policy=rankPolicy(e.rank_id)
 local rights=decode(e.rights)
 local out={company=b.name,rank=e.rank_name,wage=e.wage,scoped=policy~=nil or rights.construction==true,onDuty=dutyActive(who,e)==true,facilities={}}
 if rights.construction==true then for _,f in ipairs(exports.frontier_property:CompanyConstructionSites(b.id))do if f.contract.state=='active' then out.facilities[#out.facilities+1]=f end end end
 if not policy then return out end
 local shareholder=isOwner(b.id,who)~=nil
 local production={}
 for _,f in ipairs(workplaceCatalog(b))do
  local a=policy.facilities and policy.facilities[f.id]
  if a and a.allowed then
   local can
   if f.kind=='production' then
    if production[f.plot]==nil then production[f.plot]=productionGrant(who,f.plot,b.id,'production')==true end
    can=production[f.plot]
   else can=shareholder or rights.farm==true end
   if can then
    f.entry=a
    if f.kind=='production' then if f.order and f.order.remaining>0 then f.suggested='produce' end else f.suggested=WR.suggest(f,a) end
    out.facilities[#out.facilities+1]=f
   end
  end
 end
 return out
end)
exports('CompanyDuty',function(src,on)
 if GetInvokingResource()~='frontier_jobs' or not ready or not workplaceReady then return false,'Workplace employment unavailable' end
 if businessBusy() then return false,'Business busy; retry' end
 local who=cid(src);local e=who and employee(who);local b=e and company(e.company_id)
 if not who then return false,'Character unavailable' end
 if not on then companyDuty[who]=nil;return true,'Company duty ended.' end
 local policy=e and rankPolicy(e.rank_id)
 if not e or not b or b.status~='active' or (not policy and not decode(e.rights).construction) then return false,'No scoped company rank' end
 local has=decode(e.rights).construction==true;for _,a in pairs(policy and policy.facilities or {})do if a.allowed then has=true;break end end
 if not has then return false,'Your rank has no assigned workplaces' end
 if S("SELECT id FROM frontier_employment_shifts WHERE active_worker=?",{who}) or S("SELECT id FROM frontier_jobs_contracts WHERE worker=? AND state IN ('active','loaning','delivering','paying','returning','submitted') LIMIT 1",{who}) then return false,'Finish your other active work first' end
 if cid(src)~=who then return false,'Character changed' end
 companyDuty[who]={src=src,company=e.company_id,rank=e.rank_id};return true,'Company duty started. Open My workplace assignments.'
end)
AddEventHandler('playerDropped',function()local src=source;for who,a in pairs(companyDuty)do if a.src==src then companyDuty[who]=nil end end end)
AddEventHandler('frontier:playerUnloaded',function(p)for who,a in pairs(companyDuty)do if a.src==p.source then companyDuty[who]=nil end end end)
local function invoiceRows(typ,id)
 return commerceReady and Q([[SELECT * FROM fb_invoices WHERE (issuer_type=? AND issuer_id=?) OR (payer_type=? AND payer_id=?) ORDER BY created DESC LIMIT 60]],{typ,id,typ,id}) or {}
end
local function invoiceAccount(typ,id)
 if typ=='company' then local b=company(id);return b and b.status=='active' and account(b) or nil end
 return bank(id)
end
local function invoiceSettle(r)
 if r.state~='paying' then return end
 local ok,e=eco:TransferAccounts(tonumber(r.debit_id),tonumber(r.credit_id),tonumber(r.amount),{key='invoice:'..r.id,reason='Business invoice',reference=r.id})
 if ok then
  U("UPDATE fb_invoices SET state='paid',paid_at=? WHERE id=? AND state='paying'",{now(),r.id})
 elseif e=='insufficient_funds' or e=='insufficient_balance' then U("UPDATE fb_invoices SET state='pending',debit_id=NULL,credit_id=NULL WHERE id=? AND state='paying'",{r.id})
 else error('Invoice settlement pending: '..tostring(e),0)end
 return ok,e
end
local function commerceAction(src,who,b,a,d)
 requireThat(commerceReady,'Apply 006_commerce.sql')
 local typ,id=b and 'company' or 'character',b and b.id or who
 requireThat(not d.company or d.company=='' or b,'Invalid company')
 requireThat(not b or allowed(b,who,'finance'),'Finance permission required')
 if a=='invoiceCreate' then
  local targetType=d.targetType;local target
  if targetType=='character' then target=cid(tonumber(d.target) or -1)
  elseif targetType=='company' then local c=company(d.target);target=c and c.status=='active' and c.id end
  requireThat(target and not (typ==targetType and id==target) and str(d.description,180) and integer(d.amount,1,100000),'Invalid recipient or amount')
  requireThat(invoiceAccount(typ,id) and invoiceAccount(targetType,target),'Account unavailable')
  local n=tonumber(MySQL.scalar.await("SELECT COUNT(*) FROM fb_invoices WHERE issuer_type=? AND issuer_id=? AND state IN ('pending','paying')",{typ,id}))
  requireThat(n and n<30,'Resolve existing invoices first')
  U('INSERT INTO fb_invoices(id,issuer_type,issuer_id,payer_type,payer_id,description,amount,created) VALUES(?,?,?,?,?,?,?,?)',{uuid(),typ,id,targetType,target,d.description,d.amount,now()})
  return 'Invoice issued. Recipient must approve payment.'
 elseif a=='invoicePay' or a=='invoiceDecline' or a=='invoiceCancel' then
  local r=S('SELECT * FROM fb_invoices WHERE id=?',{d.id});requireThat(r and r.state=='pending','Invoice unavailable')
  if a=='invoiceCancel' then
   requireThat(r.issuer_type==typ and r.issuer_id==id,'Not your invoice')
   U("UPDATE fb_invoices SET state='cancelled' WHERE id=? AND state='pending'",{r.id});return
  end
  requireThat(r.payer_type==typ and r.payer_id==id,'Not your invoice')
  if a=='invoiceDecline' then U("UPDATE fb_invoices SET state='declined' WHERE id=? AND state='pending'",{r.id});return end
  local from,to=invoiceAccount(typ,id),invoiceAccount(r.issuer_type,r.issuer_id)
  requireThat(from and to and from~=to,'Account unavailable')
  requireThat(U("UPDATE fb_invoices SET state='paying',debit_id=?,credit_id=? WHERE id=? AND state='pending'",{from,to,r.id})==1,'Invoice changed')
  r.state='paying';r.debit_id=from;r.credit_id=to
  local ok,e=invoiceSettle(r);requireThat(ok,e or 'Insufficient funds');return 'Invoice paid.'
 elseif a=='recurringCreate' then
  requireThat(b and isOwner(b.id,who) and str(d.market,32) and str(d.item,48) and str(d.fixture,32) and integer(d.quantity,1,1000) and integer(d.price,1,10000) and integer(d.hours,6,168),'Owner and valid recurring order required')
  local n=tonumber(MySQL.scalar.await("SELECT COUNT(*) FROM fb_recurring_orders WHERE company_id=? AND state='active'",{b.id}))
  requireThat(n and n<10,'Recurring order limit reached')
  local ok,e=exports.frontier_trade:ValidateRecurring(src,b.id,d);requireThat(ok,e)
  U('INSERT INTO fb_recurring_orders(id,company_id,author,market,item,fixture_id,quantity,price,interval_seconds,next_due) VALUES(?,?,?,?,?,?,?,?,?,?)',{uuid(),b.id,who,d.market,d.item,d.fixture,d.quantity,d.price,d.hours*3600,now()})
  return 'Recurring purchase schedule created.'
 elseif a=='recurringCancel' then
  requireThat(b and isOwner(b.id,who),'Owner required')
  U("UPDATE fb_recurring_orders SET state='cancelled' WHERE id=? AND company_id=?",{d.id,b.id});return 'Future orders cancelled; existing contracts remain.'
 end
end
local function commerceTick()
 if not commerceReady then return end
 for _,r in ipairs(Q("SELECT * FROM fb_invoices WHERE state='paying' ORDER BY created LIMIT 5") or {})do local ok,e=pcall(invoiceSettle,r);if not ok then print('[frontier_business] '..tostring(e))end end
 for _,r in ipairs(Q("SELECT * FROM fb_recurring_orders WHERE state='active' AND next_due<=? ORDER BY next_due LIMIT 5",{now()}) or {})do
  local b=company(r.company_id)
  if not b or b.status~='active' or not isOwner(b.id,r.author) then U("UPDATE fb_recurring_orders SET state='paused',issue='Company or author unavailable' WHERE id=?",{r.id})
  else
   local ok,e=exports.frontier_trade:RunRecurring(r.id)
   if not ok then U("UPDATE fb_recurring_orders SET next_due=?,issue=? WHERE id=? AND state='active'",{now()+900,tostring(e):sub(1,180),r.id})end
  end
 end
end
local function commerceStats(b)
 local r=S([[SELECT COALESCE(SUM(IF(entry_type='credit',amount_minor,0)),0) AS credits,COALESCE(SUM(IF(entry_type='debit',amount_minor,0)),0) AS debits
 FROM frontier_economy_ledger WHERE account_id=? AND created_at>=DATE_SUB(UTC_TIMESTAMP(),INTERVAL 7 DAY)]],{account(b)})
 local best=Q([[SELECT item_id,SUM(quantity) AS units,SUM(total) AS revenue FROM (
 SELECT item_id,quantity,price AS total FROM fb_retail WHERE seller_type='company' AND seller_id=? AND state='complete' AND created>=?
 UNION ALL SELECT item_id,quantity,amount AS total FROM frontier_market_specialty WHERE company=? AND mode='counter' AND state='done' AND matched_at>=DATE_SUB(UTC_TIMESTAMP(),INTERVAL 7 DAY)
 ) sales GROUP BY item_id ORDER BY units DESC LIMIT 5]],{b.id,now()-604800,b.id})
 return {credits=r and r.credits or 0,debits=r and r.debits or 0,best=best or {}}
end
local function handle(src,a,d,bankAccess,expectedWho)
 local who=cid(src);requireThat(who and (not expectedWho or who==expectedWho),'Load a character')
 if fixtureAction and fixtureAction(src,who,a,d) then return end
 if a=='trade' then return tradeAction(src,who,d) end
 local b=company(d.company)
 if a:match('^invoice') or a:match('^recurring') then return commerceAction(src,who,b,a,d) end
 if a=='workplaceName' or a=='workplaceEnable' or a=='workplaceSave' or a=='productionOrderCreate' or a=='productionOrderClose' then return workplaceAction(src,who,b,a,d) end
 if a=='register' then
  requireThat(office(src),'Visit a registry office');requireThat(str(d.name,80) and str(d.description,255),'Invalid name or description')
  requireThat(not S('SELECT id FROM fb_companies WHERE name=?',{d.name}),'Name taken')
  local ok,accounts=eco:GetCharacterAccounts(src);requireThat(ok and accounts.characterId==who,'Bank unavailable')
  job('register',{actor=who,bank=accounts.bank.id,id=uuid(),name=d.name,description=d.description,fee=C.registration});return
 elseif a=='accept' then
  local v=S('SELECT * FROM fb_invites WHERE id=? AND target_id=? AND expires>?',{d.id,who,now()});requireThat(v and not employee(who),'Invitation unavailable or already employed')
  local r=S('SELECT * FROM fb_ranks WHERE id=? AND company_id=?',{v.rank_id,v.company_id});local employer=company(v.company_id)
  requireThat(r and employer and employer.status=='active' and tonumber(r.wage)==tonumber(v.wage),'Terms changed')
  tx({sql('INSERT INTO fb_employees(character_id,company_id,rank_id) VALUES(?,?,?)',{who,v.company_id,r.id}),sql('DELETE FROM fb_invites WHERE target_id=?',{who})});log(v.company_id,who,'hired',{rank=r.id});pcall(function()for _,s in ipairs(shares(v.company_id))do if GetResourceState('frontier_character')=='started' then pcall(function()exports.frontier_character:QuestProgress(s.character_id,'company_staff')end)end end end);return
 elseif a=='resign' then local e=employee(who);if e then U('DELETE FROM fb_employees WHERE character_id=?',{who});if hospitalityReady then U('DELETE FROM fb_hospitality_staff WHERE company_id=? AND character_id=?',{e.company_id,who})end;companyDuty[who]=nil;log(e.company_id,who,'resigned',{}) end;return
 elseif a=='license' then
  requireThat(bankAccess==true,'Purchase licenses at a bank branch');local l=C.licenses[d.category];requireThat(l,'Invalid license')
  requireThat(d.company==nil or d.company=='' or b~=nil,'Company unavailable')
  if b then requireThat(allowed(b,who,'licenses'),'Denied') end
  local typ,id,from=b and 'company' or 'character',b and b.id or who,b and account(b) or bank(who)
  requireThat(from,'Bank unavailable')
  local pendingForAccount=S([[SELECT id FROM fb_jobs WHERE
   JSON_UNQUOTE(JSON_EXTRACT(payload,'$.actor'))=?
   OR JSON_UNQUOTE(JSON_EXTRACT(payload,'$.company'))=?
   OR JSON_UNQUOTE(JSON_EXTRACT(payload,'$.owner'))=?
   OR JSON_UNQUOTE(JSON_EXTRACT(payload,'$.from'))=?
   OR JSON_UNQUOTE(JSON_EXTRACT(payload,'$.to'))=?
   OR JSON_UNQUOTE(JSON_EXTRACT(payload,'$.bank'))=? LIMIT 1]],{who,b and b.id or '',id,tostring(from),tostring(from),tostring(from)})
  requireThat(not pendingForAccount,'A financial transaction for this account is pending. Refresh before retrying.')
  local balanceOK,balance=eco:GetAccountBalance(from);requireThat(balanceOK,'Bank unavailable');requireThat(tonumber(balance.balance_minor)>=l.fee,('Insufficient funds: licence costs %.2f USD; bank balance %.2f USD'):format(l.fee/100,tonumber(balance.balance_minor)/100));local old=S('SELECT * FROM fb_licenses WHERE owner_type=? AND owner_id=? AND category=?',{typ,id,d.category});requireThat(not old or ((old.active==false or tonumber(old.active)==0) and tonumber(old.debt)==0),'Already licensed or outstanding tax')
  requireThat(cid(src)==who,'Character changed; retry');local key=job('license',{company=b and b.id,actor=who,ownerType=typ,owner=id,category=d.category,from=from,amount=l.fee});local pending=S('SELECT * FROM fb_jobs WHERE id=?',{key});if pending then process(pending)end
  local fresh=S('SELECT active FROM fb_licenses WHERE owner_type=? AND owner_id=? AND category=?',{typ,id,d.category});requireThat(fresh and (fresh.active==true or tonumber(fresh.active)==1),'Licence not yet issued; check bank funds or refresh');return 'Licence purchased and activated.'
 elseif a=='hideReceipt' then if b then requireThat(allowed(b,who,'logs'),'Denied');U("UPDATE fb_receipts SET hidden=1 WHERE id=? AND owner_type='company' AND owner_id=?",{d.id,b.id}) else U("UPDATE fb_receipts SET hidden=1 WHERE id=? AND owner_type='character' AND owner_id=?",{d.id,who}) end;return
 elseif a=='grant' then
  requireThat(b and b.status=='active','Select an active company')
  requireThat(type(d.property)=='string' and #d.property==32,'Select a settlement')
  requireThat(propertyOwner(who,d.property),'You must personally own this settlement')
  local grant={};for _,k in ipairs({'stock','retail','farm','production'}) do if type(d.rights)=='table' and d.rights[k]==true then grant[k]=true end end
  requireThat(next(grant),'Select at least one usage right')
  tx({sql('INSERT INTO fb_locations(company_id,property_id,grantor,rights) VALUES(?,?,?,?) ON DUPLICATE KEY UPDATE grantor=VALUES(grantor),rights=VALUES(rights)',{b.id,d.property,who,encode(grant)}),sql('INSERT INTO fb_logs(company_id,actor,action,detail,created) VALUES(?,?,?,?,?)',{b.id,who,'plot_granted',encode({property=d.property,rights=grant}),now()})})
  return 'Property usage rights saved.'
 elseif a=='revoke' then
  requireThat(b and type(d.property)=='string' and #d.property==32,'Select a settlement and company')
  requireThat(propertyOwner(who,d.property),'You must personally own this settlement')
  local count=U('DELETE FROM fb_locations WHERE company_id=? AND property_id=?',{b.id,d.property})
  requireThat(count==1,'No existing grant for this settlement')
  log(b.id,who,'plot_revoked',{property=d.property});return 'Property usage rights revoked.'
 end
 requireThat(b and b.status=='active','Company unavailable')
 if a=='vote' then vote(b,who,d.id);return end
 if a=='deposit' then
  requireThat(isOwner(b.id,who) and integer(d.amount,1,100000000),'Invalid deposit')
  local from=bank(who);requireThat(from,'Bank unavailable');job('transfer',{company=b.id,actor=who,from=from,to=account(b),amount=d.amount})
 elseif a=='withdraw' then
  requireThat(allowed(b,who,'withdraw') and integer(d.amount,1,100000000),'Denied')
  local to=bank(who);requireThat(to,'Bank unavailable');local day=math.floor(now()/86400)
  local p={company=b.id,actor=who,from=account(b),to=to,amount=d.amount,withdrawal=true,day=day}
  local count=tonumber(MySQL.scalar.await('SELECT COUNT(*) FROM fb_withdrawals WHERE company_id=? AND day_no=?',{b.id,day}))
  if d.amount>tonumber(b.withdrawal_limit) or count>=tonumber(b.daily_limit) then proposal(b,'withdraw',p,who) else job('transfer',p) end
 elseif a=='policy' then
  requireThat(isOwner(b.id,who) and integer(d.limit,0,100000000) and integer(d.daily,0,100),'Invalid policy');proposal(b,'policy',{limit=d.limit,daily=d.daily},who)
 elseif a=='dividendPolicy' then
  requireThat(isOwner(b.id,who) and ({manual=true,fixed=true,percentage=true,disabled=true})[d.mode] and integer(d.amount,0,d.mode=='percentage' and 10000 or 100000000) and integer(d.reserve,0,100000000),'Invalid policy');proposal(b,'dividendPolicy',{mode=d.mode,amount=d.amount,reserve=d.reserve},who)
 elseif a=='dividend' then requireThat(isOwner(b.id,who) and integer(d.amount,1,100000000),'Denied');proposal(b,'dividend',{amount=d.amount},who)
 elseif a=='close' then requireThat(isOwner(b.id,who),'Denied');proposal(b,'close',{},who)
 elseif a=='share' then
  local n=tonumber(isOwner(b.id,who) or 0);requireThat(integer(d.units,1,n) and integer(d.amount,1,100000000),'Invalid share offer')
  local target=cid(tonumber(d.target) or 0);requireThat(target and target~=who,'Target unavailable');proposal(b,'share',{actor=who,target=target,units=d.units,amount=d.amount},who)
 elseif a=='rank' then
  requireThat(allowed(b,who,'ranks') and str(d.name,60) and integer(d.level,1,1000) and integer(d.wage,0,100000),'Invalid rank')
  local r=rights(d.rights);if not isOwner(b.id,who) then local e=employee(who);requireThat(e and tonumber(e.level_no)>d.level,'Rank too high');for k in pairs(r) do requireThat(allowed(b,who,k),'Cannot grant permission') end end
  Q('INSERT INTO fb_ranks VALUES(?,?,?,?,?,?)',{uuid(),b.id,d.name,d.level,d.wage,encode(r)})
 elseif a=='employeeRank' then
  requireThat(isOwner(b.id,who),'Shareholder permission required')
  local e=employee(d.target);local r=S('SELECT id FROM fb_ranks WHERE id=? AND company_id=?',{d.rank,b.id})
  requireThat(e and e.company_id==b.id and r,'Select an employee and rank in this company')
  requireThat(not dutyActive(d.target,e),'Employee must end company duty before changing rank')
  U('UPDATE fb_employees SET rank_id=? WHERE character_id=? AND company_id=?',{r.id,d.target,b.id});log(b.id,who,'rank_changed',{target=d.target,rank=r.id});return 'Employee rank updated.'
 elseif a=='hire' then
  requireThat(allowed(b,who,'hire'),'Denied');local target=cid(tonumber(d.target) or 0)
  requireThat(target,'Player ID not online or no character loaded')
  requireThat(type(d.rank)=='string' and #d.rank==32,'Create and select an employee rank first')
  local r=S('SELECT * FROM fb_ranks WHERE id=? AND company_id=?',{d.rank,b.id});requireThat(r,'Selected rank does not exist in this company');requireThat(not employee(target),'Target already has an active employment')
  if not isOwner(b.id,who) then local e=employee(who);requireThat(tonumber(e.level_no)>tonumber(r.level_no),'Rank too high') end
  Q('INSERT INTO fb_invites VALUES(?,?,?,?,?,?)',{uuid(),b.id,target,r.id,r.wage,now()+86400})
 elseif a=='fire' then
  requireThat(allowed(b,who,'hire'),'Denied');local e=employee(d.target);requireThat(e and e.company_id==b.id,'Employee missing')
  if not isOwner(b.id,who) then requireThat(tonumber(employee(who).level_no)>tonumber(e.level_no),'Rank too high') end
  U('DELETE FROM fb_employees WHERE character_id=?',{d.target});if hospitalityReady then U('DELETE FROM fb_hospitality_staff WHERE company_id=? AND character_id=?',{b.id,d.target})end;companyDuty[d.target]=nil;log(b.id,who,'dismissed',{target=d.target})
 elseif a=='payTax' then requireThat(allowed(b,who,'finance') and tonumber(b.debt)>0,'No tax due');job('tax',{company=b.id,actor=who,from=account(b),amount=tonumber(b.debt)})
 else error('Unknown action',0) end
end
local function view(src)
 local who=cid(src);if not who then return end
 if sessions[src] and sessions[src].fixture then return fixtureView(src,sessions[src].property,sessions[src].fixture) end
 local list=Q([[SELECT DISTINCT c.* FROM fb_companies c LEFT JOIN fb_shares s ON s.company_id=c.id LEFT JOIN fb_employees e ON e.company_id=c.id WHERE s.character_id=? OR e.character_id=?]],{who,who})
 for _,b in ipairs(list) do
  b.owner=isOwner(b.id,who)~=nil;b.ranks=Q('SELECT * FROM fb_ranks WHERE company_id=?',{b.id})
  b.licenses=Q("SELECT * FROM fb_licenses WHERE owner_type='company' AND owner_id=?",{b.id});b.locations=Q('SELECT * FROM fb_locations WHERE company_id=?',{b.id});b.receipts=(b.owner or allowed(b,who,'logs')) and Q("SELECT * FROM fb_receipts WHERE owner_type='company' AND owner_id=? AND hidden=0 ORDER BY created DESC LIMIT 100",{b.id}) or {};b.shares=shares(b.id);b.employees=Q('SELECT character_id,rank_id,seconds_online FROM fb_employees WHERE company_id=?',{b.id});for _,staff in ipairs(b.employees)do local a=companyDuty[staff.character_id];staff.onDuty=a and a.company==b.id and a.rank==staff.rank_id and cid(a.src)==staff.character_id or false end
 if b.owner and b.status=='active' then if GetResourceState('frontier_character')=='started' then pcall(function()exports.frontier_character:QuestProgress(who,'company_register')end)end;if #b.employees>0 then if GetResourceState('frontier_character')=='started' then pcall(function()exports.frontier_character:QuestProgress(who,'company_staff')end)end end;for _,l in ipairs(b.licenses)do if l.category=='commerce' and (l.active==true or tonumber(l.active)==1) then if GetResourceState('frontier_character')=='started' then pcall(function()exports.frontier_character:QuestProgress(who,'license')end)end end end end
  b.proposals=Q("SELECT * FROM fb_proposals WHERE company_id=? AND status='open'",{b.id})
  -- Reuse the already loaded owner/employee authorization for this read-only view.
  local e=not b.owner and employee(who) or nil
  local rights=e and e.company_id==b.id and decode(e.rights) or {}
  b.rights={};for _,k in ipairs(C.permissions) do b.rights[k]=b.status=='active' and (b.owner or rights[k]==true) or false end
  local section=sectionWanted[src]
  local selected=section and section.company==b.id and section.name or nil
  if selected=='trade' and (b.owner or b.rights.trade) then
   tradeView(b,who)
   if specialtyWanted[src]==b.id and GetResourceState('frontier_market')=='started' then
    local ok,v=pcall(function()return exports.frontier_market:MarketSpecialtyView(src,b.id)end)
    if ok then b.specialty=v end
   end
  end
  if selected=='stock' and (b.owner or b.rights.stock) then stockView(b,who) end
  if selected=='venues' and (b.owner or b.rights.retail) and venueDirectory then b.venues=venueDirectory(b,who)end
  if selected=='workplaces' and b.owner then
   b.workplaceReady=workplaceReady;b.workplaces=workplaceCatalog(b,true);b.workplacePolicies={};b.constructionContracts=exports.frontier_property:CompanyConstructionSites(b.id)
   b.workplaceCrops=GetResourceState('frontier_farming')=='started' and exports.frontier_farming:CompanyCropOptions() or {}
   for _,r in ipairs(b.ranks)do local policy=rankPolicy(r.id);if policy then b.workplacePolicies[r.id]=policy end end
  end
  if b.owner or b.rights.finance then local ok,v=eco:GetAccountBalance(account(b));if ok then b.balance=v.balance_minor end;if commerceReady then b.invoices=invoiceRows('company',b.id);if selected=='finance' then b.stats=commerceStats(b)end end end
  if commerceReady and selected=='trade' and (b.owner or b.rights.trade) then b.recurring=Q('SELECT * FROM fb_recurring_orders WHERE company_id=? ORDER BY next_due LIMIT 30',{b.id})end
  if selected=='history' and (b.owner or b.rights.logs) then historyView(b) end
 end
 if GetResourceState('frontier_character')=='started' then pcall(function()exports.frontier_character:QuestProgress(who,'company_view')end)end
 local invites=Q('SELECT * FROM fb_invites WHERE target_id=? AND expires>?',{who,now()})
 local offers={};for _,v in ipairs(Q("SELECT * FROM fb_proposals WHERE kind='share' AND status='open' AND expires>?",{now()})) do if decode(v.payload).target==who then offers[#offers+1]=v end end
 TriggerClientEvent('frontier_business:view',src,{commerceReady=commerceReady,character=who,invoices=invoiceRows('character',who),plots=exports.frontier_property:GetOwnedPlots(who),companies=list,invites=invites,orders=Q("SELECT * FROM fb_retail WHERE buyer=? AND state='paid'",{who}),offers=offers,office=office(src)==true,licenses=C.licenses,permissions=C.permissions,personal=Q("SELECT * FROM fb_licenses WHERE owner_type='character' AND owner_id=?",{who}),receipts=Q("SELECT * FROM fb_receipts WHERE owner_type='character' AND owner_id=? AND hidden=0 ORDER BY created DESC LIMIT 100",{who})})
end
local function run(fn,src)
 if not ready or businessBusy() then if src then tell(src,'Business busy, retry shortly.') end;return end
 busy=true;local ok,e=pcall(fn);busy=false;if not ok then print('[frontier_business] '..tostring(e));if src then tell(src,tostring(e)) end end
end
exports('LedgerPayInvoice',function(src,id,expected)
 if GetInvokingResource()~='frontier_character' or not ready or not commerceReady or businessBusy() or type(id)~='string' or #id>64 or cid(src)~=expected then return false,'unavailable'end
 busy=true
 local ok,code=pcall(function()
  if S('SELECT id FROM fb_jobs LIMIT 1') then return 'busy'end
  local row=S("SELECT state FROM fb_invoices WHERE id=? AND payer_type='character' AND payer_id=?",{id,expected})
  if not row then return 'unavailable'end
  if row.state=='pending' then handle(src,'invoicePay',{id=id},false,expected)end
  row=S("SELECT state FROM fb_invoices WHERE id=? AND payer_type='character' AND payer_id=?",{id,expected})
  return row and row.state or 'unavailable'
 end)
 busy=false
 if ok and (code=='paid' or code=='paying') then return true,code end
 return false,ok and (code=='busy' or code=='unavailable') and code or 'unpaid'
end)
RegisterNetEvent('frontier_business:open' ,function() local src=source;sessions[src]=nil;specialtyWanted[src]=nil;sectionWanted[src]=nil;run(function() view(src) end,src) end)
local function actionResult(src,request,action,ok,message)
 TriggerClientEvent('frontier_business:result',src,{request=request,action=action,ok=ok,message=message})
end
RegisterNetEvent('frontier_business:refresh',function()
 local src=source;run(function() view(src) end,src)
end)
RegisterNetEvent('frontier_business:action',function(a,d,request)
 local src=source
 if type(a)~='string' or #a>40 or type(d)~='table' or type(request)~='number' or request%1~=0 or request<1 or request>2147483647 then return end
 if not ready or businessBusy() then actionResult(src,request,a,false,'Business is busy. Please try again.');return end
 busy=true
 local ok,message=pcall(function()
  if a=='ledgerSection' then
   local b,who=company(d.company),cid(src)
   local permission=({trade='trade',stock='stock',history='logs',workplaces='ranks',finance='finance',venues='retail'})[d.section]
   requireThat(b and who and permission and (isOwner(b.id,who) or (d.section~='workplaces' and allowed(b,who,permission))),'Permission required')
   sectionWanted[src]={company=b.id,name=d.section}
   if d.section~='trade' then specialtyWanted[src]=nil end
   return 'Section loaded.'
  end
  if a=='openDirectoryVenue' then requireThat(openDirectoryVenue,'Venue directory unavailable');openDirectoryVenue(src,d);return 'Establishment opened.' end
  if a=='specialtyView' then
   requireThat(allowed(company(d.company),cid(src),'trade'),'Trade permission required')
   requireThat(GetResourceState('frontier_market')=='started','Market unavailable')
   sectionWanted[src]={company=d.company,name='trade'};specialtyWanted[src]=d.company;return 'Specialty market requested.'
  end
  requireThat(not S('SELECT id FROM fb_jobs LIMIT 1'),'A financial transaction is pending. Try again shortly.')
  if a=='specialty' then
   requireThat(GetResourceState('frontier_market')=='started','Market unavailable')
   sectionWanted[src]={company=d.company,name='trade'};specialtyWanted[src]=d.company
   local ok,e=exports.frontier_market:MarketSpecialtyAction(src,d.company,d.operation,d)
   requireThat(ok,e);return e
  end
  return handle(src,a,d)
 end)
 if not ok then print('[frontier_business] action='..a..' '..tostring(message)) end
 local queued=ok and ({register=true,license=true,deposit=true,withdraw=true,vote=true,payTax=true,fixtureBuy=true,trade=true})[a]
 actionResult(src,request,a,ok,ok and (type(message)=='string' and message or queued and 'Request accepted. Refresh to check the final result.' or 'Changes saved.') or tostring(message))
 if ok and a~='fixtureStock' and a~='recoverFixture' and a~='fixtureLink' and a~='fixtureFurnitureMode' then
  local loaded,issue=pcall(view,src);if not loaded then print('[frontier_business] snapshot: '..tostring(issue));tell(src,'Action accepted, but refresh failed.') end
 end
 busy=false
end)
local function tick()
 commerceTick()
 if hospitalityReady then U([[UPDATE fb_retail r JOIN fb_hospitality_player_orders h ON h.order_id=r.id SET r.state='failed',h.status='cancelled' WHERE r.state='reserve' AND r.retry_at=2147483647 AND h.status='waiting' AND h.expires_at<=?]],{now()})end
 local t=now()
 U("UPDATE fb_proposals SET status='expired' WHERE status='open' AND expires<=?",{t})
 for _,b in ipairs(Q("SELECT * FROM fb_companies WHERE status='active' AND next_tax<=?",{t})) do
  local periods=math.floor((t-tonumber(b.next_tax))/C.week)+1;U('UPDATE fb_companies SET debt=debt+?,overdue=COALESCE(overdue,?),next_tax=next_tax+? WHERE id=?',{C.baseTax*periods,b.next_tax,periods*C.week,b.id})
 end
 for _,l in ipairs(Q('SELECT * FROM fb_licenses WHERE active=1 AND next_tax<=?',{t})) do
  local periods=math.floor((t-tonumber(l.next_tax))/C.week)+1;local fee=C.licenses[l.category].tax
  U('UPDATE fb_licenses SET debt=debt+?,overdue=COALESCE(overdue,?),next_tax=next_tax+? WHERE owner_type=? AND owner_id=? AND category=?',{fee*periods,l.next_tax,periods*C.week,l.owner_type,l.owner_id,l.category})
 end
 for _,b in ipairs(Q("SELECT * FROM fb_companies WHERE status='active' AND debt>0")) do
  local ok,v=eco:GetAccountBalance(account(b));if ok and v.balance_minor>=tonumber(b.debt) then job('tax',{company=b.id,from=account(b),amount=tonumber(b.debt)});return
  elseif tonumber(b.overdue)+C.grace<=t then U("UPDATE fb_companies SET status='liquidating',liquidate_until=? WHERE id=?",{t+C.liquidation,b.id}) end
 end
 for _,l in ipairs(Q('SELECT * FROM fb_licenses WHERE active=1 AND debt>0')) do
  local b=l.owner_type=='company' and company(l.owner_id);local from=b and account(b) or l.owner_type=='character' and bank(l.owner_id)
  if from and (not b or b.status=='active') then local ok,v=eco:GetAccountBalance(from);if ok and v.balance_minor>=tonumber(l.debt) then job('tax',{company=b and b.id,ownerType=l.owner_type,owner=l.owner_id,category=l.category,from=from,amount=tonumber(l.debt)});return end end
  if tonumber(l.overdue)+C.grace<=t then U('UPDATE fb_licenses SET active=0 WHERE owner_type=? AND owner_id=? AND category=?',{l.owner_type,l.owner_id,l.category});if b and b.status=='active' then U("UPDATE fb_companies SET status='liquidating',liquidate_until=? WHERE id=?",{t+C.liquidation,b.id}) end end
 end
 for _,b in ipairs(Q("SELECT * FROM fb_companies WHERE status='liquidating'")) do
  if liquidate(b,t) then return end
 end
 for _,b in ipairs(Q("SELECT * FROM fb_companies WHERE status='active' AND next_dividend<=?",{t})) do
  local schedule=t+C.week
  if b.dividend_mode=='fixed' or b.dividend_mode=='percentage' then
   local ok,v=eco:GetAccountBalance(account(b));if not ok then return end
   local surplus=math.max(0,v.balance_minor-tonumber(b.reserve_minor));local n=b.dividend_mode=='fixed' and math.min(surplus,tonumber(b.dividend_amount)) or (math.tointeger(surplus)*math.tointeger(b.dividend_amount))//10000
   if n>0 and totalDebt(b)==0 then distribution(b,n,nil,schedule,false);return end
  end
  U('UPDATE fb_companies SET next_dividend=? WHERE id=?',{schedule,b.id})
 end
end
-- Accrue work time in memory. Load the roster once, invalidate on actual
-- rank/membership/company changes, and journal only a real paycheck.
local payrollState,payrollFlush={},false
local function payroll()
 local players=core:GetPlayers()
 if not next(players) and not next(payrollState) then return end
 local policyJoin=workplaceReady and ' LEFT JOIN fb_workplace_policies w ON w.rank_id=e.rank_id' or ''
 local policyColumn=workplaceReady and ',w.policy AS workplace_policy' or ''
 local ids,seen={},{}
 for _,p in pairs(players)do
  local id=p.frontierCharacterId
  if id and not seen[id] then seen[id]=true;ids[#ids+1]=id end
 end
 table.sort(ids)
 local roster,online={},{}
 -- Fetch only online employees. Bound each query and keep deterministic cache keys.
 for first=1,#ids,64 do
  local args,marks={},{}
  for i=first,math.min(first+63,#ids)do args[#args+1]=ids[i];marks[#marks+1]='?' end
  local rows=Snapshot('SELECT e.*,r.wage,r.rights,b.status AS company_status'..policyColumn..' FROM fb_employees e JOIN fb_ranks r ON r.id=e.rank_id JOIN fb_companies b ON b.id=e.company_id'..policyJoin..' WHERE e.character_id IN ('..table.concat(marks,',')..')',args)
  for _,e in ipairs(rows)do roster[e.character_id]=e end
 end
 local t=now()
 for _,p in pairs(players)do
  local who=p.frontierCharacterId;online[who]=true
  local e=roster[who]
  if e and e.company_status=='active' then
   local a=payrollState[who];local seq=tonumber(e.pay_seq) or 0
   if not a or a.company~=e.company_id or a.rank~=e.rank_id then
    a={company=e.company_id,rank=e.rank_id,seq=seq,seconds=tonumber(e.seconds_online) or 0,last=t,saved=t};payrollState[who]=a
   end
   if a.pending and seq>a.seq then a.seconds=math.max(0,a.seconds-C.payInterval);a.pending=nil;a.seq=seq end
   if (not e.workplace_policy and not decode(e.rights).construction) or dutyActive(who,e) then
    local delta=math.max(0,math.min(30,t-a.last));a.seconds=a.seconds+delta
    if delta>0 then a.dirty=true end
   end
   a.last=t
   if a.seconds>=C.payInterval then
    local fresh=employee(who);local b=fresh and company(fresh.company_id)
    if fresh and b and b.status=='active' and fresh.company_id==a.company and fresh.rank_id==a.rank and ((not rankPolicy(fresh.rank_id) and not decode(fresh.rights).construction) or dutyActive(who,fresh)) then
     local wage=tonumber(fresh.wage) or 0;local to=wage>0 and bank(who)
     if wage<=0 then a.seconds=a.seconds-C.payInterval;a.dirty=true
     elseif to then
      local seqNow=tonumber(fresh.pay_seq) or 0
      if a.pending and seqNow>a.seq then a.seconds=math.max(0,a.seconds-C.payInterval);a.pending=nil;a.seq=seqNow
      else
       a.seq=seqNow;a.pending=a.pending or uuid()
       local remaining=math.max(0,a.seconds-C.payInterval)
       tx({sql('UPDATE fb_employees SET seconds_online=?,pay_seq=pay_seq+1 WHERE character_id=?',{remaining,who}),sql('INSERT INTO fb_jobs(id,kind,payload,created) VALUES(?,?,?,?)',{a.pending,'payroll',encode({company=b.id,actor=who,from=account(b),to=to,amount=wage}),t})})
       a.seconds=remaining;a.seq=seqNow+1;a.pending=nil;a.dirty=false;a.saved=t
      end
     end
    end
   end
  else payrollState[who]=nil end
 end
 for who,a in pairs(payrollState)do
  if not a.pending and a.dirty and (payrollFlush or not online[who] or t-a.saved>=300) then
   local saved=U('UPDATE fb_employees SET seconds_online=? WHERE character_id=? AND company_id=? AND rank_id=? AND pay_seq=?',{a.seconds,who,a.company,a.rank,a.seq})
   if saved~=nil then a.dirty=false;a.saved=t end
  end
  if not online[who] and not a.pending and not a.dirty then payrollState[who]=nil end
 end
 payrollFlush=false
end
AddEventHandler('frontier:state:flush',function()payrollFlush=true end)
MySQL.ready(function()
 requireThat(S('SELECT COUNT(*) AS n FROM fb_companies'),'Apply business migration');ready=true
 commerceReady=pcall(function()requireThat(Q('SELECT id FROM fb_invoices LIMIT 0'));requireThat(Q('SELECT id FROM fb_recurring_orders LIMIT 0'));requireThat(Q('SELECT fixture_id FROM fb_counter_menu LIMIT 0'))end)
 hospitalityReady=pcall(function() Q([[CREATE TABLE IF NOT EXISTS fb_hospitality_staff (fixture_id VARCHAR(39) NOT NULL, company_id VARCHAR(32) NOT NULL, character_id VARCHAR(100) NOT NULL, role VARCHAR(16) NOT NULL, PRIMARY KEY(fixture_id,character_id), INDEX(company_id)) ENGINE=InnoDB]]);Q([[CREATE TABLE IF NOT EXISTS fb_hospitality_player_orders (order_id VARCHAR(32) PRIMARY KEY,fixture_id VARCHAR(39) NOT NULL,table_id VARCHAR(39) NOT NULL,buyer VARCHAR(100) NOT NULL,expires_at BIGINT NOT NULL,status VARCHAR(16) NOT NULL DEFAULT 'waiting',INDEX(fixture_id,status),INDEX(buyer,fixture_id),INDEX(status,expires_at)) ENGINE=InnoDB]]) end)
 if not hospitalityReady then print('[frontier_business] Hospitality staff table unavailable; apply included SQL migration') end
 workplaceReady=pcall(function() S('SELECT rank_id FROM fb_workplace_policies LIMIT 1');S('SELECT facility_id FROM fb_workplace_names LIMIT 1');S('SELECT id FROM fb_production_orders LIMIT 1');S('SELECT company_order_id FROM frontier_production_station_jobs LIMIT 1') end)
 if not workplaceReady then print('[frontier_business] Apply 005_workplaces.sql; employee farm access disabled until migration') end
 CreateThread(function()
  local maintenance,cursorCreated,cursorId=0,0,''
  while true do Wait(5000);run(function()
   local j=(Scan('SELECT * FROM fb_jobs WHERE created>? OR (created=? AND id>?) ORDER BY created,id LIMIT 1',{cursorCreated,cursorCreated,cursorId},10) or {})[1]
   if j then cursorCreated,cursorId=tonumber(j.created) or 0,j.id;process(j);return end
   if cursorId~='' then cursorCreated,cursorId=0,'';return end
   local sale=(Scan("SELECT * FROM fb_retail WHERE state IN ('reserve','payment','return') AND retry_at<>2147483647 AND retry_at<=UNIX_TIMESTAMP() ORDER BY retry_at,created,id LIMIT 1",nil,60) or {})[1]
   if sale then
    local ok,e=pcall(retailStep,sale)
    U('UPDATE fb_retail SET retry_at=? WHERE id=? AND state=?',{now()+10,sale.id,sale.state})
    if not ok then print('[frontier_business] retail recovery '..sale.id..': '..tostring(e)) end
   end
   if now()>=maintenance then maintenance=now()+300;tick() end
  end) end
 end)
 -- Receipts are an independent read/write projection, not a company action.
 CreateThread(function()
  local lastIssue
  while true do
   Wait(60000)
   local ok,e=pcall(tradeReceipts)
   if not ok then if lastIssue~=tostring(e) then print('[frontier_business/receipts] '..tostring(e)) end;lastIssue=tostring(e)
   else lastIssue=nil end
  end
 end)
 CreateThread(function() while true do Wait(10000);run(payroll) end end)
end)
-- Map discovery only, never grants operational access. The property service
-- also verifies that the grantor still owns the plot in its live state.
exports('PropertyMapGrants',function(who)
 if GetInvokingResource()~='frontier_property' or not ready or type(who)~='string' then return {} end
 return Q([[SELECT DISTINCT g.property_id,g.grantor
 FROM fb_locations g JOIN fb_companies c ON c.id=g.company_id AND c.status='active'
 WHERE EXISTS (SELECT 1 FROM fb_employees e WHERE e.company_id=c.id AND e.character_id=?)
 OR EXISTS (SELECT 1 FROM fb_shares sh WHERE sh.company_id=c.id AND sh.character_id=?)]],{who,who}) or {}
end)
exports('HasCompanyPermission',function(id,who,perm) return ready and allowed(company(id),who,perm) or false end)
exports('CanUseProperty',function(id,who,sid,perm)
 if not ready or not allowed(company(id),who,perm) then return false end
 local g=S('SELECT * FROM fb_locations WHERE company_id=? AND property_id=?',{id,sid});return g and propertyOwner(g.grantor,sid) and decode(g.rights)[perm]==true or false
end)
exports('GetCompanyAccount',function(id,who,perm) local b=company(id);if ready and allowed(b,who,perm) then return account(b) end end)
exports('VerifyLicense',function(typ,id,category)
 -- Test the flag in SQL; oxmysql may decode BOOLEAN as true or as 1.
 if not ready or (typ~='character' and typ~='company') or type(id)~='string' or not C.licenses[category] then return false end
 return S('SELECT category FROM fb_licenses WHERE owner_type=? AND owner_id=? AND category=? AND active=1',{typ,id,category})~=nil
end)

-- Physical fixtures are ordinary Property furniture; only their stock and commercial ownership live here.
local openChest
local function fixture(id) if type(id)=='string' then return S('SELECT * FROM fb_fixtures WHERE id=?',{id}) end end
local function fixturePosition(sid,id) return exports.frontier_property:GetBusinessFixture(sid,id) end
local function fixtureKind(p) return p and (p.kind or (p.item=='property_counter' and 'counter' or p.item=='property_storage' and 'storage')) end
local function validFixture(f)
 if not f then return end
 local p=fixturePosition(f.property_id,f.id);if not p or not propertyOwner(f.grantor,f.property_id) then return end
 if f.owner_type=='company' then
  local b=company(f.owner_id);local g=S('SELECT * FROM fb_locations WHERE company_id=? AND property_id=?',{f.owner_id,f.property_id})
  if not b or b.status~='active' or not g or not propertyOwner(g.grantor,f.property_id) or not decode(g.rights)[f.kind=='counter' and 'retail' or 'stock'] then return end
 end
 return p
end
local hospitalityAlcohol={saloon_beer=true,saloon_whiskey=true,saloon_wine=true,saloon_brandy=true,saloon_rum=true}
local function fixtureRight(f,who,perm)
 if f.owner_type=='character' then return f.owner_id==who end
 local b=company(f.owner_id)
 if b and b.status=='liquidating' then return (perm=='retrieve' or perm=='stock') and isOwner(b.id,who)~=nil end
 return allowed(b,who,perm)
end
-- Event host funding and settlement use durable, replayable economy keys.
local venueReady=false
local venueRepCache,venueActiveCache={},{}
local venueEventTypes={
 {id='dice',name='Dice evening',cost=300,duration=420,quality=25,rep=0,seats=2,admission=45},
 {id='poker',name='Poker competition',cost=800,duration=600,quality=35,rep=10,seats=4,admission=95},
 {id='blackjack',name='Blackjack night',cost=1200,duration=720,quality=45,rep=20,seats=4,admission=135},
 {id='high_roller',name='High roller night',cost=2500,duration=900,quality=65,rep=35,seats=6,admission=260},
 {id='grand',name='Grand gambling tournament',cost=5000,duration=1200,quality=80,rep=60,seats=8,admission=500}
}
local function eventType(id)
 for _,v in ipairs(venueEventTypes)do if v.id==id then return v end end
end
local function venueReputation(fid,owner,layout)
 if not venueReady then return 0 end
 local key=fid..':'..owner; local v=venueRepCache[key];if v and v.untilAt>now()then return v.score end
 local sales=S([[SELECT COALESCE(SUM(state='done'),0) AS good,COALESCE(SUM(state='failed'),0) AS bad FROM frontier_market_specialty WHERE fixture_id=? AND company=? AND mode='counter' AND (profile LIKE 'hospitality:%' OR profile LIKE 'restaurant:%') AND matched_at>=DATE_SUB(UTC_TIMESTAMP(),INTERVAL 30 DAY)]],{fid,owner})or {}
 local events=S([[SELECT COALESCE(SUM(revenue>=cost),0) AS wins,COALESCE(SUM(revenue<cost),0) AS losses FROM fb_venue_events WHERE fixture_id=? AND company_id=? AND state='complete' AND ends_at>=?]],{fid,owner,now()-2592000})or {}
 local rounds=H3.reputationRounds(fid,owner)
 if layout and GetResourceState('frontier_character')=='started'then
  local ids={};for _,t in ipairs(layout.gamingTables or {})do ids[#ids+1]=t.id end
  local ok,ledger=pcall(function()return exports.frontier_character:VenueGamingLedger(ids,'company:'..owner)end)
  if ok then for _,v in pairs(ledger or {})do rounds=rounds+(v.npcRounds or 0)end end
 end
 local score=math.max(0,math.min(100,math.min(30,math.floor(2*math.sqrt(rounds)))+math.floor(3*math.sqrt(tonumber(sales.good)or 0))+4*(tonumber(events.wins)or 0)-math.floor(math.sqrt(tonumber(sales.bad)or 0))-2*(tonumber(events.losses)or 0)))
 venueRepCache[key]={score=score,untilAt=now()+120};return score
end
local function activeVenueEvent(fid)
 if not venueReady then return nil end
 return S("SELECT * FROM fb_venue_events WHERE fixture_id=? AND state IN ('funding','scheduled','active','settling') ORDER BY created_at DESC LIMIT 1",{fid})
end
local function eventView(f,layout,who)
 if not venueReady or f.owner_type~='company' then return nil end
 local rep=venueReputation(f.id,f.owner_id,layout)
 local types,groups,usable={},{},0
 for _,seat in ipairs(layout.gameSeats or {})do groups[seat.table]=(groups[seat.table]or 0)+1 end
 for _,n in pairs(groups)do if n>=2 then usable=usable+n end end
 for _,v in ipairs(venueEventTypes)do
  local t={};for k,x in pairs(v)do t[k]=x end
  t.available=layout.open and layout.gambling and layout.entrance~=nil and layout.quality>=v.quality and rep>=v.rep and usable>=v.seats;types[#types+1]=t
 end
 local event=activeVenueEvent(f.id)
 if event then local a=S('SELECT COALESCE(SUM(guests),0) AS guests FROM fb_venue_event_visits WHERE event_id=?',{event.id});event.guests=tonumber(a and a.guests)or 0 end
 return {reputation=rep,types=types,event=event,canHost=fixtureRight(f,who,'retail') and fixtureRight(f,who,'finance'),history=Q("SELECT kind,cost,revenue,state,ends_at FROM fb_venue_events WHERE fixture_id=? AND company_id=? AND state IN ('complete','failed') ORDER BY created_at DESC LIMIT 8",{f.id,f.owner_id})or {}}
end
local function startVenueEvent(f,layout,who,kind)
 requireThat(venueReady and f and f.owner_type=='company' and validFixture(f) and fixtureRight(f,who,'retail') and fixtureRight(f,who,'finance'),'Company retail and finance permissions required')
 local t=eventType(kind)
 requireThat(t and layout and layout.open and layout.gambling and layout.entrance and layout.quality>=t.quality and venueReputation(f.id,f.owner_id,layout)>=t.rep,'Event quality or reputation requirement not met')
 local groups={};for _,seat in ipairs(layout.gameSeats or {})do groups[seat.table]=(groups[seat.table]or 0)+1 end
 local usable=0;for _,count in pairs(groups)do if count>=2 then usable=usable+count end end
 requireThat(usable>=t.seats,'Link enough functional gaming seats')
 requireThat(not activeVenueEvent(f.id),'An event is already scheduled here')
 requireThat(not S("SELECT id FROM fb_venue_events WHERE company_id=? AND state IN ('funding','scheduled','active','settling') LIMIT 1",{f.owner_id}),'Company already has an event')
 local b=company(f.owner_id);requireThat(b and account(b),'Company bank unavailable')
 local id=uuid()
 requireThat(U([[INSERT INTO fb_venue_events(id,fixture_id,company_id,bank,kind,cost,state,created_at,starts_at,ends_at,revenue)
 VALUES(?,?,?,?,?,?,'funding',?,0,0,0)]],{id,f.id,f.owner_id,account(b),t.id,t.cost,now()})==1,'Could not schedule event')
 venueActiveCache[f.id]=nil
end
local function eventNotice(e,t)
 if GetResourceState('frontier_character')~='started'then return end
 local f=fixture(e.fixture_id);local b=company(e.company_id)
 if not f or not b then return end
 local p=fixturePosition(f.property_id,f.id);if not p then return end
 local region='global'
 pcall(function()exports.frontier_character:PublishNews({key='venue:event:'..e.id,region=region,category='general',headline=t.name..' at '..tostring(f.name):sub(1,90),body=('Hosted by %s. Visit the gaming tables at %s. Start in one minute; the event runs for %d minutes. Location: %.0f, %.0f.'):format(b.name,f.name,math.floor(t.duration/60),p.x,p.y),expires=tonumber(e.ends_at)})end)
end
local function eventStep(e)
 local t=eventType(e.kind);if not t then return end
 local bank=tonumber(e.bank)
 if e.state=='funding'then
  local ok,why=eco:DebitAccount(bank,tonumber(e.cost),{key='venue:event:'..e.id..':cost',reason='Venue event hosting',reference=e.id})
  if ok then
   local start=now()+60;local finish=start+t.duration
   U("UPDATE fb_venue_events SET state='scheduled',starts_at=?,ends_at=? WHERE id=? AND state='funding'",{start,finish,e.id})
   e.starts_at=start;e.ends_at=finish;eventNotice(e,t)
  elseif why=='insufficient_funds' or why=='insufficient_balance' or why=='balance_limit' or why=='forbidden'then U("UPDATE fb_venue_events SET state='failed',ends_at=? WHERE id=? AND state='funding'",{now(),e.id})end
 elseif e.state=='scheduled' and now()>=tonumber(e.starts_at)then
  U("UPDATE fb_venue_events SET state='active' WHERE id=? AND state='scheduled'",{e.id})
 elseif e.state=='active' and now()>=tonumber(e.ends_at)then
  local total=S('SELECT COALESCE(SUM(admission),0) AS revenue FROM fb_venue_event_visits WHERE event_id=?',{e.id})
  local revenue=math.min(tonumber(e.cost)*3,tonumber(total and total.revenue)or 0)
  U("UPDATE fb_venue_events SET state='settling',revenue=? WHERE id=? AND state='active'",{revenue,e.id})
 elseif e.state=='settling'then
  local revenue=tonumber(e.revenue)
  local ok=revenue==0 or eco:CreditAccount(bank,revenue,{key='venue:event:'..e.id..':income',reason='Venue event admissions',reference=e.id})
  if ok then U("UPDATE fb_venue_events SET state='complete' WHERE id=? AND state='settling'",{e.id});venueRepCache[e.fixture_id..':'..e.company_id]=nil end
 end
end
MySQL.ready(function()
 local ok,err=pcall(function()
  Q([[CREATE TABLE IF NOT EXISTS fb_venue_events (
   id VARCHAR(32) PRIMARY KEY,fixture_id VARCHAR(39) NOT NULL,company_id VARCHAR(32) NOT NULL,bank BIGINT UNSIGNED NOT NULL,
   kind VARCHAR(24) NOT NULL,cost INT UNSIGNED NOT NULL,state VARCHAR(16) NOT NULL,
   created_at BIGINT UNSIGNED NOT NULL,starts_at BIGINT UNSIGNED NOT NULL,ends_at BIGINT UNSIGNED NOT NULL,revenue INT UNSIGNED NOT NULL DEFAULT 0,
   KEY venue_event_fixture(fixture_id,state),KEY venue_event_company(company_id,state),KEY venue_event_due(state,ends_at)
  ) ENGINE=InnoDB]])
  Q([[CREATE TABLE IF NOT EXISTS fb_venue_event_visits (
   event_id VARCHAR(32) NOT NULL,visit_id VARCHAR(90) NOT NULL,guests TINYINT UNSIGNED NOT NULL,admission INT UNSIGNED NOT NULL,
   PRIMARY KEY(event_id,visit_id)
  ) ENGINE=InnoDB]])
 end);venueReady=ok;if not ok then print('[frontier_business/events] '..tostring(err))end
end)
CreateThread(function()
 while true do
  Wait(10000)
  if ready and venueReady and not businessBusy() then
   run(function()
    for _,e in ipairs(Q("SELECT * FROM fb_venue_events WHERE state='funding' OR state='settling' OR (state='scheduled' AND starts_at<=?) OR (state='active' AND ends_at<=?) ORDER BY created_at LIMIT 10",{now(),now()})or {})do
     local ok,err=pcall(eventStep,e);if not ok then print('[frontier_business/events] '..tostring(err))end
    end
   end)
  end
 end
end)
-- Only the property scheduler may report a durable paid NPC visit. Insert
-- from active event in one statement, so a late arrival cannot alter settlement.
exports('RecordVenueEventVisit',function(fid,visit,guests,profile)
 if GetInvokingResource()~='frontier_property' or not venueReady or not str(fid,39) or not str(visit,90) or not integer(guests,2,4) then return false end
 local cached=venueActiveCache[fid];if cached and cached>now()then return false end
 local e=activeVenueEvent(fid);if not e then venueActiveCache[fid]=now()+45;return false end
 if e.state~='active' or now()>=tonumber(e.ends_at)then return false end
 local t=eventType(e.kind);if not t then return false end
 local f=fixture(fid);if not f or f.owner_id~=e.company_id or not validFixture(f)then return false end
 local layout=exports.frontier_property:HospitalityLayout(f.property_id,fid);local rep=venueReputation(fid,e.company_id,layout)
 if not layout or not layout.open or not layout.gambling then return false end
 local admission=math.floor(guests*t.admission*(.65+rep/150+layout.quality/250)*math.random(65,145)/100*(profile=='vip' and 1.5 or profile=='high_roller' and 1.3 or profile=='wealthy' and 1.15 or 1))
 return U([[INSERT IGNORE INTO fb_venue_event_visits(event_id,visit_id,guests,admission)
 SELECT id,?,?,? FROM fb_venue_events WHERE id=? AND state='active' AND ends_at>?]],{visit,guests,admission,e.id,now()})==1
end)
exports('PayVenueGaming',function(key)
 if GetInvokingResource()~='frontier_character' or not ready or not str(key,100) then return false end
 local row=S("SELECT payload FROM frontier_social_parts WHERE part_key=?",{ 'gamepay:'..key })
 if not row then return false end
 local intent=decode(row.payload);if type(intent)~='table' or not str(intent.company,32) or not integer(intent.amount,1,100000)then return false end
 local b=company(intent.company);if not b or not account(b)then return false end
 return eco:CreditAccount(account(b),intent.amount,{key='venue:game:'..key,reason='Gaming table commission',reference=intent.company})
end)
-- Read-only on-demand directory; opening a physical counter still requires proximity.
venueDirectory=function(b,who)
 if not b or not allowed(b,who,'retail') then return {} end
 local out={}
 for _,f in ipairs(Q("SELECT * FROM fb_fixtures WHERE owner_type='company' AND owner_id=? AND kind='counter' ORDER BY name LIMIT 100",{b.id})or {})do
  local p=validFixture(f)
  if p then
   local l=exports.frontier_property:HospitalityLayout(f.property_id,f.id)
   out[#out+1]={id=f.id,property=f.property_id,name=f.name,kind=l and l.kind or 'store',open=l and l.open,quality=l and l.quality,entrance=l and l.entrance~=nil,point={x=p.x,y=p.y,z=p.z}}
  end
 end
 return out
end
openDirectoryVenue=function(src,d)
 local who=cid(src);local f=fixture(d.id);local b=f and f.owner_type=='company' and company(f.owner_id)
 requireThat(who and b and b.id==d.company and allowed(b,who,'retail') and f.kind=='counter','Retail permission required')
 local p=validFixture(f);requireThat(p and near(src,p,C.storageDistance),'Approach the establishment counter first.')
 sessions[src]={property=f.property_id,fixture=f.id}
end
local function stock(f)
 local ok,v=inv:GetStorageContents('business_'..f.id);requireThat(ok,'Stock unavailable')
 local items={};for _,s in pairs(v.slots or {}) do if s.item or s.itemId or s.item_id then local k=s.item or s.itemId or s.item_id;items[k]=(items[k] or 0)+tonumber(s.quantity or 0) end end
 return items
end
receipt=function(typ,id,ref,detail)
 Q('INSERT IGNORE INTO fb_receipts(id,owner_type,owner_id,reference_id,detail,created) VALUES(?,?,?,?,?,?)',{uuid(),typ,id,ref,encode(detail),now()})
end
local function hospitalityRole(f,who)
 if not hospitalityReady or not f or f.owner_type~='company' then return nil end
 local e=employee(who);if not e or e.company_id~=f.owner_id then return nil end
 local r=S('SELECT role FROM fb_hospitality_staff WHERE fixture_id=? AND company_id=? AND character_id=?',{f.id,f.owner_id,who})
 return r and r.role or nil
end
local function hospitalityTickets(f)
 local out=Q([[SELECT id,item_id,quantity,amount,profile,state,issue,JSON_UNQUOTE(JSON_EXTRACT(asset_snapshot,'$.customerType')) AS customerType,TIMESTAMPDIFF(SECOND,UTC_TIMESTAMP(),deadline) AS remaining FROM frontier_market_specialty WHERE fixture_id=? AND company=? AND mode='counter' AND profile IN ('hospitality:waiting','hospitality:served') AND (state IN ('pay','goods','settle','refund') OR created_at>=DATE_SUB(UTC_TIMESTAMP(),INTERVAL 30 MINUTE)) ORDER BY (profile='hospitality:waiting' AND state='pay') DESC,created_at DESC LIMIT 25]],{f.id,f.owner_id}) or {}
 for _,r in ipairs(out)do r.source='NPC' end
 if hospitalityReady then
  for _,r in ipairs(Q([[SELECT r.id,r.item_id,r.quantity,r.price AS amount,r.state,h.status AS ticket_status,h.expires_at-? AS remaining,h.table_id
  FROM fb_hospitality_player_orders h JOIN fb_retail r ON r.id=h.order_id WHERE h.fixture_id=? AND (h.status='waiting' OR r.created>=?) ORDER BY (h.status='waiting') DESC,r.created DESC LIMIT 25]],{now(),f.id,now()-1800})or {})do
   r.source='Player';r.profile=r.ticket_status=='waiting' and 'hospitality:waiting' or 'hospitality:served'
   if r.state=='reserve' and r.ticket_status=='waiting' and (tonumber(r.remaining)or 0)>0 then r.state='pay' end
   if r.state=='paid' or r.state=='complete' then r.state='done' end
   out[#out+1]=r
  end
 end
 return out
end
local function hospitalityView(f,who,layout,manage,access)
 if not f or not layout or layout.kind=='store' or not validFixture(f) then return nil end
 local role=hospitalityRole(f,who)
 if not manage and not access and not role then return nil end
 local b=f.owner_type=='company' and company(f.owner_id);local canServe=manage or (role=='waiter' or role=='general' or role=='bartender') and access
 local out={role=role,canServe=canServe,staffReady=hospitalityReady,orders={},staff={},stations={},sales={},gaming={},canStaff=false}
 -- A retail manager may assign only current employees; the existing rank remains authoritative.
 out.canStaff=b and (isOwner(b.id,who)~=nil or allowed(b,who,'hire')) or false
 if canServe or access then
  out.orders=hospitalityTickets(f)
 end
 if out.canStaff and hospitalityReady then
  out.staff=Q([[SELECT e.character_id,r.name AS rank_name,h.role,c.full_name AS name FROM fb_employees e JOIN fb_ranks r ON r.id=e.rank_id LEFT JOIN frontier_character_data c ON c.character_id=e.character_id LEFT JOIN fb_hospitality_staff h ON h.fixture_id=? AND h.character_id=e.character_id AND h.company_id=e.company_id WHERE e.company_id=? LIMIT 50]],{f.id,f.owner_id}) or {}
 end
 local kinds={property_station_stove='stove',property_station_oven='oven',property_station_prep='prep',property_station_grill='grill',property_station_coffee='coffee',property_station_bar='bar',property_station_brewery='brewery'}
 out.pantry={};for _,l in ipairs(layout.links or {})do if l.active and (l.role=='storage' or l.item=='property_storage') then local pantry=fixture(l.id);if pantry and pantry.owner_type==f.owner_type and pantry.owner_id==f.owner_id and validFixture(pantry) and fixtureRight(pantry,who,'stock') then local contents=stock(pantry);out.pantry[#out.pantry+1]={name=pantry.name,items=contents}end end;local station=l.station or kinds[l.item];if l.active and ({stove=true,oven=true,prep=true,grill=true,coffee=true,bar=true,brewery=true})[station]then
  local recipes={};if GetResourceState('frontier_production')=='started'then recipes=exports.frontier_production:CompanyStationRecipes(station)or {}end
  out.stations[#out.stations+1]={id=l.id,name=l.name,kind=station,recipes=recipes}
 end end
 if manage then
  out.events=eventView(f,layout,who)
  out.customers=Q([[SELECT JSON_UNQUOTE(JSON_EXTRACT(asset_snapshot,'$.customerType')) AS customerType,COUNT(*) AS visits,SUM(quantity) AS units,SUM(amount) AS revenue FROM frontier_market_specialty WHERE fixture_id=? AND company=? AND mode='counter' AND state='done' AND completed_at>=DATE_SUB(UTC_TIMESTAMP(),INTERVAL 7 DAY) AND JSON_EXTRACT(asset_snapshot,'$.customerType') IS NOT NULL GROUP BY customerType]],{f.id,f.owner_id})or {}
  out.sales=Q([[SELECT item_id,SUM(quantity) AS units,SUM(total) AS revenue FROM (
   SELECT item_id,quantity,price AS total FROM fb_retail WHERE fixture_id=? AND state IN ('paid','complete') AND created>=?
   UNION ALL SELECT item_id,quantity,amount AS total FROM frontier_market_specialty WHERE fixture_id=? AND mode='counter' AND state='done' AND completed_at>=DATE_SUB(UTC_TIMESTAMP(),INTERVAL 7 DAY)
  ) sales GROUP BY item_id ORDER BY revenue DESC LIMIT 30]],{f.id,now()-604800,f.id}) or {}
  if b and allowed(b,who,'finance')then
   out.cashflow=commerceStats(b)
   if #out.stations>0 then
    local marks,args={},{};for _,st in ipairs(out.stations)do marks[#marks+1]='?';args[#args+1]=st.id end
    args[#args+1]=account(b)
    local ok,wages=pcall(S,[[SELECT COALESCE(SUM(l.amount_minor),0) AS wages FROM frontier_production_station_jobs j JOIN frontier_economy_operations o ON o.request_key=CONCAT('station:',j.id,':wage') JOIN frontier_economy_ledger l ON l.operation_id=o.id WHERE j.station_id IN (]]..table.concat(marks,',')..[[) AND l.account_id=? AND l.entry_type='debit' AND l.created_at>=DATE_SUB(UTC_TIMESTAMP(),INTERVAL 7 DAY)]],args)
    if ok and wages then out.stationWages=tonumber(wages.wages)or 0 end
   end
  end
  if GetResourceState('frontier_character')=='started'then
   local ids={};for _,t in ipairs(layout.gamingTables or {})do ids[#ids+1]=t.id end
   local ok,v=pcall(function()return exports.frontier_character:VenueGamingLedger(ids)end);if ok then for _,id in ipairs(ids)do out.gaming[#out.gaming+1]=v and v[id] or {tableId=id,npcChips=0,playerChips=0,npcRounds=0,playerRounds=0,today=0}end end
  end
 end
 out.v3=H3.view(f,layout,who)
 return out
end
fixtureView=function(src,sid,id)
 local who=cid(src);local p=fixturePosition(sid,id);local session=sessions[src];local tableId=session and session.tableId
 local tableAccess=tableId and exports.frontier_property:ValidateHospitalityTable(src,sid,id,tableId)
 requireThat(who and p and (tableId and tableAccess or not tableId and near(src,p,C.storageDistance)),'Approach fixture or linked dining table')
 local f=fixture(id);if tableId then requireThat(f and validFixture(f),'Establishment unavailable')end
 local canSetup=not tableId and propertyOwner(who,sid)
 local options={}
 if canSetup then for _,b in ipairs(Q("SELECT c.id,c.name FROM fb_companies c JOIN fb_locations l ON c.id=l.company_id WHERE l.property_id=? AND c.status='active'",{sid})) do if allowed(company(b.id),who,'locations') then options[#options+1]=b end end end
 local layout
 if f and GetResourceState('frontier_property')=='started' then local ok,v=pcall(function()return exports.frontier_property:HospitalityLayout(sid,id)end);if ok then layout=v end end
 local products,available,history,summary,market={},{},{},{},{}
 local manage=not tableId and f and fixtureRight(f,who,'retail') or false
 local access=not tableId and f and fixtureRight(f,who,'stock') or false
 if f and validFixture(f) then
  local quantities=stock(f)
  local function label(item)
   local ok,def=inv:GetTradeItemDefinition(item);return ok and def and def.name or item,ok and def and def.classification or nil
  end
  local listed={}
  for _,row in ipairs(Q(commerceReady and 'SELECT p.*,m.title,m.description FROM fb_prices p LEFT JOIN fb_counter_menu m ON m.fixture_id=p.fixture_id AND m.item_id=p.item_id WHERE p.fixture_id=?' or 'SELECT * FROM fb_prices WHERE fixture_id=?',{id}))do
   listed[row.item_id]=row;local title,classification=label(row.item_id);products[#products+1]={item=row.item_id,name=title,group=hospitalityAlcohol[row.item_id] and 'alcohol' or classification=='food' and 'food' or classification=='drink' and 'drink' or 'other',title=row.title,description=row.description,price=row.price,quantity=quantities[row.item_id] or 0}
  end
  if manage or access then
   for item,n in pairs(quantities)do if n>0 then local ok,def=inv:GetTradeItemDefinition(item);if ok and def and def.transferable then available[#available+1]={item=item,name=def.name or item,quantity=n,price=listed[item] and listed[item].price or 0}end end end
   for item,row in pairs(listed)do if not quantities[item]then available[#available+1]={item=item,name=label(item),quantity=0,price=row.price}end end
   table.sort(available,function(a,b)return a.name<b.name end)
   if GetResourceState('frontier_market')=='started' then
    local items={};for item in pairs(quantities)do items[item]=true end;for item in pairs(listed)do items[item]=true end
    local ok,result=pcall(function()return exports.frontier_market:CounterMarketStatus(id,items,layout)end);if ok then market=result or {}end
   end
   if f.kind=='counter'then
    local ok,rows=pcall(Q,[[SELECT item_id,quantity,amount,state,issue,UNIX_TIMESTAMP(created_at) AS created FROM frontier_market_specialty WHERE fixture_id=? AND mode='counter' ORDER BY created_at DESC LIMIT 25]],{id})
    if ok then for _,v in ipairs(rows or {})do v.customer='NPC';history[#history+1]=v end end
    for _,v in ipairs(Q([[SELECT item_id,quantity,price AS amount,state,created FROM fb_retail WHERE fixture_id=? ORDER BY created DESC LIMIT 25]],{id})or {})do v.customer='Player';history[#history+1]=v end
    table.sort(history,function(a,b)return tonumber(a.created or 0)>tonumber(b.created or 0)end)
    local player=S([[SELECT COALESCE(SUM(price),0) AS revenue,COALESCE(SUM(quantity),0) AS units FROM fb_retail WHERE fixture_id=? AND state IN ('paid','complete') AND created>=UNIX_TIMESTAMP(UTC_DATE())]],{id})
    local npcOk,npc=pcall(S,[[SELECT COALESCE(SUM(amount),0) AS revenue,COALESCE(SUM(quantity),0) AS units FROM frontier_market_specialty WHERE fixture_id=? AND mode='counter' AND state='done' AND completed_at>=UTC_DATE()]],{id})
    summary={playerRevenue=tonumber(player and player.revenue)or 0,playerUnits=tonumber(player and player.units)or 0,npcRevenue=npcOk and tonumber(npc and npc.revenue)or 0,npcUnits=npcOk and tonumber(npc and npc.units)or 0,npcEligible=f.owner_type=='company'}
   end
  end
 end
 local hospitality
 if not tableId and f then hospitality=hospitalityView(f,who,layout,manage,access)end
 if layout and not tableId then layout.visits=exports.frontier_property:HospitalityVisitCount(id);layout.gamblingSession=exports.frontier_property:HospitalityGamblingStats(id,sid,f and f.owner_type=='company' and ('company:'..f.owner_id) or nil)end
 local myOrders={}
 if tableId and hospitalityReady then myOrders=Q([[SELECT r.id,r.item_id,r.quantity,r.price AS amount,r.state,h.status AS ticket_status,h.expires_at-? AS remaining FROM fb_hospitality_player_orders h JOIN fb_retail r ON r.id=h.order_id WHERE h.fixture_id=? AND h.buyer=? AND (h.status='waiting' OR r.created>=?) ORDER BY r.created DESC LIMIT 15]],{now(),id,who,now()-1800})or {}end
 if tableId and layout then layout={kind=layout.kind,open=layout.open,seats=layout.seats,serviceMode='manual',playerTickets=hospitalityReady and H3.isReady()}end
 TriggerClientEvent('frontier_business:view',src,{fixture={id=id,property=sid,kind=fixtureKind(p),registered=f,tableOrder=tableId~=nil,commerceReady=commerceReady,setup=canSetup,canLink=not tableId and canSetup and manage and f and f.kind=='counter' or false,companies=options,products=products,available=available,history=history,summary=summary,market=market,layout=layout,hospitality=hospitality,myOrders=myOrders,manage=manage,access=access,unregister=f and canSetup or false}})
end
AddEventHandler('frontier_business:fixture',function(src,sid,id,tableId)
 if GetInvokingResource()~='frontier_property' then return end
 CreateThread(function() run(function()
  local p=fixturePosition(sid,id)
  requireThat(p and (tableId and exports.frontier_property:ValidateHospitalityTable(src,sid,id,tableId) or not tableId and near(src,p,C.storageDistance)),'Approach fixture or linked dining table')
  if fixtureKind(p)=='storage' and not tableId then
   sessions[src]=nil;sectionWanted[src]=nil;specialtyWanted[src]=nil
   return openChest(src,sid,id)
  end
  sessions[src]={property=sid,fixture=id,tableId=tableId};fixtureView(src,sid,id)
 end,src) end)
end)
exports('FixtureBound',function(id) return not ready or fixture(id)~=nil end)
local function canAccessStorage(src,id,action)
 if not ready or type(id)~='string' then return false end
 local f=fixture(id:match('^business_([a-f0-9]+)$'));local who=cid(src)
 if not f or not who then return false end
 local p=validFixture(f)
 local b=f.owner_type=='company' and company(f.owner_id)
 if b and b.status=='liquidating' and tonumber(b.liquidate_until)>now() and isOwner(b.id,who) then
  p=exports.frontier_property:GetBusinessFixtureRecovery(f.property_id,f.id);return p and near(src,p,C.storageDistance) and (action=='view' or action=='retrieve') or false
 end
 if not p then
  -- Revoked grants or foreclosed plots cannot strand stock. Only recovery, at the original physical location.
  if (f.owner_type=='character' and f.owner_id==who or b and b.status=='active' and isOwner(b.id,who)) then
   p=exports.frontier_property:GetBusinessFixtureRecovery(f.property_id,f.id)
   return p and near(src,p,C.storageDistance) and (action=='view' or action=='retrieve') or false
  end
  return false
 end
 if not near(src,p,C.storageDistance) then return false end
 if action=='view' then return fixtureRight(f,who,'stock') end
 if action=='store' then return fixtureRight(f,who,'deposit') end
 if action=='retrieve' then return fixtureRight(f,who,'retrieve') end
 if action=='storageMove' or action=='storageSplit' then return fixtureRight(f,who,'deposit') and fixtureRight(f,who,'retrieve') end
 return false
end
exports('CanAccessStorage',canAccessStorage)

-- Storage furniture opens straight into Inventory. Keep sales counters on their
-- retail interface, and never create a registration on behalf of a non-owner.
openChest=function(src,sid,id)
 local who=cid(src);local p=fixturePosition(sid,id)
 requireThat(who and p and fixtureKind(p)=='storage' and near(src,p,C.storageDistance),'Approach storage chest')
 local f=fixture(id)
 if not f then
  requireThat(propertyOwner(who,sid),'Only a property owner can initialize a new chest')
  local storage='business_'..id
  local found,existing=inv:GetStorageContents(storage)
  requireThat(found and not next(existing.slots or {}) or not found and existing=='not_found','Unregistered stock requires administrator recovery')
  local ok,e=inv:CreateStorage({id=storage,name='Commercial stock',slots=100,grams=1000000,ace=''});requireThat(ok,e)
  p=fixturePosition(sid,id)
  requireThat(cid(src)==who and p and fixtureKind(p)=='storage' and propertyOwner(who,sid) and near(src,p,C.storageDistance),'Character or property changed')
  Q('INSERT INTO fb_fixtures VALUES(?,?,?,?,?,?,?)',{id,sid,'character',who,'storage','Storage chest',who})
 end
 requireThat(canAccessStorage(src,'business_'..id,'view'),'You do not have access to this chest')
 local ok,e=inv:OpenStorage(src,'business_'..id);requireThat(ok,e)
end

local function linkOption(f,who,id)
 local b=company(id)
 if not b or not allowed(b,who,'locations') or not allowed(b,who,'stock') then return end
 local g=S('SELECT * FROM fb_locations WHERE company_id=? AND property_id=?',{id,f.property_id})
 if not g or not propertyOwner(g.grantor,f.property_id) or decode(g.rights).stock~=true then return end
 return b
end
exports('GetChestHeader',function(src,storage)
 if GetInvokingResource()~='frontier_inventory' or not ready or type(storage)~='string' then return end
 local f=fixture(storage:match('^business_([a-f0-9]+)$'));local who=cid(src)
 if not f or f.kind~='storage' or not who or not canAccessStorage(src,storage,'view') then return end
 local b=f.owner_type=='company' and company(f.owner_id)
 local out={name=f.name,owner=b and b.name or 'Personal storage',linked=f.owner_type=='company',options={}}
 if f.owner_type=='character' and f.owner_id==who and propertyOwner(who,f.property_id) and validFixture(f) then
  for _,r in ipairs(Q("SELECT c.id,c.name FROM fb_companies c JOIN fb_locations l ON c.id=l.company_id WHERE l.property_id=? AND c.status='active' ORDER BY c.name",{f.property_id})) do
   if linkOption(f,who,r.id) then out.options[#out.options+1]={id=r.id,name=r.name} end
  end
 end
 return out
end)
exports('LinkChest',function(src,storage,target,revision)
 if GetInvokingResource()~='frontier_inventory' then return false,'forbidden' end
 if not ready or businessBusy() then return false,'busy' end
 if type(storage)~='string' or not storage:match('^business_[a-f0-9]+$') or type(target)~='string' or #target~=32 or not target:match('^[a-f0-9]+$') or not integer(revision,0,4294967294) then return false,'invalid_request' end
 busy=true
 local success,ok,err=pcall(function()
  local who=cid(src);local f=fixture(storage:sub(10))
  if not who or not f or f.kind~='storage' or not canAccessStorage(src,storage,'view') then return false,'forbidden' end
  -- Same target after an uncertain network response is an idempotent success.
  if f.owner_type=='company' and f.owner_id==target then return true end
  if f.owner_type~='character' or f.owner_id~=who or not propertyOwner(who,f.property_id) or not validFixture(f) or not linkOption(f,who,target) then return false,'forbidden' end
  for _,r in ipairs({'frontier_farming','frontier_production','frontier_logistics','frontier_trade'}) do
   local st=GetResourceState(r)
   if st~='missing' and st~='started' then return false,'busy' end
  end
  if GetResourceState('frontier_farming')=='started' and exports.frontier_farming:StorageBound(storage) or
     GetResourceState('frontier_production')=='started' and exports.frontier_production:StorageBound(storage) or
     GetResourceState('frontier_logistics')=='started' and exports.frontier_logistics:StockBound(storage) or
     GetResourceState('frontier_trade')=='started' and exports.frontier_trade:BusinessFixtureBusy(f.id) then return false,'chest_bound' end
  if S("SELECT id FROM fb_retail WHERE fixture_id=? AND state NOT IN ('complete','failed') LIMIT 1",{f.id}) then return false,'chest_bound' end
  local found,box=inv:GetStorageContents(storage)
  if not found then return false,box end
  if next(box.slots or {}) then return false,'chest_not_empty' end
  if box.revision~=revision then return false,'conflict' end
  if cid(src)~=who or not canAccessStorage(src,storage,'view') or not propertyOwner(who,f.property_id) or not linkOption(f,who,target) then return false,'forbidden' end
  -- Change registration and container revision atomically. A stale inventory
  -- transaction using the old revision cannot commit after ownership changes.
  local n=U([[UPDATE fb_fixtures f JOIN frontier_inventory_containers c ON c.id=?
   SET f.owner_type='company',f.owner_id=?,f.grantor=?,c.revision=c.revision+1
   WHERE f.id=? AND f.kind='storage' AND f.owner_type='character' AND f.owner_id=?
     AND c.revision=? AND NOT EXISTS (SELECT 1 FROM frontier_inventory_slots s WHERE s.container_id=c.id)]],
   {'s_'..storage,target,who,f.id,who,revision})
  if not n or n<1 then return false,'conflict' end
  return true
 end)
 busy=false
 if not success then print('[frontier_business] chest link: '..tostring(ok));return false,'database_error' end
 return ok,err
end)
fixtureAction=function(src,who,a,d)
 if a=='recoverFixture' then
  local f=fixture(d.id);requireThat(f and canAccessStorage(src,'business_'..f.id,'retrieve'),'Approach an authorized stock location')
  TriggerClientEvent('frontier_business:close',src);local ok,e=inv:OpenStorage(src,'business_'..f.id);requireThat(ok,e);return true
 end
 if a=='claimRetail' then
  local row=S("SELECT * FROM fb_retail WHERE id=? AND buyer=? AND state='paid'",{d.id,who});requireThat(row,'Purchase unavailable')
  local f=fixture(row.fixture_id);local p=f and fixturePosition(f.property_id,f.id)
  -- Already-paid customer stock is never confiscated as company property.
  requireThat(p and near(src,p,C.storageDistance) or not p and office(src),'Collect at the counter, or registry if the counter has closed')
  local ok,e=inv:BusinessMoveStock(row.fixture_id,row.id,who,row.item_id,tonumber(row.quantity),'claim');requireThat(ok,e)
  U("UPDATE fb_retail SET state='complete' WHERE id=?",{row.id});return true
 end
 if not ({fixtureSetup=true,fixtureStock=true,fixturePrice=true,fixtureMenu=true,fixtureBuy=true,fixtureRemove=true,fixtureOpen=true,fixtureLink=true,fixtureFurnitureMode=true,fixtureType=true,fixtureUnlink=true,fixtureGambling=true,hospitalityMode=true,hospitalityServe=true,hospitalityStaff=true,hospitalityCancel=true,venueEvent=true,hospitalityDuty=true,hospitalityPickup=true,hospitalityPickupSet=true,hospitalityAutomation=true,hospitalityGamingFund=true,hospitalityGamingTable=true})[a] then return false end
 local session=sessions[src];requireThat(session and session.fixture,'Open fixture first')
 local id,sid=session.fixture,session.property;local p=fixturePosition(sid,id)
 if session.tableId then
  requireThat((a=='fixtureBuy' or a=='hospitalityCancel') and p and exports.frontier_property:ValidateHospitalityTable(src,sid,id,session.tableId),'Order from your linked dining table only')
 else requireThat(p and near(src,p,C.storageDistance),'Approach fixture')end
 local f=fixture(id)
 if a=='fixtureFurnitureMode'then
  requireThat(not session.tableId and f and f.kind=='counter' and validFixture(f) and propertyOwner(who,sid),'Property owner permission required')
  local ok,why=exports.frontier_property:BeginFurnitureMode(src,sid,id);requireThat(ok,why);sessions[src]=nil;TriggerClientEvent('frontier_business:close',src);return true
 end
 if ({hospitalityDuty=true,hospitalityPickup=true,hospitalityPickupSet=true,hospitalityAutomation=true,hospitalityGamingFund=true,hospitalityGamingTable=true})[a]then
  local layout=f and f.kind=='counter' and validFixture(f) and exports.frontier_property:HospitalityLayout(sid,id)
  requireThat(not session.tableId and layout and layout.kind~='store','Establishment unavailable')
  return H3.action(src,f,layout,who,a,d)
 end
 if a=='venueEvent'then
  requireThat(f and f.kind=='counter' and validFixture(f),'Establishment unavailable')
  startVenueEvent(f,exports.frontier_property:HospitalityLayout(sid,id),who,d.kind);return true
 end
 if a=='hospitalityCancel' then
  requireThat(hospitalityReady and session.tableId and str(d.id,36),'Invalid order')
  requireThat(U([[UPDATE fb_retail r JOIN fb_hospitality_player_orders h ON h.order_id=r.id SET r.state='failed',h.status='cancelled' WHERE r.id=? AND h.fixture_id=? AND h.buyer=? AND r.state='reserve' AND r.retry_at=2147483647 AND h.status='waiting']],{d.id,id,who})>0,'Order already changed')
  return true
 end
 if a=='hospitalityMode' or a=='hospitalityServe' or a=='hospitalityStaff' then
  requireThat((not session.tableId or a=='hospitalityServe') and f and f.kind=='counter' and validFixture(f),'Establishment unavailable')
  local layout=exports.frontier_property:HospitalityLayout(sid,id)
  requireThat(layout and layout.kind~='store','Configure a hospitality venue first')
  if a=='hospitalityMode' then
   requireThat(fixtureRight(f,who,'retail') and (d.mode=='manual' or d.mode=='automatic'),'Retail permission required')
   requireThat(exports.frontier_property:SetHospitalityServiceMode(src,sid,id,d.mode),'Venue settings unavailable; retry shortly')
  elseif a=='hospitalityStaff' then
   requireThat(hospitalityReady and f.owner_type=='company' and (isOwner(f.owner_id,who) or allowed(company(f.owner_id),who,'hire')),'Company owner or hiring permission required')
   requireThat(str(d.target,100),'Choose a current company employee');local e=employee(d.target);requireThat(e and e.company_id==f.owner_id,'Choose a current company employee')
   requireThat(({waiter=true,cook=true,bartender=true,general=true,supplier=true,none=true})[d.role],'Invalid staff role')
   if d.role=='none'then U('DELETE FROM fb_hospitality_staff WHERE fixture_id=? AND character_id=?',{id,d.target})
   else U('INSERT INTO fb_hospitality_staff(fixture_id,company_id,character_id,role) VALUES(?,?,?,?) ON DUPLICATE KEY UPDATE company_id=VALUES(company_id),role=VALUES(role)',{id,f.owner_id,d.target,d.role})end
  else error('Start service duty and use G at the guest to deliver their order.',0)
  end
  return true
 end
 if a=='fixtureSetup' then
  requireThat(not f and propertyOwner(who,sid) and str(d.name,60),'Invalid fixture setup')
  local typ,owner='character',who;local kind=fixtureKind(p)
  if d.company and d.company~='' then
   local b=company(d.company);local g=S('SELECT * FROM fb_locations WHERE company_id=? AND property_id=?',{d.company,sid})
   requireThat(allowed(b,who,'locations') and g and propertyOwner(g.grantor,sid) and decode(g.rights)[kind=='counter' and 'retail' or 'stock'],'Company usage not granted')
   typ,owner='company',b.id
  end
  local ok,e=inv:CreateStorage({id='business_'..id,name='Commercial stock',slots=100,grams=1000000,ace='' });requireThat(ok,e)
  Q('INSERT INTO fb_fixtures VALUES(?,?,?,?,?,?,?)',{id,sid,typ,owner,kind,d.name,who})
 elseif a=='fixtureStock' then
  requireThat(f and (validFixture(f) or f.owner_type=='company' and company(f.owner_id).status=='liquidating') and fixtureRight(f,who,'stock'),'Denied')
  TriggerClientEvent('frontier_business:close',src);local ok,e=inv:OpenStorage(src,'business_'..id);requireThat(ok,e);return true
 elseif a=='fixtureRemove' then
  requireThat(f and propertyOwner(who,sid),'Plot owner required')
  requireThat(not H3.blockRemoval(f),'Withdraw gaming reserve and finish outstanding service first')
  local farm=GetResourceState('frontier_farming');requireThat(farm=='missing' or farm=='started' and not exports.frontier_farming:StorageBound('business_'..id),'Unlink farming storage and resolve orders first')
  local production=GetResourceState('frontier_production');requireThat(production=='missing' or production=='started' and not exports.frontier_production:StorageBound('business_'..id),'Unlink production storage and resolve orders first')
  local logistics=GetResourceState('frontier_logistics');requireThat(logistics~='started' or not exports.frontier_logistics:StockBound('business_'..id),'Resolve freight contracts first')
  requireThat(not S("SELECT id FROM frontier_market_specialty WHERE fixture_id=? AND state IN ('pay','goods','settle','refund') LIMIT 1",{id}),'Resolve NPC purchases first')
  requireThat(not exports.frontier_trade:BusinessFixtureBusy(id) and not next(stock(f)) and not S("SELECT id FROM fb_retail WHERE fixture_id=? AND state NOT IN ('complete','failed') LIMIT 1",{id}),'Empty storage and resolve purchases first')
  if f.kind=='counter'then local reset,why=exports.frontier_property:ConfigureHospitality(src,sid,id,'reset');requireThat(reset,why)end
  tx({sql('DELETE FROM fb_prices WHERE fixture_id=?',{id}),sql('DELETE FROM fb_fixtures WHERE id=?',{id})});if hospitalityReady then U('DELETE FROM fb_hospitality_staff WHERE fixture_id=?',{id})end
 elseif a=='fixturePrice' then
  requireThat(f and validFixture(f) and f.kind=='counter' and fixtureRight(f,who,'retail') and str(d.item,48) and integer(d.price,0,100000000),'Denied')
  local ok,def=inv:GetTradeItemDefinition(d.item);requireThat(ok and def.transferable,'Invalid item')
  if d.price==0 then U('DELETE FROM fb_prices WHERE fixture_id=? AND item_id=?',{id,d.item}) else Q('INSERT INTO fb_prices VALUES(?,?,?) ON DUPLICATE KEY UPDATE price=VALUES(price)',{id,d.item,d.price}) end
 elseif a=='fixtureMenu' then
  requireThat(commerceReady and f and validFixture(f) and f.kind=='counter' and fixtureRight(f,who,'retail') and str(d.item,48) and str(d.title,60) and type(d.description)=='string' and #d.description<=180,'Denied')
  requireThat(S('SELECT item_id FROM fb_prices WHERE fixture_id=? AND item_id=?',{id,d.item}),'Set a price first')
  U('INSERT INTO fb_counter_menu(fixture_id,item_id,title,description) VALUES(?,?,?,?) ON DUPLICATE KEY UPDATE title=VALUES(title),description=VALUES(description)',{id,d.item,d.title,d.description})
 elseif a=='fixtureLink' or a=='fixtureType' or a=='fixtureUnlink' or a=='fixtureGambling' then
  requireThat(f and validFixture(f) and f.kind=='counter' and propertyOwner(who,sid) and fixtureRight(f,who,'retail'),'Property owner and retail permission required')
  local mode=a=='fixtureLink' and 'begin' or a=='fixtureType' and 'type' or a=='fixtureGambling' and 'gambling' or 'unlink'
  local value=d.kind;if a=='fixtureUnlink'then value=d.fid elseif a=='fixtureGambling'then value=d.enabled end
  if (mode=='type' or mode=='begin') and value=='store'then requireThat(not H3.blockRemoval(f),'Withdraw gaming reserve and finish outstanding service first')end
  local ok,why=exports.frontier_property:ConfigureHospitality(src,sid,id,mode,value);requireThat(ok,why)
  if (a=='fixtureType' or a=='fixtureLink') and value~='store' and GetResourceState('frontier_character')=='started'then pcall(function()exports.frontier_character:QuestProgress(who,'hospitality_setup')end)end
  if a=='fixtureLink'then sessions[src]=nil;TriggerClientEvent('frontier_business:close',src)end
 elseif a=='fixtureOpen' then
  requireThat(f and validFixture(f) and f.kind=='counter' and fixtureRight(f,who,'retail') and type(d.open)=='boolean','Denied')
  requireThat(exports.frontier_property:SetHospitalityOpen(src,sid,id,d.open),'Venue settings unavailable; retry shortly')
  if not d.open then U([[UPDATE frontier_market_specialty SET state='failed',issue='Establishment closed',completed_at=UTC_TIMESTAMP() WHERE fixture_id=? AND state='pay' AND profile='hospitality:waiting']],{id});if hospitalityReady then U([[UPDATE fb_retail r JOIN fb_hospitality_player_orders h ON h.order_id=r.id SET r.state='failed',h.status='cancelled' WHERE r.fixture_id=? AND r.state='reserve' AND r.retry_at=2147483647 AND h.status='waiting']],{id})end end
 elseif a=='fixtureBuy' then
  requireThat(f and validFixture(f) and f.kind=='counter' and str(d.item,48) and integer(d.quantity,1,1000),'Invalid purchase')
  local layout=exports.frontier_property:HospitalityLayout(sid,id);requireThat(not layout or layout.open~=false,'This establishment is closed')
  if type(d.item)=='string' and d.item:match('^farm_') and not d.item:match('^farm_seed_') then local l=S('SELECT category FROM fb_licenses WHERE owner_type=? AND owner_id=? AND category=? AND active=1',{f.owner_type,f.owner_id,'agriculture'});requireThat(l~=nil,'Agriculture license required') end
  if hospitalityAlcohol[d.item] then requireThat(S('SELECT category FROM fb_licenses WHERE owner_type=? AND owner_id=? AND category=? AND active=1',{f.owner_type,f.owner_id,'alcohol'}),'Alcohol license required') end
   local manualTable=session.tableId and layout and layout.kind~='store'
  requireThat(not manualTable or hospitalityReady and H3.isReady(),'Hospitality unavailable')
  local r=S('SELECT * FROM fb_prices WHERE fixture_id=? AND item_id=?',{id,d.item});requireThat(r and (manualTable or (stock(f)[d.item] or 0)>=d.quantity),'Stock unavailable')
  local from=bank(who);local to=f.owner_type=='company' and account(company(f.owner_id)) or bank(f.owner_id)
  requireThat(from and to and from~=to,'Invalid accounts')
  local sale=uuid();local total=tonumber(r.price)*d.quantity
  if manualTable then
   local ok,def=inv:GetTradeItemDefinition(d.item);requireThat(d.quantity<=5 and ok and def.transferable and (def.classification=='food' or def.classification=='drink'),'Choose up to five prepared food or drink portions')
   local pendingCount=tonumber(MySQL.scalar.await([[SELECT COUNT(*) FROM fb_hospitality_player_orders h JOIN fb_retail r ON r.id=h.order_id WHERE h.fixture_id=? AND h.status='waiting' AND h.expires_at>? AND r.state='reserve']],{id,now()}))or 0
   local ownCount=tonumber(MySQL.scalar.await([[SELECT COUNT(*) FROM fb_hospitality_player_orders h JOIN fb_retail r ON r.id=h.order_id WHERE h.fixture_id=? AND h.buyer=? AND h.status='waiting' AND h.expires_at>? AND r.state='reserve']],{id,who,now()}))or 0
   requireThat(pendingCount<12 and ownCount<4,'All service places are occupied')
   local checked,balance=eco:GetAccountBalance(from);requireThat(checked and tonumber(balance.balance_minor)>=total,'Insufficient funds')
   tx({sql("INSERT INTO fb_retail(id,fixture_id,buyer,buyer_bank,seller_type,seller_id,seller_bank,item_id,quantity,price,state,created,retry_at) VALUES(?,?,?,?,?,?,?,?,?,?,'reserve',?,2147483647)",{sale,id,who,from,f.owner_type,f.owner_id,to,d.item,d.quantity,total,now()}),
    sql("INSERT INTO fb_hospitality_player_orders(order_id,fixture_id,table_id,buyer,expires_at,status) VALUES(?,?,?,?,?,'waiting')",{sale,id,session.tableId,who,now()+240})})
   return true
  end
  local fits,issue=inv:BusinessMoveStock(id,sale,who,d.item,d.quantity,'check')
  requireThat(fits,({weight='Your inventory is too heavy',slots='Your inventory has no free slots',capacity='Your inventory is full',insufficient_stock='Stock unavailable'})[issue] or tostring(issue))
  local checked,balance=eco:GetAccountBalance(from);requireThat(checked,'Bank unavailable')
  requireThat(tonumber(balance.balance_minor)>=total,'Insufficient funds')
  Q("INSERT INTO fb_retail(id,fixture_id,buyer,buyer_bank,seller_type,seller_id,seller_bank,item_id,quantity,price,state,created) VALUES(?,?,?,?,?,?,?,?,?,?,'reserve',?)",{sale,id,who,from,f.owner_type,f.owner_id,to,d.item,d.quantity,total,now()})
 end
 return true
end
local function retailNotice(r,message)
 for _,player in pairs(core:GetPlayers()) do
  if player.frontierCharacterId==r.buyer and cid(player.source)==r.buyer then tell(player.source,message);return end
 end
end
retailStep=function(r)
 if tonumber(r.retry_at)==2147483647 then return end -- unpaid hospitality ticket
 local quantity=tonumber(r.quantity)
 if r.state=='reserve' then
  local ok,e=inv:BusinessMoveStock(r.fixture_id,r.id,r.buyer,r.item_id,quantity,'reserve')
  if ok then U("UPDATE fb_retail SET state='payment' WHERE id=?",{r.id}) elseif e=='insufficient_stock' then U("UPDATE fb_retail SET state='failed' WHERE id=?",{r.id});retailNotice(r,'Purchase rejected: stock unavailable. No payment taken.') end
 elseif r.state=='payment' then
  local ok,e=transfer(r.id,tonumber(r.buyer_bank),tonumber(r.seller_bank),tonumber(r.price))
  if ok then
   local detail={item=r.item_id,quantity=quantity,total=tonumber(r.price),buyer=r.buyer,seller=r.seller_id}
   receipt('character',r.buyer,'retail:'..r.id,detail);receipt(r.seller_type,r.seller_id,'retail:'..r.id,detail)
   -- Persist paid state before attempting delivery. The existing claim receipt
   -- is shared by automatic and manual delivery, including after a restart.
   U("UPDATE fb_retail SET state='paid' WHERE id=?",{r.id})
   local delivered,issue=inv:BusinessMoveStock(r.fixture_id,r.id,r.buyer,r.item_id,quantity,'claim')
   if delivered then
    U("UPDATE fb_retail SET state='complete' WHERE id=? AND state='paid'",{r.id})
    retailNotice(r,('Purchased %d × %s. Items delivered to your inventory.'):format(quantity,r.item_id))
   else
    retailNotice(r,'Payment received, but delivery could not finish ('..tostring(issue)..'). Collect your paid items under Personal > Purchases.')
   end
  elseif definite(e) or e=='balance_limit' then U("UPDATE fb_retail SET state='return' WHERE id=?",{r.id});retailNotice(r,'Purchase rejected: '..tostring(e)..'. No payment taken.') end
 elseif r.state=='return' then
  if H3.carriedReturn(r.id) then return end
  if inv:BusinessMoveStock(r.fixture_id,r.id,r.buyer,r.item_id,quantity,'return') then U("UPDATE fb_retail SET state='failed' WHERE id=?",{r.id}) end
 end
end
AddEventHandler('frontier:playerUnloaded',function(p) sessions[p.source]=nil;specialtyWanted[p.source]=nil;sectionWanted[p.source]=nil;TriggerClientEvent('frontier_business:close',p.source) end)
AddEventHandler('playerDropped',function() sessions[source]=nil;specialtyWanted[source]=nil;sectionWanted[source]=nil end)

exports('RecurringFixture',function(companyId,fid,author)
 if GetInvokingResource()~='frontier_trade' or not ready or not commerceReady then return false end
 local f=fixture(fid);local b=company(companyId)
 return b and isOwner(companyId,author)~=nil and f and f.owner_type=='company' and f.owner_id==companyId and f.kind=='storage' and validFixture(f)~=nil or false
end)
exports('AuthorizeTradeFixture',function(src,id,fid,perm,physical)
 if GetInvokingResource()~='frontier_trade' or not ready then return false end
 local who=cid(src);local f=fixture(fid);local b=company(id)
 if not who or not f or f.owner_type~='company' or f.owner_id~=id or not b then return false end
 local p
 if b.status=='liquidating' and tonumber(b.liquidate_until)>now() and isOwner(id,who) and perm=='deposit' then
  p=exports.frontier_property:GetBusinessFixtureRecovery(f.property_id,f.id)
 else
  if not allowed(b,who,'trade') or not fixtureRight(f,who,perm) then return false end
  p=validFixture(f)
 end
 return p~=nil and (not physical or near(src,p,C.storageDistance)==true)
end)
tradeAction=function(src,who,d)
 local b=company(d.company);requireThat(b,'Company unavailable')
 local recovery=d.operation=='claimDelivery' or d.operation=='claimSale'
 requireThat(allowed(b,who,'trade') or recovery and b.status=='liquidating' and tonumber(b.liquidate_until)>now() and isOwner(b.id,who),'Denied')
 local ok,e=exports.frontier_trade:BusinessAction(src,b.id,d.operation,d);requireThat(ok,e);log(b.id,who,'trade:'..d.operation,{reference=e});tell(src,tostring(e))
end
tradeView=function(b,who)
 if b.status~='active' and not (b.owner and b.status=='liquidating') then return end
 b.trade=exports.frontier_trade:BusinessSnapshot(b.id)
 b.tradeFixtures={}
 for _,f in ipairs(Q("SELECT * FROM fb_fixtures WHERE owner_type='company' AND owner_id=?",{b.id})) do
  if validFixture(f) or b.status=='liquidating' and fixturePosition(f.property_id,f.id) then
   b.tradeFixtures[#b.tradeFixtures+1]={id=f.id,name=f.name,deposit=fixtureRight(f,who,'deposit') or b.status=='liquidating' and b.owner,retrieve=fixtureRight(f,who,'retrieve')}
  end
 end
end
-- Idempotent receipt synchronization catches crashes after Trade settles a payment.
tradeReceipts=function()
 local rows=Q("SELECT source_kind,reference_id FROM frontier_business_receipt_queue ORDER BY seq LIMIT 25")
 requireThat(rows,'Receipt queue unavailable; apply 012_performance.sql')
 local groups={}
 for _,r in ipairs(rows) do
  groups[r.source_kind]=groups[r.source_kind] or {}
  groups[r.source_kind][#groups[r.source_kind]+1]=r.reference_id
 end
 for kind,ids in pairs(groups) do
  local marks=string.rep('?,',#ids):sub(1,-2)
  local statements={}
  local function queue(q) statements[#statements+1]={query=q,values=ids} end
  if kind=='delivery' or kind=='sale' then
   for _,side in ipairs({'buyer','seller'}) do
    if kind=='delivery' then
     local actor=side=='buyer' and 'r.buyer_id' or 'c.seller_id'
     queue(([[INSERT IGNORE INTO fb_receipts(id,owner_type,owner_id,reference_id,detail,created)
      SELECT REPLACE(UUID(),'-',''),IF(b.id IS NULL,'character','company'),%s,CONCAT('trade:delivery:',d.id),
      JSON_OBJECT('item',r.item_id,'quantity',d.quantity,'total',d.quantity*c.unit_minor,'buyer',r.buyer_id,'seller',c.seller_id),UNIX_TIMESTAMP()
      FROM frontier_trade_deliveries d JOIN frontier_trade_contracts c ON c.id=d.contract_id JOIN frontier_trade_requests r ON r.id=c.request_id
      LEFT JOIN fb_companies b ON b.id=%s WHERE d.id IN (%s) AND d.state='complete'
      AND (b.id IS NOT NULL OR LEFT(%s,2)='f_')]]):format(actor,actor,marks,actor))
    else
     local actor=side=='buyer' and 's.buyer_id' or 'o.seller_id'
     queue(([[INSERT IGNORE INTO fb_receipts(id,owner_type,owner_id,reference_id,detail,created)
      SELECT REPLACE(UUID(),'-',''),IF(b.id IS NULL,'character','company'),%s,CONCAT('trade:sale:',s.id),
      JSON_OBJECT('item',o.item_id,'quantity',s.quantity,'total',s.quantity*o.unit_minor,'buyer',s.buyer_id,'seller',o.seller_id),UNIX_TIMESTAMP()
      FROM frontier_trade_sales s JOIN frontier_trade_offers o ON o.id=s.offer_id LEFT JOIN fb_companies b ON b.id=%s
      WHERE s.id IN (%s) AND s.state='complete' AND (b.id IS NOT NULL OR LEFT(%s,2)='f_')]]):format(actor,actor,marks,actor))
    end
   end
  elseif kind=='specialty' then
   queue(([[INSERT IGNORE INTO fb_receipts(id,owner_type,owner_id,reference_id,detail,created)
    SELECT REPLACE(UUID(),'-',''),'company',j.company,CONCAT('market:specialty:',j.id),
    JSON_OBJECT('item',j.item_id,'quantity',j.quantity,'total',j.amount,'buyer',j.region,'profile',j.profile),UNIX_TIMESTAMP()
    FROM frontier_market_specialty j WHERE j.id IN (%s) AND j.state='done']]):format(marks))
  else error('Unknown receipt event',0) end
  local args={kind};for _,id in ipairs(ids) do args[#args+1]=id end
  statements[#statements+1]={query="DELETE FROM frontier_business_receipt_queue WHERE source_kind=? AND reference_id IN ("..marks..")",values=args}
  -- Receipt projection and acknowledgement are atomic. A crash cannot lose an event.
  requireThat(MySQL.transaction.await(statements),'Receipt batch failed')
  Wait(0)
 end
end

-- Final liquidation is restartable at every state transition. Never delete a paid customer purchase.
liquidate=function(b,t)
 if not H3.releaseCompany(b.id,account(b))then return false end
 -- Never distribute/close a company account while a bank loan is unsettled.
 if tonumber(MySQL.scalar.await("SELECT COUNT(*) FROM information_schema.tables WHERE table_schema=DATABASE() AND table_name='fbank_loans'"))>0 then
  if S("SELECT id FROM fbank_loans WHERE owner_type='business' AND owner_id=? AND active_account IS NOT NULL LIMIT 1",{b.id}) then return false end
 end
 tx({sql('DELETE FROM fb_employees WHERE company_id=?',{b.id}),sql("UPDATE fb_licenses SET active=0 WHERE owner_type='company' AND owner_id=? AND active=1",{b.id}),sql('DELETE FROM fb_invites WHERE company_id=?',{b.id}),sql("UPDATE fb_proposals SET status='expired' WHERE company_id=? AND status='open'",{b.id})})
 local expired=tonumber(b.liquidate_until)<=t
 local drained=exports.frontier_trade:DrainBusiness(b.id,expired)
 if not expired or not drained then return false end
 if S("SELECT id FROM frontier_horses WHERE owner_type='company' AND owner_id=? AND JSON_EXTRACT(record,'$.rental.home') IS NOT NULL LIMIT 1",{b.id}) then return false end
 if S("SELECT id FROM fl_transport_offers WHERE (seller_type='company' AND seller_id=? OR buyer_type='company' AND buyer_id=?) AND state='payment' LIMIT 1",{b.id,b.id}) then return false end
 if S("SELECT id FROM fl_transport_rentals WHERE state IN ('active','returning','debt') AND (renter_type='company' AND renter_id=? OR provider_bank=?) LIMIT 1",{b.id,account(b)}) then return false end
 U("UPDATE fl_transport_offers SET state='cancelled',active_asset=NULL WHERE seller_type='company' AND seller_id=? AND state='open'",{b.id})
 U("UPDATE frontier_market_specialty SET state='cancelled',completed_at=UTC_TIMESTAMP(),issue='Company closing' WHERE company=? AND state='open'",{b.id})
 U("UPDATE frontier_market_specialty SET state='refund',issue='Company closing; return buyer funds' WHERE company=? AND state='commission'",{b.id})
 if S("SELECT id FROM frontier_market_specialty WHERE company=? AND state IN ('pay','goods','settle','refund','commission') LIMIT 1",{b.id}) then return false end
 local farm=GetResourceState('frontier_farming')
 if farm~='missing' and (farm~='started' or exports.frontier_farming:CompanyOrdersPending(b.id) or not exports.frontier_farming:DrainCompany(b.id)) then return false end
 if S("SELECT id FROM fb_retail WHERE seller_type='company' AND seller_id=? AND state IN ('reserve','payment','return') LIMIT 1",{b.id}) then return false end
 for _,f in ipairs(Q("SELECT * FROM fb_fixtures WHERE owner_type='company' AND owner_id=? ORDER BY id",{b.id})) do
  local row=S('SELECT * FROM fb_confiscations WHERE company_id=? AND fixture_id=?',{b.id,f.id})
  if not row then
   local ok,data=inv:GetStorageContents('business_'..f.id);requireThat(ok,'Cannot read stock for liquidation')
   local op=uuid();Q("INSERT INTO fb_confiscations VALUES(?,?,?,?,?,'pending',?)",{op,b.id,f.id,encode(data.slots),data.revision,t})
   row=S('SELECT * FROM fb_confiscations WHERE id=?',{op})
  end
  if row.status~='complete' then
   local ok,e=inv:ConfiscateBusinessStock(b.id,f.id,row.id,tonumber(row.revision))
   if not ok then
    if e=='conflict' then
     local read,data=inv:GetStorageContents('business_'..f.id);requireThat(read,'Cannot refresh stock')
     U('UPDATE fb_confiscations SET snapshot=?,revision=? WHERE id=? AND status=?',{encode(data.slots),data.revision,row.id,'pending'})
    end
    return false
   end
   tx({sql("UPDATE fb_confiscations SET status='complete' WHERE id=?",{row.id}),sql('INSERT INTO fb_logs(company_id,actor,action,detail,created) VALUES(?,?,?,?,?)',{b.id,'government','stock_confiscated',encode({fixture=f.id,operation=row.id,items=decode(row.snapshot)}),t})})
  end
 end
 local ok,v=eco:GetAccountBalance(account(b));requireThat(ok,'Company bank unavailable')
 if tonumber(b.final_tax_settled)==0 then
  local due=totalDebt(b);local payment=math.min(v.balance_minor,due)
  if payment>0 then job('finalTax',{company=b.id,actor='government',from=account(b),amount=payment,totalDebt=due});return true end
  U('UPDATE fb_companies SET final_tax_settled=1,final_tax_paid=0 WHERE id=?',{b.id})
  return false
 end
 if v.balance_minor>0 then distribution(b,v.balance_minor,nil,nil,true);return true end
 local stm=archiveStatements(b.id)
 stm[#stm+1]=sql('INSERT INTO fb_logs(company_id,actor,action,detail,created) VALUES(?,?,?,?,?)',{b.id,'government','archived',encode({taxPaid=tonumber(b.final_tax_paid),uncollectedTax=math.max(0,totalDebt(b)-tonumber(b.final_tax_paid))}),t})
 tx(stm);return false
end
stockView=function(b,who)
 b.stock={}
 for _,f in ipairs(Q("SELECT * FROM fb_fixtures WHERE owner_type='company' AND owner_id=? ORDER BY id",{b.id})) do
  local ok,v=inv:GetStorageContents('business_'..f.id)
  local pos=exports.frontier_property:GetBusinessFixtureRecovery(f.property_id,f.id)
  b.stock[#b.stock+1]={id=f.id,name=f.name,kind=f.kind,position=pos,items=ok and v.slots or {},available=ok}
 end
end
historyView=function(b)
 b.logs=Q('SELECT * FROM fb_logs WHERE company_id=? ORDER BY id DESC LIMIT 100',{b.id})
 if b.owner or b.rights.stock then
  -- Start with the selected company's recent audits, then lookup the receipt by
  -- its ASCII primary key. Avoid casting the large receipt table's indexed key.
  b.storageAudit=Q([[SELECT a.*,f.name FROM fb_storage_audit a
    STRAIGHT_JOIN frontier_inventory_receipts r ON r.request_key=CONVERT(a.request_id USING ascii) COLLATE ascii_bin AND r.actor=a.actor AND r.completed=1
    LEFT JOIN fb_fixtures f ON f.id=a.fixture_id
    WHERE a.company_id=? ORDER BY a.created DESC LIMIT 100]],{b.id})
  b.confiscations=Q("SELECT id,fixture_id,snapshot,status,created FROM fb_confiscations WHERE company_id=?",{b.id})
 end
end
exports('PlotHasBusinessFixtures',function(sid)
 if not ready then return true end
 return S('SELECT id FROM fb_fixtures WHERE property_id=? LIMIT 1',{sid})~=nil
end)
RegisterCommand('businessrecovery',function(src)
 if src~=0 and not core:HasPermission(src,'frontier.business.admin') then return end
 local function report(s) if src==0 then print(s) else tell(src,s) end end
 for _,j in ipairs(Q('SELECT id,kind,created FROM fb_jobs ORDER BY created,id LIMIT 50')) do report(('Pending financial job %s (%s), created %s'):format(j.id,j.kind,j.created)) end
 for _,r in ipairs(Q("SELECT id,state FROM fb_retail WHERE state IN ('reserve','payment','return') ORDER BY created LIMIT 50")) do report('Pending retail '..r.id..' '..r.state) end
 for _,r in ipairs(Q("SELECT id,fixture_id,status FROM fb_confiscations WHERE status<>'complete' LIMIT 50")) do report('Pending seizure '..r.id..' '..r.fixture_id) end
 report('Recovery is replay-only. Do not delete pending jobs or manually edit ledger balances.')
end,false)

exports('CanManagePropertyCompany',function(who,id)
 if GetInvokingResource()~='frontier_production' or not ready then return false end
 local b=company(id);return b and b.status=='active' and isOwner(id,who)~=nil or false
end)
exports('PropertyFacilityCompanies',function(who,sid)
 if GetInvokingResource()~='frontier_property' or not ready or not workplaceReady or not propertyOwner(who,sid) then return {} end
 local out={all={},owned={},farm={},production={}}
 for _,b in ipairs(Q([[SELECT c.id,c.name,c.status,sh.character_id AS shareholder,g.rights,g.grantor
 FROM fb_companies c LEFT JOIN fb_shares sh ON sh.company_id=c.id AND sh.character_id=?
 LEFT JOIN fb_locations g ON g.company_id=c.id AND g.property_id=?
 WHERE sh.character_id IS NOT NULL OR g.company_id IS NOT NULL ORDER BY c.name]],{who,sid}) or {})do
  local item={id=b.id,name=b.name};out.all[#out.all+1]=item
  if b.shareholder and b.status=='active' then
   out.owned[b.id]=true
   if b.grantor and propertyOwner(b.grantor,sid) then
    local rights=decode(b.rights)
    if rights.farm==true then out.farm[#out.farm+1]=item end
    if rights.production==true and S("SELECT category FROM fb_licenses WHERE owner_type='company' AND owner_id=? AND category='manufacturing' AND active=1",{b.id}) then out.production[#out.production+1]=item end
   end
  end
 end
 return out
end)
exports('FarmOwnershipOptions',function(who,sid)
 if GetInvokingResource()~='frontier_farming' or not ready or not workplaceReady or not propertyOwner(who,sid) then return {} end
 local out={}
 for _,b in ipairs(Q([[SELECT c.id,c.name,g.grantor,g.rights FROM fb_companies c
 JOIN fb_shares sh ON sh.company_id=c.id AND sh.character_id=?
 JOIN fb_locations g ON g.company_id=c.id AND g.property_id=?
 WHERE c.status='active' ORDER BY c.name]],{who,sid}) or {})do
  if propertyOwner(b.grantor,sid) and decode(b.rights).farm==true then out[#out+1]={id=b.id,name=b.name} end
 end
 return out
end)
exports('CanManageFarmOwnership',function(who,id)
 if GetInvokingResource()~='frontier_farming' or not ready or not workplaceReady then return false end
 local b=company(id)
 return b and b.status=='active' and isOwner(id,who)~=nil or false
end)
exports('FarmStock',function(who,sid,typ,id)
 if GetInvokingResource()~='frontier_farming' or not ready then return {} end
 if typ=='character' and who~=id or typ=='company' and not allowed(company(id),who,'farm') then return {} end
 local out={}
 for _,f in ipairs(Q("SELECT * FROM fb_fixtures WHERE property_id=? AND owner_type=? AND owner_id=? AND kind IN ('storage','counter')",{sid,typ,id})) do
  local layout=f.kind=='counter' and exports.frontier_property:HospitalityLayout(sid,f.id) or nil
  if validFixture(f) and (f.kind=='storage' or layout and layout.kind~='store') then out[#out+1]={id='business_'..f.id,name=f.name} end
 end
 return out
end)
exports('FarmStockValid',function(sid,typ,id,storage)
 if GetInvokingResource()~='frontier_farming' or not ready or type(storage)~='string' then return false end
 local f=fixture(storage:match('^business_([a-f0-9]+)$'))
 if not f or f.property_id~=sid or f.owner_type~=typ or f.owner_id~=id or not validFixture(f)then return false end
 if f.kind=='storage'then return true end
 local layout=f.kind=='counter' and exports.frontier_property:HospitalityLayout(sid,f.id)
 return layout and layout.kind~='store' or false
end)

-- Only a persisted farming order may debit a company account. Replay is independent of employee changes.
exports('PayFarmOrder',function(id)
 if GetInvokingResource()~='frontier_farming' or not ready then return false,'forbidden' end
 local j=S("SELECT * FROM ff_orders WHERE id=? AND owner_type='company' AND phase='payment'",{id})
 if not j then return false,'invalid_order' end
 local b=company(j.owner_id);if not b then return false,'invalid_company' end
 return eco:DebitAccount(account(b),tonumber(j.amount),{key='farm_order_'..id,reason='Agricultural supplies',reference=id})
end)

exports('PayFarmHorseSale',function(id)
 if GetInvokingResource()~='frontier_farming' or not ready then return false,'forbidden' end
 local j=S("SELECT h.*,f.owner_type AS seller_type,f.owner_id AS seller_id,t.owner_type AS buyer_type,t.owner_id AS buyer_id FROM ff_horse_sales h JOIN ff_facilities f ON f.id=h.source_id JOIN ff_facilities t ON t.id=h.dest_id WHERE h.id=? AND h.phase='payment'",{id})
 if not j then return false,'invalid_sale' end
 local from=j.buyer_type=='company' and account(company(j.buyer_id)) or bank(j.buyer_id)
 local to=j.seller_type=='company' and account(company(j.seller_id)) or bank(j.seller_id)
 if from~=tonumber(j.debit) or to~=tonumber(j.credit) then return false,'invalid_account' end
 return eco:TransferAccounts(from,to,tonumber(j.amount),{key='farm_horse_'..id,reason='Horse certificate sale',reference=id})
end)

exports('RefundFarmOrder',function(id)
 if GetInvokingResource()~='frontier_farming' or not ready then return false,'forbidden' end
 local j=S("SELECT * FROM ff_orders WHERE id=? AND owner_type='company' AND phase='paid'",{id})
 local b=j and company(j.owner_id);if not b or b.status~='liquidating' then return false,'invalid_order' end
 return eco:CreditAccount(account(b),tonumber(j.amount),{key='farm_refund_'..id,reason='Undelivered agricultural supply refund',reference=id})
end)

productionGrant=function(who,sid,id,perm)
 local b=company(id);local g=S('SELECT * FROM fb_locations WHERE company_id=? AND property_id=?',{id,sid})
 -- Filter active licenses in SQL: oxmysql may return BOOLEAN columns as Lua booleans.
 local l=S("SELECT category FROM fb_licenses WHERE owner_type='company' AND owner_id=? AND category='manufacturing' AND active=1",{id})
 return allowed(b,who,perm) and g and propertyOwner(g.grantor,sid) and decode(g.rights).production==true and l~=nil or false
end
exports('ProductionWorkplaceAccess',function(who,sid,id,fid,recipe,batches)
 if GetInvokingResource()~='frontier_production' or not ready then return false,nil,'Forbidden' end
 if not productionGrant(who,sid,id,'production') then return false,nil,'Company manufacturing permission missing' end
 if isOwner(id,who) then return true,nil end
 if not workplaceReady then return false,nil,'Apply workplace migration 005' end
 local e=employee(who);local policy=e and rankPolicy(e.rank_id)
 if not policy then
  if H3.cookAccess(who,sid,id,fid)then return true,{entry={},needsOrder=false,name='Kitchen'}end
  return true,nil
 end
 local a=policy.facilities and policy.facilities[fid]
 local ok,reason=WR.authorize(a,'produce',nil,dutyActive(who,e))
 if not ok then return false,nil,reason end
 local o=productionOrder(id,fid)
 local n=S('SELECT label FROM fb_workplace_names WHERE company_id=? AND facility_id=?',{id,fid})
 local scope={entry=a,order=o,name=n and n.label,needsOrder=a.mode~='free'}
 if recipe then
  if o then
   if o.recipe~=recipe or not integer(batches,1,10000) or batches*tonumber(o.units_per_batch)>o.remaining then return false,nil,'Select the assigned recipe and stay within the remaining order quantity' end
  elseif scope.needsOrder then return false,nil,'Wait for an owner production order' end
 end
 return true,scope
end)
exports('ProductionCompanies',function(who,sid)
 if GetInvokingResource()~='frontier_production' or not ready then return {} end
 local out={}
 for _,b in ipairs(Q("SELECT c.id,c.name FROM fb_companies c JOIN fb_locations l ON c.id=l.company_id WHERE l.property_id=? AND c.status='active'",{sid})) do
  if productionGrant(who,sid,b.id,'locations') and productionGrant(who,sid,b.id,'production') then out[#out+1]=b end
 end
 return out
end)
exports('ProductionAccess',function(who,sid,typ,id,manage)
 if GetInvokingResource()~='frontier_production' or not ready then return false end
 if typ=='character' then return who==id end
 return typ=='company' and productionGrant(who,sid,id,manage and 'locations' or 'production') or false
end)
exports('ProductionStocks',function(who,sid,typ,id)
 if GetInvokingResource()~='frontier_production' or not ready then return {} end
 if typ=='character' and who~=id or typ=='company' and not productionGrant(who,sid,id,'production') then return {} end
 local out={}
 for _,f in ipairs(Q("SELECT * FROM fb_fixtures WHERE property_id=? AND owner_type=? AND owner_id=? AND kind='storage'",{sid,typ,id})) do
  if validFixture(f) then out[#out+1]={id='business_'..f.id,name=f.name} end
 end
 return out
end)
exports('ProductionStockValid',function(sid,typ,id,storage)
 if GetInvokingResource()~='frontier_production' or not ready or type(storage)~='string' then return false end
 local f=fixture(storage:match('^business_([a-f0-9]+)$'))
 return f and f.kind=='storage' and f.property_id==sid and f.owner_type==typ and f.owner_id==id and validFixture(f)~=nil or false
end)

exports('LogisticsStock',function(src,all)
 if GetInvokingResource()~='frontier_logistics' or not ready then return {} end
 local who=cid(src);if not who then return {} end
 local out={}
 for _,f in ipairs(Q("SELECT * FROM fb_fixtures WHERE kind='storage'")) do
  local p=validFixture(f)
  if p and fixtureRight(f,who,'stock') and (all or near(src,p,C.storageDistance)) then
   out[#out+1]={id='business_'..f.id,name=f.name,x=p.x,y=p.y,z=p.z,ownerType=f.owner_type,ownerId=f.owner_id,deposit=fixtureRight(f,who,'deposit')==true,retrieve=fixtureRight(f,who,'retrieve')==true}
  end
 end
 return out
end)
exports('LogisticsStockPoint',function(id)
 if GetInvokingResource()~='frontier_logistics' or not ready or type(id)~='string' then return end
 local f=fixture(id:match('^business_([a-f0-9]+)$'));local p=f and f.kind=='storage' and validFixture(f)
 if p then return {id=id,name=f.name,x=p.x,y=p.y,z=p.z,ownerType=f.owner_type,ownerId=f.owner_id} end
end)
exports('LogisticsCompanies',function(who)
 if GetInvokingResource()~='frontier_logistics' or not ready then return {} end
 local out={}
 for _,b in ipairs(Q("SELECT id,name FROM fb_companies WHERE status='active'")) do
  if allowed(company(b.id),who,'trade') then
   local l=S("SELECT category FROM fb_licenses WHERE owner_type='company' AND owner_id=? AND category='transport' AND active=1",{b.id})
   if l then out[#out+1]={id=b.id,name=b.name} end
  end
 end
 return out
end)

exports('PayPublicHorseSale',function(id)
 if GetInvokingResource()~='frontier_farming' or not ready then return false,'forbidden' end
 local j=S("SELECT j.*,f.owner_type AS seller_type,f.owner_id AS seller_id FROM ff_public_horse_sales j JOIN ff_facilities f ON f.id=j.source_id WHERE j.id=? AND j.phase='payment'",{id})
 if not j then return false,'invalid_sale' end
 local from=tonumber(MySQL.scalar.await("SELECT id FROM frontier_economy_accounts WHERE owner_type='character' AND owner_id=? AND account_type='cash' AND currency='USD'",{j.buyer}))
 local seller=j.seller_type=='company' and company(j.seller_id) or nil
 local to=j.seller_type=='company' and seller and account(seller) or (j.seller_type=='character' and bank(j.seller_id))
 if not from or not to or from==to then return false,'invalid_account' end
 return eco:TransferAccounts(from,to,tonumber(j.amount),{key='public_horse_'..id,reason='Ranch horse sale',reference=id})
end)
exports('HorseCompanies',function(who)
 if GetInvokingResource()~='frontier_horses' or not ready then return {} end
 local out={}
 for _,b in ipairs(Q("SELECT * FROM fb_companies WHERE status='active'")) do
  if allowed(b,who,'trade') and allowed(b,who,'withdraw') then out[#out+1]={id=b.id,name=b.name} end
 end
 return out
end)
exports('PayStableCompanyHorse',function(id)
 if GetInvokingResource()~='frontier_horses' or not ready then return false,'forbidden' end
 local j=S("SELECT * FROM frontier_horse_orders WHERE id=? AND kind='buy' AND state='payment'",{id})
 if not j then return false,'invalid_order' end
 local p=decode(j.payload);local b=company(p.ownerId)
 if p.ownerType~='company' or not b or account(b)~=tonumber(j.account) then return false,'invalid_account' end
 return eco:DebitAccount(account(b),tonumber(j.amount),{key='horse:'..id..':pay',reason='Company horse purchase',reference=id})
end)

-- Read-only licence hints for the exchange; only authorised companies.
exports('ExchangeCompanies',function(who)
 if GetInvokingResource()~='frontier_market' or not ready or type(who)~='string' then return {} end
 local out={}
 for _,b in ipairs(Q([[SELECT DISTINCT c.id,c.name,c.status FROM fb_companies c
 LEFT JOIN fb_shares s ON s.company_id=c.id LEFT JOIN fb_employees e ON e.company_id=c.id
 WHERE c.status='active' AND (s.character_id=? OR e.character_id=?)]],{who,who}) or {}) do
  if allowed(b,who,'trade') then
   local l=S("SELECT category FROM fb_licenses WHERE owner_type='company' AND owner_id=? AND category='commerce' AND active=1",{b.id})
   if l then out[#out+1]={name=b.name} end
  end
 end
 return out
end)

exports('MarketOfferPoint',function(companyId,fid,item)
 if GetInvokingResource()~='frontier_market' or not ready then return nil end
 local b=company(companyId);local f=fixture(fid)
 if not b or b.status~='active' or not f or f.owner_type~='company' or f.owner_id~=companyId or f.kind~='storage' then return nil end
 local license=item:match('^farm_') and 'agriculture' or nil
 local query="SELECT category FROM fb_licenses WHERE owner_type='company' AND owner_id=? AND active=1 AND "
 local l;if license then l=S(query.."category IN (?, 'commerce')",{companyId,license}) else l=S(query.."category IN ('commerce','manufacturing','mining')",{companyId}) end
 if not l then return nil end
 local p=validFixture(f);if p then return {x=p.x,y=p.y,z=p.z,name=f.name} end
end)

-- Dedicated read-only specialty authorization. No generic business wallet grant.
exports('MarketSpecialtySeller',function(id,category,fid,item)
 if GetInvokingResource()~='frontier_market' or not ready then return nil end
 local b=company(id)
 if not b or b.status~='active' or not account(b) then return nil end
 local function licensed(k)return S("SELECT category FROM fb_licenses WHERE owner_type='company' AND owner_id=? AND active=1 AND category=?",{id,k})~=nil end
 if category=='weapon' then if not licensed('weapons') then return nil end
 elseif category=='tool' then if not (licensed('manufacturing') or licensed('commerce')) then return nil end
 elseif category=='horse' then if not (licensed('agriculture') or licensed('commerce')) then return nil end
 elseif category=='commodity' then if not (licensed('commerce') or licensed('manufacturing') or licensed('agriculture') or (type(item)=='string' and hospitalityAlcohol[item] and licensed('alcohol'))) then return nil end
 else return nil end
 if category=='horse' or (fid=='' and category~='commodity') then return {bank=account(b),name=b.name} end
 local f=fixture(fid)
 if not f or f.owner_type~='company' or f.owner_id~=id or f.kind~=(category=='commodity' and 'counter' or 'storage') then return nil end
 local p=validFixture(f);if not p then return nil end
 local layout;if category=='commodity' then local ok,v=pcall(function()return exports.frontier_property:HospitalityLayout(f.property_id,f.id)end);if ok then layout=v end end
 if layout and layout.kind~='store'then layout.reputation=venueReputation(f.id,id,layout)end
 return {bank=account(b),name=b.name,x=p.x,y=p.y,z=p.z,layout=layout}
end)

-- Banking uses the existing company permission model, not a second ownership list.
exports('BankCompanies',function(who)
 if GetInvokingResource()~='frontier_bank' or not ready then return {} end
 local out={}
 for _,b in ipairs(Q([[SELECT DISTINCT c.* FROM fb_companies c LEFT JOIN fb_shares s ON s.company_id=c.id LEFT JOIN fb_employees e ON e.company_id=c.id WHERE (s.character_id=? OR e.character_id=?) AND c.status IN ('active','liquidating')]],{who,who}))do
  local owner=isOwner(b.id,who)~=nil
  local finance=allowed(b,who,'finance') or owner
  if finance then out[#out+1]={id=b.id,name=b.name,account=account(b),status=b.status,deposit=allowed(b,who,'deposit') or owner,withdraw=allowed(b,who,'withdraw') or owner,borrow=b.status=='active' and owner,repay=owner or allowed(b,who,'finance')} end
 end
 return out
end)

exports('AdminLicense',function(src,target,expected,category,on,companyId)
 if GetInvokingResource()~='frontier_admin' or not IsPlayerAceAllowed(src,'frontier.admin.testing') or not ready or businessBusy() or type(on)~='boolean' or not C.licenses[category] then return false,'Permission or registry unavailable' end
 if core:GetPlayerCharacterId(target)~=expected then return false,'Character changed' end
 local kind,id='character',expected
 if type(companyId)=='string' and companyId~='' then
  local b=company(companyId)
  if not b or b.status~='active' or not isOwner(b.id,expected)then return false,'Selected character must own the company' end
  kind,id='company',b.id
 end
 if core:GetPlayerCharacterId(target)~=expected then return false,'Character changed' end
 if on then
  U([[INSERT INTO fb_licenses(owner_type,owner_id,category,active,next_tax,debt,overdue) VALUES(?,?,?,1,?,0,NULL)
  ON DUPLICATE KEY UPDATE active=1,next_tax=VALUES(next_tax)]],{kind,id,category,os.time()+C.week})
 else U('UPDATE fb_licenses SET active=0 WHERE owner_type=? AND owner_id=? AND category=?',{kind,id,category})end
 return true,category..(on and ' licence granted' or ' licence revoked')
end)

-- Only the bank server can call these; its existing ticket, branch and capability checks apply.
exports('BankLicenseView',function(src)
 if GetInvokingResource()~='frontier_bank' or not ready then return nil end
 local who=cid(src);if not who then return nil end
 local scopes={}
 local function scope(typ,id,label,accountId)
  local ok,bal=eco:GetAccountBalance(accountId)
  scopes[#scopes+1]={id=typ=='character' and '' or id,name=label,balance=ok and bal.balance_minor or nil,permits=Q('SELECT category,active,next_tax,debt FROM fb_licenses WHERE owner_type=? AND owner_id=?',{typ,id})}
 end
 scope('character',who,'Personal licenses',bank(who))
 for _,b in ipairs(Q([[SELECT DISTINCT c.* FROM fb_companies c LEFT JOIN fb_shares s ON s.company_id=c.id LEFT JOIN fb_employees e ON e.company_id=c.id WHERE (s.character_id=? OR e.character_id=?) AND c.status='active']],{who,who})) do
  if allowed(b,who,'licenses') then scope('company',b.id,b.name,account(b)) end
 end
 for _,s in ipairs(scopes)do for _,l in ipairs(s.permits or {})do if l.category=='commerce' and (l.active==true or tonumber(l.active)==1) then if GetResourceState('frontier_character')=='started' then pcall(function()exports.frontier_character:QuestProgress(who,'license')end)end end end end
 return {catalog=C.licenses,scopes=scopes}
end)
exports('BankPurchaseLicense',function(src,companyId,category)
 if GetInvokingResource()~='frontier_bank' or not ready or busy then return false,'License registry busy; retry shortly.' end
 if type(companyId)~='string' or #companyId>64 or type(category)~='string' or not C.licenses[category] then return false,'Invalid license selection.' end
 local who=cid(src);if not who then return false,'Load a character' end
 local scope=companyId~='' and ('company:'..companyId) or ('character:'..who)
 if licenseLocks[scope] or busy then return false,'License account busy; retry shortly.' end
 licenseLocks[scope]=true;licenseActive=licenseActive+1
 local ok,msg=pcall(handle,src,'license',{company=companyId,category=category},true,who)
 licenseLocks[scope]=nil;licenseActive=licenseActive-1
 return ok,tostring(msg or 'License registry unavailable')
end)

AddEventHandler('frontier:performance:collect',function(token)
 TriggerEvent('frontier:state:work',token,GetCurrentResourceName(),{['Business mutation active']=busy and 1 or 0,['License accounts active']=licenseActive})
end)

exports('HospitalityCounterAvailable',function(sid,fid)
 if GetInvokingResource()~='frontier_property' or not ready then return false end
 local f=fixture(fid);if not f or f.property_id~=sid or f.kind~='counter' or not validFixture(f)then return false end
 local layout=exports.frontier_property:HospitalityLayout(sid,fid);return layout and layout.open~=false and layout.kind~='store' or false
end)
exports('MarketCounterVisit',function(fid,companyId,saleId,item,waiting,customerType,quantity)
 if GetInvokingResource()~='frontier_market' or not ready or type(saleId)~='string' or type(item)~='string'then return false end
 local f=fixture(fid)
 if not f or f.owner_type~='company' or f.owner_id~=companyId or f.kind~='counter' or not validFixture(f)then return false end
 return exports.frontier_property:QueueHospitalityVisit(f.property_id,f.id,saleId,item,waiting==true,customerType,quantity)
end)

-- Only property server uses this read-only authorization during link mode.
exports('CanConfigureVenue',function(src,sid,fid)
 if GetInvokingResource()~='frontier_property' or not ready then return false end
 local who=cid(src);local f=fixture(fid)
 return who and f and f.property_id==sid and f.kind=='counter' and validFixture(f) and propertyOwner(who,sid) and fixtureRight(f,who,'retail') and true or false
end)

local function gamingRecipient(sid,fid)
 if not ready then return false end
 local f=fixture(fid)
 if not f or f.property_id~=sid or f.kind~='counter' or not validFixture(f)then return false end
 if f.owner_type=='company'then return true,'company:'..f.owner_id,venueReputation(fid,f.owner_id,exports.frontier_property:HospitalityLayout(sid,fid))end
 return true,f.owner_id,0
end
exports('VenueGamblingRegistered',function(sid,fid)
 if GetInvokingResource()~='frontier_property'then return false end
 return gamingRecipient(sid,fid)
end)
exports('VenueGamingRecipient',function(sid,fid)
 if GetInvokingResource()~='frontier_character'then return false end
 return gamingRecipient(sid,fid)
end)

exports('HospitalityDoorAccess',function(sid,fid,who)
 if GetInvokingResource()~='frontier_property' or not ready then return false end
 local f=fixture(fid);return f and f.property_id==sid and validFixture(f) and (fixtureRight(f,who,'retail') or fixtureRight(f,who,'stock') or fixtureRight(f,who,'production')) or false
end)

H3.init({uuid=uuid,fixture=fixture,validFixture=validFixture,right=fixtureRight,role=hospitalityRole,stock=stock,company=company,account=function(b)return b and account(b)end,core=core,cid=cid,near=function(src,p,r)return p and near(src,p,r)end,position=position,tell=tell,eco=eco,inv=inv,ready=function()return ready and hospitalityReady end,busy=businessBusy})
