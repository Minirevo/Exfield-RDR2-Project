local C,R=MarketConfig,MarketRules
local ready=false
local current,overview,lastError,lastLedgerError
local function Q(q,a)return MySQL.query.await(q,a or {}) end
local function S(q,a)return MySQL.single.await(q,a or {}) end
local function U(q,a)return MySQL.update.await(q,a or {}) end
local function report(e)
 e=tostring(e)
 if lastError~=e then print('[frontier_market] '..e) end
 lastError=e
end
local function loadSnapshot()
 local row=S('SELECT epoch,TIMESTAMPDIFF(SECOND,\'1970-01-01 00:00:00\',created_at) AS created,payload FROM frontier_market_snapshots ORDER BY epoch DESC LIMIT 1')
 if not row then return nil end
 local state=json.decode(row.payload)
 assert(type(state)=='table' and type(state.regions)=='table' and tonumber(row.epoch)==state.epoch,'Invalid saved market snapshot')
 state.created=tonumber(row.created);return state
end
local function init()
 local statements={{query='UPDATE frontier_market_merchants SET enabled=0',values={}}}
 for id,m in pairs(C.merchants) do
  assert(C.regions[m.region],'Unknown merchant region: '..id)
  for _,item in ipairs(m.products or {}) do assert(C.products[item],'Unknown merchant product: '..item) end
  for _,item in ipairs(m.inputs or {}) do assert(C.products[item],'Unknown merchant input: '..item) end
  statements[#statements+1]={query=[[INSERT INTO frontier_market_merchants(id,region_id,name,kind,profile_json,enabled) VALUES(?,?,?,?,?,1)
   ON DUPLICATE KEY UPDATE region_id=VALUES(region_id),name=VALUES(name),kind=VALUES(kind),profile_json=VALUES(profile_json),enabled=1]],values={id,m.region,m.name,m.kind,json.encode(m)}}
 end
 assert(MySQL.transaction.await(statements),'Merchant registry initialization failed')
 current=loadSnapshot();ready=true
 print('[frontier_market] Ready - Phase 2 funding; market prices and goods remain observational')
end
local function signals()
 local requests=Q([[SELECT market_id,item_id,SUM(quantity-settled_quantity) AS amount
  FROM frontier_trade_requests WHERE state='open' AND expires_at>UTC_TIMESTAMP() AND quantity>settled_quantity GROUP BY market_id,item_id]])
 local offers=Q([[SELECT market_id,item_id,SUM(available) AS amount
  FROM frontier_trade_offers WHERE state='open' AND active_sale IS NULL AND expires_at>UTC_TIMESTAMP() AND available>0 GROUP BY market_id,item_id]])
 assert(requests and offers,'Trade signals unavailable')
 local out={}
 for _,g in ipairs({{name='requests',rows=requests},{name='offers',rows=offers}}) do
  for _,v in ipairs(g.rows) do
   if C.regions[v.market_id] and C.products[v.item_id] then
    out[v.market_id]=out[v.market_id] or {};local region=out[v.market_id]
    region[v.item_id]=region[v.item_id] or {};region[v.item_id][g.name]=tonumber(v.amount) or 0
   end
  end
 end
 return out
end
local function ledger()
 local balances=Q([[SELECT owner_type,account_type,COUNT(*) AS accounts,SUM(balance_minor) AS balance
  FROM frontier_economy_accounts WHERE currency='USD' GROUP BY owner_type,account_type]])
 local days=Q([[SELECT DATE_FORMAT(l.created_at,'%Y-%m-%d') AS day,
  SUM(CASE WHEN o.kind='credit' AND l.entry_type='credit' THEN l.amount_minor ELSE 0 END) AS issued,
  SUM(CASE WHEN o.kind='debit' AND l.entry_type='debit' THEN l.amount_minor ELSE 0 END) AS removed,
  SUM(CASE WHEN o.kind='transfer' AND l.entry_type='debit' THEN l.amount_minor ELSE 0 END) AS transferred
  FROM frontier_economy_ledger l JOIN frontier_economy_operations o ON o.id=l.operation_id
  WHERE o.completed=1 AND l.currency='USD' AND l.created_at>=DATE_SUB(UTC_DATE(),INTERVAL 6 DAY) AND l.created_at<DATE_ADD(UTC_DATE(),INTERVAL 1 DAY)
  GROUP BY DATE(l.created_at) ORDER BY DATE(l.created_at)]])
 local today=S([[SELECT DATE_FORMAT(UTC_DATE(),'%Y-%m-%d') AS day]])
 assert(balances and days and today,'Economy ledger unavailable')
 local result={total=0,private=0,escrow=0,accounts={},days={},today=today.day,asOf=os.time()}
 for _,b in ipairs(balances) do
  local amount=tonumber(b.balance) or 0
  result.total=result.total+amount
  if b.owner_type=='character' or b.owner_type=='business' then result.private=result.private+amount end
  if b.owner_type=='trade_hold' then result.escrow=result.escrow+amount end
  result.accounts[#result.accounts+1]={owner=b.owner_type,kind=b.account_type,count=tonumber(b.accounts),balance=amount}
 end
 for _,d in ipairs(days) do result.days[#result.days+1]={day=d.day,issued=tonumber(d.issued) or 0,removed=tonumber(d.removed) or 0,transferred=tonumber(d.transferred) or 0} end
 return result
end
local function tick()
 local now=tonumber(MySQL.scalar.await('SELECT UNIX_TIMESTAMP()'))
 assert(now,'Database clock unavailable')
 local epoch=R.epoch(now,C)
 if current and current.epoch>=epoch then lastError=nil;return end
 local snapshot=R.project(C,current,signals(),epoch)
 local saved=U('INSERT IGNORE INTO frontier_market_snapshots(epoch,created_at,payload) VALUES(?,UTC_TIMESTAMP(6),?)',{epoch,json.encode(snapshot)})
 assert(saved~=nil,'Snapshot write failed')
 current=loadSnapshot();assert(current and current.epoch>=epoch,'Snapshot not confirmed')
 U('DELETE FROM frontier_market_snapshots WHERE epoch<?',{math.max(0,epoch-C.historyLimit+1)})
 lastError=nil
end
MySQL.ready(function()
 CreateThread(function()
  local nextLedger=0
  while true do
   local ok,e=pcall(function()if not ready then init() end;tick() end)
   if not ok then report(e) end
   if ready then MarketFunding.step() end
   if os.time()>=nextLedger then
    nextLedger=os.time()+60
    local good,data=pcall(ledger)
    if good then overview=data;lastLedgerError=nil
    else if not lastLedgerError then print('[frontier_market] Ledger read failed: '..tostring(data)) end;lastLedgerError='Ledger unavailable; see server console' end
   end
   Wait(C.pollMs)
  end
 end)
end)
exports('GetAdminOverview',function()
 if GetInvokingResource()~='frontier_admin' then return false,'forbidden' end
 return true,{mode='funding',ready=ready,market=current,ledger=overview,funding=MarketFunding.overview(),
  marketIssue=lastError and 'Market simulation delayed; see server console' or (not current and 'Waiting for first snapshot' or nil),
  ledgerIssue=lastLedgerError or (not overview and 'Waiting for ledger snapshot' or nil),tickSeconds=C.tickSeconds,serverTime=os.time()}
end)
