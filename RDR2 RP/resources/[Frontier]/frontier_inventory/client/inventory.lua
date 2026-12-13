local Config = InventoryConfig
local E = 'frontier_inventory:'
local active, awaiting, pageReady, held, ticket, opening, request, late
local view, activeId = 0, nil
local drops = {}
local dropTime = 0
local keys = { F5 = 0x74, F6 = 0x75, F7 = 0x76, F8 = 0x77, F9 = 0x78, F10 = 0x79, F11 = 0x7A }
local chosen = GetResourceKvpString('inventory_open_key') or Config.DefaultKey
local keyMapping = false
local marker = 0x94FDAE17 -- prop_mk_cylinder

local function notice(text)
    if GetResourceState('frontier_hud')=='started' then TriggerEvent('frontier_hud:notify','Inventory',tostring(text)) else TriggerEvent('chat:addMessage', { args = { 'Frontier Inventar', text } }) end
end

local function otherNuiFocused()
    return not active and type(IsNuiFocused) == 'function' and IsNuiFocused()
end

local function close()
    local hadFocus = active
    if ticket then TriggerServerEvent(E .. 'close', ticket) end
    active, awaiting, held, ticket, opening, request, activeId, late = nil, nil, nil, nil, nil, nil, nil, nil
    if hadFocus then SetNuiFocus(false, false) end
    SendNUIMessage({ type = 'close' })
end

local function present(data)
    if otherNuiFocused() then
        close()
        notice('Schließe zuerst das andere Fenster.')
        return
    end
    held = nil
    active = true
    SetNuiFocus(true, true)
    SetNuiFocusKeepInput(false)
    SendNUIMessage({ type = 'open', data = data })
end

local function open()
    if active or awaiting or held or otherNuiFocused() or IsPauseMenuActive() then return end
    view = view + 1
    local requested = view
    opening, awaiting = requested, true
    TriggerServerEvent(E .. 'open', requested)
    SetTimeout(Config.RequestTimeoutMs, function()
        if opening ~= requested or active then return end
        close()
        notice('Das Inventar antwortet gerade nicht.')
    end)
end

RegisterCommand(Config.Command, open, false)

if type(RegisterKeyMapping) == 'function' then
    keyMapping = pcall(RegisterKeyMapping, Config.Command, 'Frontier-Inventar öffnen', 'keyboard', Config.DefaultKey:lower())
end
if not keyMapping and type(RegisterRawKeymap) == 'function' then
    for name, key in pairs(keys) do
        RegisterRawKeymap('frontier_inventory_' .. name, nil, function()
            if chosen == name then open() end
        end, key, true)
    end
end

RegisterCommand(Config.KeyCommand, function(_, args)
    if keyMapping then notice('Ändere die Frontier-Belegung in den Tastatureinstellungen.'); return end
    local key = (args[1] or ''):upper()
    if not keys[key] or key == Config.PickupKey then
        notice(('Wähle eine Taste von F5 bis F11. %s ist fürs Aufheben reserviert.'):format(Config.PickupKey))
        return
    end
    chosen = key
    SetResourceKvp('inventory_open_key', key)
    notice(('Inventartaste gespeichert (%s).'):format(key))
end, false)

RegisterNetEvent(E .. 'open', function(id, token, data)
    if source ~= 65535 or (id ~= 0 and (not awaiting or id ~= opening)) then return end
    awaiting, opening, ticket, request, activeId, late = nil, nil, token, nil, id, nil
    if pageReady then
        present(data)
    else
        held = data
        SetTimeout(Config.RequestTimeoutMs, function()
            if held ~= data then return end
            close()
            notice('Die Inventaroberfläche konnte nicht geladen werden.')
        end)
    end
end)

RegisterNetEvent(E .. 'result', function(id, seq, result)
    if source ~= 65535 then return end
    if seq == 0 then
        if id == opening then close(); notice(result.message) end
        return
    end
    if not active or id ~= activeId or (result.ticket and result.ticket~=ticket) then return end
    local pending=(request and seq==request.seq and request) or (late and seq==late.seq and late)
    if not pending then return end
    if result.code=='busy' and pending.retried then
        request=nil;late=pending;result.retry=true
    else
        request=nil;late=nil
    end
    result.type, result.sequence = 'result', seq
    SendNUIMessage(result)
end)
RegisterNetEvent(E .. 'sync',function(id,token,kind,payload)
    if source~=65535 or not active or id~=activeId or token~=ticket then return end
    SendNUIMessage({type='sync',kind=kind,data=payload})
end)
RegisterNetEvent(E .. 'close', function()
    if source == 65535 and (active or awaiting or held) then close() end
end)
RegisterNetEvent(E .. 'consumptionCooldown',function(d)
    if source~=65535 or type(d)~='table' then return end
    SendNUIMessage({type='consumptionCooldown',data=d})
end)
RegisterNetEvent(E .. 'notice', function(text)
    if source == 65535 then notice(text) end
end)
RegisterNetEvent(E .. 'world', function(payload)
    if source ~= 65535 then return end
    drops, dropTime = type(payload) == 'table' and payload or {}, GetGameTimer()
end)

RegisterNUICallback('ready', function(_, cb)
    pageReady = true
    if active then close() end
    if held then present(held) end
    cb({ ok = true })
end)
RegisterNUICallback('close', function(_, cb) close(); cb({ ok = true }) end)
RegisterNUICallback('action', function(payload, cb)
    if not active or request or type(payload) ~= 'table' or type(payload.sequence) ~= 'number' then
        cb({ ok = false }); return
    end
    local seq = payload.sequence
    if late and seq~=late.seq then cb({ok=false});return end
    local pending = { seq = seq, retried=late~=nil }
    request = pending;late=nil
    TriggerServerEvent(E .. 'request', ticket, seq, payload.action, payload.data)
    SetTimeout(Config.RequestTimeoutMs, function()
        if request ~= pending then return end
        SendNUIMessage({ type = 'slow', sequence = seq,
            message = 'Database response delayed. Your request is still pending.' })
    end)
    SetTimeout(Config.ActionHardTimeoutMs or 90000, function()
        if request ~= pending then return end
        request=nil;late=pending
        SendNUIMessage({ type = 'result', sequence = seq, ok = false, retry = true,
            message = 'Confirmation delayed. Retry the same request; a late confirmation will still update the inventory.' })
    end)
    cb({ ok = true })
end)

CreateThread(function()
    while true do
        if LocalPlayer.state.IsInSession==true and not active and not awaiting then
            TriggerServerEvent(E .. 'world')
        end
        Wait(Config.GroundUpdateMs)
    end
end)

-- G uses the same contextual selector as every other Frontier action.
local groundZ={}
local function floorOf(d)
 if groundZ[d.id] then return groundZ[d.id] end
 local z=d.z-0.8
 local ok,found,h=pcall(GetGroundZFor_3dCoord,d.x+0.0,d.y+0.0,d.z+1.5,false)
 if ok and (found==true or found==1) and type(h)=='number' and math.abs(h-d.z)<=2 then z=h;groundZ[d.id]=h end
 return z
end
AddEventHandler('frontier_interaction:groundPickup',function(id)
 if active or awaiting or otherNuiFocused() or IsPauseMenuActive() or GetGameTimer()-dropTime>Config.GroundUpdateMs*3 then return end
 for _,d in pairs(drops)do if d.id==id then TriggerServerEvent(E..'pickup',id);return end end
end)
CreateThread(function()
 while true do
  local list={};local live={}
  if not active and not awaiting and not otherNuiFocused() and GetGameTimer()-dropTime<=Config.GroundUpdateMs*3 and LocalPlayer.state.IsInSession then
   for _,d in pairs(drops)do
    live[d.id]=true
    list[#list+1]={id=d.id,x=d.x,y=d.y,z=floorOf(d)+.15,range=Config.PickupDistance,label='Pick up '..(d.name or d.item_id),detail=tostring(d.quantity)..' × '..(d.name or d.item_id),icon='object',event='frontier_interaction:groundPickup',data=d.id,priority=1}
   end
  end
  for id in pairs(groundZ)do if not live[id] then groundZ[id]=nil end end
  if GetResourceState('frontier_interaction')=='started' then exports.frontier_interaction:Publish(list)end
  Wait(200)
 end
end)
CreateThread(function()
 while true do
  local delay=500
  if not active and GetGameTimer()-dropTime<=Config.GroundUpdateMs*3 then
   local p=GetEntityCoords(PlayerPedId())
   for _,d in pairs(drops)do
    if (p.x-d.x)^2+(p.y-d.y)^2+(p.z-d.z)^2<=Config.VisibilityDistance^2 then
     delay=0;Citizen.InvokeNative(0x2A32FAA57B937173,marker,d.x,d.y,floorOf(d)+.04,0.0,0.0,0.0,0.0,0.0,0.0,.30,.30,.08,220,220,220,145,0,0,2,0,0,0,0)
    end
   end
  end
  Wait(delay)
 end
end)
AddEventHandler('onClientResourceStop', function(resource)
    if resource == GetCurrentResourceName() and active then SetNuiFocus(false, false) end
end)

-- Closes this UI before an authorized blueprint opens the property catalogue.
exports('CloseForProperty',function()
    if GetInvokingResource()=='frontier_property' and active then close() end
end)

-- Quick selection uses remappable commands; avoid overriding RedM's weapon keys.
for i=1,6 do
 local slot=i;local name='frontier_belt_'..slot
 RegisterCommand(name,function()
  if not active and not otherNuiFocused() and not IsPauseMenuActive() then TriggerServerEvent(E..'selectBelt',slot) end
 end,false)
 if type(RegisterKeyMapping)=='function' then pcall(RegisterKeyMapping,name,'Select toolbelt slot '..slot,'keyboard','') end
end

RegisterCommand('toolholster',function()if not active then TriggerServerEvent(E..'holsterTool') end end,false)


exports('OpenKey',function()return chosen end)
