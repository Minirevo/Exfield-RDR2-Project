local core = exports.frontier_core
local Config = InventoryConfig
Inventory.restricted = {}
Inventory.generations = {}
Inventory.WeaponSessions = {}

function Inventory.Generation(source)
    if not Inventory.generations[source] then Inventory.generations[source] = {} end
    return Inventory.generations[source]
end

local function finite(value)
    return type(value) == 'number' and value == value and math.abs(value) < 100000
end

function Inventory.Position(source)
    local ped = GetPlayerPed(source)
    if ped == 0 or not DoesEntityExist(ped) then return end
    local coords = GetEntityCoords(ped)
    if not coords or not finite(coords.x) or not finite(coords.y) or not finite(coords.z) then return end
    return { x = coords.x, y = coords.y, z = coords.z, bucket = GetPlayerRoutingBucket(source), ped = ped }
end

-- Optional sheriff integration. A broken or restarting law resource must not
-- take the shared inventory/session API (and gathering, jobs etc.) offline.
function Inventory.SheriffCheck(method,...)
    if type(GetResourceState)~='function' or GetResourceState('frontier_sheriff')~='started' then return false end
    local ok,result=pcall(function(...)
        local sheriff=exports.frontier_sheriff
        return sheriff[method](sheriff,...)
    end,...)
    return ok and result==true
end

function Inventory.Session(source)
    if not Inventory.ready then return nil, 'not_ready' end
    if not Inventory.Int(source, 2147483647) then return nil, 'character' end
    local id = core:GetPlayerCharacterId(source)
    if not Inventory.Id(id, 64) then return nil, 'character' end
    if Inventory.RecoveryEnforced and Inventory.AmmoRecovered[source]~=id then return nil,'not_ready' end
    if Inventory.restricted[source] then return nil, 'restricted' end
    if Inventory.SheriffCheck('IsRestrained',source) or Inventory.SheriffCheck('IsLoadoutTransition',source) then return nil,'restricted' end
    local position = Inventory.Position(source)
    if not position then return nil, 'character' end
    local health = GetEntityHealth(position.ped)
    if Config.RestrictDead then
        -- RedM/RDR2 health values can be misleading during player state transitions.
        -- Prefer the native death-state check; use health only if the native is unavailable/errors.
        local dead
        if type(IsPedDeadOrDying) == 'function' then
            local ok, result = pcall(IsPedDeadOrDying, position.ped, true)
            if ok then dead = result == true or result == 1 end
        end
        if dead == nil then dead = health <= 0 end
        if dead then return nil, 'restricted' end
    end
    if Config.IncapacitatedHealth > 0 and health <= Config.IncapacitatedHealth then
        return nil, 'restricted'
    end
    return id, position
end

function Inventory.CloseEnough(a, b, distance)
    return a and b and a.bucket == b.bucket
        and (a.x-b.x)^2 + (a.y-b.y)^2 + (a.z-b.z)^2 <= distance^2
end

function Inventory.Player(source, id)
    local owner = 'p_' .. id
    local ok, container = Inventory.Load(owner)
    if not ok and container == 'not_found' then
        ok, container = Inventory.Ensure(owner, 'player', Config.Slots, Config.WeightGrams)
        if ok then ok, container = Inventory.Load(owner) end
    end
    if not ok then return false, container end
    if Inventory.Session(source) ~= id then return false, 'character' end
    return true, container
end

-- Private container: deliberately not in the public s_ storage namespace.
function Inventory.Belt(source,id)
    local owner='b_'..id
    local ok,box=Inventory.Load(owner)
    if not ok and box=='not_found' then
        ok,box=Inventory.Ensure(owner,'storage',Config.BeltSlots,Config.BeltWeightGrams)
        if ok then ok,box=Inventory.Load(owner) end
    end
    if not ok then return false,box end
    if Inventory.Session(source)~=id then return false,'character' end
    return true,box
end
function Inventory.Equipment(source,id)
    local owner='e_'..id
    local ok,box=Inventory.Load(owner)
    if not ok and box=='not_found' then
        ok,box=Inventory.Ensure(owner,'storage',4,10000)
        if ok then ok,box=Inventory.Load(owner) end
    end
    if not ok then return false,box end
    if Inventory.Session(source)~=id then return false,'character' end
    return true,box
end
function Inventory.EquipmentEligible(item,slot,quantity)
    local d=Inventory.items[item]
    if not d then return false end
    if slot==1 then return d.classification=='longgun' and quantity==1 end
    if slot==2 then return d.classification=='sidearm' and quantity==1 end
    return (slot==3 or slot==4) and d.classification=='ammo' and quantity<=(Config.QuickAmmoCapacity or 30)
end
function Inventory.BeltEligible(item)
    local def=Inventory.items[item]
    return def and def.maxStack==1 and (def.classification=='tool' or (Config.BeltTools or {})[item]==true)
end
function Inventory.Storage(source, id)
    if not Inventory.Id(id, 48) then return false, 'invalid_request' end
    if id:match('^law_') then return false,'forbidden' end
    if id:match('^gang_') then
        local ok,allowed=pcall(function()return GetResourceState('frontier_outlaw')=='started' and exports.frontier_outlaw:CanAccessHideout(source,id)end)
        if not ok or allowed~=true then return false,'forbidden' end
    end
    if id:match('^bankbox_') then
        local ok,allowed=pcall(function()return GetResourceState('frontier_bank')=='started' and exports.frontier_bank:CanAccessBox(source,id)end)
        if not ok or allowed~=true then return false,'forbidden' end
    end
    if id:match('^horse_') and (GetResourceState('frontier_horses')~='started' or not exports.frontier_horses:CanAccessSaddlebags(source,id)) then return false,'forbidden' end
    if id:match('^property_') then
        if GetResourceState('frontier_property')~='started' or not exports.frontier_property:CanAccessCampStorage(source,id) then return false,'forbidden' end
    end
    if id:match('^business_') and (GetResourceState('frontier_business')~='started' or not exports.frontier_business:CanAccessStorage(source,id,'view')) then return false,'forbidden' end
    local owner, position = Inventory.Session(source)
    if not owner then return false, position end
    local ok, storage = Inventory.Load('s_' .. id)
    if not ok then return false, storage end
    if storage.access_ace and not core:HasPermission(source, storage.access_ace) then return false, 'forbidden' end
    -- Gang containers have a live, rank/property-validated access point above.
    if storage.x and not id:match('^gang_') and not Inventory.CloseEnough(position, storage, storage.distance_limit) then return false, 'distance' end
    return true, storage
end

function Inventory.CreateStorage(input)
    if type(input) ~= 'table' or not Inventory.Id(input.id, 48) or not Inventory.Text(input.name, 100) then
        return false, 'invalid_request'
    end
    local slots = input.slots or Config.StorageSlots
    local grams = input.grams or Config.StorageWeightGrams
    local ace = input.ace or Config.AdminAce
    local distance = input.distance or Config.PickupDistance
    local located = input.x ~= nil or input.y ~= nil or input.z ~= nil
    local bucket = input.bucket or 0
    if not Inventory.Int(slots, 200) or not Inventory.Int(grams, 100000000)
        or (ace ~= '' and not Inventory.Text(ace, 128)) or not finite(distance) or distance <= 0 or distance > 30
        or (bucket ~= 0 and not Inventory.Int(bucket, 2147483647))
        or (located and not (finite(input.x) and finite(input.y) and finite(input.z))) then
        return false, 'invalid_request'
    end
    local ok, result = Inventory.Db('update', [[
        INSERT INTO frontier_inventory_containers
            (id, kind, slot_limit, weight_limit, label, access_ace, x, y, z, bucket, distance_limit)
        VALUES (?, 'storage', ?, ?, ?, NULLIF(?, ''), NULLIF(?, ''), NULLIF(?, ''), NULLIF(?, ''), ?, ?)
        ON DUPLICATE KEY UPDATE id = id
    ]], { 's_' .. input.id, slots, grams, input.name, ace, input.x and tostring(input.x) or '', input.y and tostring(input.y) or '',
        input.z and tostring(input.z) or '', bucket, distance })
    if not ok then return false, result end
    local found, saved = Inventory.Load('s_' .. input.id)
    if not found then return false, saved end
    if saved.slot_limit ~= slots or saved.weight_limit ~= grams or saved.label ~= input.name
        or (saved.access_ace or '') ~= ace or saved.x ~= input.x or saved.y ~= input.y or saved.z ~= input.z
        or saved.bucket ~= bucket or saved.distance_limit ~= distance then
        return false, 'definition_conflict'
    end
    return true, input.id
end

-- Ground markers are a session projection, not a position-dependent SQL
-- query. The pickup itself still checks the durable container and its revision.
local ground,groundReady,groundLoading={},false,false
function Inventory.GroundUncertain()groundReady=false end
function Inventory.InitializeGround()
 if groundReady then return true end
 if groundLoading then return false end
 groundLoading=true
 local ok,rows=Inventory.Db('query',[[SELECT c.id,c.x,c.y,c.z,c.bucket,
 TIMESTAMPDIFF(SECOND,UTC_TIMESTAMP(),c.expires_at) AS ttl,s.item_id,s.quantity
 FROM frontier_inventory_containers c JOIN frontier_inventory_slots s ON s.container_id=c.id AND s.slot=1
 WHERE c.kind='ground' AND c.expires_at>UTC_TIMESTAMP()]])
 groundLoading=false
 if not ok or type(rows)~='table' then return false end
 local nextGround={};local now=os.time()
 for _,r in ipairs(rows)do r.expires=now+math.max(0,tonumber(r.ttl) or 0);nextGround[r.id]=r end
 ground=nextGround;groundReady=true;return true
end
function Inventory.RecordGround(c)
 local s=c.slots[1]
 if not s then ground[c.id]=nil;return end
 local previous=ground[c.id]
 ground[c.id]={id=c.id,x=c.x,y=c.y,z=c.z,bucket=c.bucket,item_id=s.item,quantity=s.quantity,
 expires=previous and previous.expires or os.time()+math.max(0,tonumber(c.ground_ttl) or Config.GroundExpirySeconds)}
end
function Inventory.NearbyDrops(position)
 if not Inventory.InitializeGround()then return false,'database_error' end
 local range=Config.VisibilityDistance;local now=os.time();local rows={}
 for id,r in pairs(ground)do
  if r.expires<=now then ground[id]=nil
  elseif tonumber(r.bucket)==tonumber(position.bucket) then
   local x,y,z=r.x-position.x,r.y-position.y,r.z-position.z
   if math.abs(x)<=range and math.abs(y)<=range and math.abs(z)<=range then
    rows[#rows+1]={id=id,x=r.x,y=r.y,z=r.z,item_id=r.item_id,name=Inventory.items[r.item_id] and Inventory.items[r.item_id].name or r.item_id,quantity=r.quantity,distance=x*x+y*y+z*z}
   end
  end
 end
 table.sort(rows,function(x,y)return x.distance<y.distance end)
 while #rows>40 do rows[#rows]=nil end
 return true,rows
end

local function newDrop(key, position)
    local id = 'g_' .. key
    local ok, issue = Inventory.Db('update', [[
        INSERT INTO frontier_inventory_containers
            (id, kind, slot_limit, weight_limit, x, y, z, bucket, expires_at)
        VALUES (?, 'ground', 1, 100000000, ?, ?, ?, ?, DATE_ADD(UTC_TIMESTAMP(), INTERVAL ? SECOND))
        ON DUPLICATE KEY UPDATE id = id
    ]], { id, position.x, position.y, position.z, position.bucket, Config.GroundExpirySeconds })
    if not ok then return false, issue end
    return Inventory.Load(id)
end

local function latest(source, id, guard)
    return Inventory.Session(source) == id and (not guard or guard())
end

local function commit(ctx, ...)
    if ctx.source and type(ctx.storage)=='string' and ctx.storage:match('^horse_') and (GetResourceState('frontier_horses')~='started' or not exports.frontier_horses:CanAccessSaddlebags(ctx.source,ctx.storage)) then return false,'forbidden' end
    if ctx.source and type(ctx.storage)=='string' and ctx.storage:match('^property_') then
        if GetResourceState('frontier_property')~='started' or not exports.frontier_property:CanAccessCampStorage(ctx.source,ctx.storage) then return false,'forbidden' end
    end
    local businessStorage=ctx.source and type(ctx.storage)=='string' and ctx.storage:match('^business_')
    local stockAction=({store=true,retrieve=true,storageMove=true,storageSplit=true})[ctx.businessAction]
    if businessStorage then
        if GetResourceState('frontier_business')~='started' or not exports.frontier_business:CanAccessStorage(ctx.source,ctx.storage,stockAction and ctx.businessAction or 'view') then return false,'forbidden' end
    end
    if ctx.source and (Inventory.Generation(ctx.source) ~= ctx.generation or not latest(ctx.source, ctx.id, ctx.guard)) then
        return false, 'character'
    end
    if businessStorage and stockAction then
        local fid=ctx.storage:match('^business_([a-f0-9]+)$')
        local logged,result=Inventory.Db('update',[[INSERT IGNORE INTO fb_storage_audit(request_id,fixture_id,actor,action,detail,created,company_id)
          SELECT ?,id,?,?,?,UNIX_TIMESTAMP(),IF(owner_type='company',owner_id,NULL) FROM fb_fixtures WHERE id=?]],
          {ctx.key,ctx.actor,ctx.businessAction,json.encode(ctx.businessDetail or {}),fid})
        if not logged then return false,result end
    end
    return Inventory.Commit(ctx.key, ctx.actor, ctx.fingerprint, ...)
end

local function moveBetween(from, to, slot, quantity, target, permission)
    local ok, item = Inventory.Take(from, slot, quantity)
    if not ok then return false, item end
    if permission and (not Inventory.items[item.item][permission] or Inventory.IsDepartmentSupply(item)) then return false, 'forbidden' end
    return Inventory.Place(to, item, target)
end

local function revise(container, revision)
    return revision == nil or container.revision == revision
end

local function use(ctx, container, slot)
    if GetResourceState('frontier_medical')=='started' and not exports.frontier_medical:CanAct(ctx.source) then return false,'restricted' end
    local stack = container.slots[slot]
    if not stack then return false, 'not_found' end
    local def = Inventory.items[stack.item]
    local handler = def.usable and Inventory.handlers[stack.item]
    if not handler then return false, 'unusable' end
    if Inventory.Generation(ctx.source) ~= ctx.generation or not latest(ctx.source, ctx.id, ctx.guard) then
        return false, 'character'
    end
    local worker = coroutine.create(function()
        return handler.callback(ctx.source, { item = stack.item, slot = slot, metadata = json.decode(stack.metadata),
            instance = stack.instance, requestId = ctx.key })
    end)
    local ok, accepted = coroutine.resume(worker)
    if coroutine.status(worker) ~= 'dead' then
        coroutine.close(worker)
        Inventory.Log('WARN', 'Usable inventory callback attempted to yield', { item = stack.item })
        return false, 'use_failed'
    end
    if not ok or accepted ~= true then return false, 'use_failed' end
    if handler.consume and (def.classification=='food' or def.classification=='drink') then
        if GetResourceState('frontier_needs')~='started' then return false,'not_ready' end
        -- Prepare a durable outbox record; needs only applies it if this exact
        -- inventory receipt commits successfully. A failed use has no effect.
        local queued,why=exports.frontier_needs:QueueConsumption(ctx.source,ctx.id,stack.item,ctx.key,ctx.actor,ctx.fingerprint)
        if not queued then return false,why or 'use_failed' end
        if Inventory.Generation(ctx.source)~=ctx.generation or not latest(ctx.source,ctx.id,ctx.guard) then return false,'character' end
    end
    if handler.consume and (stack.item=='bandage' or stack.item=='splint' or stack.item=='tonic') then
        if GetResourceState('frontier_medical')~='started' then return false,'not_ready' end
        local queued,why=exports.frontier_medical:QueueConsumption(ctx.source,ctx.id,stack.item,ctx.key,ctx.actor,ctx.fingerprint)
        if not queued then return false,why or 'use_failed' end
        if Inventory.Generation(ctx.source)~=ctx.generation or not latest(ctx.source,ctx.id,ctx.guard) then return false,'character' end
    end
    if handler.consume then Inventory.Take(container, slot, 1) end
    local saved, result, replayed = commit(ctx, container)
    if saved then
        if replayed then TriggerEvent('frontier:inventoryUseReplay',ctx.source,ctx.id,ctx.key)
        else TriggerEvent('frontier:inventoryItemUsed', ctx.source, ctx.id, stack.item, ctx.key) end
    end
    return saved, result
end

function Inventory.Act(ctx, action, data)
    ctx.businessAction=action;ctx.businessDetail=data
    local id, position = Inventory.Session(ctx.source)
    if not id or id ~= ctx.id then return false, id and 'character' or position end
    ctx.generation = Inventory.Generation(ctx.source)
    local checked,replay=true,false
    if not ctx.freshLayoutRequest then checked,replay=Inventory.Replay(ctx.key,ctx.actor,ctx.fingerprint) end
    if not checked then return false, replay end
    if replay then
        if action=='use' then TriggerEvent('frontier:inventoryUseReplay',ctx.source,ctx.id,ctx.key) end
        return true, ctx.key
    end
    local ok, player = Inventory.Player(ctx.source, ctx.id)
    if not ok then return false, player end
    if not revise(player, data.revision) then return false, 'conflict' end

    if action=='weaponClean' then
        if GetResourceState('frontier_medical')=='started' and not exports.frontier_medical:CanAct(ctx.source) then return false,'restricted' end
        local box=player
        if data.side=='equipment' then
            local loaded,e=Inventory.Equipment(ctx.source,id);if not loaded then return false,e end
            if not revise(e,data.equipmentRevision) then return false,'conflict' end
            box=e
        elseif data.side~='player' then return false,'invalid_request' end
        local row=box.slots[data.slot]
        if not row or row.instance~=data.instance then return false,'conflict' end
        local W=FrontierWeaponRules;local def=W.models[row.item]
        if not def or def.experimental then return false,'unusable' end
        local active=Inventory.WeaponSessions[ctx.source];if active and active.instance==row.instance then return false,'weapon_drawn' end
        local rounds,m=W.loaded(row,def);if rounds==nil or m.checkout then return false,'orphan_checkout' end
        if not W.clean(m,os.time()) then return false,'already_clean' end
        local supply
        for slot=1,player.slot_limit do local e=player.slots[slot];if e and e.item=='weapon_oil' then supply=slot;break end end
        if not supply then return false,'insufficient_stock' end
        Inventory.Take(player,supply,1);row.metadata=json.encode(m)
        if box==player then return commit(ctx,player) end
        return commit(ctx,player,box)
    end
    if action=='equipmentStore' or action=='equipmentRetrieve' or action=='equipmentMove' then
        local loaded,equipment=Inventory.Equipment(ctx.source,id)
        if not loaded then return false,equipment end
        if not revise(equipment,data.equipmentRevision) then return false,'conflict' end
        local from=action=='equipmentStore' and player or equipment
        local to=action=='equipmentRetrieve' and player or equipment
        local stack=from.slots[data.slot]
        if not stack then return false,'not_found' end
        local weapon=Inventory.WeaponSessions[ctx.source]
        if weapon and weapon.id==id and stack.instance==weapon.instance then return false,'weapon_drawn' end
        if FrontierWeaponRules.models[stack.item] then
            local _,metadata=FrontierWeaponRules.loaded(stack,FrontierWeaponRules.models[stack.item])
            if not metadata or metadata.checkout then return false,'orphan_checkout' end
        end
        if from==to and data.slot==data.target then return false,'invalid_slot' end
        if to==equipment then
            local existing=to.slots[data.target]
            local total=data.quantity+(existing and existing.quantity or 0)
            if not Inventory.EquipmentEligible(stack.item,data.target,total) then return false,'forbidden' end
        end
        local m=json.decode(stack.metadata);local service=type(m)=='table' and m.sheriff_department
        local moved,issue=moveBetween(from,to,data.slot,data.quantity,data.target,action=='equipmentStore' and not service and 'store' or nil)
        if not moved then return false,issue end
        return commit(ctx,player,equipment)
    end

    if action=='beltStore' or action=='beltRetrieve' or action=='beltMove' or action=='beltUse' then
        local loaded,belt=Inventory.Belt(ctx.source,id)
        if not loaded then return false,belt end
        if not revise(belt,data.beltRevision) then return false,'conflict' end
        if action=='beltUse' then return use(ctx,belt,data.slot) end
        local stack=(action=='beltStore' and player or belt).slots[data.slot]
        if not stack then return false,'not_found' end
        local moved,issue
        if action=='beltStore' then
            if not Inventory.BeltEligible(stack.item) then return false,'forbidden' end
            if stack.item=='gather_axe_job' or stack.item=='gather_pickaxe_job' then
                moved,issue=moveBetween(player,belt,data.slot,data.quantity,data.target,nil)
            else moved,issue=moveBetween(player,belt,data.slot,data.quantity,data.target,'store') end
        elseif action=='beltRetrieve' then moved,issue=moveBetween(belt,player,data.slot,data.quantity,data.target)
        else moved,issue=Inventory.Move(belt,data.slot,data.target,data.quantity,false) end
        if not moved then return false,issue end
        return commit(ctx,player,belt)
    end

    if action == 'sort' then
        local sorted = Inventory.Present(player).slots
        table.sort(sorted, function(a, b)
            if a.item == b.item then return a.slot < b.slot end
            return a.item < b.item
        end)
        local packed = {}
        for i, item in ipairs(sorted) do packed[i] = player.slots[item.slot] end
        player.slots = packed
        return commit(ctx, player)
    end

    if action == 'move' or action == 'split' then
        local moved, issue = Inventory.Move(player, data.slot, data.target, data.quantity, action == 'split')
        if not moved then return false, issue end
        local saved,result,replayed=commit(ctx,player)
        if saved and not replayed and not ctx.storage then
            player.revision=player.revision+1
            ctx.playerPatch=Inventory.Present(player,true)
        end
        return saved,result
    end
    if action == 'use' then return use(ctx, player, data.slot) end

    local other, moved, issue
    if action == 'give' then
        local recipient, targetPosition = Inventory.Session(data.recipient)
        if not recipient or recipient == id then return false, 'recipient' end
        if not Inventory.CloseEnough(position, targetPosition, Config.TransferDistance) then return false, 'distance' end
        local generation = Inventory.Generation(data.recipient)
        ok, other = Inventory.Player(data.recipient, recipient)
        if not ok then return false, other end
        moved, issue = moveBetween(player, other, data.slot, data.quantity, nil, 'transfer')
        if not moved then return false, issue end
        local current, where = Inventory.Session(data.recipient)
        if current ~= recipient or Inventory.Generation(data.recipient) ~= generation
            or not Inventory.CloseEnough(Inventory.Position(ctx.source), where, Config.TransferDistance) then
            return false, 'distance'
        end
    elseif action == 'drop' then
        local stack = player.slots[data.slot]
        if not stack then return false, 'not_found' end
        if not Inventory.items[stack.item].drop or Inventory.IsDepartmentSupply(stack) then return false, 'forbidden' end
        if not Inventory.Int(data.quantity, stack.quantity) then return false, 'quantity' end
        position = Inventory.Position(ctx.source)
        if not position then return false, 'character' end
        ok, other = newDrop(ctx.key, position)
        if not ok then return false, other end
        if next(other.slots) then return false, 'conflict' end
        moved, issue = moveBetween(player, other, data.slot, data.quantity, 1, 'drop')
        if not Inventory.CloseEnough(Inventory.Position(ctx.source), other, Config.PickupDistance) then return false, 'distance' end
    elseif action == 'pickup' then
        if type(data.drop) ~= 'string' or #data.drop > 80 or not data.drop:match('^g_[a-zA-Z0-9_%-:]+$') then
            return false, 'invalid_request'
        end
        ok, other = Inventory.Load(data.drop)
        if not ok then return false, other end
        if other.kind ~= 'ground' or not Inventory.CloseEnough(Inventory.Position(ctx.source), other, Config.PickupDistance) then
            return false, 'distance'
        end
        local stack = other.slots[1]
        if not stack then return false, 'not_found' end
        moved, issue = moveBetween(other, player, 1, stack.quantity)
    elseif action == 'store' or action == 'retrieve' or action == 'storageMove' or action == 'storageSplit' then
        ok, other = Inventory.Storage(ctx.source, ctx.storage)
        if not ok then return false, other end
        if not revise(other, data.storageRevision) then return false, 'conflict' end
        if other.x and not Inventory.CloseEnough(Inventory.Position(ctx.source), other, other.distance_limit) then
            return false, 'distance'
        end
        if ctx.storage:match('^business_') then
            local origin=action=='store' and player or other;local stack=origin.slots[data.slot]
            ctx.businessDetail={character=ctx.id,item=stack and stack.item,quantity=data.quantity or (stack and stack.quantity),slot=data.slot,target=data.target}
        end
        if action == 'store' then
            moved, issue = moveBetween(player, other, data.slot, data.quantity, data.target, 'store')
        elseif action == 'retrieve' then
            moved, issue = moveBetween(other, player, data.slot, data.quantity, data.target)
        else
            moved, issue = Inventory.Move(other, data.slot, data.target, data.quantity, action == 'storageSplit')
        end
    else
        return false, 'invalid_request'
    end
    if not moved then return false, issue end
    return commit(ctx, player, other)
end

function Inventory.Change(ctx, container, add, item, quantity, metadata)
    local def = Inventory.items[item]
    if not def then return false, 'invalid_item' end
    if not Inventory.Int(quantity, 10000) then return false, 'quantity' end
    if metadata ~= nil and not Inventory.Metadata(metadata, def.condition) then return false, 'invalid_metadata' end
    if add then
        metadata = metadata or def.metadata
        if container.kind == 'storage' and not def.store then return false, 'forbidden' end
        if def.stackable then
            local ok, err = Inventory.Place(container, { item = item, quantity = quantity, metadata = metadata })
            if not ok then return false, err end
        else
            if quantity > container.slot_limit then return false, 'slots' end
            for _ = 1, quantity do
                local instance = Inventory.Uuid()
                if not instance then return false, 'database_error' end
                local ok, err = Inventory.Place(container,
                    { item = item, quantity = 1, metadata = metadata, instance = instance })
                if not ok then return false, err end
            end
        end
    else
        for slot = 1, container.slot_limit do
            local entry = container.slots[slot]
            if entry and entry.item == item and (not metadata or metadata == entry.metadata) and (ctx.actor=='resource:frontier_medical' or not Inventory.IsDepartmentSupply(entry)) then
                local count = math.min(entry.quantity, quantity)
                local taken,why=Inventory.Take(container, slot, count);if not taken then return false,why end
                quantity = quantity - count
                if quantity == 0 then break end
            end
        end
        if quantity > 0 then return false, 'quantity' end
    end
    return commit(ctx, container)
end
