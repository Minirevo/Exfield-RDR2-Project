-- Dedicated retail escrow; callable only by Market, values from immutable order.
local function db(method,q,args)return Economy.Db(method,q,args) end
local function execute(id,phase)
 if type(id)~='string' or #id~=36 or not id:match('^[a-f0-9-]+$') then return false,'invalid_request' end
 if phase~='pay' and phase~='settle' and phase~='refund' then return false,'invalid_request' end
 local ok,o=db('single',[[SELECT r.*,p.owner_type AS payer_kind,p.owner_id AS payer_owner,p.account_type AS payer_account_type,
  m.owner_type AS merchant_kind,m.owner_id AS merchant_owner,m.account_type AS merchant_account_type
  FROM frontier_market_retail r JOIN frontier_economy_accounts p ON p.id=r.payer_account
  JOIN frontier_economy_accounts m ON m.id=r.merchant_account WHERE r.id=?]],{id})
 if not ok then return false,o end
 if not o or o.state~=phase or o.payer_kind~=o.payer_type or o.payer_owner~=o.payer_id or o.merchant_kind~='market_merchant'
  or o.merchant_owner~=o.merchant or o.merchant_account_type~='bank'
  or not ((o.payer_type=='character' and o.payer_account_type=='cash') or (o.payer_type=='market_population' and o.payer_account_type=='bank')) then return false,'forbidden' end
 local amount=tonumber(o.amount);if not Economy.PositiveInteger(amount,250000) then return false,'invalid_amount' end
 local ready,e=db('query','CALL frontier_economy_provision_market_retail_hold(?)',{id});if not ready then return false,e end
 local found,hold=db('scalar',[[SELECT id FROM frontier_economy_accounts WHERE owner_type='market_retail_hold' AND owner_id=? AND account_type='escrow' AND currency='USD']],{id})
 if not found or not hold then return false,'database_error' end
 local payer,merchant=tonumber(o.payer_account),tonumber(o.merchant_account);hold=tonumber(hold)
 local from,to=payer,hold
 if phase=='settle' then from,to=hold,merchant elseif phase=='refund' then from,to=hold,payer end
 if phase~='pay' then
  local checked,receipt=db('scalar',[[SELECT id FROM frontier_economy_operations WHERE actor='market:commerce' AND request_key=? AND completed=1]],{'market:retail:'..id..':pay'})
  if not checked then return false,receipt end
  if not receipt then return false,'missing_receipt' end
 end
 return Economy.Apply('market:commerce','transfer',from,to,amount,{key='market:retail:'..id..':'..phase,reason='Market retail '..phase,reference=id})
end
exports('MarketRetailPayment',function(id,phase)
 if GetInvokingResource()~='frontier_market' then return false,'forbidden' end
 return execute(id,phase)
end)
