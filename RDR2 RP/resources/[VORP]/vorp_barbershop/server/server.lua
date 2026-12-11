local Core = exports.vorp_core:GetCore()
local T = Translation.Langs[Lang]

RegisterServerEvent('vorp_barbershop:getinfo')
AddEventHandler('vorp_barbershop:getinfo', function()
    local User = Core.getUser(source)
    local _source = source
    local Character = User.getUsedCharacter
    local u_charid = Character.charIdentifier
    exports.ghmattimysql:execute('SELECT skinPlayer FROM characters WHERE charidentifier = @charidentifier',
        { ['charidentifier'] = u_charid }, function(result)
            if result[1] ~= nil then
                local skin = result[1].skinPlayer
                TriggerClientEvent("vorp_barbershop:recinfo", _source, skin)
            end
        end)
end)

Core.Callback.Register("vorp_barbershop:payforservice", function(source, cb, data)
    local _source = source
    if type(data)~='table' or not Core.getUser(_source) or GetResourceState('frontier_economy')~='started' then return cb(false)end
    local ped=GetPlayerPed(_source);if ped==0 then return cb(false)end
    local q=GetEntityCoords(ped);local price,nearest
    for _,shop in pairs(Config.locations)do
        local p=shop.pos;local d=(q.x-p.x)^2+(q.y-p.y)^2+(q.z-p.z)^2
        if d<=8^2 and (not nearest or d<nearest)then nearest=d;price=shop.price end
    end
    if not price then return cb(false)end
    local ok,paid=pcall(function()return exports.frontier_economy:AppearancePayment(_source,math.floor(price*100+.5),false)end)
    if not ok or not paid then
        Core.NotifyRightTip(_source,T.nomoney,10000)
        return cb(false)
    end
    Core.NotifyRightTip(_source,T.youpaid .. price,10000)

    local newcomps = {}
    if data.beard ~= nil then
        newcomps["Beard"] = data.beard
    end
    newcomps["Hair"] = data.hair
    local newskinjson = json.encode(newcomps)

    TriggerClientEvent("vorpcharacter:savenew", _source, false, newskinjson)
    return cb(true)
end)
