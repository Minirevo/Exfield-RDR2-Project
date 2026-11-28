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
