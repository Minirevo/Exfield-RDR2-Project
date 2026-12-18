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

-- Dedicated commercial counter. Prices/quantity are immutable server intents.
exports('MarketExchangePayment',function(id,phase)
 if GetInvokingResource()~='frontier_market' or type(id)~='string' or #id~=36 or not id:match('^[a-f0-9-]+$') then return false,'forbidden' end
 local ok,o=db('single',[[SELECT o.*,a.owner_id AS account_owner,a.owner_type AS account_owner_type,a.account_type,a.currency
  FROM frontier_market_exchange_orders o JOIN frontier_economy_accounts a ON a.id=o.account_id WHERE o.id=?]],{id})
 if not ok then return false,o end
 if not o or o.state~=phase or o.account_owner~=o.owner_id or o.account_owner_type~=(o.owner_type=='company' and 'business' or 'character') or o.account_type~='bank' or o.currency~='USD' then return false,'forbidden' end
 local amount,account,n,unit=tonumber(o.amount),tonumber(o.account_id),tonumber(o.quantity),tonumber(o.unit_minor)
 if not Economy.PositiveInteger(n,500) or not Economy.PositiveInteger(unit,10000) or amount~=n*unit or not Economy.PositiveInteger(amount,250000) then return false,'invalid_amount' end
 local key='market:retail:'..id..':exchange-'
 if phase=='settle' then
  local checked,receipt=db('scalar',[[SELECT request_key FROM frontier_inventory_receipts WHERE request_key=? AND actor='resource:frontier_market' AND completed=1]],{'market:exchange:'..id..':goods'})
  if not checked or not receipt then return false,'missing_goods_receipt' end
  if o.direction=='export' and (o.merchant=='saint_denis_harbour' or ({regional_export_valentine=true,regional_export_blackwater=true,regional_export_strawberry=true,regional_export_rhodes=true,regional_export_annesburg=true,regional_export_vanhorn=true})[o.merchant]) then
   return Economy.Apply('market:commerce','credit',0,account,amount,{key=key..'export',reason=o.merchant=='saint_denis_harbour' and 'External commodity export' or 'Regional commodity purchase',reference=id})
  end
 end
 if o.direction~='buy' or (phase~='pay' and phase~='settle' and phase~='refund') then return false,'forbidden' end
 local made,why=db('query','CALL frontier_economy_provision_market_retail_hold(?)',{id});if not made then return false,why end
 local found,hold=db('scalar',[[SELECT id FROM frontier_economy_accounts WHERE owner_type='market_retail_hold' AND owner_id=? AND account_type='escrow' AND currency='USD']],{id})
 if not found or not hold then return false,'database_error' end
 hold=tonumber(hold)
 if phase=='pay' then return Economy.Apply('market:commerce','transfer',account,hold,amount,{key=key..'pay',reason='Wholesale purchase reserved',reference=id}) end
 local checked,receipt=db('scalar',[[SELECT id FROM frontier_economy_operations WHERE actor='market:commerce' AND request_key=? AND completed=1]],{key..'pay'})
 if not checked or not receipt then return false,'missing_payment' end
 if phase=='refund' then return Economy.Apply('market:commerce','transfer',hold,account,amount,{key=key..'refund',reason='Wholesale purchase refund',reference=id}) end
 if o.merchant=='saint_denis_harbour' then return Economy.Apply('market:commerce','debit',hold,0,amount,{key=key..'import',reason='External commodity import',reference=id}) end
 local got,merchant=db('scalar',[[SELECT id FROM frontier_economy_accounts WHERE owner_type='market_merchant' AND owner_id=? AND account_type='bank' AND currency='USD']],{o.merchant})
 if not got or not merchant then return false,'merchant_wallet_unavailable' end
 return Economy.Apply('market:commerce','transfer',hold,tonumber(merchant),amount,{key=key..'settle',reason='Domestic wholesale sale',reference=id})
end)

-- Population-funded specialty sales. No minting; immutable journal drives escrow.
exports('MarketSpecialtyPayment',function(id,phase)
 if GetInvokingResource()~='frontier_market' or type(id)~='string' or #id~=36 or not id:match('^[a-f0-9-]+$') then return false,'forbidden' end
 if phase~='pay' and phase~='settle' and phase~='refund' then return false,'invalid_request' end
 local ok,o=db('single',[[SELECT j.*,p.owner_id AS payer_owner,p.owner_type AS payer_type,p.account_type AS payer_kind,p.currency AS payer_currency,
  b.owner_id AS seller_owner,b.owner_type AS seller_type,b.account_type AS seller_kind,b.currency AS seller_currency
  FROM frontier_market_specialty j JOIN frontier_economy_accounts p ON p.id=j.buyer_bank
  JOIN frontier_economy_accounts b ON b.id=j.seller_bank WHERE j.id=?]],{id})
 if not ok then return false,o end
 if not o or o.state~=phase or phase=='pay' and o.profile=='hospitality:waiting' or o.payer_owner~=(o.category=='commodity' and o.region or 'specialty_'..o.region) or o.payer_type~='market_population' or o.payer_kind~='bank' or o.payer_currency~='USD'
  or o.seller_owner~=o.company or o.seller_type~='business' or o.seller_kind~='bank' or o.seller_currency~='USD' then return false,'forbidden' end
 local amount=tonumber(o.amount);if not Economy.PositiveInteger(amount,250000) then return false,'invalid_amount' end
 local prefix='market:retail:'..id..':specialty-'
 local checked,payment=db('single',[[SELECT id,kind FROM frontier_economy_operations WHERE actor='market:commerce' AND request_key=? AND completed=1]],{prefix..'pay'})
 if not checked then return false,payment end
 if phase~='pay' then
  if not payment then return false,'missing_payment' end
  local goods=tonumber(o.goods_taken)==1
  if o.category~='horse' then
   local read,found=db('scalar',[[SELECT request_key FROM frontier_inventory_receipts WHERE request_key=? AND actor='resource:frontier_market' AND completed=1]],{'market:specialty:'..id..':goods'})
   if not read then return false,found end
   goods=found~=nil
  end
  if phase=='settle' and not goods then return false,'missing_goods_receipt' end
  if phase=='refund' and goods then return false,'goods_already_taken' end
 end
 local made,e=db('query','CALL frontier_economy_provision_market_retail_hold(?)',{id});if not made then return false,e end
 local found,hold=db('scalar',[[SELECT id FROM frontier_economy_accounts WHERE owner_type='market_retail_hold' AND owner_id=? AND account_type='escrow' AND currency='USD']],{id})
 if not found or not hold then return false,'database_error' end
 local payer,seller=tonumber(o.buyer_bank),tonumber(o.seller_bank);hold=tonumber(hold)
 local from,to=payer,hold
 local kind='transfer'
 -- A real player/company sale is the only time V4 generates customer money.
 -- Legacy transfers replay with the exact original key and fingerprint.
 if phase=='pay' and (not payment or payment.kind=='credit') then kind='credit';from=0
 elseif phase=='settle' then from,to=hold,seller
 elseif phase=='refund' then from,to=hold,payer;if payment.kind=='credit' then kind='debit';to=0 end end
 return Economy.Apply('market:commerce',kind,from,to,amount,{key=prefix..phase,reason='NPC specialty purchase '..phase,reference=id})
end)
