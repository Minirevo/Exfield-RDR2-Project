local focused, active, ready = false, nil, false
local depotSelection
local sequence = 0

local function close()
    active = nil
    if focused then SetNuiFocus(false, false) end
    focused = false
    SendNUIMessage({ type = 'close' })
end

local function load(market)
    sequence = sequence + 1
    local request = sequence
    active = request
    TriggerServerEvent('frontier_trade:marketSnapshot', request, market)
    SetTimeout(10000, function()
        if active ~= request then return end
        active = nil
        if focused then
            SendNUIMessage({ type = 'status', message = 'Der Markt antwortet gerade nicht.' })
        else
            if GetResourceState('frontier_hud')=='started' then TriggerEvent('frontier_hud:notify','Trade',tostring('Kein Markt verfügbar. Ist dein Charakter geladen?')) else TriggerEvent('chat:addMessage', { args = { 'Frontier Handel', 'Kein Markt verfügbar. Ist dein Charakter geladen?' } }) end
        end
    end)
end

RegisterCommand('handel', function()
    if focused then close(); return end
    if not ready or active or (type(IsNuiFocused) == 'function' and IsNuiFocused()) then return end
    load('valentine')
end, false)

RegisterNetEvent('frontier_trade:marketSnapshot', function(request, data)
    if source ~= 65535 or active ~= request then return end
    active = nil
    if not focused then SetNuiFocus(true, true); SetNuiFocusKeepInput(false); focused = true end
    SendNUIMessage({ type = 'snapshot', data = data, depot = depotSelection });depotSelection=nil
end)
RegisterNetEvent('frontier_trade:closeMarket', function()
    if source == 65535 then close() end
end)
RegisterNUICallback('ready', function(_, cb) ready = true; if focused then close() end; cb({ ok = true }) end)
RegisterNUICallback('close', function(_, cb) close(); cb({ ok = true }) end)
RegisterNUICallback('refresh', function(data, cb)
    local allowed = focused and type(data) == 'table' and type(data.market) == 'string'
        and #data.market < 48 and data.market:match('^[a-z_]+$')
    if allowed then load(data.market) end
    cb({ ok = allowed and true or false })
end)

local actions = { exchangeOrder = { 'frontierexchangeorder', 5, 6 }, create = { 'handelsgesuch', 6 }, accept = { 'handelannehmen', 2 },
    deliver = { 'handelliefern', 2 }, claim = { 'handelsabholung', 1 }, cancel = { 'handelsstorno', 1 }, cancelContract = { 'handelsvertragsstorno', 1 },
    sell = { 'handelsangebot', 4 }, buy = { 'handelskaufen', 2 },
    cancelOffer = { 'handelsangebotstorno', 1 }, claimSale = { 'handelskaufabholung', 1 } }
RegisterNUICallback('action', function(data, cb)
    local spec = focused and type(data) == 'table' and actions[data.action]
    local args = spec and data.args
    if not spec or type(args) ~= 'table' or #args ~= spec[2] and #args ~= spec[3] then cb({ ok = false }); return end
    for _, arg in ipairs(args) do
        if type(arg) ~= 'string' or #arg > 48 or not arg:match('^[a-z0-9_%-]+$') then cb({ ok = false }); return end
    end
    ExecuteCommand(spec[1] .. ' ' .. table.concat(args, ' '))
    cb({ ok = true })
end)
AddEventHandler('onClientResourceStop', function(resource)
    if resource == GetCurrentResourceName() and focused then SetNuiFocus(false, false) end
end)

RegisterNUICallback('licenseRegistry',function(_,cb)
 if not focused or GetResourceState('frontier_business')~='started' then cb({ok=false});return end
 close();TriggerEvent('frontier_business:openLicenses');cb({ok=true})
end)
RegisterNUICallback('propertyMarket',function(_,cb)
    if not focused or GetResourceState('frontier_property')~='started' then cb({ok=false});return end
    close(); ExecuteCommand('propertymarket'); cb({ok=true})
end)

RegisterNUICallback('exchangeWaypoint',function(d,cb)
 if not focused or type(d)~='table' or type(d.x)~='number' or type(d.y)~='number' or type(d.z)~='number' then cb({ok=false});return end
 local ok=pcall(function()
  Citizen.InvokeNative(0x9E0AB9AAEE87CE28)
  Citizen.InvokeNative(0x3D3D15AF7BCAAF83,joaat('COLOR_RED'),true,true)
  Citizen.InvokeNative(0x64C59DD6834FA942,d.x+0.0,d.y+0.0,d.z+0.0,false)
  Citizen.InvokeNative(0x4426D65E029A4DC0,true)
 end)
 cb({ok=ok})
end)

RegisterNetEvent('frontier_trade:exchangeResult',function(message)
 if source~=65535 or not focused then return end
 SendNUIMessage({type='exchangeResult',message=tostring(message)})
end)

AddEventHandler('frontier_trade:openDepot',function(region,id)
 if type(region)~='string' or not region:match('^[a-z_]+$') or focused or active or not ready or IsNuiFocused() then return end
 depotSelection=id;load(region)
end)
