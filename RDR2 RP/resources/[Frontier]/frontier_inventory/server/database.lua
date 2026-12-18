Inventory = { resource = GetCurrentResourceName(), items = {}, handlers = {}, ready = false }

function Inventory.Int(value, max)
    return type(value) == 'number' and value >= 1 and value <= max and FrontierLib.IsInteger(value)
end

function Inventory.Id(value, max)
    return type(value) == 'string' and #value <= max and value:match('^[a-z0-9_]+$') ~= nil
end

function Inventory.Log(level, message, context)
    if level ~= 'DEBUG' or InventoryConfig.Debug then
        FrontierLib.Log(level == 'DEBUG' and 'INFO' or level, Inventory.resource, message, context)
    end
end

function Inventory.Db(method, statement, args)
    local started=type(GetGameTimer)=='function' and GetGameTimer() or 0
    local ok, value = pcall(MySQL[method].await, statement, args)
    local elapsed=type(GetGameTimer)=='function' and math.max(0,GetGameTimer()-started) or 0
    if elapsed>=500 then
        local operation=type(statement)=='string' and (statement:match('^%s*[Cc][Aa][Ll][Ll]%s+([%w_]+)') or statement:match('^%s*(%a+)')) or method
        print(('[frontier_inventory] db-await %s %dms (includes driver/network/SQL)'):format(operation or method,elapsed))
    end
    if not ok then
        Inventory.Log('ERROR', 'Inventory database operation failed', { method = method, issue = tostring(value):sub(1,300) })
        return false, 'database_error'
    end
    return true, value
end

function Inventory.Uuid()
    if FrontierState then return FrontierState.uuid() end
    local ok, id = Inventory.Db('scalar', 'SELECT UUID()')
    if ok and type(id) == 'string' and #id == 36 and id:match('^[a-f0-9-]+$') then return id end
end

function Inventory.Ensure(id, kind, slots, grams)
    return Inventory.Db('update', [[
        INSERT INTO frontier_inventory_containers (id, kind, slot_limit, weight_limit)
        VALUES (?, ?, ?, ?) ON DUPLICATE KEY UPDATE id = id
    ]], { id, kind, slots, grams })
end

-- Weak-key original slot snapshots never escape this module or survive a load.
local originals=setmetatable({}, {__mode='k'})
-- Cached row sets are cloned before being turned into mutable inventory
-- objects. Revisions and receipts are still checked by the SQL commit.
local function loadRows(id,sql,args)
 if FrontierState and (id:match('^[pebr]_') or id:match('^mkt_')) then
  local ok,rows=pcall(FrontierState.memo,'query',sql,args,300)
  if ok and type(rows)=='table' then return true,rows end
  return false,'database_error'
 end
 return Inventory.Db('query',sql,args)
end
local function decodeRegular(id,rows)
    local container = rows[1]
    if not container then return false, 'not_found' end
    container.commercial=id:sub(1,5)=='lg_w_' or id:sub(1,5)=='lg_f_' or id:sub(1,5)=='prod_' or id:sub(1,6)=='trade_'
    if id:sub(1,11)=='s_business_' then
        local ok,owner=Inventory.Db('scalar',"SELECT owner_type FROM fb_fixtures WHERE id=?",{id:sub(12)})
        if not ok then return false,owner end
        container.commercial=owner=='company'
    end
    container.revision = tonumber(container.revision)
    container.slot_limit = tonumber(container.slot_limit)
    container.weight_limit = tonumber(container.weight_limit)
    container.slots = {}
    for _, row in ipairs(rows) do
        if row.slot then
            container.slots[tonumber(row.slot)] = { item = row.item_id, quantity = tonumber(row.quantity),
                metadata = row.metadata, instance = row.instance_id }
        end
    end
    local before={}
    for slot,r in pairs(container.slots) do
        before[slot]={item=r.item,quantity=r.quantity,metadata=r.metadata,instance=r.instance}
    end
    originals[container]={revision=container.revision,slots=before}
    return true, container
end
function Inventory.Load(id)
    if id:sub(1,4)=='mkt_' then
        local ok,rows=loadRows(id,[[SELECT c.id,c.kind,c.revision,c.weight_limit,c.label,s.item_id,s.quantity,s.reserved
          FROM frontier_inventory_containers c LEFT JOIN frontier_stock_quantities s ON s.container_id=c.id AND s.quantity>0
          WHERE c.id=? ORDER BY s.item_id]],{id})
        if not ok then return false,rows end
        local b=rows[1];if not b then return false,'not_found' end
        b.bulk=true;b.revision=tonumber(b.revision);b.weight_limit=tonumber(b.weight_limit)
        b.slot_limit=math.max(200,#rows+32);b.slots={}
        local before={}
        for _,r in ipairs(rows) do
            if r.item_id then
                local d=Inventory.items[r.item_id];if not d then return false,'invalid_item' end
                local n=tonumber(r.quantity)
                b.slots[#b.slots+1]={item=r.item_id,quantity=n,metadata=d.metadata,reserved=tonumber(r.reserved)}
                before[r.item_id]=n
            end
        end
        originals[b]={revision=b.revision,bulk=before}
        return true,b
    end
    local ok, rows = loadRows(id, [[
        SELECT c.id, c.kind, c.slot_limit, c.weight_limit, c.revision, c.label, c.access_ace,
               c.x, c.y, c.z, c.bucket, c.distance_limit, TIMESTAMPDIFF(SECOND,UTC_TIMESTAMP(),c.expires_at) AS ground_ttl, s.slot, s.item_id, s.quantity, s.metadata, s.instance_id
        FROM frontier_inventory_containers c LEFT JOIN frontier_inventory_slots s ON s.container_id = c.id
        WHERE c.id = ? AND (c.expires_at IS NULL OR c.expires_at > UTC_TIMESTAMP())
        ORDER BY s.slot
    ]], { id })
    if not ok then return false, rows end
    return decodeRegular(id,rows)
end

-- Read private containers in a single round trip. The same revision snapshots
-- are registered as in Load; all mutations still require a SQL receipt.
function Inventory.LoadPrivateMany(ids)
 if type(ids)~='table' or #ids<1 or #ids>8 then return false,'invalid_request' end
 local args,marks,seen={},{},{}
 for _,id in ipairs(ids)do
  if not Inventory.Id(id,72) or not (id:match('^[pebr]_') or id:match('^lawhold_[pebr]_')) or seen[id] then return false,'invalid_request' end
  seen[id]=true;args[#args+1]=id
 end
 table.sort(args)
 for i=1,#args do marks[i]='?' end
 local sql=[[
        SELECT c.id, c.kind, c.slot_limit, c.weight_limit, c.revision, c.label, c.access_ace,
               c.x, c.y, c.z, c.bucket, c.distance_limit, TIMESTAMPDIFF(SECOND,UTC_TIMESTAMP(),c.expires_at) AS ground_ttl, s.slot, s.item_id, s.quantity, s.metadata, s.instance_id
        FROM frontier_inventory_containers c LEFT JOIN frontier_inventory_slots s ON s.container_id = c.id
        WHERE c.id IN (]]..table.concat(marks,',')..[[) AND (c.expires_at IS NULL OR c.expires_at > UTC_TIMESTAMP())
        ORDER BY c.id,s.slot]]
 local ok,rows=loadRows(args[1],sql,args)
 if not ok then return false,rows end
 local grouped,result={},{}
 for _,row in ipairs(rows)do
  if not seen[row.id] then return false,'database_error' end
  local list=grouped[row.id] or {};grouped[row.id]=list;list[#list+1]=row
 end
 for id,list in pairs(grouped)do
  local found,container=decodeRegular(id,list)
  if not found then return false,container end
  result[id]=container
 end
 return true,result -- absent containers are provisioned only when necessary
end

function Inventory.Replay(key, actor, fingerprint)
    local ok, result = Inventory.Db('single',
        'SELECT actor, fingerprint FROM frontier_inventory_receipts WHERE request_key = ? AND completed = TRUE',
        { key })
    if not ok then return false, result end
    if not result then return true, false end
    if result.actor ~= actor or result.fingerprint ~= fingerprint then return false, 'request_conflict' end
    return true, true
end

local function same(a,b)
    return a and b and a.item==b.item and a.quantity==b.quantity and a.metadata==b.metadata and a.instance==b.instance
end
local function commitContainers(key, actor, fingerprint, routine, ...)
    local changes = {}
    local v3=false
    for _,c in ipairs({...}) do if c.bulk or c.commercial then v3=true end end
    local delta=v3 or (actor~='resource:frontier_sheriff' and InventoryConfig.DeltaCommits~=false)
    for _,container in ipairs({...}) do
        local before=originals[container]
        if not before or before.revision~=container.revision then delta=false;break end
    end
    if v3 and not delta then return false,'conflict' end
    if v3 then routine='CALL frontier_stock_commit_v3(?,?,?,?)' elseif delta then routine='CALL frontier_inventory_delta_v2(?, ?, ?, ?)' end

    for _, container in ipairs({ ... }) do
        local entries,removed = {},{}
        local before=delta and originals[container].slots or nil
        if container.bulk then
            local original=originals[container]
            if not original or not original.bulk or original.revision~=container.revision then return false,'conflict' end
            local current={}
            for _,row in pairs(container.slots) do
                if current[row.item] then return false,'invalid_item' end
                current[row.item]=row.quantity
            end
            for item,n in pairs(original.bulk) do
                if not current[item] then entries[#entries+1]={slot=1,item=item,quantity=0,metadata=Inventory.items[item].metadata} end
            end
            for item,n in pairs(current) do
                if original.bulk[item]~=n then entries[#entries+1]={slot=1,item=item,quantity=n,metadata=Inventory.items[item].metadata} end
            end
            table.sort(entries,function(a,b)return a.item<b.item end)
        else
        if before then
            for slot,row in pairs(before) do if not same(row,container.slots[slot]) then removed[#removed+1]=slot end end
            table.sort(removed)
        end
        for slot, row in pairs(container.slots) do
            if not before or not same(row,before[slot]) then
            entries[#entries + 1] = {
                slot = slot,
                item = row.item,
                quantity = row.quantity,
                metadata = row.metadata,
                instance = row.instance
            }
            end
        end
        table.sort(entries,function(a,b)return a.slot<b.slot end)
        end

        changes[#changes + 1] = {
            id = container.id,
            revision = container.revision,
            entries = entries,
            removed = delta and removed or nil
        }
    end

    table.sort(changes, function(a, b)
        return a.id < b.id
    end)

    local payload = json.encode(changes)

    Inventory.Log('DEBUG', 'Inventory commit diagnostic', {
        key = key,
        bytes = #payload,
        routine = routine,
        containers = #changes
    })

    local ok, result = Inventory.Db(
        'query',
        routine,
        { key, actor, fingerprint, payload }
    )

    if not ok then
        if Inventory.GroundUncertain then for _,c in ipairs({...})do if c.kind=='ground' then Inventory.GroundUncertain() end end end
        if FrontierState then FrontierState.changed({['@inventory']=true}) end
        Inventory.Log('ERROR', 'Inventory SQL call failed')
        return false, result
    end

    local row = result and type(result[1]) == 'table' and result[1][1]

    if not row then
        Inventory.Log('ERROR', 'Inventory SQL returned no result row')
        return false, 'database_error'
    end

    Inventory.Log('DEBUG', 'Inventory SQL procedure response', {
        code = row.code,
        replayed = row.replayed
    })

    if row.code ~= 'ok' then
        if row.code=='conflict' and FrontierState then FrontierState.changed({['@inventory']=true}) end
        return false, row.code
    end
    local replayed=tonumber(row.replayed)==1
    if Inventory.RecordGround then
        for _,c in ipairs({...})do if c.kind=='ground' then
            if replayed then Inventory.GroundUncertain() else Inventory.RecordGround(c) end
        end end
    end
    if not replayed then
        local changed={}
        for _,c in ipairs({...})do changed[c.id]=true end
        TriggerEvent('frontier_inventory:containersChanged',changed,actor)
    end
    return true, key, replayed
end

-- Existing callers retain the original two-container routine.
function Inventory.Commit(key,actor,fingerprint,...)
    return commitContainers(key,actor,fingerprint,'CALL frontier_inventory_commit_v1(?, ?, ?, ?)',...)
end

-- The wider atomic routine is installed by frontier_logistics migration 002.
-- Keep the caller, key and fingerprint unchanged so existing receipts replay.
-- Only server-internal adapters can call this helper.
function Inventory.CommitJobDelivery(key,actor,fingerprint,...)
    if actor~='resource:frontier_jobs' or select('#',...)~=3 then return false,'invalid_request' end
    return commitContainers(key,actor,fingerprint,'CALL frontier_inventory_logistics_commit_v1(?, ?, ?, ?)',...)
end

-- Existing wider logistics adapter keeps its actor/key/fingerprint contract.
function Inventory.CommitLogistics(key,fingerprint,...)
    local count=select('#',...)
    if count<1 or count>16 then return false,'invalid_request' end
    local ok,reason=commitContainers(key,'resource:frontier_logistics',fingerprint,'CALL frontier_inventory_logistics_commit_v1(?,?,?,?)',...)
    return ok,ok and 'ok' or reason
end

function Inventory.CommitSheriff(key,fingerprint,...)
 local count=select('#',...);if count<1 or count>8 then return false,'invalid_request' end
 return commitContainers(key,'resource:frontier_sheriff',fingerprint,'CALL frontier_inventory_logistics_commit_v1(?,?,?,?)',...)
end

-- Console-only, bounded manual diagnostic. Await time includes driver/pool,
-- network and SQL execution; it is not MariaDB CPU time.
if type(RegisterCommand)=='function' then
RegisterCommand('frontierdbprobe',function(src,args)
 if src~=0 then return end
 local n=math.max(1,math.min(10,math.floor(tonumber(args[1]) or 5)))
 CreateThread(function()
  local samples={}
  for i=1,n do
   local start=GetGameTimer();local ok,value=Inventory.Db('scalar','SELECT 1')
   if not ok or tonumber(value)~=1 then print('[frontierdbprobe] SELECT 1 failed');return end
   samples[#samples+1]=math.max(0,GetGameTimer()-start)
   Wait(250)
  end
  local total=0;for _,ms in ipairs(samples)do total=total+ms end
  print(('[frontierdbprobe] SELECT 1 await samples ms: %s | avg=%.1f'):format(table.concat(samples,', '),total/#samples))
 end)
end,true)
end
