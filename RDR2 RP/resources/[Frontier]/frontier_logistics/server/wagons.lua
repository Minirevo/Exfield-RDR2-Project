
local L = LogisticsRuntime
local C = L.C

local function modelHash(name)
    return GetHashKey(name) & 0xffffffff
end

local function setWagonState(w, state, p, h)
    L.U(
        'UPDATE fl_wagons SET state=?,x=?,y=?,z=?,heading=?,updated_at=? WHERE id=?',
        {state, p.x, p.y, p.z, h or 0, L.now(), w.id}
    )
end

local function delete(entity)
    if entity and entity ~= 0 and DoesEntityExist(entity) then
        pcall(DeleteEntity, entity)
    end
end

local function cleanup(id)
    local e = L.entities[id]
    L.entities[id] = nil

    if e then
        for _, h in ipairs(e.horses or {}) do
            delete(h)
        end

        delete(e.vehicle)
    end
end

function L.retireEmploymentWagon(id)
 if L.spawnStatus then L.spawnStatus[id]=nil end
 local lease=L.leases[id]
 if lease and lease.token and lease.src then TriggerClientEvent(L.E..'spawnCancelled',lease.src,lease.token) end
 L.leases[id]=nil
 if L.spawnModes then L.spawnModes[id]=nil end
 cleanup(id)
end

-- =========================================================
-- HORSE OWNERSHIP AND ASSIGNMENT
-- =========================================================

local assignmentSignatures={}
function L.assignmentState()
 local players=L.Core:GetPlayers()
 if not next(players) then assignmentSignatures={};return end
 local rows=L.Snapshot('SELECT horse_id,character_id FROM fl_harnesses ORDER BY character_id,horse_id')
 local byCharacter={}
 for _,h in ipairs(rows)do
  local a=byCharacter[h.character_id] or {};a[#a+1]=tostring(h.horse_id);byCharacter[h.character_id]=a
 end
 local online={}
 for _,p in pairs(players)do
  local a=byCharacter[p.frontierCharacterId] or {};local signature=p.frontierCharacterId..':'..table.concat(a,':')
  online[p.source]=true
  if assignmentSignatures[p.source]~=signature then
   local assigned={};for _,id in ipairs(a)do assigned[id]=true end
   Player(p.source).state:set('frontierHarnesses',assigned,true);assignmentSignatures[p.source]=signature
  end
 end
 for src in pairs(assignmentSignatures)do if not online[src] then assignmentSignatures[src]=nil end end
end

function L.assign(src, w, ids)
    L.check(
        w
        and L.right(src, w, 'trade')
        and w.state == 'stored'
        and L.storageYard(src)
        and not (w.rental_id and w.rental_id~='')
        and not L.wagonBusy(w.id),
        'Store wagon at a stable first'
    )
    local yard=L.storageYard(src)
    L.check(not yard.horseOnly and (not yard.private or yard.work),'Stable work permission required')
    if L.transportListed then L.check(not L.transportListed(w.id),'Cancel the active listing first') end
    L.check(not w.stable_id or w.stable_id=='' or w.stable_id==yard.id,'Visit the wagon home stable first')

    L.check(
        type(ids) == 'table'
        and (
            #ids == 0
            or #ids == C.Wagons[w.model].horses
        ),
        'Select exactly '..C.Wagons[w.model].horses..
        ' horses, or clear assignment'
    )

    L.check(GetResourceState('frontier_horses')=='started','Start Frontier Horses')
    local ok,why=exports.frontier_horses:AssignDraftTeam(src,w.id,ids)
    L.check(ok,why)

    L.assignmentState()

    TriggerClientEvent(
        L.E..'dismissAssigned',
        src
    )
end

-- =========================================================
-- SPAWN STATUS AND LEASES
-- =========================================================

local function spawnStatus(id, message, src)
    if not id then
        print(
            '[frontier_logistics/spawn] Missing wagon ID: '..
            tostring(message)
        )
        return
    end

    L.spawnStatus = L.spawnStatus or {}

    local old = L.spawnStatus[id]

    L.spawnStatus[id] = message

    if old ~= message then
        print(
            ('[frontier_logistics/spawn] %s: %s'):format(
                id,
                message
            )
        )

        if src then
            L.tell(src, message)
        end
    end
end

function L.spawnLease(w, src)
    if not w or not w.id then
        return
    end

    src = tonumber(src)

    if not src then
        return
    end

    if L.entities[w.id]
        or L.leases[w.id]
        or not C.EnabledModels[w.model]
        or w.state ~= 'world' then

        return
    end

    local a = L.assignments(w.id,w)

    if #a ~= C.Wagons[w.model].horses then
        spawnStatus(
            w.id,
            'Missing assigned horses',
            src
        )
        return
    end

    if w.owner_type=='employment' and not (L.employmentAuthorized and L.employmentAuthorized(src,w.owner_id,w.id)) then return end
    for _, h in ipairs(a) do
        if w.owner_type~='employment' and (GetResourceState('frontier_horses')~='started'
            or not exports.frontier_horses:ValidateDraft(tostring(h.horse_id),w.id,h.model)) then
            spawnStatus(
                w.id,
                'Assigned horse ownership/model no longer matches',
                src
            )

            return
        end
    end

    local ticket = L.uuid()

    L.spawnModes = L.spawnModes or {}

    local lease = {
        id = w.id,
        token = ticket,
        src = src,
        untilTime = L.now() + C.SpawnLeaseSeconds,
        model = w.model,

        x = tonumber(w.x) + 0.0,
        y = tonumber(w.y) + 0.0,
        z = tonumber(w.z) + 0.0,
        heading = tonumber(w.heading) + 0.0,

        horses = a,
        employment = w.owner_type=='employment' and w.owner_id or nil,
        networkWagon = L.spawnModes[w.id] == true
    }

    L.leases[w.id] = lease

    spawnStatus(
        w.id,
        'Spawning wagon and assigned horses...',
        src
    )

    TriggerClientEvent(
        L.E..'spawn',
        src,
        lease
    )
end

-- =========================================================
-- RECEIVE CLIENT NETWORK ACKNOWLEDGEMENT
-- =========================================================

RegisterNetEvent(L.E..'spawnAck', function(
    id,
    token,
    net,
    horseNets,
    models
)
    local src = tonumber(source)

    if not L.id(id) or not src then
        return
    end

    local lease = L.leases[id]
    local registered = L.entities[id]

    -- Replay an already successful acknowledgement.

    if registered
        and registered.token == token
        and registered.spawnSource == src
        and registered.net == net
        and DoesEntityExist(registered.vehicle) then

        TriggerClientEvent(
            L.E..'spawnAccepted',
            src,
            token
        )

        return
    end

    if not lease
        or tonumber(lease.src) ~= src
        or lease.token ~= token
        or lease.untilTime < L.now() then

        return
    end

    if type(net) ~= 'number'
        or net % 1 ~= 0
        or net <= 0
        or net > 65535
        or type(horseNets) ~= 'table'
        or #horseNets ~= #lease.horses
        or type(models) ~= 'table'
        or #models ~= #lease.horses + 1 then

        spawnStatus(
            id,
            'Invalid spawn acknowledgement payload',
            src
        )

        return
    end

    local seen = {}
    seen[net] = true

    for _, n in ipairs(horseNets) do
        if type(n) ~= 'number'
            or n % 1 ~= 0
            or n <= 0
            or n > 65535
            or seen[n] then

            spawnStatus(
                id,
                'Invalid or duplicate draft network ID',
                src
            )

            return
        end

        seen[n] = true
    end

    for _, m in ipairs(models) do
        if type(m) ~= 'number'
            or m % 1 ~= 0
            or m == 0
            or m < -2147483648
            or m > 4294967295 then

            spawnStatus(
                id,
                'Invalid client model hash',
                src
            )

            return
        end
    end

    if lease.ack then
        return
    end

    lease.ack = {
        src = src,
        net = net,
        horseNets = horseNets,
        models = models
    }

    spawnStatus(
        id,
        'Server received wagon team; checking network entities',
        src
    )
end)

-- =========================================================
-- SERVER ENTITY VALIDATION
-- =========================================================

local function validateTeamEntity(
    net,
    src,
    lease,
    expected,
    clientModel,
    kind,
    label,
    radius
)
    local entity = NetworkGetEntityFromNetworkId(net)

    L.check(
        entity
        and entity ~= 0
        and DoesEntityExist(entity),
        label..' net='..tostring(net)..
        ' not yet visible to server'
    )

    local actualType = GetEntityType(entity)

    L.check(
        actualType == kind,
        label..' entity type='..tostring(actualType)..
        ' expected='..tostring(kind)
    )

    local actualOwner = tonumber(
        NetworkGetEntityOwner(entity)
    )

    L.check(
        actualOwner == tonumber(src),
        label..' network owner='..tostring(actualOwner)..
        ' expected='..tostring(src)
    )

    if type(GetEntityRoutingBucket) == 'function' then
        L.check(
            GetEntityRoutingBucket(entity) == 0,
            label..' outside world routing bucket'
        )
    end

    local serverModel = GetEntityModel(entity)

    local ok, fallback = L.R.networkModel(
        serverModel,
        expected,
        clientModel,
        kind == 1
    )

    L.check(
        ok,
        label..' server model='..tostring(serverModel)..
        ' expected='..tostring(expected)..
        ' client='..tostring(clientModel)
    )

    local p = GetEntityCoords(entity)
    local distance = L.dist(p, lease)

    if not (distance <= radius) then
        lease.positionFailure = true

        error(
            (
                '%s distance from lease=%.1f | '..
                'server=(%.1f, %.1f, %.1f) '..
                'expected=(%.1f, %.1f, %.1f)'
            ):format(
                label,
                distance,
                p.x,
                p.y,
                p.z,
                lease.x,
                lease.y,
                lease.z
            ),
            0
        )
    end

    print(
        (
            '[frontier_logistics/spawn] %s validated: '..
            'entity=%s net=%s distance=%.2f'
        ):format(
            label,
            tostring(entity),
            tostring(net),
            distance
        )
    )

    -- IMPORTANT: Return the validated entity handle.

    return entity, fallback
end

-- =========================================================
-- REGISTER COMPLETE WAGON TEAM
-- =========================================================

local function registerTeam(id, lease)
    L.check(
        L.id(id),
        'Invalid wagon registration ID'
    )

    L.check(
        lease
        and lease.ack
        and L.leases[id] == lease
        and not L.entities[id]
        and lease.untilTime >= L.now(),
        'Spawn lease expired'
    )

    local ack = lease.ack
    local src = tonumber(ack.src)

    L.check(
        src,
        'Missing spawn player'
    )

    L.check(
        L.near(src, lease, C.StreamDistance),
        'Spawn player left saved location or world'
    )

    if lease.employment then L.check(L.employmentAuthorized(src,lease.employment,id),'Employment wagon lease ended') end

    -- Validate wagon.

    local v = validateTeamEntity(
        ack.net,
        src,
        lease,
        modelHash(lease.model),
        ack.models[1],
        2,
        'Wagon',
        15
    )

    L.check(
        v and v ~= 0,
        'Wagon validation returned no entity handle'
    )

    local horses = {}
    local unverified = {}
    local seen = {}

    seen[v] = true

    -- Validate every assigned horse.

    for i, n in ipairs(ack.horseNets) do
        local assigned = lease.horses[i]

        L.check(
            assigned
            and assigned.model
            and assigned.horse_id
            and assigned.slot_no ~= nil,
            'Missing assigned horse record at index '..i
        )

        local h, fb = validateTeamEntity(
            n,
            src,
            lease,
            modelHash(assigned.model),
            ack.models[i + 1],
            1,
            'Horse slot '..tostring(assigned.slot_no),
            25
        )

        L.check(
            h and h ~= 0,
            'Horse validation returned no entity handle'
        )

        L.check(
            not seen[h],
            'Duplicate resolved entity'
        )

        seen[h] = true
        horses[i] = h

        if fb then
            unverified[#unverified + 1] =
                tostring(assigned.slot_no)
        end
    end

    L.check(
        #horses == #lease.horses,
        'Incomplete draft team'
    )

    -- Prevent reusing an entity registered to another wagon.

    for _, other in pairs(L.entities) do
        if other.vehicle then
            L.check(
                not seen[other.vehicle],
                'Vehicle already assigned to another wagon'
            )
        end

        for _, h in ipairs(other.horses or {}) do
            L.check(
                not seen[h],
                'Horse already assigned to another wagon'
            )
        end
    end

    print(
        '[frontier_logistics/spawn] All team entities validated'
    )

    -- Publish horse state.

    for i, h in ipairs(horses) do
        local assigned = lease.horses[i]

        Entity(h).state:set(
            'frontierDraftHorse',
            {
                wagon = id,
                horse = assigned.horse_id
            },
            true
        )
    end

    -- Publish wagon registration state.

    Entity(v).state:set(
        'frontierWagonId',
        id,
        true
    )

    -- Publish the exact server-validated harness membership, never create
    -- new horses in a streaming observer's client.
    local draft={}
    for i,assigned in ipairs(lease.horses) do
        draft[i]={slot=tonumber(assigned.slot_no),net=ack.horseNets[i]}
    end
    Entity(v).state:set('frontierDraftTeam',draft,true)

    -- Preserve network entities after owner migration.

    if type(SetEntityOrphanMode) == 'function' then
        pcall(SetEntityOrphanMode, v, 2)

        for _, h in ipairs(horses) do
            pcall(SetEntityOrphanMode, h, 2)
        end
    end

    -- Register the verified wagon.

    L.entities[id] = {
        vehicle = v,
        horses = horses,
        net = ack.net,
        seen = L.now(),
        lastSave = L.now(),
        token = lease.token,
        spawnSource = src,
        publishPending = true
    }

    L.leases[id] = nil

    if L.spawnModes then
        L.spawnModes[id] = nil
    end

    TriggerClientEvent(
        L.E..'spawnAccepted',
        src,
        lease.token
    )

    local suffix = ''

    if #unverified > 0 then
        suffix =
            ' (RedM horse model unavailable on server, slots '..
            table.concat(unverified, ',')..
            '; client model matched)'
    end

    spawnStatus(
        id,
        'Wagon registered and ready'..suffix,
        src
    )
end

-- =========================================================
-- REGISTRATION WORKER
-- =========================================================

CreateThread(function()
    while true do
        Wait(200)

        if L.ready and not L.busy then
            L.run(nil, function()

                for id, lease in pairs(L.leases) do
                    if lease.ack
                        and lease.untilTime >= L.now() then

                        local src = lease.ack.src

                        local ok, why = xpcall(
                            function()
                                registerTeam(id, lease)
                            end,
                            function(err)
                                if debug and debug.traceback then
                                    return debug.traceback(
                                        tostring(err),
                                        2
                                    )
                                end

                                return tostring(err)
                            end
                        )

                        if not ok then
                            local message =
                                'Registration pending: '..tostring(why)

                            if (L.spawnStatus or {})[id] ~= message then
                                spawnStatus(
                                    id,
                                    message,
                                    src
                                )
                            end
                        end
                    end
                end
            end)
        end
    end
end)

-- =========================================================
-- FAILED SPAWN HANDLING
-- =========================================================

RegisterNetEvent(L.E..'spawnFailed', function(
    id,
    token,
    why
)
    local src = tonumber(source)

    if not L.id(id) then
        return
    end

    local a = L.leases[id]

    if a
        and tonumber(a.src) == src
        and a.token == token then

        a.ack = nil
        a.untilTime = L.now() + 8

        local previous = (L.spawnStatus or {})[id] or ''

        L.spawnModes = L.spawnModes or {}

        local alternate = ''

        if a.positionFailure
            and not a.networkWagon then

            L.spawnModes[id] = true

            alternate =
                ' | next attempt: network-first wagon, local horses'

        elseif a.networkWagon then

            L.spawnModes[id] = nil

            alternate =
                ' | next attempt: local-first wagon'
        end

        spawnStatus(
            id,
            'Spawn failed: '..tostring(why):sub(1, 140)..
            ' | last server check: '..previous:sub(1, 240)..
            alternate,
            src
        )
    end
end)

-- =========================================================
-- DEPLOY WAGON
-- =========================================================


function L.deploy(src,w)
    L.check(
        w
        and L.right(src,w,'trade')
        and w.state=='stored'
        and not L.wagonBusy(w.id),
        'Wagon not deployable'
    )

    local yard=L.storageYard(src)

    L.check(yard and not yard.horseOnly and (not yard.private or yard.work or w.rental),'Approach an authorized transport stable')
    L.check(not w.rental or w.rental.expires>L.now(),'Return the overdue stored rental')
    if L.transportListed then L.check(not L.transportListed(w.id),'Cancel the active listing first') end
    L.check(not w.stable_id or w.stable_id=='' or w.stable_id==yard.id,'Visit the wagon home stable first')

    local p=yard.spawn or yard

    L.check(
        tonumber(w.condition_value)>0,
        'Repair wagon first'
    )

    L.check(
        #L.assignments(w.id,w)==C.Wagons[w.model].horses,
        'Assign draft horses first'
    )

    for _,other in ipairs(
        L.Snapshot("SELECT * FROM fl_wagons WHERE state='world'")
    ) do
        L.check(
            L.dist(other,p)>8,
            'Freight yard spawn occupied'
        )
    end

    setWagonState(w,'world',p,p.heading)

    L.spawnLease(L.wagon(w.id),src)
end


-- =========================================================
-- RETRY EXISTING WAGON
-- =========================================================

function L.retrySpawn(src, w)
    L.check(
        w
        and w.state == 'world'
        and L.right(src, w, 'trade'),
        'Wagon not deployed or unauthorized'
    )

    L.check(
        L.near(src, w, C.StreamDistance),
        'Go to the last saved wagon location first'
    )

    L.check(
        not L.entities[w.id],
        'Wagon already registered; look at its saved location'
    )

    local lease = L.leases[w.id]

    if lease and lease.untilTime >= L.now() then
        return 'Spawn already pending: '..
            tostring(
                (L.spawnStatus or {})[w.id]
                or 'please wait'
            )
    end

    L.leases[w.id] = nil

    L.spawnLease(w, src)

    return 'Spawn retry requested'
end

-- =========================================================
-- STORE WAGON
-- =========================================================

function L.store(src, w)
    L.check(w and L.right(src,w,'trade') and w.state=='world'
        and L.stationary(w) and not L.wagonBusy(w.id),
        'Approach stationary wagon at yard')

    local p = L.point(w)
    local yard = L.storageYard(src)
    L.check(p and yard and L.near(src,p,C.InteractionDistance),
        'Approach stationary wagon at yard')
    L.check(tonumber(w.stolen)==0,'Resolve stolen wagon report first')
    L.check(L.dist(p,yard)<=C.DepotDistance
        or (yard.spawn and L.dist(p,yard.spawn)<=C.DepotDistance),
        'Wagon outside yard')

    local ok, box = L.I:LogisticsRead(L.route(w.id))
    L.check(ok and #L.freight(w.id)==0 and not L.V("SELECT id FROM fl_contracts WHERE wagon_id=? AND state IN ('pay','xp') LIMIT 1",{w.id}),
        'Finish active freight before storing')
    if w.rental then
      L.check(L.rentalReturn(src,w,yard,box),'Rental return pending')
      L.retireEmploymentWagon(w.id);return
    end
    L.check(not yard.horseOnly and (not yard.private or yard.work),'Stable work permission required')
    L.check(L.stableSpace(yard,w.id),'Stable wagon capacity reached')

    L.check(GetResourceState('frontier_horses')=='started','Horse registry unavailable')
    local ok,why=exports.frontier_horses:StoreDraftWagon(src,w.id,yard.id,p,GetEntityHeading(L.entities[w.id].vehicle))
    L.check(ok,why)
    cleanup(w.id)
end

-- =========================================================
-- WAGON DESTRUCTION AND CARGO RECOVERY
-- =========================================================

function L.wreck(w, p)
    if w.state ~= 'world' then
        return
    end

    if w.rental_id and w.rental_id~='' then
        -- Unreliable native zero-health must not destroy leased assets or cargo.
        return
    end
    if w.owner_type=='employment' then
        L.U("UPDATE fl_contracts SET state='fallback',issue='Company wagon lost; NPC fallback' WHERE wagon_id=? AND carrier_type='employment' AND state IN ('pickup','in_transit')",{w.id})
        L.U("UPDATE fl_wagons SET state='stored',condition_value=100,updated_at=? WHERE id=? AND state='world'",{L.now(),w.id})
        L.retireEmploymentWagon(w.id);return
    end
    local id = L.uuid()

    local statements = {
        {
            query = [[
                UPDATE fl_wagons
                SET state='wreck_pending',
                    x=?,y=?,z=?,updated_at=?
                WHERE id=?
                AND state='world'
            ]],

            values = {
                p.x,
                p.y,
                p.z,
                L.now(),
                w.id
            }
        },

        {
            query = [[
                INSERT INTO fl_crates
                (
                    id,
                    wagon_id,
                    x,y,z,
                    state,
                    created_at
                )
                VALUES(?,?,?,?,?,'pending',?)
            ]],

            values = {
                id,
                w.id,
                p.x,
                p.y,
                p.z,
                L.now()
            }
        },

        {
            query = [[
                UPDATE fl_contracts
                SET state='wreck',
                    issue='Wagon destroyed'
                WHERE wagon_id=?
                AND state='in_transit'
            ]],

            values = {w.id}
        },

        {
            query = [[
                UPDATE fl_contracts
                SET state='return',
                    issue='Wagon destroyed before pickup'
                WHERE wagon_id=?
                AND state='pickup'
            ]],

            values = {w.id}
        },

        {
            query = [[
                INSERT INTO fl_jobs
                (
                    id,
                    kind,
                    actor,
                    wagon_id,
                    state,
                    payload,
                    created_at
                )
                VALUES(?,'wreck',?,?,'wreck',?,?)
            ]],

            values = {
                id,
                w.owner_id,
                w.id,
                json.encode({
                    crate = id
                }),
                L.now()
            }
        }
    }

    L.check(
        MySQL.transaction.await(statements),
        'Could not journal destruction'
    )

    cleanup(w.id)
end

-- =========================================================
-- PERSISTENT WORLD WORKER
-- =========================================================

function L.checkpointWagon(id,e,p,heading)
 if not e.savedPoint then return end
 local wear=math.floor(e.wear or 0)
 local moved=L.dist(e.savedPoint,p)>=1 or math.abs((e.savedPoint.heading or 0)-heading)>=2
 if not moved and wear==0 then e.lastSave=L.now();return end
 local count=L.U([[UPDATE fl_wagons SET x=?,y=?,z=?,heading=?,updated_at=?,condition_value=GREATEST(1,condition_value-?)
 WHERE id=? AND state='world']],{p.x,p.y,p.z,heading,L.now(),wear,id})
 if count and count>0 then
  e.savedPoint={x=p.x,y=p.y,z=p.z,heading=heading}
  e.wear=(e.wear or 0)-wear;e.lastSave=L.now()
  if wear>0 then e.publishPending=true end
 end
end
function L.flushWorld()
 for id,e in pairs(L.entities)do
  if e.vehicle and DoesEntityExist(e.vehicle) and e.savedPoint then
   local p=GetEntityCoords(e.vehicle)
   L.checkpointWagon(id,e,p,GetEntityHeading(e.vehicle))
  end
 end
end
function L.worldTick()
    local players = L.Core:GetPlayers()
    local nearbyPlayers=FrontierImpound and FrontierImpound.players() or {}

    for _, w in ipairs(
        L.Q("SELECT * FROM fl_wagons WHERE state='world'")
    ) do

        local e = L.entities[w.id]

        if e
            and e.vehicle
            and DoesEntityExist(e.vehicle) then

            -- Publish initial cargo state.

            if e.publishPending then
                local ok, why = pcall(
                    L.broadcastWagon,
                    w
                )

                if ok then
                    e.publishPending = nil
                else
                    spawnStatus(
                        w.id,
                        'Registered; cargo state pending: '..
                        tostring(why)
                    )
                end
            end

            local p = L.point(w)

            -- RedM server health may report zero for a live wagon.
            -- Automatic wreck detection is disabled until independently verified.
            -- Position persistence must continue even if health is unavailable.
            if p then
                if FrontierImpound and (w.owner_type=='character' or w.owner_type=='company') and (not w.rental_id or w.rental_id=='') and tonumber(w.stolen)==0 and GetEntityRoutingBucket(e.vehicle)==0 then
                    local action,zone
                    e.impound,action,zone=FrontierImpound.observe(e.impound,p,GetEntitySpeed(e.vehicle),FrontierImpound.attended(p,nearbyPlayers),L.now())
                    if action then
                        local locked=false;for _,t in pairs(L.lockTests)do if t.wagon==w.id then locked=true;break end end
                        if locked or L.wagonBusy(w.id) or #L.freight(w.id)>0 or L.V("SELECT id FROM fl_contracts WHERE wagon_id=? AND state IN ('pay','xp') LIMIT 1",{w.id}) or L.transportListed(w.id) then e.impound=nil
                        else
                            local yard=FrontierImpound.nearest(p,C.Depots)
                            if yard then
                                local function inform(message)
                                    for _,player in pairs(players)do if L.right(player.source,w,'trade') then L.tell(player.source,message) end end
                                end
                                if action=='warn' then inform('Your unattended wagon will be impounded in 5 minutes. Recovery: '..yard.name)
                                elseif not FrontierImpound.attended(p,FrontierImpound.players()) and GetEntitySpeed(e.vehicle)<=.35 then
                                    L.checkpointWagon(w.id,e,p,GetEntityHeading(e.vehicle))
                                    local dest=yard.spawn or yard
                                    local ok,why=exports.frontier_horses:ImpoundDraftWagon(w.id,yard.id,dest,dest.heading or yard.heading or 0)
                                    if ok then
                                        cleanup(w.id);L.assignmentState()
                                        inform('Your wagon was impounded. Cargo and team are safe at '..yard.name..'.')
                                        print('[frontier_logistics] Impounded '..w.id..' to '..yard.id)
                                        goto nextWagon
                                    else e.impound=nil;print('[frontier_logistics] Impound skipped: '..tostring(why)) end
                                end
                            end
                        end
                    end
                else e.impound=nil end
                if type(GetEntityHealth)=='function' and not e.healthWarning then
                    local ok,health = pcall(GetEntityHealth,e.vehicle)
                    if ok and type(health)=='number' and health<=0 then
                        print('[frontier_logistics] Wagon '..w.id..
                            ' reported zero health. Automatic destruction ignored.')
                        e.healthWarning = true
                    end
                end

                local previous=e.lastPoint or w
                local travelled=L.dist(previous,p)
                if travelled>=1 then
                    e.wear=(e.wear or 0)+travelled/5000*(1.25-(tonumber(w.quality) or 50)/200)
                    e.lastPoint={x=p.x,y=p.y,z=p.z}
                end
                e.savedPoint=e.savedPoint or {x=w.x,y=w.y,z=w.z,heading=w.heading}
                local heading=GetEntityHeading(e.vehicle)
                if L.now()-e.lastSave>=300 then
                    L.checkpointWagon(w.id,e,p,heading)
                end
            end

        elseif e then
		
			
			print(
				'[frontier_logistics] Wagon '..
				w.id..
				' lost its network entity. Attempting recovery.'
			)

            -- Network entity disappeared.
            -- Preserve cargo and the last saved position.

            cleanup(w.id)

            L.leases[w.id] = {
                untilTime = L.now() + 10
            }

        else

            local lease = L.leases[w.id]

            if lease and lease.untilTime < L.now() then

                if lease.positionFailure
                    and not lease.networkWagon then

                    L.spawnModes = L.spawnModes or {}
                    L.spawnModes[w.id] = true
                end

                L.leases[w.id] = nil
                lease = nil
            end

            if not lease then
                for _, p in pairs(players) do

                    if (w.owner_type~='employment' or (L.employmentAuthorized and L.employmentAuthorized(p.source,w.owner_id,w.id))) and L.near(
                        p.source,
                        w,
                        C.StreamDistance
                    ) then

                        L.spawnLease(w, p.source)

                        break
                    end
                end
            end
        end
        ::nextWagon::
    end

    -- One cached world projection, not a spatial SQL query for every player.
    local rows=next(players) and L.Snapshot("SELECT id,x,y,z FROM fl_crates WHERE state='available'") or {}
    for _,p in pairs(players)do
        local pos=L.pos(p.source)
        local visible={}
        if pos then
            for _, c in ipairs(rows) do

                if L.dist(c, pos) <= C.StreamDistance then
                    visible[#visible + 1] = c
                end
            end
        end

        TriggerClientEvent(
            L.E..'crates',
            p.source,
            visible
        )
    end
end

-- =========================================================
-- RESOURCE CLEANUP
-- =========================================================

function L.stopWorld()
    for id in pairs(L.entities) do
        cleanup(id)
    end
end

-- =========================================================
-- VORP STABLES INTEGRATION
-- =========================================================

exports('HorseAssigned', function(horse)
    if GetInvokingResource() ~= 'vorp_stables' then
        return true
    end

    if not L.ready then
        return true
    end

    return L.V(
        'SELECT horse_id FROM fl_harnesses WHERE horse_id=?',
        {tostring(horse)}
    ) ~= nil
end)
