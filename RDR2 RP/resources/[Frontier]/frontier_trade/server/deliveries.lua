local core = exports.frontier_core
local economy = exports.frontier_economy
local inventory = exports.frontier_inventory
local pending = {}
local marketErrors,marketWorker={}, {lastRun=0,issue=nil}

local function db(method, sql, args, idle)
    local fn=idle and FrontierState and FrontierState.scan or MySQL[method].await
    local ok, result = pcall(fn, sql, args, idle)
    if not ok then
        FrontierLib.Log('ERROR', GetCurrentResourceName(), 'Trade delivery database call failed', { method = method, error = tostring(result):sub(1,500) })
        marketWorker.issue=tostring(result):sub(1,300)
        return nil
    end
    return result
end

local function uuid(value)
    return type(value) == 'string' and #value == 36 and value:match('^[a-f0-9-]+$')
end

local function procedure(action, id, parent, actor, value, quote)
    local out = db('query', 'CALL frontier_trade_contract_v1(?, ?, ?, ?, ?, ?)',
        { action, id, parent or '', actor or '', value or 0, quote or 0 })
    return out and out[1] and out[1][1] and out[1][1].code == 'ok'
end

local function say(source, message)
    if GetResourceState('frontier_hud')=='started' then TriggerClientEvent('frontier_hud:serverNotice',source,'Trade',tostring(message)) else TriggerClientEvent('chat:addMessage', source, { args = { 'Frontier Handel', message } }) end
end

local function command(name, callback)
    RegisterCommand(name, function(source, args)
        if source == 0 or pending[source] then return end
        local character = core:GetPlayerCharacterId(source)
        if not character then return end
        pending[source] = true
        local ok, message = pcall(callback, source, character, args)
        pending[source] = nil
        if core:GetPlayerCharacterId(source) == character then
            say(source, ok and message or 'Der Handelsdienst ist momentan nicht erreichbar.')
        end
    end, false)
end


local function farmSaleAllowed(typ,id,item)
 if not TradeConfig.Agricultural[item] then return true end
 return GetResourceState('frontier_business')=='started' and (exports.frontier_business:VerifyLicense(typ,id,'agriculture') or exports.frontier_business:VerifyLicense(typ,id,'commerce'))
end

command('handelannehmen', function(source, character, args)
    if not uuid(args[1]) then return 'Verwendung: /handelannehmen <Gesuch-ID>' end
    local ok, accounts = economy:GetCharacterAccounts(source)
    if not ok or accounts.characterId ~= character then return 'Das Bankkonto ist nicht verfügbar.' end
    local id = db('scalar', 'SELECT UUID()')
    if not uuid(id) or core:GetPlayerCharacterId(source) ~= character then return 'Annahme konnte nicht bestätigt werden.' end
    local quote = args[2] and (tonumber(args[2]) or -1) or 0
    if quote < 0 or quote > 10000 or quote ~= math.floor(quote) then return 'Ungültiger Preis.' end
    local item=db('scalar','SELECT item_id FROM frontier_trade_requests WHERE id=?',{args[1]})
    if not item or not farmSaleAllowed('character',character,item) then return 'Agriculture license required or request unavailable.' end
    if quote<1 then return 'Enter your bid in cents per unit.' end
    local out=db('query','CALL frontier_auction_bid(?,?,?,?,?)',{args[1],character,accounts.bank.id,'character',quote})
    return out and out[1] and out[1][1] and out[1][1].code=='ok' and 'Bid recorded. The lowest valid bid wins at the deadline.' or 'Bid unavailable or above maximum price.'
end)

command('handelliefern', function(source, character, args)
    local count = tonumber(args[2])
    if not uuid(args[1]) or not count or count < 1 or count > 1000 or count ~= math.floor(count) then
        return 'Verwendung: /handelliefern <Vertrags-ID> <Menge>'
    end
    local id = db('scalar', 'SELECT UUID()')
    if not uuid(id) or core:GetPlayerCharacterId(source) ~= character then return 'Lieferung konnte nicht bestätigt werden.' end
    local item=db('scalar','SELECT r.item_id FROM frontier_trade_contracts c JOIN frontier_trade_requests r ON r.id=c.request_id WHERE c.id=?',{args[1]})
    local depot=db('scalar',[[SELECT p.merchant FROM frontier_market_procurement p JOIN frontier_trade_contracts c ON c.request_id=p.request_id WHERE c.id=?]],{args[1]})
    if depot and (GetResourceState('frontier_market')~='started' or not exports.frontier_market:AtMarketDepot(source,depot)) then return 'Bring the goods to the buyer depot first.' end
    if not item or not farmSaleAllowed('character',character,item) then return 'Agriculture license required or contract unavailable.' end
    if procedure('deliver', id, args[1], character, count) then
        return 'Lieferung vorgemerkt. Liefer-ID: ' .. id
    end
    return 'Lieferung nicht bestätigt. Prüfe den Vertrag. Vorgangs-ID: ' .. id
end)

command('handelsvertragsstorno', function(source, character, args)
    if not uuid(args[1]) then return 'Verwendung: /handelsvertragsstorno <Vertrags-ID>' end
    if procedure('cancel', args[1], nil, character) then return 'Vertrag storniert.' end
    return 'Vertrag nicht verfügbar oder eine Lieferung ist in Abwicklung.'
end)

command('handelsvertraege', function(source, character)
    local rows = db('query', [[
        SELECT c.id,c.state,c.due_at,r.item_id,r.quantity,r.settled_quantity
        FROM frontier_trade_contracts c JOIN frontier_trade_requests r ON r.id=c.request_id
        WHERE c.seller_id=? OR r.buyer_id=? ORDER BY c.due_at DESC LIMIT 20
    ]], { character, character })
    if not rows then return 'Verträge konnten nicht geladen werden.' end
    if core:GetPlayerCharacterId(source) ~= character then return 'Dein Charakter hat gewechselt.' end
    local labels = { active = 'Aktiv', expired = 'Abgelaufen', cancelled = 'Storniert', closed = 'Abgeschlossen' }
    for _, row in ipairs(rows) do
        say(source, ('%s | %s | %s von %s geliefert | Frist: %s UTC'):format(
            row.id, labels[row.state], row.settled_quantity, row.quantity, row.due_at))
    end
    return #rows == 0 and 'Keine Verträge gefunden.' or 'Verträge geladen.'
end)

command('handelslieferungen', function(source, character)
    local rows = db('query', [[
        SELECT d.id,d.state,d.quantity,r.item_id,c.seller_id
        FROM frontier_trade_deliveries d JOIN frontier_trade_contracts c ON c.id=d.contract_id
        JOIN frontier_trade_requests r ON r.id=c.request_id
        WHERE c.seller_id=? OR r.buyer_id=? ORDER BY d.retry_at DESC,d.id LIMIT 20
    ]], { character, character })
    if not rows then return 'Lieferungen konnten nicht geladen werden.' end
    if core:GetPlayerCharacterId(source) ~= character then return 'Dein Charakter hat gewechselt.' end
    local labels = { stock = 'Warenprüfung', payment = 'Zahlung ausstehend',
        complete = 'Abgerechnet', rejected = 'Abgelehnt' }
    for _, row in ipairs(rows) do
        say(source, ('%s | %s × %s | %s'):format(row.id, row.quantity,
            TradeConfig.Products[row.item_id] or row.item_id, labels[row.state]))
    end
    return #rows == 0 and 'Keine Lieferungen gefunden.' or 'Lieferungen geladen.'
end)

command('handelsabholung', function(source, character, args)
    if not uuid(args[1]) then return 'Verwendung: /handelsabholung <Liefer-ID>' end
    local row = db('single', [[
        SELECT d.id,d.quantity,r.item_id,d.claimed_at
        FROM frontier_trade_deliveries d JOIN frontier_trade_contracts c ON c.id=d.contract_id
        JOIN frontier_trade_requests r ON r.id=c.request_id
        WHERE d.id=? AND r.buyer_id=? AND d.state='complete'
    ]], { args[1], character })
    if not row or core:GetPlayerCharacterId(source) ~= character then return 'Diese Lieferung ist nicht verfügbar.' end
    if row.claimed_at then return 'Diese Lieferung wurde bereits abgeholt.' end
    local ok = inventory:ClaimTradeDelivery(row.id, character, row.item_id, tonumber(row.quantity))
    if not ok then return 'Abholung nicht bestätigt. Prüfe freie Plätze und Gewicht und wiederhole denselben Auftrag.' end
    db('update', 'UPDATE frontier_trade_deliveries SET claimed_at=UTC_TIMESTAMP() WHERE id=? AND claimed_at IS NULL', { row.id })
    return 'Lieferung erhalten.'
end)

local reject = { insufficient_stock = true, not_found = true, weight = true, slots = true, invalid_item = true }
local function diagnostic(row,stage,reason)
    if not row.market_supply and not row.market_job then return end
    local message=tostring(reason or 'unknown_error'):sub(1,200)
    local old=marketErrors[row.id]
    if not old or old.stage~=stage or old.reason~=message then
        print(('[frontier_trade/market] %s %s: %s'):format(row.id,stage,message))
    end
    marketErrors[row.id]={stage=stage,reason=message,at=os.time()}
end
local function step(row)
    if row.state == 'stock' then
        local ok, reason
        if row.company_supply then ok,reason=inventory:MoveTradeSaleStock(row.id,row.company_supply,row.item_id,tonumber(row.quantity),false)
        elseif row.market_supply then ok,reason=inventory:ReserveMarketSupply(row.id)
        else ok,reason=inventory:ReserveTradeDelivery(row.id, row.seller_id, row.item_id, tonumber(row.quantity)) end
        if ok then
            local changed=db('update', "UPDATE frontier_trade_deliveries SET state='payment',retry_at=UTC_TIMESTAMP() WHERE id=? AND state='stock'", { row.id })
            if changed==1 then marketErrors[row.id]=nil;return true end
            return false,'stock confirmation','state update failed'
        end
        if reject[reason] then
            if procedure('reject', row.id) then
                diagnostic(row,'rejected',reason)
                return true
            end
            return false,'stock rejection',reason
        end
        return false,'stock reservation',reason
    end
    local ok,reason
    local amount=tonumber(row.quantity)*tonumber(row.price_minor)
    if row.market_job then
        ok,reason=economy:PayMarketJobCash(row.request_id,row.id,row.seller_id,tonumber(row.seller_bank),amount)
    else
        ok,reason=economy:PayTradeDelivery(row.request_id,row.id,row.seller_id,tonumber(row.seller_bank),amount)
    end
    if not ok then return false,'payment',reason end
    if not procedure('complete', row.id) then return false,'contract completion','procedure failed or unavailable' end
    marketErrors[row.id]=nil
    if row.market_job then
        -- Notify only after the actual transfer and contract completion.
        -- Durable ledger history is authoritative even if the worker is offline.
        pcall(function()
            for _,player in pairs(core:GetPlayers()) do
                if player.frontierCharacterId==row.seller_id and core:GetPlayerCharacterId(player.source)==row.seller_id then
                    local destination=reason.paidTo=='bank' and 'bank' or 'cash'
                    TriggerClientEvent('frontier_jobs:notice',player.source,('Market delivery paid: $%.2f in %s for %d x %s.'):format(amount/100,destination,tonumber(row.quantity),row.item_id))
                    break
                end
            end
        end)
    end
    return true
end

local function run()
    local arrivals=db('query',[[SELECT d.id,r.buyer_id,r.item_id,d.quantity FROM frontier_market_bulk_transit t JOIN frontier_trade_deliveries d ON d.id=t.delivery_id JOIN frontier_trade_contracts c ON c.id=d.contract_id JOIN frontier_trade_requests r ON r.id=c.request_id JOIN frontier_market_procurement p ON p.request_id=r.id WHERE d.state='complete' AND d.claimed_at IS NULL AND d.retry_at<=UTC_TIMESTAMP() ORDER BY d.retry_at,d.id LIMIT 8]],nil,60)
    for _,r in ipairs(arrivals or {}) do
        local ok=inventory:ClaimTradeDelivery(r.id,r.buyer_id,r.item_id,tonumber(r.quantity))
        if ok then db('update','UPDATE frontier_trade_deliveries SET claimed_at=UTC_TIMESTAMP() WHERE id=? AND claimed_at IS NULL',{r.id})
        else db('update','UPDATE frontier_trade_deliveries SET retry_at=DATE_ADD(UTC_TIMESTAMP(),INTERVAL 30 SECOND) WHERE id=?',{r.id}) end
    end
    -- Release the remaining wholesale order after a small employment delivery.
    -- The same Trade cancellation procedure protects in-flight goods/payment.
    local finishedJobs=db('query',[[SELECT c.id,c.seller_id FROM frontier_market_job_deliveries j
     JOIN frontier_trade_deliveries d ON d.id=j.delivery_id JOIN frontier_trade_contracts c ON c.id=j.contract_id
     WHERE d.state IN ('complete','rejected') AND c.state='active' AND c.active_delivery IS NULL LIMIT 30]],nil,300)
    if finishedJobs then for _,j in ipairs(finishedJobs) do procedure('cancel',j.id,nil,j.seller_id) end end
    local expired = db('query', [[
        SELECT id FROM frontier_trade_contracts WHERE state='active' AND due_at<=UTC_TIMESTAMP()
          AND active_delivery IS NULL ORDER BY due_at,id LIMIT 20
    ]],nil,120)
    if expired then for _, row in ipairs(expired) do procedure('expire', row.id) end end
    -- Detect NPC routing by its persisted dispatch row, not by a name heuristic.
    local rows = db('query', [[
        SELECT d.id,d.state,d.quantity,c.seller_id,c.seller_bank,r.id AS request_id,r.item_id,c.unit_minor AS price_minor,s.delivery_id AS market_supply,j.delivery_id AS market_job,cs.offer_id AS company_supply
        FROM frontier_trade_deliveries d JOIN frontier_trade_contracts c ON c.id=d.contract_id
        JOIN frontier_trade_requests r ON r.id=c.request_id
        LEFT JOIN frontier_market_supply s ON s.delivery_id=d.id
        LEFT JOIN frontier_market_job_deliveries j ON j.delivery_id=d.id
        LEFT JOIN frontier_market_company_supply cs ON cs.delivery_id=d.id
        WHERE d.state IN ('stock','payment') AND d.retry_at<=UTC_TIMESTAMP()
        ORDER BY d.retry_at,d.id LIMIT 8
    ]],nil,60)
    if not rows then return end
    marketWorker.lastRun=os.time();marketWorker.issue=nil
    for _, row in ipairs(rows) do
        local ran,ok,stage,reason=pcall(step,row)
        if not ran or not ok then
            if not ran then reason=ok;stage='worker exception' end
            diagnostic(row,stage,reason)
            if not row.market_supply and not row.market_job then FrontierLib.Log('WARN',GetCurrentResourceName(),'Delivery will be retried',{id=row.id,stage=stage,issue=tostring(reason)}) end
            db('update', [[UPDATE frontier_trade_deliveries SET retry_at=DATE_ADD(UTC_TIMESTAMP(), INTERVAL ? SECOND)
             WHERE id=? AND state=?]], {(row.market_supply or row.market_job or row.company_supply) and 15 or 30,row.id,row.state})
        end
    end
    for id,e in pairs(marketErrors) do if os.time()-e.at>3600 then marketErrors[id]=nil end end
end

exports('MarketDeliveryDiagnostics',function()
    if GetInvokingResource()~='frontier_market' then return false,'forbidden' end
    return true,{lastRun=marketWorker.lastRun,issue=marketWorker.issue,deliveries=marketErrors}
end)

exports('MarketJobDiagnostics',function(worker)
    if GetInvokingResource()~='frontier_jobs' or type(worker)~='string' then return false,'forbidden' end
    local rows=db('query',[[SELECT j.delivery_id FROM frontier_market_job_deliveries j
        JOIN frontier_trade_deliveries d ON d.id=j.delivery_id
        WHERE j.worker=? AND d.state IN ('stock','payment','rejected')
        ORDER BY j.created_at DESC LIMIT 50]],{worker})
    if not rows then return false,'database_error' end
    local result={}
    for _,r in ipairs(rows) do if marketErrors[r.delivery_id] then result[r.delivery_id]=marketErrors[r.delivery_id] end end
    return true,result
end)

MySQL.ready(function()
    while true do
        local ok,reason=pcall(run)
        if not ok then
            marketWorker.issue=tostring(reason):sub(1,300)
            print('[frontier_trade/deliveries] Worker error: '..marketWorker.issue)
        end
        Wait(TradeConfig.WorkerIntervalMs)
    end
end)

local marketRequestAt = {}
RegisterNetEvent('frontier_trade:marketSnapshot', function(view, market)
    local player = tonumber(source)
    if not player or type(view) ~= 'number' or view < 1 or view > 2147483647 or view ~= math.floor(view)
        or type(market) ~= 'string' or not TradeConfig.Markets[market] then return end
    local character = core:GetPlayerCharacterId(player)
    if not character then return end
    local now = GetGameTimer()
    local last = marketRequestAt[player]
    if last and now >= last and now - last < 500 then return end
    marketRequestAt[player] = now
    local requests = db('query', [[
        SELECT r.id,r.item_id,r.quantity-r.settled_quantity AS remaining,r.price_minor,
            DATE_FORMAT(a.close_at,'%Y-%m-%d %H:%i:%s') AS bid_deadline,a.stage AS auction_stage,
            (SELECT MIN(b.price) FROM frontier_market_bids b WHERE b.request_id=r.id) AS best_bid,
            IF(active_contract IS NULL AND buyer_id<>? AND a.stage IN ('prepare','open') AND a.close_at>UTC_TIMESTAMP(),1,0) AS available,
            IF(buyer_id=? AND active_contract IS NULL,1,0) AS cancellable
        FROM frontier_trade_requests r LEFT JOIN frontier_market_auctions a ON a.request_id=r.id WHERE r.state='open' AND r.market_id=? AND r.expires_at>UTC_TIMESTAMP()
        ORDER BY r.expires_at,r.id LIMIT 40
    ]], { character, character, market })
    local contracts = db('query', [[
        SELECT c.id,c.state,DATE_FORMAT(c.due_at,'%Y-%m-%d %H:%i') AS due_at,
            r.item_id,r.quantity-r.settled_quantity AS remaining,
            IF(c.seller_id=? AND c.state='active' AND c.active_delivery IS NULL,1,0) AS deliverable,
            IF(c.state='active' AND c.active_delivery IS NULL,1,0) AS cancellable
        FROM frontier_trade_contracts c JOIN frontier_trade_requests r ON r.id=c.request_id
        WHERE c.seller_id=? OR r.buyer_id=? ORDER BY c.due_at DESC LIMIT 40
    ]], { character, character, character })
    local deliveries = db('query', [[
        SELECT d.id,d.quantity,d.state,r.item_id,d.claimed_at,IF(r.buyer_id=? AND d.state='complete' AND d.claimed_at IS NULL,1,0) AS claimable
        FROM frontier_trade_deliveries d JOIN frontier_trade_contracts c ON c.id=d.contract_id
        JOIN frontier_trade_requests r ON r.id=c.request_id WHERE c.seller_id=? OR r.buyer_id=?
        ORDER BY d.retry_at DESC,d.id LIMIT 40
    ]], { character, character, character })
    local offers = db('query', [[
        SELECT id,item_id,available,unit_minor, state,
          IF(seller_id<>? AND active_sale IS NULL AND state='open',1,0) AS buyable,
          IF(seller_id=? AND active_sale IS NULL AND state='open',1,0) AS cancellable
        FROM frontier_trade_offers
        WHERE market_id=? AND ((state='open' AND expires_at>UTC_TIMESTAMP()) OR seller_id=?)
        ORDER BY expires_at DESC,id LIMIT 40
    ]], { character,character,market,character })
    local sales = db('query', [[
        SELECT s.id,s.quantity,s.state,s.claimed_at,o.item_id,
          IF(s.buyer_id=? AND s.state='complete' AND s.claimed_at IS NULL,1,0) AS claimable
        FROM frontier_trade_sales s JOIN frontier_trade_offers o ON o.id=s.offer_id
        WHERE s.buyer_id=? OR o.seller_id=? ORDER BY s.retry_at DESC,s.id LIMIT 40
    ]], { character,character,character })
    local prices = db('query', [[
        SELECT item_id,price_minor,DATE_FORMAT(quoted_at,'%Y-%m-%d %H:%i') AS quoted_at
        FROM frontier_trade_price_history WHERE market_id=? ORDER BY id DESC LIMIT 25
    ]], { market })
    if core:GetPlayerCharacterId(player) ~= character or marketRequestAt[player] ~= now then return end
    local exchange
    if GetResourceState('frontier_market')=='started' then local called,ok,v=pcall(function()return exports.frontier_market:ExchangeSnapshot(player) end);if called and ok then exchange=v end end
    if core:GetPlayerCharacterId(player)~=character or marketRequestAt[player]~=now then return end
    TriggerClientEvent('frontier_trade:marketSnapshot', player, view, {
        exchange=exchange,
        market = market, markets = TradeConfig.Markets, products = TradeConfig.Products,
        requests = requests or {}, contracts = contracts or {}, deliveries = deliveries or {}, prices = prices or {}, offers = offers or {}, sales = sales or {},
        available = requests ~= nil and contracts ~= nil and deliveries ~= nil and prices ~= nil and offers ~= nil and sales ~= nil,
    })
end)
AddEventHandler('playerDropped', function() marketRequestAt[tonumber(source) or 0] = nil end)
AddEventHandler('frontier:playerUnloaded', function(player)
    marketRequestAt[player.source] = nil
    TriggerClientEvent('frontier_trade:closeMarket', player.source)
end)

RegisterCommand('handelspruefung', function(source)
    if source ~= 0 and not core:HasPermission(source, 'frontier.trade.admin') then return end
    local rows = db('query', [[
        SELECT id,state,retry_at FROM frontier_trade_deliveries
        WHERE state IN ('stock','payment') ORDER BY retry_at,id LIMIT 20
    ]])
    local function report(message)
        if source == 0 then print('[FRONTIER TRADE] ' .. message) else say(source, message) end
    end
    if not rows then report('Die Handelsdatenbank ist nicht verfügbar.'); return end
    if #rows == 0 then report('Keine Lieferungen in Abwicklung.'); return end
    for _, row in ipairs(rows) do report(('%s | %s | %s'):format(row.id,
        row.state == 'stock' and 'Warenprüfung' or 'Zahlung ausstehend', row.retry_at)) end
end, false)

command('frontierexchangeorder',function(src,character,args)
 local function finish(msg)if core:GetPlayerCharacterId(src)==character then TriggerClientEvent('frontier_trade:exchangeResult',src,tostring(msg))end;return tostring(msg)end
 if GetResourceState('frontier_market')~='started' then return finish('Exchange unavailable') end
 local accountOk,a=economy:GetCharacterAccounts(src)
 if not accountOk or a.characterId~=character then return finish('Bank unavailable') end
 local ok,result=exports.frontier_market:ExchangeOrder(src,args[1],args[2],args[3],tonumber(args[4]),tonumber(args[5]),args[6],a.bank.id)
 if core:GetPlayerCharacterId(src)==character then TriggerClientEvent('frontier_trade:exchangeResult',src,tostring(result)) end
 return tostring(result)
end)
