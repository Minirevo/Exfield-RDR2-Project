local C,R=MarketConfig,MarketFundingRules
local E=exports.frontier_economy
local snapshot,issue,nextRun,nextRead,lastCycle,lastReadMode
local function Q(q,a)return MySQL.query.await(q,a or {}) end
local function S(q,a)return MySQL.single.await(q,a or {}) end
local function U(q,a)return MySQL.update.await(q,a or {}) end
local function account(typ,id)
 local ok,row=E:ProvisionMarketWallet(typ,id)
 assert(ok and type(row)=='table','Wallet provisioning failed: '..id..' / '..tostring(row))
 return row
end
local function plan(typ,id,hour,amount,cap,wallet,override)
 local key=override or R.key(typ,id,hour)
 -- Immutable intent; a skipped (full) wallet also consumes this hour's grant.
 local saved=U([[INSERT IGNORE INTO frontier_market_funding
  (request_key,owner_type,owner_id,account_id,hour_epoch,amount_minor,cap_minor,state,created_at,completed_at)
  VALUES(?,?,?,?,?,?,?, ?,UTC_TIMESTAMP(6),IF(?=0,UTC_TIMESTAMP(6),NULL))]],
  {key,typ,id,wallet.id,hour,amount,cap,amount==0 and 'skipped' or 'pending',amount})
 assert(saved~=nil,'Funding intent write failed')
end
local function recover()
 local scan=FrontierState and FrontierState.scan or Q
 local rows=scan("SELECT request_key FROM frontier_market_funding WHERE state='pending' ORDER BY created_at,request_key LIMIT 100")
 assert(rows,'Funding journal unavailable')
 for _,j in ipairs(rows) do
  local ok,receipt=E:FundMarketIntent(j.request_key)
  assert(ok and type(receipt)=='table','Pending funding '..j.request_key..': '..tostring(receipt))
  local saved=U("UPDATE frontier_market_funding SET state='done',receipt=?,completed_at=UTC_TIMESTAMP(6) WHERE request_key=? AND state='pending'",{receipt.operationId,j.request_key})
  assert(saved~=nil,'Funding receipt write failed')
 end
 if #rows==0 then return end
 local pending=S("SELECT COUNT(*) AS n FROM frontier_market_funding WHERE state='pending'")
 assert(pending and tonumber(pending.n)==0,'More funding intents await recovery')
end
local function cycle(test)
 -- Resolve every outstanding intent before calculating further grants.
 recover()
 local hour=test and test.hour or tonumber(MySQL.scalar.await('SELECT FLOOR(UNIX_TIMESTAMP()/3600)'))
 assert(hour,'Funding clock unavailable')
 if not C.funding.enabled then return end
 -- Provision wallets even if starting balances are zero. Only the configured
 -- current hour is considered; no loops over elapsed hours.
 if not test or hour>=1 then for id,region in pairs(C.regions) do
  local key=test and MarketClock.testKey(id,test.token,hour) or R.key('market_population',id,hour)
  if not S('SELECT request_key FROM frontier_market_funding WHERE request_key=?',{key}) then
   local w=account('market_population',id)
   local hourly,cap=R.budget(region.population,C.funding)
   plan('market_population',id,hour,R.grant(w.balance,hourly,cap),cap,w,key)
  end
 end end
 -- Specialty wallets use real UTC hours even during accelerated tests.
 local realHour=tonumber(MySQL.scalar.await('SELECT FLOOR(UNIX_TIMESTAMP()/3600)'))
 assert(realHour,'Specialty funding clock unavailable')
 local policy=C.specialty.wallet
 for id,region in pairs(C.regions) do
  local owner='specialty_'..id;local key=R.key('market_population',owner,realHour)
  if not S('SELECT request_key FROM frontier_market_funding WHERE request_key=?',{key}) then
   local w=account('market_population',owner)
   local prior=S('SELECT request_key FROM frontier_market_funding WHERE owner_type=\'market_population\' AND owner_id=? LIMIT 1',{owner})
   local hourly=math.max(policy.minimumHourly,math.floor(region.population*policy.hourlyPer100/100))
   local grant=R.grant(w.balance,prior and hourly or policy.initial,policy.cap)
   plan('market_population',owner,realHour,grant,policy.cap,w,key)
  end
 end
 for id,m in pairs(C.merchants) do
  local key=R.key('market_merchant',id,0)
  if not S('SELECT request_key FROM frontier_market_funding WHERE request_key=?',{key}) then
   local w=account('market_merchant',id)
   local seed=C.funding.seed[m.kind]
   assert(type(seed)=='number' and seed%1==0 and seed>0 and seed<=100000,'Invalid NPC seed capital')
   plan('market_merchant',id,0,R.grant(w.balance,seed,seed),seed,w)
  end
 end
 recover()
 -- One-time working capital for the enlarged supply chain, never a periodic bailout.
 for id,amount in pairs(C.funding.capitalV1 or {}) do
  local key='market:capital:v1:'..id
  if not S('SELECT request_key FROM frontier_market_funding WHERE request_key=?',{key}) then
   local w=account('market_merchant',id)
   plan('market_merchant',id,0,R.grant(w.balance,amount,400000),400000,w,key)
  end
 end
 recover()
end
local function read()
 local accounts=Q([[SELECT owner_type,owner_id,balance_minor FROM frontier_economy_accounts
  WHERE owner_type IN ('market_population','market_merchant') AND account_type='bank' AND currency='USD']])
 local totals=Q([[SELECT a.owner_type,a.owner_id,
  SUM(CASE WHEN o.actor='market:funding' AND l.entry_type='credit' THEN l.amount_minor ELSE 0 END) AS funding,
  SUM(CASE WHEN o.actor='market:funding' AND l.entry_type='credit' AND l.created_at>=UTC_DATE() THEN l.amount_minor ELSE 0 END) AS today,
  SUM(CASE WHEN o.actor<>'market:funding' AND l.entry_type='credit' THEN l.amount_minor ELSE 0 END) AS inflow,
  SUM(CASE WHEN l.entry_type='debit' THEN l.amount_minor ELSE 0 END) AS outflow
  FROM frontier_economy_accounts a JOIN frontier_economy_ledger l ON a.id=l.account_id
  JOIN frontier_economy_operations o ON o.id=l.operation_id
  WHERE a.owner_type IN ('market_population','market_merchant') AND o.completed=1
  GROUP BY a.owner_type,a.owner_id]])
 local pending=S("SELECT COUNT(*) AS n FROM frontier_market_funding WHERE state='pending'")
 local recent=Q([[SELECT owner_type,owner_id,amount_minor,state,receipt,request_key,
  TIMESTAMPDIFF(SECOND,'1970-01-01 00:00:00',created_at) AS created
  FROM frontier_market_funding WHERE state<>'skipped' ORDER BY created_at DESC,request_key LIMIT 30]])
 assert(accounts and totals and pending and recent,'Funding overview unavailable')
 local indexed={}
 for _,r in ipairs(accounts) do indexed[r.owner_type..':'..r.owner_id]={balance=tonumber(r.balance_minor),funding=0,today=0,inflow=0,outflow=0} end
 for _,r in ipairs(totals) do
  local v=indexed[r.owner_type..':'..r.owner_id]
  if v then for _,k in ipairs({'funding','today','inflow','outflow'}) do v[k]=tonumber(r[k]) or 0 end end
 end
 local out={enabled=false,asOf=os.time(),regions={},merchants={},recent=recent,pending=tonumber(pending.n),
  populationBalance=0,merchantBalance=0,issued=0,issuedToday=0,hourly=0,cap=0}
 for id,r in pairs(C.regions) do
  local v=indexed['market_population:'..id] or {}
  local hourly,cap=R.budget(r.population,C.funding)
  local policy=C.specialty.wallet;local special=indexed['market_population:specialty_'..id] or {}
  special.name=r.name..' specialty reserve';special.hourly=math.max(policy.minimumHourly,math.floor(r.population*policy.hourlyPer100/100));special.cap=policy.cap
  v.name=r.name;v.hourly=hourly;v.cap=cap;out.regions[id]=v;out.regions['specialty_'..id]=special;out.hourly=out.hourly+hourly+special.hourly;out.cap=out.cap+cap+special.cap
 end
 for id,m in pairs(C.merchants) do
  local v=indexed['market_merchant:'..id] or {}
  v.name=m.name;v.region=m.region;v.kind=m.kind;v.seed=C.funding.seed[m.kind];out.merchants[id]=v
 end
 for key,v in pairs(indexed) do
  if key:match('^market_population:') then out.populationBalance=out.populationBalance+v.balance else out.merchantBalance=out.merchantBalance+v.balance end
  out.issued=out.issued+v.funding;out.issuedToday=out.issuedToday+v.today
 end
 return out
end
local fundingCursor=0
local function realProcurementBudget(now)
 local ids={};for _,p in pairs(C.pilot)do ids[p.merchant]=true end
 local list={};for id in pairs(ids)do list[#list+1]=id end;table.sort(list)
 if #list==0 then return end;fundingCursor=fundingCursor%#list+1;local id=list[fundingCursor];local hour=math.floor(now/3600)
 local key='market:procurement:'..id..':'..hour
 if S('SELECT request_key FROM frontier_market_funding WHERE request_key=?',{key})then return end
 local w=account('market_merchant',id);plan('market_merchant',id,hour,R.grant(w.balance,2500,10000),10000,w,key)
end
MarketFunding={}
function MarketFunding.step(test,admin)
 local now=os.time()
 local mode=test and test.token or 'normal'
 local cycleKey=test and (mode..':'..test.hour) or ('normal:'..math.floor(now/3600))
 if not nextRun or now>=nextRun or (lastCycle~=cycleKey and not issue) then
  nextRun=now+(test and 5 or 60);lastCycle=cycleKey
  local ok,e=pcall(function()recover();realProcurementBudget(now);recover()end)
  if ok then issue=nil;nextRun=os.time()+60 else
   local msg=tostring(e)
   if issue~=msg then print('[frontier_market/funding] '..msg) end
   issue=msg
  end
 end
 if admin and (not nextRead or now>=nextRead or lastReadMode~=mode) then
  lastReadMode=mode;nextRead=now+C.performance.fundingOverviewSeconds
  local ok,data=pcall(read)
  if ok then snapshot=data else
   if not issue then print('[frontier_market/funding] '..tostring(data));issue=tostring(data) end
  end
 end
end
function MarketFunding.overview()
 return {data=snapshot,issue=issue and 'Funding delayed; see server console' or (not snapshot and 'Waiting for funding overview' or nil)}
end
