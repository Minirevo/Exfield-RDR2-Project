local core = exports.frontier_core

local messages = {
    account_not_found = 'Das Konto wurde nicht gefunden.',
    character_changed = 'Der Charakter hat während der Anfrage gewechselt.',
    character_unavailable = 'Der Charakter ist noch nicht geladen.',
    identity_migration_required = 'Die Migration der Wirtschaftskonten steht noch aus.',
    database_error = 'Die Wirtschaftsdatenbank ist momentan nicht verfügbar. Bei Wiederholung dieselbe Vorgangskennung verwenden.',
    idempotency_conflict = 'Diese Vorgangskennung wurde bereits für andere Daten verwendet.',
    invalid_amount = 'Der Betrag muss eine positive ganze Zahl in Cent sein.',
    invalid_key = 'Die Vorgangskennung muss aus 1 bis 96 Zeichen bestehen (A–Z, 0–9, Punkt, Unterstrich, Doppelpunkt, Bindestrich).',
    invalid_reason = 'Der Grund fehlt oder ist zu lang (maximal 255 Byte).',
    balance_limit = 'Das Guthaben würde die Kontogrenze überschreiten.',
}

local function reply(playerSource, message)
    if playerSource == 0 then
        print(('[Frontier Wirtschaft] %s'):format(message))
    else
        if GetResourceState('frontier_hud')=='started' then TriggerClientEvent('frontier_hud:serverNotice',playerSource,'Economy',tostring(message)) else TriggerClientEvent('chat:addMessage', playerSource, { args = { 'Frontier Wirtschaft', message } }) end
    end
end

local function reportError(playerSource, code)
    reply(playerSource, messages[code] or 'Der Vorgang konnte nicht abgeschlossen werden.')
end

local function formatMoney(minor)
    return ('%d,%02d $'):format(minor // 100, minor % 100)
end

local function parsePositive(text, maximum)
    if type(text) == 'string' and #text <= 16 and text:match('^[0-9]+$') then
        local value = tonumber(text)
        if Economy.PositiveInteger(value, maximum) then
            return value
        end
    end
end

RegisterCommand(EconomyConfig.BalanceCommand, function(playerSource, args)
    if playerSource == 0 or #args ~= 0 then
        reply(playerSource, ('Im Spiel ohne Parameter verwenden: /%s'):format(EconomyConfig.BalanceCommand))
        return
    end
    local ok, accounts = Economy.GetCharacterAccounts(playerSource)
    if not ok then
        reportError(playerSource, accounts)
        return
    end
    reply(playerSource, ('Bargeld: %s | Bank: %s'):format(
        formatMoney(accounts.cash.balance_minor), formatMoney(accounts.bank.balance_minor)
    ))
end, false)

RegisterCommand(EconomyConfig.AdminCreditCommand, function(playerSource, args)
    if playerSource ~= 0 and not core:HasPermission(playerSource, EconomyConfig.AdminPermission) then
        FrontierLib.Log('WARN', Economy.Resource, 'Unauthorized economy admin command', { source = playerSource })
        reply(playerSource, 'Dir fehlt die Berechtigung für diesen Befehl.')
        return
    end

    local target = parsePositive(args[1], 2147483647)
    local inputType = args[2]
    local amount = parsePositive(args[3], Economy.MaxMinor)
    if not target or (inputType ~= 'bar' and inputType ~= 'bank') or not amount or #args < 5 then
        reply(playerSource, ('Verwendung: /%s <Spieler-ID> <bar|bank> <Cent> <Vorgangskennung> <Grund>'):format(
            EconomyConfig.AdminCreditCommand
        ))
        return
    end

    local adminLicense = playerSource ~= 0 and GetPlayerIdentifierByType(playerSource, 'license')
    local ok, accounts = Economy.GetCharacterAccounts(target)
    if playerSource ~= 0 and (not adminLicense
        or GetPlayerIdentifierByType(playerSource, 'license') ~= adminLicense
        or not core:HasPermission(playerSource, EconomyConfig.AdminPermission)) then
        return
    end
    if not ok then
        reportError(playerSource, accounts)
        return
    end

    local account = accounts[inputType == 'bar' and 'cash' or 'bank']
    local applied, result = Economy.Apply('admin:command', 'credit', 0, account.id, amount, {
        key = args[4],
        reason = table.concat(args, ' ', 5),
        metadataJson = json.encode({ admin = adminLicense or 'server_console' }),
    })
    FrontierLib.Log(applied and 'INFO' or 'WARN', Economy.Resource, 'Economy admin credit attempted', {
        source = playerSource, accountId = account.id, amountMinor = amount,
        operationId = applied and result.operationId or nil,
        replayed = applied and result.replayed or nil,
        error = not applied and result or nil,
    })
    if playerSource ~= 0 and GetPlayerIdentifierByType(playerSource, 'license') ~= adminLicense then
        return
    end
    if not applied then
        reportError(playerSource, result)
        return
    end
    reply(playerSource, ('Gutschrift %s. Vorgang: %s.'):format(
        result.replayed and 'war bereits verbucht' or 'wurde verbucht', result.operationId
    ))
end, false)

-- Narrow self-only admin tool; no generic resource trust grant.
local function testingAllowed(src)
 return GetInvokingResource()=='frontier_admin' and type(src)=='number' and src>0 and IsPlayerAceAllowed(src,'frontier.admin.testing')
end
exports('AdminSelfBalances',function(src)
 if not testingAllowed(src) then return false,'forbidden' end
 local ok,a=Economy.GetCharacterAccounts(src)
 if not ok then return false,a end
 if not IsPlayerAceAllowed(src,'frontier.admin.testing') then return false,'forbidden' end
 return true,{cash=a.cash.balance_minor,bank=a.bank.balance_minor}
end)
exports('AdminSelfMoney',function(src,kind,account,amount)
 if not testingAllowed(src) or (kind~='credit' and kind~='debit') or (account~='cash' and account~='bank')
 or not Economy.PositiveInteger(amount,10000000) then return false,'invalid_request' end
 local license=GetPlayerIdentifierByType(src,'license')
 if not license then return false,'identity_unavailable' end
 local ok,a=Economy.GetCharacterAccounts(src);if not ok then return false,a end
 local got,key=Economy.Db('scalar','SELECT LOWER(UUID())')
 if not got or not key then return false,'database_error' end
 if not IsPlayerAceAllowed(src,'frontier.admin.testing') or not Economy.IsCurrentCharacter(src,a.characterId)
 or GetPlayerIdentifierByType(src,'license')~=license then return false,'character_changed' end
 local id=a[account].id
 local applied,result=Economy.Apply('admin:testing',kind,kind=='debit' and id or 0,kind=='credit' and id or 0,amount,{
  key='admin:test:'..key,reason='Admin self-test '..kind,reference=a.characterId,metadataJson=json.encode({admin=license,account=account})})
 FrontierLib.Log(applied and 'INFO' or 'WARN',Economy.Resource,'Admin self-test money',{source=src,character=a.characterId,amountMinor=amount,kind=kind,account=account,operationId=applied and result.operationId or nil,issue=not applied and result or nil})
 return applied,result
end)

exports('AdminPlayerMoney',function(src,target,expected,kind,account,amount)
 if not testingAllowed(src) or (kind~='credit' and kind~='debit') or (account~='cash' and account~='bank') or not Economy.PositiveInteger(amount,10000000)then return false,'invalid_request' end
 local license=GetPlayerIdentifierByType(src,'license')
 local ok,a=Economy.GetCharacterAccounts(target)
 if not license or not ok or a.characterId~=expected then return false,'character_changed' end
 local got,key=Economy.Db('scalar','SELECT LOWER(UUID())')
 if not got or not key or not IsPlayerAceAllowed(src,'frontier.admin.testing') or GetPlayerIdentifierByType(src,'license')~=license or not Economy.IsCurrentCharacter(target,expected)then return false,'character_changed' end
 local id=a[account].id
 return Economy.Apply('admin:testing',kind,kind=='debit' and id or 0,kind=='credit' and id or 0,amount,{key='admin:target:'..key,reason='Staff character adjustment',reference=expected,metadataJson=json.encode({admin=license,account=account})})
end)
