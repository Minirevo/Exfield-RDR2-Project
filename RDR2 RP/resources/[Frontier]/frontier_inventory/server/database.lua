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
    local ok, value = pcall(MySQL[method].await, statement, args)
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
local function loadRaw(id)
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
local function commitRaw(key, actor, fingerprint, routine, ...)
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
    return true, key, replayed
end

-- Same-satchel layout changes are server-authoritative, but do not change
-- ownership, quantities or metadata totals. Persist the final arrangement
-- using the existing revision-checked atomic routine. Never defer a grant,
-- consumption, drop, equipment transfer or any cross-container mutation.
local layouts,committedLayout={},{}
local function copy(t)
 if type(t)~='table'then return t end
 local r={};for k,v in pairs(t)do r[k]=copy(v)end;return r
end
local function decorate(box)
 local c=committedLayout[box.id]
 if c and c.revision==box.revision then box.layoutVersion=c.token end
 return box
end
function Inventory.FlushLayout(id)
 local e=layouts[id]
 if not e then return true end
 if e.flushing then return false,'busy' end
 e.flushing=true;e.attempted=true
 e.base.slots=copy(e.current.slots)
 local ran,ok,why,replay=pcall(commitRaw,e.key,'player:'..id:sub(3),e.fingerprint,
  'CALL frontier_inventory_commit_v1(?,?,?,?)',e.base)
 e.flushing=false
 if not ran then Inventory.Log('ERROR','Layout checkpoint raised');return false,'database_error' end
 if ok then
  committedLayout[id]={revision=e.current.revision,token=e.current.layoutVersion}
  layouts[id]=nil
  return true
 end
 if why~='database_error' and why~='busy' then
  -- Another durable writer changed the bag or the layout was rejected. Only the arrangement is lost;
  -- never overwrite the new assets or attempt to replay a stale layout.
  layouts[id]=nil;committedLayout[id]=nil
  Inventory.Log('WARN','Satchel layout changed concurrently or was rejected; reload required')
  return false,'conflict'
 end
 return false,why
end
function Inventory.Load(id)
 local ok,why=Inventory.FlushLayout(id);if not ok then return false,why end
 local loaded,box=loadRaw(id);if not loaded then return false,box end
 return true,decorate(box)
end
function Inventory.LoadLayout(id)
 local e=layouts[id]
 if e then return true,copy(e.current) end
 return Inventory.Load(id)
end
function Inventory.LayoutMatches(id,revision,token)
 local e=layouts[id];local c=committedLayout[id]
 if e then return revision==e.current.revision and token==e.current.layoutVersion end
 if c and revision==c.revision then return token==c.token end
 return token==nil
end
function Inventory.Arrange(id,action,d,guard)
 local e=layouts[id]
 if e and (e.flushing or e.attempted) then return false,'busy' end
 local loaded,box=Inventory.LoadLayout(id)
 if not loaded then return false,box end
 if layouts[id]~=e then return false,'conflict' end
 if guard and not guard() then return false,'character' end
 if box.kind~='player' or box.revision~=d.revision or not Inventory.LayoutMatches(id,d.revision,d.layoutVersion) then return false,'conflict' end
 local before=copy(box)
 local ok,why
 if action=='sort' then
  local ordered=Inventory.Present(box).slots
  table.sort(ordered,function(a,b)return a.item==b.item and a.slot<b.slot or a.item<b.item end)
  local packed={};for i,row in ipairs(ordered)do packed[i]=box.slots[row.slot]end
  box.slots=packed;ok=true
 else
  ok,why=Inventory.Move(box,d.slot,d.target,d.quantity,action=='split')
 end
 if not ok then return false,why end
 -- Re-check conservation including unique instances and exact metadata.
 local function total(b)
  local sums={}
  for _,s in pairs(b.slots)do
   local k=json.encode({s.item,s.metadata,s.instance or false})
   sums[k]=(sums[k] or 0)+s.quantity
  end
  return sums
 end
 local a,z=total(before),total(box)
 for k,n in pairs(a)do if z[k]~=n then return false,'invalid_request' end end
 for k,n in pairs(z)do if a[k]~=n then return false,'invalid_request' end end
 if not e then
  local op=Inventory.Uuid();if not op then return false,'database_error' end
  -- Preserve the exact original SQL snapshot; no DB revision bump per move.
  before.layoutVersion=nil
  originals[before]=originals[box]
  if not originals[before] then return false,'conflict' end
  e={base=before,key='layout:'..op,fingerprint='layout:'..op,created=os.time(),count=0}
  layouts[id]=e
 end
 e.count=e.count+1
 box.revision=e.base.revision+1
 box.layoutVersion=e.key..':'..e.count
 e.current=box
 return true,Inventory.Present(box,true)
end
local function commitContainers(key,actor,fingerprint,routine,...)
 for _,c in ipairs({...})do
  if layouts[c.id] then
   local ok,why=Inventory.FlushLayout(c.id);if not ok then return false,why end
   -- The caller loaded the old canonical revision before a layout edit.
   -- Reject and let the existing retry path load the new slot positions.
   return false,'conflict'
  end
 end
 return commitRaw(key,actor,fingerprint,routine,...)
end
local flushRequested={}
AddEventHandler('frontier:playerUnloaded',function(p)
 if type(p)=='table' and type(p.frontierCharacterId)=='string' then flushRequested['p_'..p.frontierCharacterId]=true end
end)
AddEventHandler('frontier:state:flush',function()
 for id in pairs(layouts)do flushRequested[id]=true end
end)
CreateThread(function()
 while true do
  Wait(5000)
  for id,e in pairs(layouts)do
   if flushRequested[id] or os.time()-e.created>=(InventoryConfig.LayoutCheckpointSeconds or 300) then
    local ok,why=Inventory.FlushLayout(id)
    if ok or why=='conflict' then flushRequested[id]=nil end
   end
  end
  for id in pairs(flushRequested)do if not layouts[id]then flushRequested[id]=nil end end
 end
end)
RegisterCommand('frontierlayoutstatus',function(src)
 if src~=0 then return end
 local n=0;for id,e in pairs(layouts)do n=n+1;print(('[frontier_inventory] pending layout %s edits=%d attempted=%s'):format(id,e.count,tostring(e.attempted)))end
 print(('[frontier_inventory] %d pending satchel checkpoints'):format(n))
end,false)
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
