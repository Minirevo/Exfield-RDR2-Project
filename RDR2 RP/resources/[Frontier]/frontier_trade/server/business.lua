-- Company adapter to the existing market, contracts, escrow and inventory workers.
-- No parallel market or synthetic character inventory.
local core,inventory=exports.frontier_core,exports.frontier_inventory
local Q,S,U=MySQL.query.await,MySQL.single.await,MySQL.update.await
local cfg=TradeConfig
local function id(v) return type(v)=='string' and #v==36 and v:match('^[a-f0-9-]+$') end
local function integer(v,lo,hi) return type(v)=='number' and v%1==0 and v>=lo and v<=hi end
local function farmSaleAllowed(id,item) return not cfg.Agricultural[item] or exports.frontier_business:VerifyLicense('company',id,'agriculture') or exports.frontier_business:VerifyLicense('company',id,'commerce') end
local function allowedCaller() return GetInvokingResource()=='frontier_business' end
local function fresh() return MySQL.scalar.await('SELECT UUID()') end
local function procedure(name,a,ref,parent,actor,value,quote)
 local rows=Q('CALL '..name..'(?,?,?,?,?,?)',{a,ref,parent or '',actor or '',value or 0,quote or 0})
 return rows and rows[1] and rows[1][1] and rows[1][1].code=='ok'
end
local function contract(a,ref,parent,actor,value,quote) return procedure('frontier_trade_contract_v1',a,ref,parent,actor,value,quote) end
local function sale(a,ref,parent,actor,bank,qty) return procedure('frontier_trade_sale_v1',a,ref,parent,actor,bank,qty) end
local function route(ref,company,fixture)
 U('INSERT INTO fb_trade_routes(reference_id,company_id,fixture_id,created) VALUES(?,?,?,?)',{ref,company,fixture,os.time()})
end
local function routeFor(ref,company)
 return MySQL.scalar.await('SELECT fixture_id FROM fb_trade_routes WHERE reference_id=? AND company_id=?',{ref,company})
end
local function active(actor)
 local b=S('SELECT status FROM fb_companies WHERE id=?',{actor});return not b or b.status=='active'
end
local function fixture(src,company,fid,permission,physical)
 if type(fid)~='string' then return false end
 return exports.frontier_business:AuthorizeTradeFixture(src,company,fid,permission,physical)
end
local function claim(src,company,ref,kind,physical)
 local row
 if kind=='delivery' then
  row=S([[SELECT d.id,d.quantity,d.claimed_at,r.item_id,r.id AS route_id FROM frontier_trade_deliveries d
   JOIN frontier_trade_contracts c ON c.id=d.contract_id JOIN frontier_trade_requests r ON r.id=c.request_id
   WHERE d.id=? AND r.buyer_id=? AND d.state='complete']],{ref,company})
 else
  row=S([[SELECT s.id,s.quantity,s.claimed_at,o.item_id,s.id AS route_id FROM frontier_trade_sales s
   JOIN frontier_trade_offers o ON o.id=s.offer_id WHERE s.id=? AND s.buyer_id=? AND s.state='complete']],{ref,company})
 end
 if not row then return false,'Purchase unavailable' end
 if row.claimed_at then return true,'Already collected' end
 local fid=routeFor(row.route_id,company)
 if not fid or physical and not fixture(src,company,fid,'deposit',true) then return false,'Approach the authorized destination storage' end
 local ok,e=inventory:ClaimTradeDelivery(row.id,company,row.item_id,tonumber(row.quantity))
 if not ok then return false,e end
 if kind=='delivery' then U('UPDATE frontier_trade_deliveries SET claimed_at=UTC_TIMESTAMP() WHERE id=? AND claimed_at IS NULL',{ref})
 else U('UPDATE frontier_trade_sales SET claimed_at=UTC_TIMESTAMP() WHERE id=? AND claimed_at IS NULL',{ref}) end
 return true,'Collected'
end
exports('BusinessAction',function(src,company,action,d)
 if not allowedCaller() or type(d)~='table' then return false,'Forbidden' end
 local who=core:GetPlayerCharacterId(src);if not who then return false,'No character' end
 local bank=exports.frontier_business:GetCompanyAccount(company,who,'trade')
 -- Shareholders may recover purchases during the liquidation window, but cannot open new orders.
 if action=='claimDelivery' or action=='claimSale' then
  if not id(d.id) then return false,'Invalid reference' end
  return claim(src,company,d.id,action=='claimDelivery' and 'delivery' or 'sale',true)
 end
 if not bank or not active(company) then return false,'No trade permission' end
 local ref,ok
 if action=='request' or action=='offer' then
  if not cfg.Markets[d.market] or not cfg.Products[d.item] or not integer(d.quantity,1,math.min(cfg.MaxQuantity,1000)) or not integer(d.price,1,math.min(cfg.MaxUnitMinor,10000)) then return false,'Invalid market, product, quantity or price' end
  local cap=d.cap or d.price
  if not integer(cap,d.price,math.min(cfg.MaxUnitMinor,10000)) then return false,'Invalid maximum price' end
  if action=='offer' and not farmSaleAllowed(company,d.item) then return false,'Agriculture license required' end
  local known,def=inventory:GetTradeItemDefinition(d.item);if not known or not def.transferable then return false,'Item not tradeable' end
  if not fixture(src,company,d.fixture,action=='offer' and 'retrieve' or 'deposit',action=='offer') then return false,'Invalid or inaccessible stock location' end
  ref=fresh();route(ref,company,d.fixture)
  if action=='request' then
   U([[INSERT INTO frontier_trade_requests(id,buyer_id,bank_id,market_id,item_id,quantity,price_minor,budget_minor,state,expires_at,retry_at,base_quote_minor,quote_minor,next_quote_at)
     VALUES(?,?,?,?,?,?,?,?,'funding',DATE_ADD(UTC_TIMESTAMP(),INTERVAL ? HOUR),UTC_TIMESTAMP(),?,?,DATE_ADD(UTC_TIMESTAMP(),INTERVAL ? HOUR))]],
     {ref,company,bank,d.market,d.item,d.quantity,cap,d.quantity*cap,cfg.LifetimeHours,cap,cap,math.max(1,math.min(12,math.floor(tonumber(d.hours) or 1)))})
  else
   U([[INSERT INTO frontier_trade_offers(id,seller_id,seller_bank,market_id,item_id,quantity,available,unit_minor,expires_at)
     VALUES(?,?,?,?,?,?,?,?,DATE_ADD(UTC_TIMESTAMP(),INTERVAL ? HOUR))]],{ref,company,bank,d.market,d.item,d.quantity,d.quantity,d.price,cfg.LifetimeHours})
  end
  return true,ref
 end
 if not id(d.id) then return false,'Invalid reference' end
 if action=='accept' then
  local r=S("SELECT buyer_id,item_id FROM frontier_trade_requests WHERE id=? AND state='open'",{d.id})
  if not r or not active(r.buyer_id) or not farmSaleAllowed(company,r.item_id) then return false,'Request unavailable or agriculture license required' end
  if not (exports.frontier_business:VerifyLicense('company',company,'commerce') or exports.frontier_business:VerifyLicense('company',company,'manufacturing') or exports.frontier_business:VerifyLicense('company',company,'mining') or (cfg.Agricultural[r.item_id] and exports.frontier_business:VerifyLicense('company',company,'agriculture'))) then return false,'Relevant producer or commerce licence required' end
  local bid=tonumber(d.quote)
  if not integer(bid,1,10000) then return false,'Invalid bid' end
  local out=Q('CALL frontier_auction_bid(?,?,?,?,?)',{d.id,company,bank,'company',bid})
  return out and out[1] and out[1][1] and out[1][1].code=='ok','Bid submitted; contract awarded at deadline'
 elseif action=='deliver' then
  if not integer(d.quantity,1,1000) or not fixture(src,company,d.fixture,'retrieve',true) then return false,'Invalid delivery or stock location' end
  local r=S([[SELECT r.id AS request_id,r.buyer_id,r.item_id FROM frontier_trade_contracts c JOIN frontier_trade_requests r ON r.id=c.request_id WHERE c.id=? AND c.seller_id=? AND c.state='active']],{d.id,company})
  if not r or not active(r.buyer_id) or not farmSaleAllowed(company,r.item_id) then return false,'Contract unavailable or agriculture license required' end
  if MarketTradeCommercial.isMarket(r.request_id) then return false,'NPC procurement requires physical company wagon delivery at the buyer depot' end
  if S('SELECT id FROM fb_companies WHERE id=?',{r.buyer_id}) then return false,'Company deliveries require a wagon at the buyer warehouse. Load your goods, travel there and use the wagon cargo menu.' end
  ref=fresh();route(ref,company,d.fixture);ok=contract('deliver',ref,d.id,company,d.quantity)
 elseif action=='buy' then
  if not integer(d.quantity,1,1000) or not fixture(src,company,d.fixture,'deposit',false) then return false,'Invalid purchase or destination' end
  local r=S("SELECT seller_id FROM frontier_trade_offers WHERE id=? AND state='open'",{d.id})
  if not r or not active(r.seller_id) then return false,'Offer unavailable' end
  ref=fresh();route(ref,company,d.fixture);ok=sale('buy',ref,d.id,company,bank,d.quantity)
 elseif action=='cancelContract' then ok=contract('cancel',d.id,nil,company);ref=d.id
 elseif action=='cancelRequest' then ok=U("UPDATE frontier_trade_requests SET state='refund',retry_at=UTC_TIMESTAMP(),attempts=0 WHERE id=? AND buyer_id=? AND state='open' AND active_contract IS NULL",{d.id,company})==1;ref=d.id
 elseif action=='cancelOffer' then ok=U("UPDATE frontier_trade_offers SET state='return',retry_at=UTC_TIMESTAMP() WHERE id=? AND seller_id=? AND state='open' AND active_sale IS NULL",{d.id,company})==1;ref=d.id
 else return false,'Unknown trade action' end
 return ok==true,ok and ref or 'Operation unavailable'
end)
exports('BusinessSnapshot',function(company)
 if not allowedCaller() then return end
 return {markets=cfg.Markets,products=cfg.Products,commercial=MarketTradeCommercial.stats(company),
 requests=Q([[SELECT id,market_id,item_id,quantity-settled_quantity AS remaining,price_minor AS price,state,buyer_id,active_contract,
 (SELECT DATE_FORMAT(a.close_at,'%Y-%m-%d %H:%i:%s') FROM frontier_market_auctions a WHERE a.request_id=frontier_trade_requests.id) AS bid_deadline,
 (SELECT a.stage FROM frontier_market_auctions a WHERE a.request_id=frontier_trade_requests.id) AS auction_stage,
 (SELECT MIN(b.price) FROM frontier_market_bids b WHERE b.request_id=frontier_trade_requests.id) AS best_bid,EXISTS(SELECT 1 FROM frontier_market_procurement p WHERE p.request_id=frontier_trade_requests.id) AS npc FROM frontier_trade_requests WHERE (state='open' AND expires_at>UTC_TIMESTAMP()) OR buyer_id=? ORDER BY expires_at DESC LIMIT 100]],{company}),
 offers=Q([[SELECT id,market_id,item_id,available,unit_minor AS price,state,seller_id,active_sale FROM frontier_trade_offers WHERE (state='open' AND expires_at>UTC_TIMESTAMP()) OR seller_id=? ORDER BY expires_at DESC LIMIT 100]],{company}),
 contracts=Q([[SELECT c.id,c.seller_id,r.buyer_id,c.state,c.active_delivery,DATE_FORMAT(c.due_at,'%Y-%m-%d %H:%i:%s') AS due_at,r.item_id,r.quantity-r.settled_quantity AS remaining,c.unit_minor AS price,IF((EXISTS(SELECT 1 FROM fb_companies b WHERE b.id=r.buyer_id) OR EXISTS(SELECT 1 FROM frontier_market_procurement p WHERE p.request_id=r.id)) AND EXISTS(SELECT 1 FROM fb_companies s WHERE s.id=c.seller_id),1,0) AS wagon_required FROM frontier_trade_contracts c JOIN frontier_trade_requests r ON r.id=c.request_id WHERE c.seller_id=? OR r.buyer_id=? ORDER BY c.due_at DESC LIMIT 60]],{company,company}),
 deliveries=Q([[SELECT d.id,d.quantity,d.state,d.claimed_at,r.item_id,r.buyer_id,c.seller_id FROM frontier_trade_deliveries d JOIN frontier_trade_contracts c ON c.id=d.contract_id JOIN frontier_trade_requests r ON r.id=c.request_id WHERE c.seller_id=? OR r.buyer_id=? ORDER BY d.retry_at DESC LIMIT 60]],{company,company}),
 sales=Q([[SELECT s.id,s.quantity,s.state,s.claimed_at,o.item_id,s.buyer_id,o.seller_id FROM frontier_trade_sales s JOIN frontier_trade_offers o ON o.id=s.offer_id WHERE s.buyer_id=? OR o.seller_id=? ORDER BY s.retry_at DESC LIMIT 60]],{company,company})}
end)
-- Closing a company never interrupts a stock/payment transition. Settle those first.
exports('DrainBusiness',function(company,expired)
 if not allowedCaller() then return false end
 for _,v in ipairs(Q([[SELECT c.id FROM frontier_trade_contracts c JOIN frontier_trade_requests r ON r.id=c.request_id WHERE c.state='active' AND c.active_delivery IS NULL AND (c.seller_id=? OR r.buyer_id=?) LIMIT 100]],{company,company})) do contract('cancel',v.id,nil,company) end
 U("UPDATE frontier_trade_requests SET state='refund',retry_at=UTC_TIMESTAMP(),attempts=0 WHERE buyer_id=? AND state='open' AND active_contract IS NULL",{company})
 U("UPDATE frontier_trade_offers SET state='return',retry_at=UTC_TIMESTAMP() WHERE seller_id=? AND state='open' AND active_sale IS NULL",{company})
 if expired then
  -- At the deadline the Inventory adapter confiscates these company-owned escrow goods instead of moving them to a player.
  for _,v in ipairs(Q([[SELECT d.id FROM frontier_trade_deliveries d JOIN frontier_trade_contracts c ON c.id=d.contract_id JOIN frontier_trade_requests r ON r.id=c.request_id WHERE r.buyer_id=? AND d.state='complete' AND d.claimed_at IS NULL LIMIT 100]],{company})) do claim(0,company,v.id,'delivery',false) end
  for _,v in ipairs(Q("SELECT id FROM frontier_trade_sales WHERE buyer_id=? AND state='complete' AND claimed_at IS NULL LIMIT 100",{company})) do claim(0,company,v.id,'sale',false) end
 end
 local dep=MySQL.scalar.await("SELECT COUNT(*) FROM frontier_market_commercial_contracts WHERE company=? AND state NOT IN ('done','failed')",{company});if tonumber(dep or 1)>0 then return false end
 local pending=MySQL.scalar.await([[SELECT
 (SELECT COUNT(*) FROM frontier_trade_requests WHERE buyer_id=? AND state IN ('funding','open','refund'))+
 (SELECT COUNT(*) FROM frontier_trade_offers WHERE seller_id=? AND state IN ('stock','open','return'))+
 (SELECT COUNT(*) FROM frontier_trade_contracts c JOIN frontier_trade_requests r ON r.id=c.request_id WHERE c.state='active' AND (c.seller_id=? OR r.buyer_id=?))+
 (SELECT COUNT(*) FROM frontier_trade_deliveries d JOIN frontier_trade_contracts c ON c.id=d.contract_id JOIN frontier_trade_requests r ON r.id=c.request_id WHERE r.buyer_id=? AND d.state='complete' AND d.claimed_at IS NULL)+
 (SELECT COUNT(*) FROM frontier_trade_sales s JOIN frontier_trade_offers o ON o.id=s.offer_id WHERE (s.buyer_id=? OR o.seller_id=?) AND s.state IN ('stock','payment','reverse'))+
 (SELECT COUNT(*) FROM frontier_trade_sales WHERE buyer_id=? AND state='complete' AND claimed_at IS NULL)]],{company,company,company,company,company,company,company,company})
 return tonumber(pending)==0
end)
exports('BusinessFixtureBusy',function(fid)
 if not allowedCaller() then return true end
 local n=MySQL.scalar.await([[SELECT
 (SELECT COUNT(*) FROM fb_trade_routes x JOIN frontier_trade_requests r ON r.id=x.reference_id WHERE x.fixture_id=? AND (r.state IN ('funding','open','refund') OR EXISTS(SELECT 1 FROM frontier_trade_deliveries d JOIN frontier_trade_contracts c ON c.id=d.contract_id WHERE c.request_id=r.id AND d.state='complete' AND d.claimed_at IS NULL)))+
 (SELECT COUNT(*) FROM fb_trade_routes x JOIN frontier_trade_offers o ON o.id=x.reference_id WHERE x.fixture_id=? AND o.state IN ('stock','open','return'))+
 (SELECT COUNT(*) FROM fb_trade_routes x JOIN frontier_trade_deliveries d ON d.id=x.reference_id WHERE x.fixture_id=? AND d.state IN ('stock','payment'))+
 (SELECT COUNT(*) FROM fb_trade_routes x JOIN frontier_trade_sales s ON s.id=x.reference_id WHERE x.fixture_id=? AND (s.state IN ('stock','payment','reverse') OR s.state='complete' AND s.claimed_at IS NULL))]],{fid,fid,fid,fid})
 return tonumber(n)~=0
end)

RegisterCommand('handelspferde',function(src)
 if src>0 and GetResourceState('frontier_farming')=='started' then exports.frontier_farming:OpenHorseMarket(src) end
end,false)

-- Logistics uses the existing trade contract and the existing delivery procedure.
-- Only company-to-company purchase contracts use this first physical route.
local function wagonOffers(src,company,ref)
 local who=core:GetPlayerCharacterId(src)
 if not who or not exports.frontier_business:HasCompanyPermission(company,who,'trade') or not active(company) then return {} end
 local sql=[[SELECT c.id,c.seller_id,r.buyer_id,r.item_id,r.quantity-r.settled_quantity AS remaining,c.unit_minor AS price,
  COALESCE(x.fixture_id,p.merchant) AS destination_id,COALESCE(b.name,m.name) AS buyer_name,
  IF(p.request_id IS NULL,0,1) AS npc
  FROM frontier_trade_contracts c JOIN frontier_trade_requests r ON r.id=c.request_id
  LEFT JOIN fb_companies b ON b.id=r.buyer_id AND b.status='active'
  LEFT JOIN fb_trade_routes x ON x.reference_id=r.id AND x.company_id=r.buyer_id
  LEFT JOIN frontier_market_procurement p ON p.request_id=r.id
  LEFT JOIN frontier_market_merchants m ON m.id=p.merchant
  WHERE (b.id IS NOT NULL AND x.fixture_id IS NOT NULL OR p.request_id IS NOT NULL) AND c.seller_id=? AND c.state='active' AND c.active_delivery IS NULL AND r.state='open'
  AND r.active_contract=c.id AND c.due_at>UTC_TIMESTAMP() AND r.expires_at>UTC_TIMESTAMP()
  AND r.quantity>r.settled_quantity]]
 local args={company}
 if ref then sql=sql..' AND c.id=?';args[2]=ref end
 return Q(sql..' ORDER BY c.due_at LIMIT 60',args)
end
exports('WagonContracts',function(src,company)
 if GetInvokingResource()~='frontier_logistics' or type(company)~='string' then return {} end
 return wagonOffers(src,company)
end)
exports('WagonDispatch',function(src,company,ref,quantity,wagon,destination)
 if GetInvokingResource()~='frontier_logistics' or not id(ref) or not integer(quantity,1,1000)
  or type(wagon)~='string' or #wagon~=32 or not wagon:match('^[a-f0-9]+$') then return false,'Invalid dispatch' end
 local row=wagonOffers(src,company,ref)[1]
 if not row or row.destination_id~=destination or quantity>tonumber(row.remaining) or not farmSaleAllowed(company,row.item_id) then return false,'Contract unavailable or agriculture license required' end
 if not S("SELECT id FROM fl_wagons WHERE id=? AND owner_type='company' AND owner_id=? AND state='world'",{wagon,company}) then return false,'Company wagon required' end
 local delivery=fresh()
 -- Persist the source BEFORE the original SQL procedure exposes a delivery to the worker.
 -- If an SQL response is ambiguous, keep the source mapping; never dispatch a second ID automatically.
 U('INSERT INTO ft_wagon_deliveries(delivery_id,wagon_id,seller_id,destination_id) VALUES(?,?,?,?)',{delivery,wagon,company,destination})
 local ok=contract('deliver',delivery,ref,company,quantity)
 if not ok then
  U('DELETE FROM ft_wagon_deliveries WHERE delivery_id=? AND NOT EXISTS (SELECT 1 FROM frontier_trade_deliveries WHERE id=?)',{delivery,delivery})
  return false,'Contract unavailable; refresh before retrying'
 end
 return true,delivery
end)

local function recurringValid(d)
 return cfg.Markets[d.market] and cfg.Products[d.item] and integer(tonumber(d.quantity),1,math.min(cfg.MaxQuantity,1000)) and integer(tonumber(d.price),1,math.min(cfg.MaxUnitMinor,10000))
end
exports('ValidateRecurring',function(src,company,d)
 if not allowedCaller() or not recurringValid(d) or not fixture(src,company,d.fixture,'deposit',false) then return false,'Invalid recurring order or destination' end
 local ok,def=inventory:GetTradeItemDefinition(d.item);return ok and def.transferable==true,'Item unavailable'
end)
exports('RunRecurring',function(id)
 if not allowedCaller() or type(id)~='string' then return false,'Forbidden' end
 local r=S("SELECT * FROM fb_recurring_orders WHERE id=? AND state='active' AND next_due<=UNIX_TIMESTAMP()",{id})
 if not r or not recurringValid(r) or not exports.frontier_business:RecurringFixture(r.company_id,r.fixture_id,r.author) then return false,'Invalid storage or authorization' end
 if r.last_request then
  local previous=S("SELECT id FROM frontier_trade_requests WHERE id=? AND state IN ('funding','open','refund')",{r.last_request})
  if previous then return false,'Previous request still active' end
 end
 local b=S("SELECT account_id FROM fb_companies WHERE id=? AND status='active'",{r.company_id});if not b then return false,'Company unavailable' end
 local price,quantity=tonumber(r.price),tonumber(r.quantity)
 local balance=S('SELECT balance_minor FROM frontier_economy_accounts WHERE id=?',{b.account_id})
 if not balance or tonumber(balance.balance_minor)<price*quantity then return false,'Insufficient company funds' end
 local ref=fresh();local now=os.time()
 local ok=MySQL.transaction.await({
  {query='INSERT INTO fb_trade_routes(reference_id,company_id,fixture_id,created) VALUES(?,?,?,?)',values={ref,r.company_id,r.fixture_id,now}},
  {query=[[INSERT INTO frontier_trade_requests(id,buyer_id,bank_id,market_id,item_id,quantity,price_minor,budget_minor,state,expires_at,retry_at,base_quote_minor,quote_minor,next_quote_at)
 VALUES(?,?,?,?,?,?,?,?,'funding',DATE_ADD(UTC_TIMESTAMP(),INTERVAL ? HOUR),UTC_TIMESTAMP(),?,?,DATE_ADD(UTC_TIMESTAMP(),INTERVAL 1 HOUR))]],values={ref,r.company_id,b.account_id,r.market,r.item,quantity,price,quantity*price,cfg.LifetimeHours,price,price}},
  {query="UPDATE fb_recurring_orders SET last_request=?,next_due=?,issue='' WHERE id=? AND state='active'",values={ref,now+tonumber(r.interval_seconds),id}}
 })
 return ok==true,ok and ref or 'Request transaction failed'
end)
