local Q,S,U=MySQL.query.await,MySQL.single.await,MySQL.update.await
local function caller()return GetInvokingResource()=='frontier_market' end
local claimErrors={}
exports('MarketClaimDiagnostics',function()
 if not caller() then return false,'forbidden' end
 return true,claimErrors
end)
exports('ClaimMarketDeliveries',function(merchant)
 if not caller() then return false,'forbidden' end
 local rows=Q([[SELECT d.id,d.quantity,r.item_id FROM frontier_trade_deliveries d
 JOIN frontier_trade_contracts c ON c.id=d.contract_id JOIN frontier_trade_requests r ON r.id=c.request_id
 JOIN frontier_market_procurement p ON p.request_id=r.id AND p.merchant=r.buyer_id
 WHERE r.buyer_id=? AND d.state='complete' AND d.claimed_at IS NULL AND NOT EXISTS(SELECT 1 FROM frontier_market_freight f WHERE f.delivery_id=d.id) ORDER BY d.id LIMIT 20]],{merchant})
 if not rows then return false,'database_error' end
 for _,r in ipairs(rows) do
  local ran,ok,e=pcall(function()return exports.frontier_inventory:ClaimTradeDelivery(r.id,merchant,r.item_id,tonumber(r.quantity)) end)
  if ran and ok then
   local changed=U('UPDATE frontier_trade_deliveries SET claimed_at=UTC_TIMESTAMP() WHERE id=? AND claimed_at IS NULL',{r.id})
   if changed~=nil then claimErrors[r.id]=nil else claimErrors[r.id]={stage='claim confirmation',reason='database_error',at=os.time()} end
  else
   local msg=tostring(ran and e or ok):sub(1,200)
   if not claimErrors[r.id] or claimErrors[r.id].reason~=msg then print('[frontier_trade/market] Claim '..r.id..': '..msg) end
   claimErrors[r.id]={stage='stock collection',reason=msg,at=os.time()}
  end
 end
 for id,e in pairs(claimErrors) do if os.time()-e.at>3600 then claimErrors[id]=nil end end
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

-- Employment is another entry point into funded market procurement.
exports('SubmitMarketJob',function(src,request,merchant,qty,quote)
 if GetInvokingResource()~='frontier_jobs' then return false,'forbidden' end
 if type(src)~='number' or type(request)~='string' or #request~=36 or not request:match('^[a-f0-9-]+$')
 or type(merchant)~='string' or #merchant>48 or type(qty)~='number' or qty%1~=0 or qty<1 or qty>10
 or type(quote)~='number' or quote%1~=0 or quote<1 or quote>10000 then return false,'invalid_request' end
 local who=exports.frontier_core:GetPlayerCharacterId(src)
 if not who then return false,'character_unavailable' end
 local r=S([[SELECT r.item_id FROM frontier_trade_requests r JOIN frontier_market_procurement p ON p.request_id=r.id
 WHERE r.id=? AND p.merchant=? AND r.state='open' AND r.active_contract IS NULL AND r.expires_at>UTC_TIMESTAMP()]],{request,merchant})
 if not r then return false,'order_unavailable' end
 if TradeConfig.Agricultural[r.item_id] and (GetResourceState('frontier_business')~='started' or not exports.frontier_business:VerifyLicense('character',who,'agriculture')) then return false,'Agriculture license required' end
 local ok,a=exports.frontier_economy:GetCharacterAccounts(src)
 if not ok or a.characterId~=who then return false,'bank_unavailable' end
 local contract,delivery=uuid(),uuid()
 if not contract or not delivery or exports.frontier_core:GetPlayerCharacterId(src)~=who then return false,'character_changed' end
 local out=Q('CALL frontier_market_job_dispatch(?,?,?,?,?,?,?,?)',{request,contract,delivery,who,a.bank.id,qty,quote,merchant})
 local code=out and out[1] and out[1][1] and out[1][1].code
 if code~='ok' then return false,code or 'dispatch_failed' end
 return true,delivery
end)
