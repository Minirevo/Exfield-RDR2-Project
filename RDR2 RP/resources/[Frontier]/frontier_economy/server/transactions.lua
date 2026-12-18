local applySql = 'CALL frontier_economy_apply_v1(?, ?, ?, ?, ?, ?, ?, ?, ?, ?)'

local function validText(value, maximum)
    return type(value) == 'string' and #value <= maximum and utf8.len(value) ~= nil
end

local function accountId(value, required)
    if value == 0 and not required then
        return true
    end
    return Economy.PositiveInteger(value, Economy.MaxId)
end

function Economy.Apply(actor, kind, debitId, creditId, amount, options)
    if not accountId(debitId, kind ~= 'credit') or not accountId(creditId, kind ~= 'debit') then
        return false, 'invalid_account'
    end
    if debitId == creditId then
        return false, 'same_account'
    end
    if not Economy.PositiveInteger(amount, Economy.MaxMinor) then
        return false, 'invalid_amount'
    end
    if type(options) ~= 'table' then
        return false, 'invalid_options'
    end

    local key = options.key
    if type(key) ~= 'string' or #key > 96 or not key:match('^[A-Za-z0-9_.:%-]+$') then
        return false, 'invalid_key'
    end

    local reason = options.reason
    local reference = options.reference == nil and '' or options.reference
    local metadata = options.metadataJson == nil and '{}' or options.metadataJson
    if not validText(reason, 255) or FrontierLib.Trim(reason) == '' then
        return false, 'invalid_reason'
    end
    if not validText(reference, 128) then
        return false, 'invalid_reference'
    end
    if not validText(metadata, 4096) then
        return false, 'invalid_metadata'
    end

    -- The medical treasury is not a business or a personal bank account.
    -- No generic transfer OUT is allowed even from the Medical resource.
    local medOk, medRows = Economy.Db('query', [[
        SELECT id, owner_type, owner_id, account_type FROM frontier_economy_accounts
        WHERE id IN (?, ?)
    ]], { debitId, creditId })
    if not medOk then return false, medRows end
    local marketAccount
    for _, row in ipairs(medRows or {}) do
        if row.owner_type == 'market_population' or row.owner_type == 'market_merchant' or row.owner_type == 'market_retail_hold' then
            marketAccount = row
            local grant=actor=='market:funding' and row.owner_type~='market_retail_hold' and kind=='credit' and debitId==0 and tonumber(row.id)==creditId and key:match('^market:')
            local commerce=actor=='market:commerce' and key:match('^market:retail:') and (kind=='transfer' or (row.owner_type=='market_retail_hold' and ((kind=='debit' and tonumber(row.id)==debitId and (key:match(':exchange%-import$') or key:match(':specialty%-refund$'))) or (kind=='credit' and debitId==0 and tonumber(row.id)==creditId and key:match(':specialty%-pay$')))))
            local procurement=actor=='trade:escrow' and row.owner_type=='market_merchant' and kind=='transfer'
            if not grant and not commerce and not procurement then return false,'forbidden' end
        end
    end
    if actor == 'market:funding' and not marketAccount then return false, 'forbidden' end

    -- Sheriff treasuries are not ordinary accounts. Only the journal adapter can move their funds.
    for _,row in ipairs(medRows or {}) do
        if row.owner_type=='sheriff_service' and actor~='sheriff:journal' then return false,'forbidden' end
    end
    local medDebit, medCredit, payer
    for _, row in ipairs(medRows or {}) do
        if tonumber(row.id) == debitId then payer = row end
        if row.owner_type == 'medical_service' then
            if tonumber(row.id) == debitId then medDebit = row else medCredit = row end
        end
    end
    if medDebit or medCredit then
        if actor ~= 'resource:frontier_medical' then return false, 'forbidden' end
        if medDebit and not (kind == 'debit' and creditId == 0 and key:match('^med%-supply:')) then return false, 'forbidden' end
        if medCredit and not ((kind == 'credit' and debitId == 0 and key:match('^med%-state:')) or
            (kind == 'transfer' and payer and payer.owner_type == 'character' and payer.account_type == 'bank' and key:match('^med%-bill:'))) then return false, 'forbidden' end
    end

    if actor ~= 'trade:escrow' and actor ~= 'market:commerce' then
        -- Company accounts are not generic resource wallets. Business and the verified Trade escrow adapter are the only writers.
        -- Reuse the authoritative account metadata already read above.
        for _,row in ipairs(medRows or {}) do
            if row.owner_type=='business' and actor~='resource:frontier_business' and actor~='transport:journal' and actor~='bank:journal' then return false,'forbidden' end
            if row.owner_type=='trade_hold' or row.owner_type=='trade_npc' then return false,'forbidden' end
        end
    end

    local ok, result = Economy.Db('query', applySql, {
        actor, key, kind, debitId, creditId, amount, reason, reference, metadata, 'USD',
    })
    if not ok then
        return false, result
    end
    local receipt = result and type(result[1]) == 'table' and result[1][1]
    if not receipt or type(receipt.code) ~= 'string' then
        FrontierLib.Log('ERROR', Economy.Resource, 'Missing economy operation receipt', { kind = kind })
        return false, 'database_error'
    end
    if receipt.code ~= 'ok' then
        FrontierLib.Log('DEBUG', Economy.Resource, 'Economy operation rejected', {
            actor = actor, kind = kind, code = receipt.code,
        })
        return false, receipt.code
    end
    if type(receipt.operation_id) ~= 'string' then
        FrontierLib.Log('ERROR', Economy.Resource, 'Invalid economy operation ID', { kind = kind })
        return false, 'database_error'
    end
    return true, {
        operationId = receipt.operation_id,
        replayed = tonumber(receipt.replayed) == 1,
    }
end

Economy.Export('CreditAccount', function(resource, id, amount, options)
    return Economy.Apply('resource:' .. resource, 'credit', 0, id, amount, options)
end)

Economy.Export('DebitAccount', function(resource, id, amount, options)
    return Economy.Apply('resource:' .. resource, 'debit', id, 0, amount, options)
end)

Economy.Export('TransferAccounts', function(resource, fromId, toId, amount, options)
    return Economy.Apply('resource:' .. resource, 'transfer', fromId, toId, amount, options)
end)

local function stillAuthorized(guard, sender, recipient)
    return not guard or guard(sender, recipient)
end

function Economy.MoveCharacterFunds(actor, playerSource, fromType, toType, amount, options, guard)
    local ok, accounts = Economy.GetCharacterAccounts(playerSource)
    if not ok then
        return false, accounts
    end
    if not stillAuthorized(guard, accounts.characterId) then
        return false, 'character_changed'
    end
    return Economy.Apply(actor, 'transfer', accounts[fromType].id, accounts[toType].id, amount, options)
end

Economy.Export('Deposit', function(resource, playerSource, amount, options)
    return Economy.MoveCharacterFunds('resource:' .. resource, playerSource, 'cash', 'bank', amount, options)
end)

Economy.Export('Withdraw', function(resource, playerSource, amount, options)
    return Economy.MoveCharacterFunds('resource:' .. resource, playerSource, 'bank', 'cash', amount, options)
end)

function Economy.TransferCharacters(actor, fromSource, toSource, amount, options, guard)
    local senderOk, sender = Economy.GetCharacterAccounts(fromSource)
    if not senderOk then
        return false, sender
    end
    local receiverOk, receiver = Economy.GetCharacterAccounts(toSource)
    if not receiverOk then
        return false, receiver
    end
    if not Economy.IsCurrentCharacter(fromSource, sender.characterId)
        or not Economy.IsCurrentCharacter(toSource, receiver.characterId)
        or not stillAuthorized(guard, sender.characterId, receiver.characterId) then
        return false, 'character_changed'
    end
    return Economy.Apply(actor, 'transfer', sender.bank.id, receiver.bank.id, amount, options)
end

Economy.Export('TransferCharacters', function(resource, fromSource, toSource, amount, options)
    return Economy.TransferCharacters('resource:' .. resource, fromSource, toSource, amount, options)
end)

local function history(accountId, limit)
    if not Economy.PositiveInteger(accountId, Economy.MaxId) then
        return false, 'invalid_account'
    end
    if limit == nil then
        limit = Economy.DefaultHistoryLimit
    end
    if not Economy.PositiveInteger(limit, Economy.MaxHistoryLimit) then
        return false, 'invalid_limit'
    end
    local ok, rows = Economy.Db('query', [[
        SELECT CAST(l.id AS CHAR) AS id, l.account_id, l.entry_type, l.amount_minor, l.currency,
               l.balance_before, l.balance_after, l.related_account_id,
               CAST(l.operation_id AS CHAR) AS operation_id,
               DATE_FORMAT(l.created_at, '%Y-%m-%dT%H:%i:%s.%fZ') AS created_at,
               o.kind, o.actor, o.request_key, o.reason, o.reference_text, o.metadata_json
        FROM frontier_economy_ledger l
        JOIN frontier_economy_operations o ON o.id = l.operation_id
        WHERE l.account_id = ?
        ORDER BY l.id DESC
        LIMIT ?
    ]], { accountId, limit })
    if not ok then
        return false, rows
    end
    for _, row in ipairs(rows) do
        row.account_id = tonumber(row.account_id)
        row.related_account_id = tonumber(row.related_account_id)
        row.amount_minor = tonumber(row.amount_minor)
        row.balance_before = tonumber(row.balance_before)
        row.balance_after = tonumber(row.balance_after)
    end
    return true, rows
end

Economy.Export('GetAccountTransactions', function(_, id, limit)
    return history(id, limit)
end)
function Economy.GetCharacterTransactions(playerSource, accountType, limit)
    if accountType ~= 'cash' and accountType ~= 'bank' then
        return false, 'invalid_account'
    end
    local ok, accounts = Economy.GetCharacterAccounts(playerSource)
    if not ok then
        return false, accounts
    end
    local read, result = history(accounts[accountType].id, limit)
    if not Economy.IsCurrentCharacter(playerSource, accounts.characterId) then
        return false, 'character_changed'
    end
    return read, result
end

Economy.Export('GetCharacterTransactions', function(_, playerSource, accountType, limit)
    return Economy.GetCharacterTransactions(playerSource, accountType, limit)
end)

-- Multi-shareholder payouts and terminal wage decisions share a single atomic ledger operation.
Economy.Export('TransferBusinessBatch',function(resource,job,from,payments,reserve,skip)
    if resource~='frontier_business' then return false,'forbidden' end
    if type(job)~='string' or #job~=32 or not job:match('^[a-f0-9]+$')
        or not Economy.PositiveInteger(from,Economy.MaxId) or type(payments)~='table'
        or type(reserve)~='number' or reserve%1~=0 or reserve<0 or reserve>Economy.MaxMinor
        or type(skip)~='boolean' then return false,'invalid_request' end
    local list,seen,total={},{},0
    for _,p in ipairs(payments) do
        if type(p)~='table' or not Economy.PositiveInteger(p.to,Economy.MaxId) or p.to==from or seen[p.to]
            or not Economy.PositiveInteger(p.amount,Economy.MaxMinor) or total>Economy.MaxMinor-p.amount then return false,'invalid_request' end
        seen[p.to]=true;total=total+p.amount;list[#list+1]={p.to,p.amount}
    end
    if #list<1 or #list>10000 then return false,'invalid_request' end
    table.sort(list,function(a,b) return a[1]<b[1] end)
    local ok,result=Economy.Db('query','CALL frontier_economy_business_batch_v1(?,?,?,?,?)',
        {'business:'..job..':batch',from,reserve,json.encode(list),skip and 1 or 0})
    if not ok then return false,result end
    local row=result and type(result[1])=='table' and result[1][1]
    if not row or type(row.code)~='string' then return false,'database_error' end
    if row.code~='ok' then return false,row.code end
    return true,{operationId=row.operation_id,replayed=tonumber(row.replayed)==1}
end)

-- Journal-bound transport money movement. No caller-supplied amount or account.
Economy.Export('TransportPayment',function(resource,id,stage)
 if resource~='frontier_logistics' or type(id)~='string' or #id~=32 or not id:match('^[a-f0-9]+$') then return false,'forbidden' end
 local function row(sql,args)
  local ok,rows=Economy.Db('query',sql,args);if not ok then return nil end;return rows and rows[1]
 end
 local function bank(id,typ,owner)
  local a=row('SELECT owner_type,owner_id,account_type FROM frontier_economy_accounts WHERE id=?',{id})
  return a and a.owner_type==(typ=='company' and 'business' or 'character') and a.owner_id==owner and a.account_type=='bank'
 end
 local from,to,amount,kind
 if stage=='job' then
  local j=row("SELECT * FROM fl_jobs WHERE id=? AND state IN ('purchase','transport_service','rent_extend')",{id});if not j then return false,'invalid_order' end
  local d=json.decode(j.payload)
  if not ({buy=true,rent=true,privateRent=true,publicRepair=true,transfer=true,rentExtend=true})[j.kind] or not bank(d.bank,d.ownerType,d.ownerId) then return false,'invalid_account' end
  from,to,amount,kind=tonumber(d.bank),0,tonumber(d.price),'debit'
 elseif stage=='sale' then
  local j=row("SELECT * FROM fl_transport_offers WHERE id=? AND state='payment' AND mode='sale'",{id});if not j then return false,'invalid_order' end
  if not bank(j.buyer_bank,j.buyer_type,j.buyer_id) or not bank(j.seller_bank,j.seller_type,j.seller_id) then return false,'invalid_account' end
  from,to,amount,kind=tonumber(j.buyer_bank),tonumber(j.seller_bank),tonumber(j.price),'transfer'
 elseif stage=='refund' or stage=='debt' or stage=='provider' then
  local j=row("SELECT * FROM fl_transport_rentals WHERE id=? AND state IN ('returning','debt')",{id});if not j then return false,'invalid_order' end
  if not bank(j.renter_bank,j.renter_type,j.renter_id) then return false,'invalid_account' end
  if stage=='refund' then from,to,amount,kind=0,tonumber(j.renter_bank),tonumber(j.refund),'credit'
  elseif stage=='debt' then from,to,amount,kind=tonumber(j.renter_bank),0,tonumber(j.debt),'debit'
  else
   local a=row("SELECT account_type,owner_type FROM frontier_economy_accounts WHERE id=?",{j.provider_bank})
   if not a or a.account_type~='bank' or (a.owner_type~='business' and a.owner_type~='character') then return false,'invalid_account' end
   from,to,amount,kind=0,tonumber(j.provider_bank),tonumber(j.provider_due),'credit'
  end
 else return false,'invalid_stage' end
 if amount==0 then return true end
 return Economy.Apply('transport:journal',kind,from,to,amount,{key='transport:'..id..':'..stage,reason='Transport '..stage,reference=id})
end)

-- Credit a private horse-hire provider only from the persisted return journal.
Economy.Export('HorseHireProvider',function(resource,id)
 if resource~='frontier_horses' or type(id)~='string' or #id~=36 or not id:match('^[a-f0-9%-]+$') then return false,'forbidden' end
 local ok,rows=Economy.Db('query',"SELECT * FROM frontier_horse_orders WHERE id=? AND kind='rentReturn' AND state='apply'",{id})
 local j=ok and rows and rows[1];if not j then return false,'invalid_order' end
 local d=json.decode(j.payload);local amount=tonumber(d.providerDue)
 if amount==0 then return true end
 local found,accounts=Economy.Db('query',"SELECT owner_type,owner_id,account_type FROM frontier_economy_accounts WHERE id=?",{d.provider})
 local a=found and accounts and accounts[1]
 if not a or a.account_type~='bank' or a.owner_type~=(d.providerType=='company' and 'business' or 'character') or a.owner_id~=d.providerId then return false,'invalid_account' end
 return Economy.Apply('transport:journal','credit',0,tonumber(d.provider),amount,{key='horse:'..id..':provider',reason='Private horse hire settlement',reference=id})
end)

-- Only a persisted, server-authorized sheriff journal can access a treasury.
Economy.Export('SheriffPayment',function(resource,id)
 if resource~='frontier_sheriff' or type(id)~='string' or #id>80 or not id:match('^[a-z0-9:%-]+$') then return false,'forbidden' end
 local ok,rows=Economy.Db('query',"SELECT * FROM fs_payments WHERE id=? AND state='pending'",{id})
 local j=ok and rows and rows[1];if not j then return false,'invalid_order' end
 local found,accounts=Economy.Db('query',"SELECT id,owner_type,owner_id,account_type FROM frontier_economy_accounts WHERE id IN (?,?)",{j.debit_id,j.credit_id})
 if not found then return false,accounts end
 local debit,credit=tonumber(j.debit_id),tonumber(j.credit_id);local a,b
 for _,row in ipairs(accounts or {})do if tonumber(row.id)==debit then a=row end;if tonumber(row.id)==credit then b=row end end
 local function treasury(x)return x and x.owner_type=='sheriff_service' and x.owner_id==j.department and x.account_type=='treasury' end
 local function personal(x,typ)return x and x.owner_type=='character' and x.owner_id==j.character_id and x.account_type==typ end
 local kind
 if j.kind=='fund' and debit==0 and treasury(b) then kind='credit'
 elseif j.kind=='salary' and debit==0 and personal(b,'cash') then kind='credit'
 elseif j.kind=='supply' and treasury(a) and credit==0 then kind='debit'
 elseif j.kind=='fine' and personal(a,'bank') and treasury(b) then kind='transfer'
 elseif j.kind=='bounty' and treasury(a) and personal(b,'bank') then kind='transfer'
 else return false,'invalid_account' end
 return Economy.Apply('sheriff:journal',kind,debit,credit,tonumber(j.amount),{key='law:'..id,reason='Sheriff '..j.kind,reference=id})
end)

-- Only durable bank orders may debit/credit customer or business accounts.
Economy.Export('BankPayment',function(resource,id)
 if resource~='frontier_bank' or type(id)~='string' or #id~=32 or not id:match('^[a-f0-9]+$') then return false,'forbidden' end
 local ok,j=Economy.Db('single',"SELECT * FROM fbank_payments WHERE id=? AND state='pending'",{id})
 if not ok or not j then return false,'invalid_order' end
 local a,b=tonumber(j.debit_id),tonumber(j.credit_id)
 local found,rows=Economy.Db('query',"SELECT id,owner_type,owner_id,account_type FROM frontier_economy_accounts WHERE id IN (?,?) AND currency='USD'",{a,b})
 if not found then return false,rows end
 local debit,credit
 for _,row in ipairs(rows)do if tonumber(row.id)==a then debit=row end;if tonumber(row.id)==b then credit=row end end
 local function own(x,typ)return x and x.owner_type=='character' and x.owner_id==j.actor and x.account_type==typ end
 local function bank(x)return x and x.account_type=='bank' and (x.owner_type=='character' or x.owner_type=='business') end
 local function borrower(x)return bank(x) and x.owner_type==j.owner_type and x.owner_id==j.owner_id end
 local kind
 if j.kind=='deposit' and own(debit,'cash') and borrower(credit) then kind='transfer'
 elseif j.kind=='withdraw' and borrower(debit) and own(credit,'cash') then kind='transfer'
 elseif j.kind=='transfer' and borrower(debit) and bank(credit) then kind='transfer'
 elseif j.kind=='loan' and a==0 and borrower(credit) then kind='credit'
 elseif j.kind=='repay' and borrower(debit) and b==0 then kind='debit'
 elseif j.kind=='rent' and own(debit,'bank') and b==0 then kind='debit'
 elseif j.kind=='salary' and a==0 and own(credit,'cash') then kind='credit'
 else return false,'invalid_account' end
 return Economy.Apply('bank:journal',kind,a,b,tonumber(j.amount),{key='fbank:'..id,reason=j.reason,reference=j.reference_id})
end)

-- Narrow VORP compatibility: appearance purchases may only debit the calling
-- player's own Frontier cash. No generic economy privileges are granted.
exports('AppearancePayment',function(src,minor,checkOnly)
 local caller=GetInvokingResource()
 if caller~='vorp_character' and caller~='vorp_barbershop' then return false,'forbidden' end
 if not Economy.PositiveInteger(minor,2000000) then return false,'invalid_amount' end
 local ok,a=Economy.GetCharacterAccounts(src);if not ok then return false,a end
 if checkOnly==true then return tonumber(a.cash.balance_minor)>=minor,'insufficient_funds' end
 local got,id=Economy.Db('scalar','SELECT UUID()')
 if not got or type(id)~='string' or not Economy.IsCurrentCharacter(src,a.characterId) then return false,'character_changed' end
 return Economy.Apply('resource:'..caller,'debit',a.cash.id,0,minor,{key='appearance:'..id,reason=caller=='vorp_barbershop' and 'Barber service' or 'Appearance purchase'})
end)

-- Narrow postage adapter: only the ledger resource, immutable saved fee,
-- sender's personal cash account, durable idempotency key.
exports('PostagePayment',function(id)
 if GetInvokingResource()~='frontier_character' or type(id)~='string' or #id~=36 then return false,'forbidden' end
 local ok,rows=Economy.Db('query',[[SELECT p.sender,p.fee,p.kind,a.id AS account FROM frontier_post p JOIN frontier_economy_accounts a ON a.owner_type='character' AND a.owner_id=p.sender AND a.account_type='cash' AND a.currency='USD' WHERE p.id=? AND p.state='pending']],{id})
 if not ok then return false,rows end
 local p=rows and rows[1];if not p then return false,'unavailable'end
 local amount=tonumber(p.fee)
 if (p.kind=='letter' and amount~=10)or(p.kind=='telegram' and amount~=35)or(p.kind~='letter' and p.kind~='telegram')then return false,'invalid_amount'end
 return Economy.Apply('post:journal','debit',tonumber(p.account),0,amount,{key='post:'..id,reason='Postage',reference=id})
end)

-- Narrow cash exchange against an immutable persisted social intent. 1 chip = 1 cent.
exports('SocialExchange',function(key)
 if GetInvokingResource()~='frontier_character' or type(key)~='string' or not key:match('^[a-fA-F0-9%-]+$') or #key~=36 then return false,'forbidden'end
 local ok,row=Economy.Db('scalar','SELECT payload FROM frontier_social_parts WHERE part_key=?',{'exchange:'..key})
 if not ok or not row then return false,'unavailable'end
 local parsed,data=pcall(json.decode,row);local p=parsed and data
 if not p or p.key~=key or type(p.owner)~='string' or not Economy.PositiveInteger(p.amount,10000) or (p.kind~='buy' and p.kind~='sell')then return false,'invalid_intent'end
 local found,a=Economy.Db('single',[[SELECT id FROM frontier_economy_accounts WHERE owner_type='character' AND owner_id=? AND account_type='cash' AND currency='USD']],{p.owner})
 if not found or not a then return false,'unavailable'end
 local id=tonumber(a.id)
 return Economy.Apply('social:exchange',p.kind=='buy' and 'debit' or 'credit',p.kind=='buy' and id or 0,p.kind=='sell' and id or 0,p.amount,{key='social:'..key,reason=p.kind=='buy' and 'Purchase saloon chips' or 'Redeem saloon chips',reference=p.owner})
end)

-- Narrow idempotent tutorial reward adapter; no general economy API access.
exports('QuestReward',function(src,expected,group,amount)
 if GetInvokingResource()~='frontier_character' or type(expected)~='string' or not expected:match('^[%w_%-]+$') or #expected>64 then return false,'forbidden' end
 local rewards={start=100,jobs=125,gather=125,craft=150,farm=150,commerce=150,transport=100,freight=175,business=150,property=150,social=75,public=50,hospitality=125}
 if type(group)~='string' or not rewards[group] or amount~=rewards[group] then return false,'invalid_reward' end
 local ok,a=Economy.GetCharacterAccounts(src)
 if not ok or a.characterId~=expected then return false,'character_changed' end
 return Economy.Apply('resource:frontier_character','credit',0,a.cash.id,amount,{key='quest:v1:'..expected..':'..group,reason='Frontier journal reward',reference=group})
end)
