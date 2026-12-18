local function validReference(value)
    return type(value) == 'string' and #value == 36 and value:match('^[a-f0-9-]+$') ~= nil
end

local function marketBuyer(reference,character,bankId,amount,refund)
 local ok,row=Economy.Db('single',[[SELECT r.budget_minor,r.spent_minor,r.state FROM frontier_market_procurement p
 JOIN frontier_trade_requests r ON r.id=p.request_id JOIN frontier_economy_accounts a ON a.id=r.bank_id
 WHERE r.id=? AND p.merchant=? AND r.buyer_id=? AND a.id=? AND a.owner_type='market_merchant' AND a.owner_id=?]],{reference,character,character,bankId,character})
 if not ok then return false,row end
 if not row then return false,'forbidden' end
 local expected=tonumber(row.budget_minor)-(refund and tonumber(row.spent_minor) or 0)
 if expected~=amount or row.state~=(refund and 'refund' or 'funding') then return false,'forbidden' end
 return true
end
local function holdAccount(reference)
    return Economy.Db('scalar', [[
        SELECT id FROM frontier_economy_accounts
        WHERE owner_type = 'trade_hold' AND owner_id = ? AND account_type = 'escrow' AND currency = 'USD'
    ]], { reference })
end

local function tradeExport(name, handler)
    Economy.Export(name, function(resource, ...)
        if resource ~= 'frontier_trade' and not ((resource=='frontier_logistics' or resource=='frontier_jobs') and (name=='FundTradeHold' or name=='ReleaseTradeHold' or name=='PayTradeDelivery')) then return false, 'forbidden' end
        return handler(...)
    end)
end

local function tradePayment(owner, account, amount, apply, reference)
    local ok, result = apply()
    if ok or result ~= 'insufficient_funds' or owner:sub(1,4) ~= 'npc_' then return ok, result end
    local verified, npc = Economy.Db('scalar', [[
        SELECT id FROM frontier_economy_accounts
        WHERE id=? AND owner_type='trade_npc' AND owner_id=? AND account_type='bank'
    ]], {account,owner})
    if not verified then return false,npc end
    if tonumber(npc) ~= account then return false,'forbidden' end
    if amount > 10000000 then return false,'invalid_amount' end
    local funded, issue = Economy.Apply('trade:escrow','credit',0,account,amount,
        { key=reference..':npc-topup', reason='NPC-Marktkasse aufgefüllt' })
    if not funded then return false,issue end
    return apply()
end

tradeExport('ProvisionTradeNpc', function(owner)
    if type(owner) ~= 'string' or #owner > 48 or not owner:match('^npc_[a-z0-9_]+$') then
        return false,'invalid_request'
    end
    local ok, issue = Economy.Db('query','CALL frontier_economy_provision_trade_npc(?)',{owner})
    if not ok then return false,issue end
    local loaded,id = Economy.Db('scalar',[[
        SELECT id FROM frontier_economy_accounts
        WHERE owner_type='trade_npc' AND owner_id=? AND account_type='bank' AND currency='USD'
    ]],{owner})
    if not loaded or not id then return false,'database_error' end
    return true,tonumber(id)
end)

tradeExport('FundTradeHold', function(reference, character, bankId, amount)
    if not validReference(reference) or type(character) ~= 'string'
        or not Economy.PositiveInteger(bankId, Economy.MaxId)
        or not Economy.PositiveInteger(amount, Economy.MaxMinor) then return false, 'invalid_request' end
    local checked, bank = Economy.Db('scalar', [[
        SELECT id FROM frontier_economy_accounts
        WHERE id = ? AND owner_type IN ('character','trade_npc','business') AND owner_id = ?
          AND account_type = 'bank' AND currency = 'USD'
    ]], { bankId, character })
    if not checked then return false, bank end
    if tonumber(bank) ~= bankId then local valid,why=marketBuyer(reference,character,bankId,amount,false);if not valid then return false,why end end

    local created, issue = Economy.Db('query', 'CALL frontier_economy_provision_trade_hold(?)', { reference })
    if not created then return false, issue end
    local loaded, hold = holdAccount(reference)
    if not loaded then return false, hold end
    return tradePayment(character,bankId,amount,function()
        return Economy.Apply('trade:escrow','transfer',bankId,tonumber(hold),amount,
            { key=reference..':fund', reason='Handelsbudget reserviert' })
    end,reference)
end)

tradeExport('ReleaseTradeHold', function(reference, character, bankId, amount)
    if not validReference(reference) or type(character) ~= 'string'
        or not Economy.PositiveInteger(bankId, Economy.MaxId)
        or not Economy.PositiveInteger(amount, Economy.MaxMinor) then return false, 'invalid_request' end
    local ok, bank = Economy.Db('scalar', [[
        SELECT id FROM frontier_economy_accounts WHERE id = ? AND owner_type IN ('character','trade_npc','business')
          AND owner_id = ? AND account_type = 'bank' AND currency = 'USD'
    ]], { bankId, character })
    if not ok then return false, bank end
    if tonumber(bank) ~= bankId then local valid,why=marketBuyer(reference,character,bankId,amount,true);if not valid then return false,why end end
    -- Require the original funding entry from the same buyer and for the same amount.
    local verified, match = Economy.Db('scalar', [[
        SELECT l.account_id FROM frontier_economy_operations o
        JOIN frontier_economy_ledger l ON l.operation_id = o.id
        WHERE o.actor = 'trade:escrow' AND o.request_key = ? AND o.completed = TRUE
          AND l.entry_type = 'debit' AND l.account_id = ? AND l.amount_minor = ?
    ]], { reference .. ':fund', bankId, amount })
    if not verified then return false, match end
    if tonumber(match) ~= bankId then return false, 'forbidden' end
    local loaded, hold = holdAccount(reference)
    if not loaded then return false, hold end
    return Economy.Apply('trade:escrow', 'transfer', tonumber(hold), bankId, amount,
        { key = reference .. ':release', reason = 'Handelsbudget freigegeben' })
end)

local function settle(reference, operation, character, bankId, amount, refund, cash)
    if not validReference(reference) or not validReference(operation) or type(character) ~= 'string'
        or not Economy.PositiveInteger(bankId, Economy.MaxId)
        or not Economy.PositiveInteger(amount, Economy.MaxMinor) then return false, 'invalid_request' end
    local accountQuery = cash and [[
        SELECT id FROM frontier_economy_accounts WHERE id=? AND owner_type='character'
          AND owner_id=? AND account_type='cash' AND currency='USD'
    ]] or [[
        SELECT id FROM frontier_economy_accounts WHERE id = ? AND owner_type IN ('character','trade_npc','business')
          AND owner_id = ? AND account_type = 'bank' AND currency = 'USD'
    ]]
    if cash and refund then return false,'forbidden' end
    local ok, bank = Economy.Db('scalar',accountQuery,{bankId,character})
    if not ok then return false, bank end
    if tonumber(bank) ~= bankId then
        if not refund or cash then return false,'forbidden' end
        local valid,why=marketBuyer(reference,character,bankId,amount,true);if not valid then return false,why end
    end
    if refund then
        local verified, original = Economy.Db('scalar', [[
            SELECT l.account_id FROM frontier_economy_operations o
            JOIN frontier_economy_ledger l ON l.operation_id = o.id
            WHERE o.actor = 'trade:escrow' AND o.request_key = ? AND o.completed = TRUE
              AND l.entry_type = 'debit' AND l.account_id = ?
        ]], { reference .. ':fund', bankId })
        if not verified then return false, original end
        if tonumber(original) ~= bankId then return false, 'forbidden' end
    end
    local loaded, hold = holdAccount(reference)
    if not loaded then return false, hold end
    return Economy.Apply('trade:escrow', 'transfer', tonumber(hold), bankId, amount, {
        key = operation .. (refund and ':remainder' or ':delivery'),
        reason = refund and 'Restbudget freigegeben' or 'Handelslieferung bezahlt',
    })
end

tradeExport('PayTradeDelivery', function(reference, operation, character, bankId, amount)
    -- Market sellers only: bind to the actual funded request, locked delivery and
    -- frozen price. Import payments leave the economy instead of minting cash.
    if type(character)=='string' and character:match('^[a-z]+_[a-z0-9_]+$') and not character:match('^f_') and not character:match('^npc_') then
        if not validReference(reference) or not validReference(operation) or not Economy.PositiveInteger(bankId,Economy.MaxId)
            or not Economy.PositiveInteger(amount,Economy.MaxMinor) then return false,'invalid_request' end
        local known,row=Economy.Db('single',[[SELECT s.source_kind,s.supplier,s.quantity,s.unit_minor,r.bank_id AS buyer_bank,c.seller_bank
         FROM frontier_market_supply s JOIN frontier_trade_deliveries d ON d.id=s.delivery_id
         JOIN frontier_trade_contracts c ON c.id=d.contract_id JOIN frontier_trade_requests r ON r.id=c.request_id
         LEFT JOIN frontier_market_procurement p ON p.request_id=r.id AND p.merchant=r.buyer_id
         LEFT JOIN frontier_market_bulk_transit bt ON bt.delivery_id=s.delivery_id
         WHERE (p.request_id IS NOT NULL OR bt.delivery_id IS NOT NULL) AND s.delivery_id=? AND s.request_id=? AND s.contract_id=c.id AND d.state='payment'
         AND c.active_delivery=d.id AND r.active_contract=c.id AND r.state='open' AND s.supplier=c.seller_id
         AND s.quantity=d.quantity AND s.unit_minor=c.unit_minor]],{operation,reference})
        if not known then return false,row end
        if not row or row.supplier~=character or tonumber(row.seller_bank)~=bankId
            or tonumber(row.quantity)*tonumber(row.unit_minor)~=amount then return false,'forbidden' end
        local loaded,hold=holdAccount(reference);if not loaded or not hold then return false,'database_error' end
        if row.source_kind=='import' and (character=='market_external' or character=='saint_denis_harbour') and bankId==tonumber(row.buyer_bank) then
            return Economy.Apply('trade:escrow','debit',tonumber(hold),0,amount,{key=operation..':delivery',reason='Market external import cost',reference=reference})
        end
        if row.source_kind~='local' then return false,'forbidden' end
        local ok,bank=Economy.Db('scalar',[[SELECT id FROM frontier_economy_accounts
         WHERE id=? AND owner_type='market_merchant' AND owner_id=? AND account_type='bank' AND currency='USD']],{bankId,character})
        if not ok then return false,bank end
        if tonumber(bank)~=bankId then return false,'forbidden' end
        return Economy.Apply('trade:escrow','transfer',tonumber(hold),bankId,amount,{key=operation..':delivery',reason='Market NPC production delivery',reference=reference})
    end
    return settle(reference, operation, character, bankId, amount, false)
end)
-- Market employment cash is allowed only for a verified, reserved job delivery.
-- Keep the original delivery receipt key, and honor prior bank credits on retry.
Economy.Export('PayMarketJobCash',function(resource,reference,operation,character,bankId,amount)
    if resource~='frontier_trade' then return false,'forbidden' end
    if not validReference(reference) or not validReference(operation) or type(character)~='string'
        or not Economy.PositiveInteger(bankId,Economy.MaxId) or not Economy.PositiveInteger(amount,Economy.MaxMinor) then
        return false,'invalid_request'
    end
    local ok,row=Economy.Db('single',[[SELECT j.worker,j.quantity,j.unit_minor,c.seller_bank
        FROM frontier_market_job_deliveries j JOIN frontier_trade_deliveries d ON d.id=j.delivery_id
        JOIN frontier_trade_contracts c ON c.id=j.contract_id AND c.id=d.contract_id
        JOIN frontier_trade_requests r ON r.id=j.request_id AND r.id=c.request_id
        JOIN frontier_market_procurement p ON p.request_id=r.id AND p.merchant=r.buyer_id
        JOIN frontier_economy_accounts a ON a.id=c.seller_bank AND a.owner_type='character'
          AND a.owner_id=j.worker AND a.account_type='bank' AND a.currency='USD'
        WHERE j.delivery_id=? AND j.request_id=? AND j.worker=c.seller_id AND j.merchant=r.buyer_id
          AND j.item_id=r.item_id AND j.quantity=d.quantity AND j.unit_minor=c.unit_minor
          AND d.state='payment' AND c.state='active' AND c.active_delivery=d.id
          AND r.state='open' AND r.active_contract=c.id]],{operation,reference})
    if not ok then return false,row end
    if not row or row.worker~=character or tonumber(row.seller_bank)~=bankId
        or tonumber(row.quantity)*tonumber(row.unit_minor)~=amount then return false,'forbidden' end
    local loaded,hold=holdAccount(reference)
    if not loaded then return false,hold end
    if not hold then return false,'escrow_unavailable' end
    local key=operation..':delivery'
    local read,prior=Economy.Db('single',[[SELECT CAST(o.id AS CHAR) AS operation_id,
        a.owner_type,a.owner_id,a.account_type,a.currency,l.account_id,l.amount_minor,
        debit.account_id AS debit_id,debit.amount_minor AS debit_amount
        FROM frontier_economy_operations o
        LEFT JOIN frontier_economy_ledger l ON l.operation_id=o.id AND l.entry_type='credit'
        LEFT JOIN frontier_economy_accounts a ON a.id=l.account_id
        LEFT JOIN frontier_economy_ledger debit ON debit.operation_id=o.id AND debit.entry_type='debit'
        WHERE o.actor='trade:escrow' AND o.request_key=? AND o.completed=1]],{key})
    if not read then return false,prior end
    if prior then
        if prior.owner_type~='character' or prior.owner_id~=character or prior.currency~='USD'
            or (prior.account_type~='cash' and prior.account_type~='bank')
            or (prior.account_type=='bank' and tonumber(prior.account_id)~=bankId)
            or tonumber(prior.amount_minor)~=amount or tonumber(prior.debit_id)~=tonumber(hold)
            or tonumber(prior.debit_amount)~=amount then return false,'payment_receipt_mismatch' end
        return true,{operationId=prior.operation_id,replayed=true,paidTo=prior.account_type}
    end
    local found,cashId=Economy.Db('scalar',[[SELECT id FROM frontier_economy_accounts
        WHERE owner_type='character' AND owner_id=? AND account_type='cash' AND currency='USD']],{character})
    if not found then return false,cashId end
    if not cashId then return false,'cash_account_unavailable' end
    local paid,receipt=settle(reference,operation,character,tonumber(cashId),amount,false,true)
    if not paid then return false,receipt end
    receipt.paidTo='cash'
    return true,receipt
end)

-- Jobs alone can settle their reserved task pay to a character's pocket cash.
-- Same receipt key as the previous bank delivery; Trade and Logistics remain bank-only.
Economy.Export('PayJobCash',function(resource,reference,character,cashId,amount)
    if resource~='frontier_jobs' then return false,'forbidden' end
    return settle(reference,reference,character,cashId,amount,false,true)
end)

tradeExport('RefundTradeRemainder', function(reference, character, bankId, amount)
    return settle(reference, reference, character, bankId, amount, true)
end)

tradeExport('PayTradeSale', function(reference, buyer, debit, seller, credit, amount)
    if not validReference(reference) or type(buyer) ~= 'string' or type(seller) ~= 'string'
        or buyer == seller or not Economy.PositiveInteger(debit, Economy.MaxId)
        or not Economy.PositiveInteger(credit, Economy.MaxId)
        or not Economy.PositiveInteger(amount, Economy.MaxMinor) then return false, 'invalid_request' end
    local ok, count = Economy.Db('scalar', [[
        SELECT COUNT(*) FROM frontier_economy_accounts
        WHERE owner_type IN ('character','trade_npc','business') AND account_type='bank' AND currency='USD'
          AND ((id=? AND owner_id=?) OR (id=? AND owner_id=?))
    ]], { debit, buyer, credit, seller })
    if not ok then return false, count end
    if tonumber(count) ~= 2 then return false, 'forbidden' end
    return tradePayment(buyer,debit,amount,function()
        return Economy.Apply('trade:escrow','transfer',debit,credit,amount,
            { key=reference..':sale', reason='Marktverkauf bezahlt' })
    end,reference)
end)

-- Commercial security escrow, only Trade's durable settlement worker.
exports('SettleCommercialDeposit',function(id)
 if GetInvokingResource()~='frontier_trade' or not validReference(id) then return false,'forbidden' end
 local ok,j=Economy.Db('single',[[SELECT j.*,c.state AS contract_state,r.bank_id AS actual_buyer,
  a.owner_type AS seller_type,a.owner_id AS seller_owner,b.owner_type AS buyer_type,b.owner_id AS buyer_owner,r.buyer_id
  FROM frontier_market_commercial_contracts j JOIN frontier_trade_contracts c ON c.id=j.id AND c.seller_id=j.company AND c.seller_bank=j.seller_bank
  JOIN frontier_trade_requests r ON r.id=j.request_id AND r.id=c.request_id
  JOIN frontier_economy_accounts a ON a.id=j.seller_bank JOIN frontier_economy_accounts b ON b.id=j.buyer_bank
  WHERE j.id=? AND j.state='settle' AND c.state IN ('closed','cancelled','expired') AND a.account_type='bank' AND b.account_type='bank' AND a.currency='USD' AND b.currency='USD']],{id})
 if not ok then return false,j end
 if not j or j.seller_type~='business' or j.seller_owner~=j.company or (j.buyer_type~='market_merchant' and j.buyer_type~='business' and j.buyer_type~='character') or j.buyer_owner~=j.buyer_id or tonumber(j.buyer_bank)~=tonumber(j.actual_buyer) then return false,'forbidden' end
 local amount,returned,qty,n=tonumber(j.deposit),tonumber(j.returned),tonumber(j.quantity),tonumber(j.delivered)
 if not Economy.PositiveInteger(amount,Economy.MaxMinor) or not Economy.PositiveInteger(qty,1000) or not n or n<0 or n>qty or returned~=math.floor(amount*n/qty) then return false,'invalid_amount' end
 local counted,actual=Economy.Db('scalar',"SELECT COALESCE(SUM(quantity),0) FROM frontier_trade_deliveries WHERE contract_id=? AND state='complete'",{id})
 if not counted or tonumber(actual)~=n then return false,'delivery_mismatch' end
 local found,hold=holdAccount(id);if not found or not hold then return false,'escrow_unavailable' end;hold=tonumber(hold)
 local checked,funded=Economy.Db('scalar',[[SELECT o.id FROM frontier_economy_operations o
 JOIN frontier_economy_ledger d ON d.operation_id=o.id AND d.entry_type='debit' AND d.account_id=? AND d.amount_minor=?
 JOIN frontier_economy_ledger c ON c.operation_id=o.id AND c.entry_type='credit' AND c.account_id=? AND c.amount_minor=?
 WHERE o.actor='trade:escrow' AND o.request_key=? AND o.completed=1]],{j.seller_bank,amount,hold,amount,id..':fund'})
 if not checked or not funded then return false,'missing_funding' end
 if returned>0 then
  local paid,e=Economy.Apply('trade:escrow','transfer',hold,tonumber(j.seller_bank),returned,{key=id..':deposit-return',reason='Commercial deposit returned',reference=id})
  if not paid then return false,e end
 end
 if amount-returned>0 then
  local paid,e=Economy.Apply('trade:escrow','transfer',hold,tonumber(j.buyer_bank),amount-returned,{key=id..':deposit-forfeit',reason='Commercial deposit compensation',reference=id})
  if not paid then return false,e end
 end
 return true
end)
exports('MarketFreightPayment',function(id,phase)
 if GetInvokingResource()~='frontier_logistics' or not validReference(id) then return false,'forbidden' end
 local ok,c=Economy.Db('single',[[SELECT f.*,m.delivery_id,r.buyer_id,r.bank_id,a.owner_type AS payer_kind,a.owner_id AS payer_owner
 FROM fl_contracts f JOIN frontier_market_freight m ON m.id=f.id
 JOIN frontier_trade_deliveries d ON d.id=m.delivery_id AND d.state='complete'
 JOIN frontier_trade_contracts t ON t.id=d.contract_id JOIN frontier_trade_requests r ON r.id=t.request_id
 JOIN frontier_market_procurement p ON p.request_id=r.id
 JOIN frontier_economy_accounts a ON a.id=f.customer_bank AND a.account_type='bank' AND a.currency='USD'
 WHERE f.id=? AND f.customer_type='market']],{id})
 if not ok then return false,c end
 if not c or c.payer_kind~='market_merchant' or c.payer_owner~=c.buyer_id or c.customer_id~=c.buyer_id or tonumber(c.customer_bank)~=tonumber(c.bank_id) then return false,'forbidden' end
 local n,bank=tonumber(c.reward),tonumber(c.customer_bank)
 if not Economy.PositiveInteger(n,2500) then return false,'invalid_amount' end
 if phase=='fund' then
  if c.state~='fund' then return false,'forbidden' end
  local made,e=Economy.Db('query','CALL frontier_economy_provision_trade_hold(?)',{id});if not made then return false,e end
 end
 local got,hold=holdAccount(id);if not got or not hold then return false,'escrow_unavailable' end;hold=tonumber(hold)
 if phase=='fund' then return Economy.Apply('trade:escrow','transfer',bank,hold,n,{key=id..':fund',reason='NPC freight reward reserved',reference=id}) end
 local checked,receipt=Economy.Db('scalar',[[SELECT o.id FROM frontier_economy_operations o JOIN frontier_economy_ledger d ON d.operation_id=o.id
 WHERE o.actor='trade:escrow' AND o.request_key=? AND o.completed=1 AND d.account_id=? AND d.entry_type='debit' AND d.amount_minor=?]],{id..':fund',bank,n})
 if not checked or not receipt then return false,'missing_funding' end
 if phase=='refund' and (c.state=='refund' or c.state=='market_refund') then
  return Economy.Apply('trade:escrow','transfer',hold,bank,n,{key=id..':freight-refund',reason='NPC freight fee refunded',reference=id})
 end
 if phase~='pay' or c.state~='pay' then return false,'forbidden' end
 local verified,goods=Economy.Db('scalar',[[SELECT request_key FROM frontier_inventory_receipts WHERE request_key=? AND actor='resource:frontier_logistics' AND completed=1]],{'market:freight:'..id..':deliver'})
 if not verified or not goods then return false,'missing_goods_receipt' end
 local found,carrier
 if c.carrier_type=='employment' then
  found,carrier=Economy.Db('scalar',[[SELECT a.id FROM frontier_economy_accounts a
   JOIN frontier_employment_shifts s ON s.bank_id=a.id JOIN fl_employment_leases l ON l.shift_id=s.id AND l.worker=s.worker AND l.employer=s.employer
   WHERE s.id=? AND s.worker=? AND l.wagon_id=? AND a.id=? AND a.owner_type='market_merchant' AND a.owner_id=s.employer AND a.account_type='bank' AND a.currency='USD']],{c.carrier_id,c.carrier_actor,c.wagon_id,c.carrier_bank})
 else
  found,carrier=Economy.Db('scalar',[[SELECT id FROM frontier_economy_accounts WHERE id=? AND owner_id=? AND owner_type=? AND account_type='bank' AND currency='USD']],{c.carrier_bank,c.carrier_id,c.carrier_type=='company' and 'business' or 'character'})
 end
 if not found or not carrier then return false,'carrier_unavailable' end
 return Economy.Apply('trade:escrow','transfer',hold,tonumber(carrier),n,{key=id..':freight-pay',reason='NPC freight delivery paid',reference=id})
end)

-- Employment escrow: frozen amounts and destinations, no client values.
Economy.Export('EmploymentPayment',function(resource,id,phase)
 if resource~='frontier_jobs' or not validReference(id) or not ({funding=true,paying=true,refunding=true})[phase] then return false,'forbidden' end
 local ok,s=Economy.Db('single',[[SELECT s.* FROM frontier_employment_shifts s
 JOIN frontier_economy_accounts a ON a.id=s.bank_id AND a.owner_type='market_merchant' AND a.owner_id=CASE WHEN LEFT(s.employer,4)='ind_' THEN SUBSTRING(s.employer,5) ELSE s.employer END AND a.account_type='bank' AND a.currency='USD'
 JOIN frontier_economy_accounts c ON c.id=s.cash_id AND c.owner_type='character' AND c.owner_id=s.worker AND c.account_type='cash' AND c.currency='USD'
 WHERE s.id=? AND s.state=?]],{id,phase})
 if not ok then return false,s end
 if not s then return false,'forbidden' end
 local budget,payout=tonumber(s.budget),tonumber(s.payout)
 if not Economy.PositiveInteger(budget,10000) or payout<0 or payout>budget then return false,'invalid_amount' end
 local bank,cash=tonumber(s.bank_id),tonumber(s.cash_id)
 if phase=='funding' then
  local made,why=Economy.Db('query','CALL frontier_economy_provision_trade_hold(?)',{id});if not made then return false,why end
 else
  local got,receipt=Economy.Db('scalar',[[SELECT l.account_id FROM frontier_economy_operations o JOIN frontier_economy_ledger l ON l.operation_id=o.id
   WHERE o.actor='trade:escrow' AND o.request_key=? AND o.completed=1 AND l.entry_type='debit' AND l.account_id=? AND l.amount_minor=?]],{id..':employment-fund',bank,budget})
  if not got or tonumber(receipt)~=bank then return false,'missing_funding' end
 end
 local loaded,hold=holdAccount(id);if not loaded or not hold then return false,'database_error' end
 hold=tonumber(hold)
 local amount,from,to,key=budget,bank,hold,'fund'
 if phase=='paying' then amount,from,to,key=payout,hold,cash,'pay'
 elseif phase=='refunding' then amount,from,to,key=budget-payout,hold,bank,'refund' end
 if amount==0 then return true,{} end
 local options={key=id..':employment-'..key,reason='Employment '..key,reference=id}
 local paid,receipt=Economy.Apply('trade:escrow','transfer',from,to,amount,options)
 if phase~='funding' or paid or receipt~='insufficient_funds' then return paid,receipt end
 -- Only a validated funding-stage NPC shift can replenish its employer.
 -- The fixed shift key makes retries safe; actual worker payouts still use escrow.
 local funded,why=Economy.Apply('market:funding','credit',0,bank,budget,{key='market:employment:'..id,reason='NPC employment operating reserve',reference=id})
 if not funded then return false,why end
 return Economy.Apply('trade:escrow','transfer',from,to,amount,options)
end)
