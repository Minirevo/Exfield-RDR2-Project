local C,R=JobsConfig,JobsRules
local E='frontier_jobs:'
local core,inv,eco,business=exports.frontier_core,exports.frontier_inventory,exports.frontier_economy,exports.frontier_business
local Q,S,U,V=MySQL.query.await,MySQL.single.await,MySQL.update.await,MySQL.scalar.await
local ready,busy=false,false
local sessions,last={},{}
local function now() return os.time() end
local function uuid() return FrontierState.uuid() end
local function cid(src) return core:GetPlayerCharacterId(src) end
local function name(src) local p=core:GetPlayer(src);return p and p.name or GetPlayerName(src) or 'Unknown' end
local function need(ok,msg) if not ok then error(msg,0) end return ok end
local function row(id) if R.uuid(id) then return S('SELECT * FROM frontier_jobs_contracts WHERE id=?',{id}) end end
local function position(src)
 local ok,p=inv:GetJobsPosition(src);if ok then return p end
end
local function near(src,p,r) return R.near(position(src),p,r or C.reach) end
local function nearEmployer(src,id) return near(src,C.employers[id],C.employerReach) end
local function company(id) if type(id)=='string' and #id==32 then return S('SELECT id,name,status FROM fb_companies WHERE id=?',{id}) end end
local function manage(who,id) return business:HasCompanyPermission(id,who,'hire') end
local function funds(who,id) return business:GetCompanyAccount(id,who,'withdraw') end
local function bank(src,who)
 local ok,a=eco:GetCharacterAccounts(src);if ok and a.characterId==who then return a.bank.id end
end
local function send(src,msg) TriggerClientEvent(E..'notice',src,tostring(msg)) end
-- Production placement is authorable on the live map instead of guessing
-- terrain/interior coordinates. Server and client consume the same positions.
local originalIndustry,industryOverrides={},{}
local function placement(id,p)
 local old=originalIndustry[id];local site=C.industry[id]
 if not old or not site then return false end
 local d=p or old
 if type(d)~='table' then return false end
 for _,axis in ipairs({'x','y','z','heading'})do local n=d[axis];if type(n)~='number' or n~=n or math.abs(n)>20000 then return false end end
 local employer=C.employers[id];employer.x=d.x;employer.y=d.y;employer.z=d.z;employer.heading=d.heading
 site.point={x=d.x,y=d.y,z=d.z};return true
end
for id,p in pairs(C.industry)do
 local e=C.employers[id];originalIndustry[id]={x=e.x,y=e.y,z=e.z,heading=e.heading}
 local saved=GetResourceKvpString('industry:placement:'..id)
 if saved then local ok,v=pcall(json.decode,saved);if ok and placement(id,v)then industryOverrides[id]=v end end
end
local function publishIndustry()
 GlobalState.frontierIndustrySites=industryOverrides
end
publishIndustry()
local function placementAdmin(src)
 if src==0 then return true end
 local v=IsPlayerAceAllowed(src,'frontier.jobs.admin');local a=IsPlayerAceAllowed(src,'frontier.admin')
 return v==true or v==1 or a==true or a==1
end
RegisterCommand('industrysites',function(src)
 if not placementAdmin(src) then return end
 local ids={};for id in pairs(C.industry)do ids[#ids+1]=id end;table.sort(ids)
 for _,id in ipairs(ids)do local e=C.employers[id];local msg=('%s · %s: %.2f %.2f %.2f h %.1f%s'):format(id,e.name,e.x,e.y,e.z,e.heading,industryOverrides[id] and ' [custom]' or '');print('[frontier_jobs] '..msg);if src>0 then send(src,msg)end end
end,false)
RegisterCommand('industryplace',function(src,args)
 if not placementAdmin(src) then return end
 local reset=args[1]=='reset';local id=reset and args[2] or args[1]
 local function answer(msg)print('[frontier_jobs] '..msg);if src>0 then send(src,msg)end end
 if not id or not originalIndustry[id] then return answer('Usage: /industryplace <site ID> or /industryplace reset <site ID>. /industrysites lists IDs.') end
 if reset then
  placement(id,nil);industryOverrides[id]=nil;DeleteResourceKvp('industry:placement:'..id)
 else
  if src==0 then return answer('Stand at the new location in game and run /industryplace '..id) end
  local p=position(src);local ped=GetPlayerPed(src)
  if not p or ped==0 or GetPlayerRoutingBucket(src)~=0 then return answer('Loaded character in the normal world required.') end
  local d={x=p.x,y=p.y,z=p.z,heading=GetEntityHeading(ped)}
  if not placement(id,d)then return answer('Invalid placement.')end
  industryOverrides[id]=d;SetResourceKvp('industry:placement:'..id,json.encode(d))
 end
 publishIndustry();answer('Workplace updated: '..id..'. Existing contracts use the new location.')
end,false)
local function owner(who,id) return tonumber(V('SELECT COUNT(*) FROM fb_shares WHERE company_id=? AND character_id=?',{id,who}))>0 end
local function transition(id,old,new)
 return U('UPDATE frontier_jobs_contracts SET state=? WHERE id=? AND state=?',{new,id,old})==1
end
local function result(src,who,msg)
 if cid(src)==who then send(src,msg) end
end
local function pendingHarvest(who)
 if GetResourceState('frontier_gathering')~='started' or exports.frontier_gathering:JobsGatheringBusy(who) then return true end
 return tonumber(V('SELECT COUNT(*) FROM frontier_gather_claims WHERE character_id=? AND phase<2',{who}))>0
end
-- Inventory checks this before starting/finishing new work with a borrowed tool.
exports('IsLoanActive',function(character,contract,item)
 if GetInvokingResource()~='frontier_inventory' or not ready then return false end
 local j=row(contract)
 return j and j.kind=='npc' and j.state=='active' and j.worker==character and j.loan==item and tonumber(j.wants_loan)==1 and tonumber(j.expires)>now() or false
end)
-- Preserve a committed bank payment after updating from an older version.
-- A failed SQL operation rolls back its receipt; only completed ledger entries count.
local function payContract(j)
 local actor,key
 if j.kind=='npc' then actor,key='resource:frontier_jobs','jobs:'..j.id..':wage'
 else actor,key='trade:escrow',j.id..':delivery' end
 local prior=S([[SELECT CAST(o.id AS CHAR) AS operation_id,a.owner_type,a.owner_id,a.account_type,l.amount_minor
 FROM frontier_economy_operations o
 LEFT JOIN frontier_economy_ledger l ON l.operation_id=o.id AND l.entry_type='credit'
 LEFT JOIN frontier_economy_accounts a ON a.id=l.account_id
 WHERE o.actor=? AND o.request_key=? AND o.completed=1]],{actor,key})
 if prior then
  if prior.owner_type~='character' or prior.owner_id~=j.worker or not ({cash=true,bank=true})[prior.account_type]
   or tonumber(prior.amount_minor)~=tonumber(j.reward) then return false,'payment_receipt_mismatch' end
  return true,{operationId=prior.operation_id,replayed=true}
 end
 local cash=tonumber(V([[SELECT id FROM frontier_economy_accounts
 WHERE owner_type='character' AND owner_id=? AND account_type='cash' AND currency='USD']],{j.worker}))
 if not cash then return false,'cash_account_unavailable' end
 if j.kind=='npc' then
  return eco:CreditAccount(cash,tonumber(j.reward),{key=key,reason='NPC work contract completed',reference=j.id})
 end
 return eco:PayJobCash(j.id,j.worker,cash,tonumber(j.reward))
end
local function progress(j)
 -- Durable states precede external effects. Every inventory/economy key is stable.
 if j.state=='funding' then
  local ok,why=eco:FundTradeHold(j.id,j.company,tonumber(j.company_bank),tonumber(j.reward))
  if ok then transition(j.id,'funding','open')
  elseif why=='insufficient_funds' then transition(j.id,'funding','cancelled')
  else return false,why end
 elseif j.state=='loaning' then
  local ok,why=inv:JobsInventory(j.id,j.worker,'loan',j.loan,1)
  if ok then transition(j.id,'loaning','active')
  elseif why=='weight' or why=='slots' then return false,why
  else return false,why end
 elseif j.state=='delivering' then
  -- Never take a tool from an unresolved gathering claim.
  if tonumber(j.wants_loan)==1 and pendingHarvest(j.worker) then return false,'Resolve pending gathering reward first (/gatherrecover).' end
  local ok,why=inv:JobsInventory(j.id,j.worker,'deliver',j.item,tonumber(j.quantity),tonumber(j.wants_loan)==1 and j.loan or false)
  if ok then transition(j.id,'delivering','paying')
  elseif why=='insufficient_stock' then transition(j.id,'delivering','active');return false,why
  else return false,why end
 elseif j.state=='paying' then
  local ok,receipt=payContract(j)
  if not ok then return false,receipt end
  U("UPDATE frontier_jobs_contracts SET state='paid',receipt=? WHERE id=? AND state='paying'",{receipt.operationId,j.id})
 elseif j.state=='returning' then
  if tonumber(j.wants_loan)==1 then
   if pendingHarvest(j.worker) then return false,'pending harvest' end
   local ok,why=inv:JobsInventory(j.id,j.worker,'return',j.loan,1)
   if not ok then return false,why end
  end
  transition(j.id,'returning','cancelled')
 elseif j.state=='refunding' then
  local ok,why=eco:ReleaseTradeHold(j.id,j.company,tonumber(j.company_bank),tonumber(j.reward))
  if not ok then return false,why end
  transition(j.id,'refunding','cancelled')
 end
 return true
end
local function advance(id)
 for i=1,4 do
  local j=row(id);if not j or not ({funding=true,loaning=true,delivering=true,paying=true,returning=true,refunding=true})[j.state] then return true,j and j.state end
  local ok,why=progress(j);if not ok then return false,why end
 end
 return false,'pending'
end
local function validView(src,v)
 if not v or cid(src)~=v.who then return false end
 if v.mode=='board' then return near(src,C.boards[v.place],C.boardReach) end
 if v.mode=='employer' then return nearEmployer(src,v.place) end
 if v.mode=='manage' then return manage(v.who,v.place) end
 return v.mode=='personal'
end
local function demand(key)
 local j=C.jobs[key]
 if not j then return 0 end
 -- Count outstanding reservations plus actual payments within a rolling window.
 -- Payment ledger uses UTC timestamps and survives resource/server restarts.
 -- Cancelled or expired work does not consume demand.
 local reserved=tonumber(V([[SELECT COUNT(*) FROM frontier_jobs_contracts j
 LEFT JOIN frontier_economy_ledger l ON j.state='paid' AND l.operation_id=CAST(j.receipt AS UNSIGNED) AND l.entry_type='credit'
 WHERE j.kind='npc' AND j.template=? AND (
  (j.state IN ('active','loaning') AND j.expires>?)
  OR j.state IN ('delivering','paying')
  OR (j.state='paid' AND l.created_at>TIMESTAMPADD(SECOND,?,UTC_TIMESTAMP(6)))
 )]],{key,now(),-C.demandWindow}))
 need(reserved~=nil,'Employer demand unavailable. Try again shortly.')
 return R.demandRemaining(j.demand or C.defaultDemand,reserved)
end
local function publicPostings()
 return Q("SELECT j.id,j.kind,j.title,j.description,j.employer,j.town,j.reward,j.expires FROM frontier_jobs_contracts j JOIN fb_companies c ON c.id=j.company WHERE j.state='open' AND j.expires>? AND c.status='active' ORDER BY j.created DESC LIMIT 100",{now()})
end
local function marketLocation(merchant)
 local id=C.marketDepots[merchant]
 return id,id and (C.employers[id] or C.boards[id])
end
local function marketView(src,v,data)
 data.marketWork={};data.marketHistory={};data.marketErrors={}
 if GetResourceState('frontier_trade')~='started' then data.marketIssue='Trade service is unavailable';return end
 local ok,err=pcall(function()
  if v.mode=='board' or v.mode=='employer' or v.mode=='personal' then
   local rows=Q([[SELECT r.id,r.buyer_id AS merchant,m.name AS employer,m.region_id AS town,r.item_id,r.quantity-r.settled_quantity AS remaining,COALESCE(r.quote_minor,r.price_minor) AS quote
    FROM frontier_market_procurement p JOIN frontier_trade_requests r ON r.id=p.request_id JOIN frontier_market_merchants m ON m.id=p.merchant
    WHERE r.state='open' AND r.active_contract IS NULL AND r.expires_at>UTC_TIMESTAMP() AND r.quantity>r.settled_quantity AND NOT EXISTS(SELECT 1 FROM frontier_market_auctions a WHERE a.request_id=r.id)
    ORDER BY r.expires_at,r.id LIMIT 500]])
   local counts={};local pos=position(src)
   need(type(rows)=='table','Market order query failed')
   for _,r in ipairs(rows) do
    local id,loc=marketLocation(r.merchant)
    if loc and (v.mode~='employer' or id==v.place) then
     if counts[r.item_id]==nil then local good,n=inv:GetItemCount(src,r.item_id);counts[r.item_id]=good and n or 0 end
     local region=C.marketRegions[r.town]
     r.townName=region and region.name or r.town;r.region=region and region.state or 'Other'
     r.depot=id;r.depotName=loc.name;r.near=R.near(pos,loc,C.employers[id] and C.employerReach or C.reach)
     r.owned=counts[r.item_id];r.maxBatch=math.min(C.marketBatch,tonumber(r.remaining));data.marketWork[#data.marketWork+1]=r
    end
   end
  end
  local accountOk,accounts=eco:GetCharacterAccounts(src)
  if accountOk and accounts.characterId==v.who then data.marketCash=accounts.cash.balance_minor end
  data.marketHistory=Q([[SELECT j.delivery_id,j.merchant,m.name AS employer,j.item_id,j.quantity,j.unit_minor,d.state,d.claimed_at,
   CASE WHEN a.id IS NOT NULL AND l.amount_minor=j.quantity*j.unit_minor THEN CAST(o.id AS CHAR) ELSE NULL END AS receipt,
   CASE WHEN a.id IS NOT NULL AND l.amount_minor=j.quantity*j.unit_minor THEN l.amount_minor ELSE NULL END AS paid_minor,
   CASE WHEN a.id IS NOT NULL AND l.amount_minor=j.quantity*j.unit_minor THEN l.balance_after ELSE NULL END AS balance_after,
   CASE WHEN a.id IS NOT NULL AND l.amount_minor=j.quantity*j.unit_minor THEN a.account_type ELSE NULL END AS paid_to,
   GREATEST(0,TIMESTAMPDIFF(SECOND,UTC_TIMESTAMP(),d.retry_at)) AS retry_seconds
   FROM frontier_market_job_deliveries j JOIN frontier_trade_deliveries d ON d.id=j.delivery_id
   JOIN frontier_trade_contracts c ON c.id=j.contract_id
   JOIN frontier_market_merchants m ON m.id=j.merchant LEFT JOIN frontier_economy_operations o ON o.actor='trade:escrow' AND o.request_key=CONCAT(j.delivery_id,':delivery') AND o.completed=1
   LEFT JOIN frontier_economy_ledger l ON l.operation_id=o.id AND l.entry_type='credit'
   LEFT JOIN frontier_economy_accounts a ON a.id=l.account_id AND a.owner_type='character' AND a.owner_id=j.worker AND a.currency='USD' AND (a.account_type='cash' OR (a.account_type='bank' AND a.id=c.seller_bank))
   WHERE j.worker=? ORDER BY j.created_at DESC,j.delivery_id LIMIT 50]],{v.who})
  need(type(data.marketHistory)=='table','Market delivery history unavailable')
  local got,errors=exports.frontier_trade:MarketJobDiagnostics(v.who)
  if got then data.marketErrors=errors end
 end)
 if not ok then data.marketIssue='Market work temporarily unavailable';print('[frontier_jobs/market] '..tostring(err)) end
end
local function view(src,v)
 if sessions[src]~=v or not validView(src,v) then sessions[src]=nil;TriggerClientEvent(E..'close',src);return end
 local data={ticket=v.ticket,mode=v.mode,place=v.place,boards=C.boards,employers=C.employers,jobs={},postings={},mine={},companyJobs={},applications={},canFund=false}
 if v.mode=='board' or v.mode=='employer' then
  for k,j in pairs(C.jobs) do if k~='logging' and k~='mining' and (v.mode=='board' or j.employer==v.place) then
   local a={id=k,title=j.title,description=j.description,employer=j.employer,item=j.item,quantity=j.quantity,reward=j.reward,onsite=j.onsite,loan=j.loan,available=demand(k)}
   data.jobs[#data.jobs+1]=a
  end end
  if v.mode=='board' then data.postings=publicPostings() end
 end
 -- Never let a large history hide a currently running contract.
 local columns='id,kind,state,title,description,employer,template,item,quantity,loan,wants_loan,reward,town,created,expires,receipt'
 data.mine=Q("SELECT "..columns.." FROM frontier_jobs_contracts WHERE worker=? AND state NOT IN ('paid','cancelled') ORDER BY created DESC,id DESC",{v.who})
 local historyCount=tonumber(V("SELECT COUNT(*) FROM frontier_jobs_contracts WHERE worker=? AND state IN ('paid','cancelled')",{v.who})) or 0
 local size=25
 data.historyPages=math.max(1,math.ceil(historyCount/size))
 v.historyPage=math.max(1,math.min(v.historyPage or 1,data.historyPages))
 data.historyPage=v.historyPage;data.historyCount=historyCount
 data.history=Q([[SELECT j.id,j.kind,j.state,j.title,j.description,j.employer,j.reward,j.created,j.expires,j.receipt,a.account_type AS paid_to
 FROM frontier_jobs_contracts j
 LEFT JOIN frontier_economy_ledger l ON l.operation_id=j.receipt AND l.entry_type='credit'
 LEFT JOIN frontier_economy_accounts a ON a.id=l.account_id AND a.owner_type='character' AND a.owner_id=j.worker
 WHERE j.worker=? AND j.state IN ('paid','cancelled') ORDER BY j.created DESC,j.id DESC LIMIT ? OFFSET ?]],{v.who,size,(v.historyPage-1)*size})
 for _,j in ipairs(data.history) do if j.kind=='npc' and C.employers[j.employer] then j.employerName=C.employers[j.employer].name end end
 local pos=position(src)
 local counts={}
 for _,j in ipairs(data.mine) do
  if j.kind=='npc' and C.employers[j.employer] then
   j.nearEmployer=R.near(pos,C.employers[j.employer],C.employerReach)
   j.employerName=C.employers[j.employer].name
   if j.state=='active' and j.item then
    if counts[j.item]==nil then local ok,n=inv:GetItemCount(src,j.item);counts[j.item]=ok and n or false end
    j.collected=counts[j.item]
   end
  end
 end
 if v.mode=='manage' then
  local b=company(v.place);if not b then return end
  data.company=b;data.canFund=funds(v.who,b.id)~=nil
  data.companyJobs=Q("SELECT id,kind,state,title,description,town,reward,worker,worker_name,expires,receipt FROM frontier_jobs_contracts WHERE company=? ORDER BY created DESC LIMIT 100",{b.id})
  data.applications=Q("SELECT a.*,j.title FROM frontier_jobs_applications a JOIN frontier_jobs_contracts j ON j.id=a.posting WHERE j.company=? ORDER BY a.created DESC LIMIT 100",{b.id})
  local online={};for _,pl in pairs(core:GetPlayers()) do online[pl.frontierCharacterId]=pl.source end
  for _,a in ipairs(data.applications) do a.online=online[a.character_id] end
 end
 data.companyWork=business:CompanyWorkView(src)
 data.employment=EmploymentV2.view(src,v)
 marketView(src,v,data)
 if sessions[src]==v and validView(src,v) then TriggerClientEvent(E..'view',src,data) end
end
local function run(src,fn)
 if not ready then return send(src,'Employment office is not ready.') end
 if busy then return send(src,'Employment office is busy. Retry shortly.') end
 local tick=GetGameTimer();if last[src] and tick-last[src]<300 then return end;last[src]=tick
 busy=true;local ok,err=pcall(fn);busy=false
 if not ok then print('[frontier_jobs] '..tostring(err));send(src,tostring(err)) end
end
RegisterNetEvent(E..'open',function(mode,place)
 local src=source;run(src,function()
  local who=need(cid(src),'Load a character first.')
  need(type(mode)=='string' and (mode=='personal' or type(place)=='string'),'Invalid employment location.')
  local v={mode=mode,place=place,who=who,ticket=uuid()}
  need(validView(src,v),'Visit a notice board or employer, or open a company you manage.')
  sessions[src]=v;view(src,v)
 if mode=='board' or mode=='employer' then if GetResourceState('frontier_character')=='started' then pcall(function()exports.frontier_character:QuestProgress(who,'job_board')end)end end
 end)
end)
RegisterNetEvent(E..'close',function(ticket) local v=sessions[source];if v and v.ticket==ticket then sessions[source]=nil end end)
AddEventHandler('playerDropped',function() sessions[source]=nil;last[source]=nil end)
local function acceptNpc(src,v,d)
 local j=C.jobs[d.id];need(j and d.id~='logging' and d.id~='mining','Visit the foreman for Employment V2.')
 need((v.mode=='board' and not j.onsite) or (v.mode=='employer' and v.place==j.employer),'Visit the employer to start this job.')
 need(tonumber(V("SELECT COUNT(*) FROM frontier_jobs_contracts WHERE worker=? AND kind='npc' AND template=? AND state IN ('loaning','active','delivering','paying','returning')",{v.who,d.id}))==0,'You already have this job. Finish or cancel it first.')
 need(demand(d.id)>0,'Employer demand temporarily filled. New orders open throughout the hour; check again shortly.')
 local a=need(bank(src,v.who),'Bank unavailable.')
 local loan=d.loan==true and j.loan~=nil
 need(not loan or v.mode=='employer','Collect equipment at the employer.')
 local id=uuid();local t=now()
 need(validView(src,v),'Session changed.')
 U([[INSERT INTO frontier_jobs_contracts(id,kind,state,poster,employer,title,description,template,item,quantity,loan,wants_loan,reward,worker,worker_bank,worker_name,created,expires)
 VALUES(?,'npc',?,'npc',?,?,?,?,?,?,?,?,?,?,?,?,?,?)]],
 {id,loan and 'loaning' or 'active',j.employer,j.title,j.description,d.id,j.item,j.quantity,j.loan or '',loan and 1 or 0,j.reward,v.who,a,name(src),t,t+C.duration})
 local ok,why=advance(id);if not ok then return 'Contract saved; equipment pending: '..tostring(why) end
 if GetResourceState('frontier_character')=='started' then pcall(function()exports.frontier_character:QuestProgress(v.who,'job_hired')end)end
 return 'Job accepted. Deliver at '..C.employers[j.employer].name..'.'
end
local function post(src,v,d)
 need(v.mode=='manage','Open company employment management.')
 local b=need(company(v.place),'Company unavailable.')
 need(b.status=='active' and manage(v.who,b.id),'Company unavailable.')
 need(d.kind=='recruitment' or d.kind=='task','Invalid posting type.')
 need(R.text(d.title,80) and R.text(d.description,500) and C.boards[d.town],'Enter title, description and town.')
 need(V("SELECT COUNT(*) FROM frontier_jobs_contracts WHERE company=? AND state IN ('funding','open','active','submitted','paying','refunding')",{b.id})<C.maxCompanyOpen,'Too many open postings.')
 local amount,account=0,0
 if d.kind=='task' then
  need(R.integer(d.reward,1,C.maxReward),'Enter a valid reward.')
  amount=d.reward;account=need(funds(v.who,b.id),'Withdraw permission required to reserve task pay.')
 end
 local id=uuid();local t=now()
 need(validView(src,v),'Session changed.')
 U([[INSERT INTO frontier_jobs_contracts(id,kind,state,company,poster,employer,title,description,town,reward,company_bank,created,expires)
 VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?)]],{id,d.kind,d.kind=='task' and 'funding' or 'open',b.id,v.who,b.name,d.title,d.description,d.town,amount,account,t,t+C.postingDuration})
 local ok,state=advance(id)
 if not ok then return 'Posting saved; funding pending: '..tostring(state) end
 return state=='cancelled' and 'Insufficient company funds. Posting not published.' or 'Posting published on employment boards.'
end
local function action(src,v,op,d)
 if op=='companyDutyStart' or op=='companyDutyEnd' then
  need(v.mode=='personal','Open My Jobs')
  local ok,msg=business:CompanyDuty(src,op=='companyDutyStart');need(ok,msg);return msg
 end
 if op=='workplaceMark' or op=='workplaceOpen' then
  local info=business:CompanyWorkView(src);need(info,'Company employment unavailable')
  local selected
  for _,f in ipairs(info.facilities or {})do if f.id==d.id then selected=f;break end end
  need(selected,'Workplace no longer assigned')
  if op=='workplaceMark' then TriggerClientEvent(E..'workplaceTarget',src,selected.point,selected.name);return 'Workplace marked.'
  else
   local p=selected.point;need(near(src,p,math.max(p.width,p.length)/2+C.reach),'Approach the marked workplace')
   TriggerClientEvent(E..'workplaceOpen',src,selected.id,selected.plot,selected.kind);return 'Opening workplace.'
  end
 end
 if op=='v2Start' or op=='acceptNpc' or op=='acceptTask' or op=='marketDeliver' then
  need(not business:CompanyDutyActive(v.who),'End company duty first.')
 end
 if op:sub(1,2)=='v2' then return EmploymentV2.action(src,v,op,d) end
 if op=='acceptNpc' or op=='acceptTask' then
  need(not EmploymentV2.isActive(v.who),'End your active duty first.')
  need(not S("SELECT id FROM frontier_jobs_contracts WHERE worker=? AND state IN ('active','loaning','delivering','paying','returning','submitted') LIMIT 1",{v.who}),'Finish your active job first.')
 end
 if op=='acceptNpc' then return acceptNpc(src,v,d) end
 if op=='post' then return post(src,v,d) end
 if op=='refresh' then return 'Refreshed.' end
 if op=='marketDeliver' then
  need(not EmploymentV2.isActive(v.who),'End your active duty before taking market delivery work.')
  need(v.mode~='manage' and R.uuid(d.id) and R.integer(d.quantity,1,C.marketBatch) and R.integer(d.quote,1,10000),'Invalid delivery.')
  local r=need(S([[SELECT r.buyer_id,r.item_id FROM frontier_market_procurement p JOIN frontier_trade_requests r ON r.id=p.request_id
   WHERE r.id=? AND r.state='open' AND r.active_contract IS NULL AND r.expires_at>UTC_TIMESTAMP()]],{d.id}),'Order no longer available.')
  local depot,loc=marketLocation(r.buyer_id)
  need(loc and near(src,loc,C.employers[depot] and C.employerReach or C.reach),'Visit the delivery depot first.')
  local ok,count=inv:GetItemCount(src,r.item_id);need(ok and count>=d.quantity,'Not enough goods in your satchel.')
  need(validView(src,v) and cid(src)==v.who and near(src,loc,C.employers[depot] and C.employerReach or C.reach),'Session or location changed.')
  local accepted,why=exports.frontier_trade:SubmitMarketJob(src,d.id,r.buyer_id,d.quantity,d.quote)
  return accepted and 'Delivery queued. Cash payment follows stock verification; refresh Market work for status.' or ('Delivery not accepted: '..tostring(why))
 end
 if op=='historyPage' then need(R.integer(d.page,1,1000000),'Invalid history page.');v.historyPage=d.page;return 'History updated.' end
 local j=need(row(d.id),'Posting or contract unavailable.')
 if op=='acceptTask' or op=='apply' then
  need(v.mode=='board' and R.canAccept(j,v.who,now()),'Posting unavailable.')
  local b=need(company(j.company),'Company unavailable.');need(b.status=='active','Company unavailable.')
  if op=='apply' then
   need(j.kind=='recruitment' and R.text(d.message,500),'Enter an application.')
   local n=U("INSERT IGNORE INTO frontier_jobs_applications(posting,character_id,name,message,created) VALUES(?,?,?,?,?)",{j.id,v.who,name(src),d.message,now()})
   return n==1 and 'Application sent.' or 'You already applied.'
  end
  need(j.kind=='task' and not owner(v.who,j.company) and not manage(v.who,j.company),'Cannot accept your own company task.')
  local a=need(bank(src,v.who),'Bank unavailable.')
  need(validView(src,v),'Session changed.')
  need(U("UPDATE frontier_jobs_contracts SET state='active',worker=?,worker_name=?,worker_bank=?,expires=? WHERE id=? AND state='open'",{v.who,name(src),a,now()+C.duration,j.id})==1,'Already accepted.')
  return 'Task accepted. Coordinate with the employer; payment is reserved.'
 elseif op=='deliver' then
  need(j.kind=='npc' and R.canSubmit(j,v.who,now()),'Contract unavailable or expired.')
  need(nearEmployer(src,j.employer),'Return to '..(C.employers[j.employer] and C.employers[j.employer].name or 'the employer')..' to deliver.')
  local ok,count=inv:GetItemCount(src,j.item)
  need(ok and count>=tonumber(j.quantity),'Not enough '..j.item..' in your satchel.')
  if tonumber(j.wants_loan)==1 then need(not pendingHarvest(v.who),'Finish your gathering action or use /gatherrecover first.') end
  need(cid(src)==v.who and nearEmployer(src,j.employer),'Move closer to your employer.')
  need(transition(j.id,'active','delivering'),'Contract changed.')
  local ok,why=advance(j.id);return ok and 'Delivery received. Payment issued in cash.' or 'Delivery pending: '..tostring(why)
 elseif op=='retry' then
  need(j.worker==v.who and j.state=='loaning' and nearEmployer(src,j.employer),'Visit the employer for equipment.')
  local ok,why=advance(j.id);return ok and 'Equipment received.' or 'Equipment pending: '..tostring(why)
 elseif op=='submitTask' then
  need(j.kind=='task' and R.canSubmit(j,v.who,now()),'Task unavailable.')
  need(transition(j.id,'active','submitted'),'Contract changed.')
  return 'Completion submitted for employer review.'
 elseif op=='abandon' or op=='cancelJob' then
  need(R.canAbandon(j,v.who),'Only your active or equipment-pending contracts can be cancelled.')
  if j.kind=='npc' and tonumber(j.wants_loan)==1 then need(not pendingHarvest(v.who),'Finish the current gathering action or use /gatherrecover before cancelling.') end
  local nextState=j.kind=='npc' and 'returning' or 'refunding'
  need(transition(j.id,j.state,nextState),'Contract changed.');local ok,why=advance(j.id)
  return ok and 'Contract cancelled. Gathered goods remain yours; no wages are paid.' or 'Cancellation pending: '..tostring(why)
 end
 need(v.mode=='manage' and j.company==v.place and manage(v.who,v.place),'Company permission required.')
 if op=='approve' then
  need(j.kind=='task' and R.canApprove(j,v.who),'Task is not awaiting review.')
  need(transition(j.id,'submitted','paying'),'Contract changed.')
  local ok,why=advance(j.id);return ok and 'Worker payment issued.' or 'Payment pending: '..tostring(why)
 elseif op=='cancel' then
  -- Employer cannot take back an accepted or submitted worker's reserved pay.
  need(j.state=='open','Only unaccepted postings may be cancelled.')
  need(transition(j.id,'open',j.kind=='task' and 'refunding' or 'cancelled'),'Posting changed.')
  local ok,why=advance(j.id);return ok and 'Posting cancelled.' or 'Refund pending: '..tostring(why)
 elseif op=='application' then
  need(j.kind=='recruitment' and type(d.character)=='string' and (d.decision=='contacted' or d.decision=='declined'),'Invalid application.')
  U("UPDATE frontier_jobs_applications SET state=? WHERE posting=? AND character_id=? AND state='pending'",{d.decision,j.id,d.character})
  return 'Application updated. Use existing Business hiring to send an employment invitation.'
 end
 error('Unknown employment action.',0)
end
RegisterNetEvent(E..'action',function(ticket,op,d)
 local src=source;run(src,function()
  local v=sessions[src];need(v and v.ticket==ticket and validView(src,v),'Employment session expired.')
  need(type(op)=='string' and type(d)=='table','Invalid action.')
  local ok,msg=pcall(action,src,v,op,d)
  result(src,v.who,ok and msg or tostring(msg))
  view(src,v)
 end)
end)
MySQL.ready(function()
 local ok,err=pcall(function()
  S('SELECT id FROM frontier_jobs_contracts LIMIT 1');S('SELECT posting FROM frontier_jobs_applications LIMIT 1')
 end)
 if not ok then print('[frontier_jobs] Apply sql/001_jobs.sql: '..tostring(err));return end
 CreateThread(function()
  for item,d in pairs(C.loans) do
   local definition={name=d.name,description='Employer-owned temporary gathering equipment',category='Tools',classification='tool',grams=d.grams,maxStack=1,condition=true,drop=false,transfer=false,store=false,metadata='{"condition":100,"material":"Crude iron","materialId":"crude","quality":30,"maxUses":60,"uses":60,"yield":0.85,"manufacturer":"Employer"}'}
   while true do local registered,why=inv:RegisterItem(item,definition);if registered then break end;print('[frontier_jobs] Loan registration: '..tostring(why));Wait(3000) end
  end
  ready=true;print('[frontier_jobs] ready')
  local scheduler=FrontierState.scheduler()
  local watch='SELECT id FROM frontier_jobs_contracts'
  local function office(fn)
   return function()
    if busy then return 1000 end
    busy=true;local ok,result=pcall(fn);busy=false
    if not ok then print('[frontier_jobs] recovery: '..tostring(result));error('worker failed',0) end
    return result
   end
  end
  scheduler.add('expiry',{interval=60000,min=1000,watch=watch},office(function()
   -- Indexed minimum deadlines instead of executing three empty UPDATEs.
   local due=tonumber(V([[SELECT MIN(due) FROM (
    SELECT MIN(expires) AS due FROM frontier_jobs_contracts WHERE kind='npc' AND state IN ('active','loaning')
    UNION ALL SELECT MIN(expires) FROM frontier_jobs_contracts WHERE kind='task' AND state IN ('open','active')
    UNION ALL SELECT MIN(expires) FROM frontier_jobs_contracts WHERE kind='recruitment' AND state='open'
   ) AS deadlines]]))
   if not due then return 60000 end
   local t=now()
   if due>t then return math.min(60000,(due-t)*1000) end
   U("UPDATE frontier_jobs_contracts SET state='returning' WHERE kind='npc' AND state IN ('active','loaning') AND expires<=UNIX_TIMESTAMP()")
   U("UPDATE frontier_jobs_contracts SET state='refunding' WHERE kind='task' AND state IN ('open','active') AND expires<=UNIX_TIMESTAMP()")
   U("UPDATE frontier_jobs_contracts SET state='cancelled' WHERE kind='recruitment' AND state='open' AND expires<=UNIX_TIMESTAMP()")
   return 1000
  end))
  scheduler.add('contract-recovery',{interval=60000,min=5000,watch=watch},office(function()
   local rows=assert(Q("SELECT id,state FROM frontier_jobs_contracts WHERE state IN ('funding','delivering','paying','returning','refunding') ORDER BY created,id LIMIT 40"))
   for _,j in ipairs(rows)do advance(j.id) end
   return #rows>0 and 5000 or 60000
  end))
  scheduler.add('employment',{interval=15000,min=1000},office(function()EmploymentV2.tick()end))
  AddEventHandler('frontier:state:report',function(reset)
   if not reset then print('[frontier_jobs/scheduler] '..json.encode(scheduler.stats())) end
  end)
  while true do Wait(scheduler.step()) end
 end)
end)
