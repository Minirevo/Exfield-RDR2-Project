local Q,S,U=MySQL.query.await,MySQL.single.await,MySQL.update.await
local function caller()return GetInvokingResource()=='frontier_market' end
exports('ClaimMarketDeliveries',function(merchant)
 if not caller() then return false,'forbidden' end
 local rows=Q([[SELECT d.id,d.quantity,r.item_id FROM frontier_trade_deliveries d
 JOIN frontier_trade_contracts c ON c.id=d.contract_id JOIN frontier_trade_requests r ON r.id=c.request_id
 JOIN frontier_market_procurement p ON p.request_id=r.id AND p.merchant=r.buyer_id
 WHERE r.buyer_id=? AND d.state='complete' AND d.claimed_at IS NULL ORDER BY d.id LIMIT 20]],{merchant})
 if not rows then return false,'database_error' end
 for _,r in ipairs(rows) do
  local ok,e=exports.frontier_inventory:ClaimTradeDelivery(r.id,merchant,r.item_id,tonumber(r.quantity))
  if not ok then return false,e end
  U('UPDATE frontier_trade_deliveries SET claimed_at=UTC_TIMESTAMP() WHERE id=? AND claimed_at IS NULL',{r.id})
 end
 return true
end)

local function uuid()return MySQL.scalar.await('SELECT LOWER(UUID())') end
exports('DispatchMarketSupply',function(request,supplier,kind,quantity,wait,cycle)
 if not caller() then return false,'forbidden' end
 if type(request)~='string' or #request~=36 or type(supplier)~='string' or #supplier>48
 or (kind~='local' and kind~='import') or type(quantity)~='number' or quantity%1~=0 or quantity<1 or quantity>100
 or type(wait)~='number' or wait%1~=0 or wait<1 or wait>1000000 or type(cycle)~='string' or #cycle>96 then return false,'invalid_request' end
 local contract,delivery=uuid(),uuid()
 if not contract or not delivery then return false,'database_error' end
 local r=Q('CALL frontier_market_dispatch(?,?,?,?,?,?,?,?)',{request,contract,delivery,supplier,kind,quantity,wait,cycle})
 local code=r and r[1] and r[1][1] and r[1][1].code
 -- Player accepted between selection and lock; harmless, do not retry immediately.
 if code=='ok' or code=='unavailable' then return true,code end
 return false,'dispatch_failed'
end)
exports('CloseMarketSupplyContracts',function()
 if not caller() then return false,'forbidden' end
 local rows=Q([[SELECT c.id,c.seller_id FROM frontier_market_supply s
 JOIN frontier_trade_contracts c ON c.id=s.contract_id JOIN frontier_trade_deliveries d ON d.id=s.delivery_id
 WHERE c.state='active' AND c.active_delivery IS NULL AND d.state IN ('complete','rejected') LIMIT 30]])
 if not rows then return false,'database_error' end
 for _,c in ipairs(rows) do
  local r=Q('CALL frontier_trade_contract_v1(?,?,?,?,?,?)',{'cancel',c.id,'',c.seller_id,0,0})
  if not r then return false,'database_error' end
 end
 return true
end)
