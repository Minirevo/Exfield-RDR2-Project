
local Q,S,U,V=MySQL.query.await,MySQL.single.await,MySQL.update.await,MySQL.scalar.await
local E,B=exports.frontier_economy,exports.frontier_business
local function uuid()return V('SELECT LOWER(UUID())') end
local function code(rows)return rows and rows[1] and rows[1][1] and rows[1][1].code end
local function reputation(company)
 local n=V("SELECT COALESCE(SUM(delta),0) FROM frontier_market_commercial_contracts WHERE company=? AND state='done'",{company})
 return math.max(0,math.min(100,50+tonumber(n or 0)))
end
local function rate(rep)return rep>=90 and 5 or rep>=75 and 10 or rep>=50 and 15 or rep>=25 and 25 or 40 end
local function advance(j)
 if j.state=='fund' then
  local ok,e=E:FundTradeHold(j.id,j.company,tonumber(j.seller_bank),tonumber(j.deposit))
  if ok then U("UPDATE frontier_market_commercial_contracts SET state='accept' WHERE id=? AND state='fund'",{j.id})
  elseif e=='insufficient_funds' then U("UPDATE frontier_market_commercial_contracts SET state='failed',issue=? WHERE id=? AND state='fund'",{e,j.id}) end
 elseif j.state=='accept' then
  local c=code(Q('CALL frontier_market_commercial_accept(?)',{j.id}))
  if c=='unavailable' then U("UPDATE frontier_market_commercial_contracts SET state='refund' WHERE id=? AND state='accept'",{j.id}) end
 elseif j.state=='refund' then
  local ok,e=E:ReleaseTradeHold(j.id,j.company,tonumber(j.seller_bank),tonumber(j.deposit))
  if ok then U("UPDATE frontier_market_commercial_contracts SET state='failed',issue='Request no longer available; deposit refunded' WHERE id=? AND state='refund'",{j.id}) end
 elseif j.state=='active' then
  local c=S("SELECT state FROM frontier_trade_contracts WHERE id=?",{j.id})
  if c and c.state~='active' then
   local n=tonumber(V("SELECT COALESCE(SUM(quantity),0) FROM frontier_trade_deliveries WHERE contract_id=? AND state='complete'",{j.id})) or 0
   n=math.min(n,tonumber(j.quantity));local full=n==tonumber(j.quantity)
   local returned=math.floor(tonumber(j.deposit)*n/tonumber(j.quantity))
   local delta=full and (n>=100 and 3 or n>=20 and 2 or 1) or c.state=='expired' and -5 or -1
   U("UPDATE frontier_market_commercial_contracts SET state='settle',returned=?,delivered=?,delta=? WHERE id=? AND state='active'",{returned,n,delta,j.id})
  end
 elseif j.state=='settle' then
  local ok,e=E:SettleCommercialDeposit(j.id)
  if ok then U("UPDATE frontier_market_commercial_contracts SET state='done',issue=NULL WHERE id=? AND state='settle'",{j.id}) end
 end
end
MarketTradeCommercial={}
function MarketTradeCommercial.isMarket(request)
 return S('SELECT merchant FROM frontier_market_procurement WHERE request_id=?',{request})~=nil
end
function MarketTradeCommercial.accept(src,company,bank,request,quote)
 local who=exports.frontier_core:GetPlayerCharacterId(src)
 local r=S([[SELECT r.id,r.buyer_id,r.item_id,r.quantity-r.settled_quantity AS remaining,COALESCE(r.quote_minor,r.price_minor) AS quote,r.bank_id
 FROM frontier_trade_requests r JOIN frontier_market_procurement p ON p.request_id=r.id WHERE r.id=? AND r.state='open' AND r.active_contract IS NULL AND r.expires_at>UTC_TIMESTAMP()]],{request})
 if not r or not who or tonumber(r.quote)~=quote then return false,'Request or quote changed; refresh' end
 if not (B:VerifyLicense('company',company,'commerce') or B:VerifyLicense('company',company,'manufacturing') or B:VerifyLicense('company',company,'mining') or (TradeConfig.Agricultural[r.item_id] and B:VerifyLicense('company',company,'agriculture'))) then return false,'Commercial or relevant producer licence required' end
 if B:GetCompanyAccount(company,who,'trade')~=bank then return false,'Trade permission required' end
 local n=tonumber(r.remaining);local percent=rate(reputation(company));local deposit=math.max(1,math.ceil(n*quote*percent/100))
 if S("SELECT id FROM frontier_market_commercial_contracts WHERE company=? AND request_id=? AND state IN ('fund','accept','active','settle','refund')",{company,request}) then return false,'Reservation already pending' end
 local id=uuid()
 if not id then return false,'Database unavailable' end
 -- Unique open company/request guard via a lock on the request in acceptance; competing intents are refunded.
 U([[INSERT INTO frontier_market_commercial_contracts(id,request_id,company,seller_bank,buyer_bank,quantity,unit_minor,deposit,percent,state) VALUES(?,?,?,?,?,?,?,?,?,'fund')]],{id,request,company,bank,r.bank_id,n,quote,deposit,percent})
 return true,'Deposit $'..('%.2f'):format(deposit/100)..' queued for reservation; contract '..id..' — check Contracts'
end
function MarketTradeCommercial.stats(company)
 local rep=reputation(company)
 return {reputation=rep,percent=rate(rep),contracts=Q("SELECT id,quantity,unit_minor,deposit,percent,returned,delivered,state,delta,issue FROM frontier_market_commercial_contracts WHERE company=? ORDER BY created_at DESC LIMIT 40",{company}) or {}}
end
local Scan=FrontierState and FrontierState.scan or Q
MySQL.ready(function()
 while true do
  local ok,e=pcall(function()
   for _,j in ipairs(Scan("SELECT * FROM frontier_market_commercial_contracts WHERE state IN ('fund','accept','refund','active','settle') ORDER BY IF(state='active',1,0),created_at LIMIT 12") or {}) do
    local ran,err=pcall(advance,j);if not ran then print('[frontier_trade/commercial] '..tostring(err)) end
   end
   -- Release player offer lock only after its reserved delivery has reached terminal state.
   for _,j in ipairs(Scan([[SELECT s.delivery_id FROM frontier_market_company_supply s JOIN frontier_trade_deliveries d ON d.id=s.delivery_id WHERE s.state='locked' AND d.state IN ('complete','rejected') LIMIT 12]]) or {}) do
    Q('CALL frontier_market_company_release(?)',{j.delivery_id})
   end
   -- Close residual automatic procurement contracts (never company reservations).
   for _,j in ipairs(Scan([[SELECT c.id,c.seller_id FROM frontier_market_company_supply s JOIN frontier_trade_contracts c ON c.id=s.contract_id JOIN frontier_trade_deliveries d ON d.id=s.delivery_id WHERE c.state='active' AND c.active_delivery IS NULL AND d.state IN ('complete','rejected') LIMIT 12]]) or {}) do
    Q('CALL frontier_trade_contract_v1(?,?,?,?,?,?)',{'cancel',j.id,'',j.seller_id,0,0})
   end
  end)
  if not ok then print('[frontier_trade/commercial] '..tostring(e)) end
  Wait(10000)
 end
end)
