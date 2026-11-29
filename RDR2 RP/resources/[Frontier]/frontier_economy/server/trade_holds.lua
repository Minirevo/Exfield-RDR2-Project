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
         JOIN frontier_market_procurement p ON p.request_id=r.id AND p.merchant=r.buyer_id
         WHERE s.delivery_id=? AND s.request_id=? AND s.contract_id=c.id AND d.state='payment'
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
