local C,R=PropertyConfig,PropertyRules
local E='frontier_property:'
local objects,markers={},{}
local constructionWork=nil
local world={claims={},objects={},markers={}}
local interior,preview,inside,focused=nil,nil,nil,false
local pendingMenu,menuSequence=nil,0
local venueEdit,venueLabels=nil,{}
local furnitureMode=nil
local function notice(msg) if GetResourceState('frontier_hud')=='started' then TriggerEvent('frontier_hud:notify','Property',tostring(msg)) else FrontierChat({args={'Frontier Property',msg}}) end end
local function close()
    pendingMenu=nil
    if focused then SetNuiFocus(false,false); focused=false end
    SendNUIMessage({type='close'})
end
local function action(a,d) TriggerServerEvent(E..'action',a,d or {}) end
local function releaseVenueEdit(send)
 venueEdit=nil;venueLabels={}
 if GetResourceState('frontier_interaction')=='started'then pcall(function()exports.frontier_interaction:Exclusive(false)end)end
 if send then action('venueEnd')end
end
RegisterNetEvent(E..'venueEdit',function(d)
 if source~=65535 then return end
 if not d then releaseVenueEdit(false);return end
 if type(d)~='table' or not R.point(d.center) or type(d.sid)~='string' or type(d.fid)~='string'then return end
 local first=not venueEdit
 d.links=d.links or {};d.occupied=d.occupied or {};d.untilAt=GetGameTimer()+math.min(900,tonumber(d.seconds)or 900)*1000
 furnitureMode=nil;venueEdit=d
 if first then notice('Link furniture: look at a nearby object and press G. /propertyentrance sets the entrance; /propertyfinish exits. Changes save immediately.')end
end)
RegisterNetEvent(E..'furnitureMode',function(d)
 if source~=65535 or type(d)~='table' or not R.point(d.center) or not R.finite(d.radius) then return end
 if venueEdit then releaseVenueEdit(true)end
 close();furnitureMode={sid=d.sid,center=d.center,radius=d.radius,untilAt=GetGameTimer()+600000}
 notice('Furniture editing enabled. Use /propertyedit or Finish editing to exit.')
end)
RegisterCommand('propertyedit',function()
 if furnitureMode then furnitureMode=nil;notice('Furniture editing disabled.')else action('furnitureMode',{})end
end,false)
local function atShop(pos,s)
    if GetResourceState('frontier_shops')=='started' then return false end
    return (pos.x-s.x)^2+(pos.y-s.y)^2<=C.ShopDistance^2 and math.abs(pos.z-s.z)<=C.ShopHeightTolerance
end
local function remove(o) if o and DoesEntityExist(o) then DeleteEntity(o) end end
local function model(name)
    local h=GetHashKey(name)
    if not IsModelValid(h) then return end
    RequestModel(h,false)
    local deadline=GetGameTimer()+3500
    while not HasModelLoaded(h) and GetGameTimer()<deadline do Wait(10) end
    if HasModelLoaded(h) then return h end
    SetModelAsNoLongerNeeded(h)
end
-- Terrain is streamed client-side. Never freeze a camp prop at an unverified height.
local function groundAt(x,y,z)
    RequestCollisionAtCoord(x+0.0,y+0.0,z+0.0)
    local ok,height=GetGroundZFor_3dCoord(x+0.0,y+0.0,z+5.0,false)
    if ok and R.finite(height) and math.abs(height-z)<=C.GroundSearchTolerance then return height end
end
-- A model (visual) and its collision (physics) are separate streaming requests.
-- Don't stall the entire placed-object loop waiting on a collision native before
-- the object exists. Request early; retry pending models when a player is nearby.
local collisionWarnings={}
local COLLISION_GRACE_MS=8000
local function requestObjectCollision(h,x,y,z)
    RequestCollisionAtCoord(x+0.0,y+0.0,z+0.0)
    local loaded=HasCollisionForModelLoaded(h)
    if loaded~=true and loaded~=1 then RequestCollisionForModel(h) end
end
local function refreshObjectCollision(o,near,now)
    local c=o.collision or {};o.collision=c
    if not near then c.nearSince=nil;c.pendingSince=nil;c.nextRequest=nil;c.lastReady=nil;return end
    local hash=GetEntityModel(o.handle)
    local first=not c.nearSince
    if first then c.nearSince=now;c.nextRequest=now end
    local loaded=HasCollisionForModelLoaded(hash);local ready=loaded==true or loaded==1
    local name=o.modelName or o.data.model
    if ready then
        if not c.lastReady then
            SetEntityCollision(o.handle,true,true)
            if collisionWarnings[hash] then
                print(('[frontier_property] Collision streaming confirmed: %s (%s)'):format(name,hash))
                collisionWarnings[hash]=nil
            end
        end
        c.pendingSince=nil
    else
        c.pendingSince=c.pendingSince or now
        if now-c.pendingSince>=COLLISION_GRACE_MS and not collisionWarnings[hash] then
            collisionWarnings[hash]=true
            print(('[frontier_property] Model loaded; collision still unconfirmed after %ds nearby: %s (%s). Check physical collision in game.'):format(COLLISION_GRACE_MS/1000,name,hash))
        end
    end
    -- Reapply on entry or readiness transition; only request streaming periodically.
    -- A false native result can also be a prop without a collision mesh. It does
    -- not warrant deleting a successfully spawned model or changing its geometry.
    if first and not ready then SetEntityCollision(o.handle,true,true) end
    if now>=(c.nextRequest or 0) then
        local p=o.actual or GetEntityCoords(o.handle)
        requestObjectCollision(hash,p.x,p.y,p.z)
        c.nextRequest=now+(not ready and now-c.pendingSince<COLLISION_GRACE_MS and 750 or 5000)
    end
    c.lastReady=ready
end
-- Loading an archetype does not guarantee that the engine can create it.
-- Only cache successfully created entities, never a catalogue-only hit.
local resolvedModels={}
local function modelCandidates(d)
    local f=d.furnitureItem and C.Furniture[d.furnitureItem]
    local key=d.furnitureItem or d.model
    local candidates,seen={},{}
    local function add(name)
        if type(name)=='string' and name~='' and not seen[name] then
            candidates[#candidates+1]=name;seen[name]=true
        end
    end
    add(resolvedModels[key])
    add(d.model)
    if f then
        add(f.model)
        for _,name in ipairs(f.modelAlternatives or {})do add(name) end
    end
    return candidates,key,f
end
local function resolveModel(d)
    for _,name in ipairs(modelCandidates(d))do
        local h=model(name)
        if h then return h,name end
    end
end
-- RedM object creation has distinct signatures for offset/no-offset. Doors
-- may reject the ordinary static creation route, despite HasModelLoaded.
-- Keep every attempt LOCAL (server remains the only source of door state);
-- immediately freeze the first real handle. Try compatibility modes only
-- for door kits, since regular furniture already works.
local doorCreationModes={
    {name='object',offset=true,dynamic=false,p7=false,p8=false},
    {name='no-offset',dynamic=false,p7=false},
    {name='no-offset/p7',dynamic=false,p7=true},
    {name='object/p7',offset=true,dynamic=false,p7=true,p8=false},
    {name='object/p8',offset=true,dynamic=false,p7=false,p8=true},
    {name='object/p7+p8',offset=true,dynamic=false,p7=true,p8=true},
    {name='no-offset/dynamic',dynamic=true,p7=false},
    {name='no-offset/dynamic+p7',dynamic=true,p7=true},
    {name='object/dynamic',offset=true,dynamic=true,p7=false,p8=false},
    {name='object/dynamic+p7',offset=true,dynamic=true,p7=true,p8=false},
    {name='object/dynamic+p8',offset=true,dynamic=true,p7=false,p8=true},
    {name='object/dynamic+p7+p8',offset=true,dynamic=true,p7=true,p8=true},
}
local doorModes={}
local function createObject(h,x,y,z,door)
    if not door then
        local o=CreateObject(h,x,y,z,false,false,false,false,false)
        if o and o~=0 and DoesEntityExist(o) then return o,'object' end
        return nil
    end
    local tried={}
    local function attempt(m)
        if not m or tried[m.name] then return end
        tried[m.name]=true
        local native=m.offset and CreateObject or CreateObjectNoOffset
        if type(native)~='function' then return end
        local ok,o
        if m.offset then
            ok,o=pcall(native,h,x,y,z,false,false,m.dynamic,m.p7,m.p8)
        else
            ok,o=pcall(native,h,x,y,z,false,false,m.dynamic,m.p7)
        end
        if ok and o and o~=0 and DoesEntityExist(o) then
            doorModes[h]=m
            return o,m.name
        end
    end
    local o,method=attempt(doorModes[h])
    if o then return o,method end
    for _,m in ipairs(doorCreationModes)do
        o,method=attempt(m)
        if o then return o,method end
    end
    doorModes[h]=nil
end
local spawn
local scanning=false
RegisterCommand('propertymodels',function(_,args)
    local mode=args and args[1] and args[1]:lower() or 'all'
    if mode=='collision' then
        local found,ready,unconfirmed={},0,0
        local pos=GetEntityCoords(PlayerPedId())
        for _,o in pairs(objects) do
            if DoesEntityExist(o.handle) then
                local p=GetEntityCoords(o.handle)
                local dist=(pos.x-p.x)^2+(pos.y-p.y)^2+(pos.z-p.z)^2
                if dist<60^2 then
                    local hash=GetEntityModel(o.handle)
                    if not found[hash] then
                        found[hash]=true
                        local loaded=HasCollisionForModelLoaded(hash)
                        local ok=loaded==true or loaded==1
                        if ok then ready=ready+1 else unconfirmed=unconfirmed+1 end
                        print(('[frontier_property] %s (%s): %s'):format(o.modelName or o.data.model,hash,ok and 'COLLISION NATIVE READY' or 'COLLISION UNCONFIRMED (model spawned)'))
                    end
                end
            end
        end
        notice(('Nearby spawned models: %d collision ready, %d unconfirmed. Details in F8.'):format(ready,unconfirmed))
        return
    end
    if mode~='all' and mode~='retry' and mode~='doors' and mode~='new' and mode~='buildings' then notice('Usage: /propertymodels [retry|collision|doors|new|buildings]');return end
    if mode=='doors' and (preview or focused) then notice('Finish your current placement/menu before testing doors.');return end
    if scanning then return end;scanning=true
    CreateThread(function()
        if mode=='buildings' then
            local good,bad,skipped=0,0,0;local checked={}
            for _,id in ipairs(C.ExpansionBuildings or {}) do
                local e=C.Exteriors[id]
                if not R.exteriorAvailable(e) then skipped=skipped+1;print('[frontier_property] '..id..': OPTIONAL RESOURCE NOT STARTED')
                else
                    local unavailable={}
                    for _,part in ipairs(R.parts(e,C)) do
                        local name=part.model
                        if checked[name]==nil then local h=model(name);checked[name]=h~=nil and h~=false;if h then SetModelAsNoLongerNeeded(h)end;Wait(0)end
                        if not checked[name] then unavailable[#unavailable+1]=name end
                    end
                    if #unavailable==0 then good=good+1;print('[frontier_property] '..id..': MODELS LOADABLE (preview to verify geometry)')
                    else bad=bad+1;print('[frontier_property] '..id..': UNAVAILABLE '..table.concat(unavailable,', '))end
                end
            end
            scanning=false;notice(('New buildings: %d loadable, %d unavailable, %d optional skipped. See F8.'):format(good,bad,skipped));return
        end
        local ids={}
        if mode=='new' then
            for _,id in ipairs(C.ExpansionFurniture or {}) do ids[#ids+1]=id end
        elseif mode=='doors' then
            for id,f in pairs(C.Furniture)do if f.door then ids[#ids+1]=id end end
        elseif mode=='retry' then
            for _,id in ipairs(C.FurnitureModelRetest or {})do if C.Furniture[id] then ids[#ids+1]=id end end
        else
            for id in pairs(C.Furniture)do ids[#ids+1]=id end
        end
        table.sort(ids)
        local good,bad=0,0
        for _,id in ipairs(ids)do
            local f=C.Furniture[id]
            if mode=='doors' then
                -- Actual local creation check, using a short-lived non-colliding
                -- ghost exactly like the real placement preview. No server save.
                local p=GetOffsetFromEntityInWorldCoords(PlayerPedId(),0.0,3.0,0.0)
                local h,reason,name,method=spawn({model=f.model,furnitureItem=id,x=p.x,y=p.y,z=p.z,heading=GetEntityHeading(PlayerPedId())},true)
                if h then
                    remove(h);good=good+1
                    print(('[frontier_property] %s: SPAWN OK %s (%s)'):format(id,name,method))
                else
                    bad=bad+1
                    print(('[frontier_property] %s: SPAWN FAILED (%s)'):format(id,reason or 'unknown'))
                end
            else
                local h,name=resolveModel({model=f.model,furnitureItem=id})
                if h then good=good+1;SetModelAsNoLongerNeeded(h)else bad=bad+1 end
                print(('[frontier_property] %s: %s'):format(id,name or 'UNAVAILABLE (all candidates)'))
            end
            Wait(50)
        end
        scanning=false
        if mode=='doors' then notice(('Door creation check: %d spawned, %d failed. Details in F8.'):format(good,bad))
        else notice(('Furniture model check: %d loadable, %d unavailable. Details in F8.'):format(good,bad)) end
    end)
end,false)
local function spawnLoaded(d,ghost,h,selected,door)
    local z=d.z;local roll=0
    if d.terrain then
        local min,max=GetModelDimensions(h)
        local g=d.terrain=='fixed' and (d.anchorZ or d.z) or groundAt(d.x,d.y,d.anchorZ or d.z)
        if not g then SetModelAsNoLongerNeeded(h);return nil,'terrain' end
        if d.terrain=='slope' then
            local a=math.rad(d.heading);local half=(max.x-min.x)/2
            local g1=groundAt(d.x-half*math.cos(a),d.y-half*math.sin(a),g)
            local g2=groundAt(d.x+half*math.cos(a),d.y+half*math.sin(a),g)
            if not g1 or not g2 then SetModelAsNoLongerNeeded(h);return nil,'terrain' end
            roll=-math.deg(math.atan(g2-g1,2*half));g=(g1+g2)/2
            if math.abs(roll)>20 then SetModelAsNoLongerNeeded(h);return nil,'terrain' end
        end
        z=g-min.z+(d.offsetZ or 0)
    elseif d.ground then
        local ground=groundAt(d.x,d.y,d.z)
        if not ground then SetModelAsNoLongerNeeded(h); return nil,'terrain' end
        local min=GetModelDimensions(h)
        z=ground-(min and min.z or 0)+(C.GroundModelOffsets[selected] or 0)
    end
    if not ghost then requestObjectCollision(h,d.x,d.y,z) end
    local o,method=createObject(h,d.x+0.0,d.y+0.0,z+0.0,door)
    SetModelAsNoLongerNeeded(h)
    if not o then return nil,'creation' end
    SetEntityAsMissionEntity(o,true,true)
    -- CreateObject can apply a model-dependent Z offset. Override it before freezing,
    -- for BOTH previews and completed models; saved coordinates are entity origins.
    SetEntityCoordsNoOffset(o,d.x+0.0,d.y+0.0,z+0.0,false,false,false)
    SetEntityRotation(o,0.0,roll,(d.heading or 0)+0.0,2,false); FreezeEntityPosition(o,true)
    if ghost then
        SetEntityAlpha(o,130,false)
        SetEntityCollision(o,false,false)
    else
        SetEntityCollision(o,true,true)
    end
    return o,nil,selected,method
end
local creationWarnings={}
spawn=function(d,ghost)
    local candidates,key,f=modelCandidates(d)
    local door=f and f.door
    local loadedAny=false
    for _,name in ipairs(candidates)do
        local h=model(name)
        if h then
            loadedAny=true
            local o,reason,selected,method=spawnLoaded(d,ghost,h,name,door)
            if o then
                resolvedModels[key]=selected
                if door and (creationWarnings[key..':'..name] or method~='object' or selected~=d.model) then
                    local logKey=key..':'..selected..':'..method
                    if not creationWarnings[logKey] then
                        creationWarnings[logKey]=true
                        print(('[frontier_property] %s created %s via %s'):format(key,selected,method))
                    end
                end
                return o,nil,selected,method
            end
            if reason=='terrain' then return nil,reason end
            local logKey=key..':'..name
            if not creationWarnings[logKey] then
                creationWarnings[logKey]=true
                print(('[frontier_property] %s: %s loaded, object creation rejected; trying alternatives'):format(key,name))
            end
        end
    end
    resolvedModels[key]=nil
    return nil,loadedAny and 'creation' or 'model'
end
local function clear()
    for _,o in pairs(objects) do remove(o.handle) end; objects={}
end
local alignPreview -- defined below, shared by initial preview and hotkeys
local function cancel(send)
    if preview then
        if preview.originalHandle and DoesEntityExist(preview.originalHandle) then SetEntityAlpha(preview.originalHandle,255,false) end
        for _,h in ipairs(preview.handles or {preview.handle}) do remove(h) end
        for _,h in ipairs(preview.supportHandles or {})do remove(h)end
        preview=nil;if send then action('cancelPreview') end
    end
end
RegisterNetEvent(E..'notice',function(msg) if source==65535 then notice(msg); SendNUIMessage({type='notice',message=msg}) end end)
RegisterNetEvent(E..'close',function() if source==65535 then close() end end)
RegisterNetEvent(E..'refresh',function() if source==65535 and focused then SendNUIMessage({type='refresh'}) end end)
RegisterNetEvent(E..'menu',function(data)
    if source~=65535 then return end
    menuSequence=menuSequence+1
    local token=menuSequence
    pendingMenu=token
    SendNUIMessage({type='menu',data=data,token=token})
    SetTimeout(3000,function()
        if pendingMenu==token then
            close()
            notice('Property interface did not acknowledge loading. Try again or check the F8 console.')
        end
    end)
end)
RegisterNetEvent(E..'world',function(data) if source==65535 then world=data end end)
RegisterNetEvent(E..'interior',function(data)
    if source~=65535 then return end
    close(); clear(); cancel(false); world={claims={},objects={},markers={}}; interior=data or nil
    if interior then
        local a=interior.anchor
        RequestCollisionAtCoord(a.x,a.y,a.z)
        CreateThread(function()
            local current=interior; local deadline=GetGameTimer()+10000
            while interior==current and GetGameTimer()<deadline do
                local ped=PlayerPedId()
                if HasCollisionLoadedAroundEntity(ped) and GetInteriorFromEntity(ped)==a.id then return end
                Wait(250)
            end
            if interior==current then notice('Interior did not load safely; returning outside.'); action('exit') end
        end)
    end
end)
RegisterNetEvent(E..'preview',function(d)
    if source~=65535 then return end
    close(); cancel(false)
    local ped=PlayerPedId(); local pos=GetOffsetFromEntityInWorldCoords(ped,0.0,3.0,0.0)
    local o=d.origin or {x=pos.x,y=pos.y,z=pos.z,heading=GetEntityHeading(ped)}
    local parts=d.parts or {{model=d.model,x=0,y=0,z=0,heading=0,furnitureItem=d.furnitureItem}}
    local handles={}
    for n,part in ipairs(parts) do
        local q=R.transform(o,part)
        q.furnitureItem=part.furnitureItem
        q.ground=n==1 and not d.origin and not d.furniture and not d.terrainBuilding
        local handle,reason=spawn(q,true)
        if not handle then
            for _,h in ipairs(handles) do remove(h) end
            if reason=='creation' then notice('Model loaded, but object creation failed: '..part.model..'. See F8 for details.')
            elseif reason=='terrain' then notice('Terrain not ready. Move closer and try again.')
            else notice('Model unavailable: '..part.model) end
            action('cancelPreview');return
        end
        handles[n]=handle
        if n==1 and q.ground and not q.terrain then local actual=GetEntityCoords(handle);o.z=actual.z-(part.z or 0) end
    end
    preview={handle=handles[1],handles=handles,parts=parts,x=o.x,y=o.y,z=o.z,heading=o.heading or 0,mode=d.mode,claim=d.claim,blockers=d.blockers,radius=d.radius,furniture=d.furniture,snapLength=d.snapLength,snaps=d.snaps or {},repeatPlace=d.mode=='furniture' and d.snapLength~=nil,snapEnabled=d.snapLength~=nil,terrainBuilding=d.terrainBuilding,follow=d.furniture and not d.origin,terrainDirty=not d.origin,terrainOkay=not d.terrainBuilding or d.origin~=nil,partHeights=o.partHeights or {},supports=o.supports or {},foundationFootprints=o.foundationFootprints or {},supportHandles={},foundationEnabled=d.origin and #(o.supports or {})>0 or false,manualHeight=0,groupManual={}}
    if d.mode=='moveFurniture' then
        local original=d.fid and objects[d.fid]
        if original and DoesEntityExist(original.handle) then preview.originalHandle=original.handle;SetEntityAlpha(original.handle,90,false) end
    elseif d.origin and d.terrainBuilding then
        for _,v in ipairs(preview.supports)do local h=spawn(R.transform(preview,v),true);if h then preview.supportHandles[#preview.supportHandles+1]=h end end
    elseif alignPreview then alignPreview(preview) end
    notice('Placement: arrows move, Q/R rotate, Shift coarse, Ctrl fine, G align, X snap, F aim mode, Enter confirm, Esc cancel.')
end)
RegisterNUICallback('menuReady',function(d,cb)
    if type(d)=='table' and pendingMenu and d.token==pendingMenu then
        pendingMenu=nil
        SetNuiFocus(true,true); focused=true
        cb({ok=true})
    else cb({ok=false}) end
end)
RegisterNUICallback('menuError',function(d,cb)
    if type(d)=='table' and d.token==pendingMenu then
        close()
        notice('Property UI error: '..tostring(d.message or 'unknown'):sub(1,200))
    end
    cb({ok=true})
end)
RegisterCommand('propertyclose',function() close(); SetNuiFocus(false,false) end,false)
RegisterNUICallback('close',function(_,cb) close(); cb({ok=true}) end)
RegisterNUICallback('action',function(d,cb)
    if focused and type(d)=='table' and type(d.action)=='string' then
        if d.action=='exit' or d.action=='chest' then close() end
        action(d.action,d.data); cb({ok=true})
    else cb({ok=false}) end
end)
RegisterCommand('propertyfurniture',function() action('furnitureMenu') end,false)
RegisterCommand('propertymarket',function() action('market') end,false)
RegisterCommand('propertyshop',function() if GetResourceState('frontier_shops')=='started' then ExecuteCommand('shop') else action('shop') end end,false)
RegisterCommand('propertyexit',function() action('exit') end,false)
RegisterCommand('propertystop',function() action('stopWork') end,false)
local function nearest()
    local p=GetEntityCoords(PlayerPedId()); local best,dist
    for _,o in pairs(objects) do
        local d=o.data; local n= #(p-(o.actual or vector3(d.x,d.y,d.z)))
        if d.action and n<=(d.interaction or C.InteractionDistance) and (not dist or n<dist) then best,dist=d,n end
    end
    return best
end
local function interact(target)
    if focused or preview or IsNuiFocused() then return end
    if venueEdit then
        if type(target)=='table' and target.venueLink and type(target.fid)=='string' then action('venueToggle',{fid=target.fid})end
        return
    end
    if interior then action('interior'); return end
    local d=target or nearest()
    if d then
        if d.action=='furnitureEdit' then action('furnitureEdit',{sid=d.sid,fid=d.fid}) elseif d.action=='farmManage' then TriggerEvent('frontier_farming:manageSign',d.bid) elseif d.action=='production' then TriggerEvent('frontier_production:stationOpen',d.sid,d.bid) elseif d.action=='wagonBench' then TriggerEvent('frontier_logistics:bench',d.sid,d.bid) elseif d.action=='transportStable' then TriggerEvent('frontier_interaction:stable') elseif d.action=='socialTable' then TriggerEvent('frontier_character:socialDesk') else action(d.action,{sid=d.sid,bid=d.bid}) end
        return
    end
    local p=GetEntityCoords(PlayerPedId())
    for _,claim in ipairs(world.claims or {})do if (p.x-claim.x)^2+(p.y-claim.y)^2<=claim.radius^2 then action('camp',{sid=claim.id});return end end
    for _,s in ipairs(C.Shops) do if atShop(p,s) then action('shop'); return end end
end
RegisterCommand('propertymenu',function()interact()end,false)
RegisterCommand('propertydoorlock',function()if focused or preview or IsNuiFocused()then return end;local pos=GetEntityCoords(PlayerPedId());local best,dist;for _,o in pairs(objects)do local d=o.data;local n=#(pos-(o.actual or vector3(d.x,d.y,d.z)));if d.action=='doorToggle' and n<3.5 and (not dist or n<dist)then best,dist=d,n end end;if best then action('doorLock',{sid=best.sid,bid=best.bid})else notice('Approach a placed door')end end,false)
local customers,visitsSeen={},{}
local serviceFeed,feedUntil=nil,0
RegisterNetEvent('frontier_business:hospitalityFeed',function(feed)
 if source~=65535 then return end
 serviceFeed=type(feed)=='table' and feed or nil;feedUntil=GetGameTimer()+14000
 TriggerEvent('frontier_hud:hospitalityFeed',serviceFeed)
end)
RegisterNetEvent('frontier_business:hospitalityPickedUp',function(fid)
 if source==65535 and serviceFeed and serviceFeed.venue==fid then serviceFeed.pickup=nil end
end)
local function serviceTargets(pos,list)
 local feed=serviceFeed
 if not feed or GetGameTimer()>feedUntil then return end
 local role=feed.role
 if role~='manager' and role~='waiter' and role~='bartender' and role~='general'then return end
 local orders={};for _,o in ipairs(feed.orders or {})do orders[o.id]=o end
 local pickup=feed.pickup
 if pickup and R.point(pickup) and R.near(pos,pickup,4)then
  local o=objects[pickup.id];local anchor=o and o.actual or pickup
  list[#list+1]={id='pickup:'..pickup.id,x=anchor.x,y=anchor.y,z=anchor.z,range=3.5,label='Collect ready orders',detail='Take only prepared items needed for open orders',event='frontier_interaction:property',data={hospitalityCollect=true,venue=feed.venue,id=pickup.id},priority=1,icon='object'}
 end
 local function target(ped,o,id,dismiss)
  if not ped or ped==0 or not DoesEntityExist(ped)then return end
  local p=GetEntityCoords(ped);if #(pos-p)>3.2 or #list>=80 then return end
  list[#list+1]={id=(dismiss and 'dismiss:' or 'serve:')..id,x=p.x,y=p.y,z=p.z,range=2.6,label=dismiss and 'Ask guest to leave' or 'Serve order',detail=dismiss and 'Redeem chips before departure' or (tostring(o.quantity)..' × '..FrontierText(o.item)),event='frontier_interaction:property',data=dismiss and {hospitalityDismiss=true,venue=feed.venue,id=id} or {hospitalityServe=true,venue=feed.venue,id=id,source=o.source},priority=dismiss and 0 or 1,icon='object'}
 end
 for id,a in pairs(customers)do if a.venue==feed.venue and a.arrived then
  local o=orders[a.order or id];if o then target(a.ped,o,o.id,false)end
  if role=='manager'then target(a.ped,nil,id,true)end
 end end
 for _,o in pairs(orders)do if o.source=='Player' and o.target then
  local index=GetPlayerFromServerId(o.target);if index~=-1 and index~=PlayerId()then target(GetPlayerPed(index),o,o.id,false)end
 end end
end
AddEventHandler('frontier_interaction:property',function(d)
    if type(d)=='table' and d.finishFurniture then furnitureMode=nil;notice('Furniture editing disabled.');return end
    if type(d)=='table' and d.hospitalityCollect then TriggerServerEvent('frontier_business:hospitalityCollect',d.venue,d.id);return end
    if type(d)=='table' and d.hospitalityServe then TriggerServerEvent('frontier_business:hospitalityServeWorld',d.venue,d.id,d.source);return end
    if type(d)=='table' and d.hospitalityDismiss then TriggerServerEvent('frontier_business:hospitalityDismissGuest',d.venue,d.id);return end
    if venueEdit then interact(d);return end
    if type(d)=='table' and d.shop then action('shop') else interact(d) end
end)
local promptNames={doorToggle={'Door','Open or close door','object'},hospitalityOrder={'Dining table','Order food & drinks','shop'},socialTable={'Card table','Play social games','object'},transportStable={'Private stable','Manage horses and wagons','horse'},camp={'Settlement ledger','Manage land and construction','camp'},chest={'Camp storage','Open settlement chest','storage'},storageFixture={'Storage chest','Open inventory','storage'},fixture={'Sales counter','Browse goods','shop'},farmManage={'Farm facility','Manage crops or animals','farm'},production={'Production station','Craft and manage orders','production'},wagonBench={'Wagon bench','Wagon construction','wagon'},site={'Construction site','Deliver materials and build','site'}}
local function venueTargets(pos)
 local list,labels={},{};local v=venueEdit
 if not v then return list end
 for _,o in pairs(objects)do
  local d=o.data;local p=o.actual or vector3(d.x,d.y,d.z)
  if d.sid==v.sid and d.furnitureItem and R.linkable(d.furnitureItem,C)then
   local distance=#(pos-p)
   if distance<=12 then
    local linked=v.links[d.key]==true;local available=R.near(v.center,d,v.radius or 40)and not v.occupied[d.key]
    local state=linked and available and 'Linked' or linked and 'Inactive' or available and 'Unlinked' or 'Unavailable'
    local color=state=='Linked' and {93,210,126} or state=='Unlinked' and {238,207,90} or {242,116,100}
    local name=d.label or C.Furniture[d.furnitureItem].name
    labels[#labels+1]={handle=o.handle,p=p,name=name,state=state,color=color,dist=distance}
    if distance<=4 then
     list[#list+1]={id='venue:'..d.key,x=p.x,y=p.y,z=p.z,range=4,label=name,detail=linked and 'G · Unlink furniture' or available and 'G · Link furniture' or 'Unavailable · range or other venue',event='frontier_interaction:property',data={venueLink=true,fid=d.key},priority=1,icon='object'}
    end
   end
  end
 end
 table.sort(labels,function(a,b)return a.dist<b.dist end)
 while #labels>10 do labels[#labels]=nil end
 venueLabels=labels
 return list
end
CreateThread(function()
 while true do
  local list={}
  if furnitureMode and (not LocalPlayer.state.IsInSession or GetGameTimer()>furnitureMode.untilAt or IsPedDeadOrDying(PlayerPedId(),true) or not R.near(GetEntityCoords(PlayerPedId()),furnitureMode.center,furnitureMode.radius+5))then furnitureMode=nil end
  if venueEdit and (not LocalPlayer.state.IsInSession or GetGameTimer()>venueEdit.untilAt or IsPedDeadOrDying(PlayerPedId(),true))then releaseVenueEdit(true)end
  if venueEdit and not focused and not pendingMenu and not preview and not IsNuiFocused() then
   local pos=GetEntityCoords(PlayerPedId())
   if not R.near(pos,venueEdit.center,(venueEdit.radius or 40)+5)then releaseVenueEdit(true);notice('Left establishment linking area.')
   else list=venueTargets(pos)end
  elseif not venueEdit and not focused and not pendingMenu and not preview and not IsNuiFocused() then
   local pos=GetEntityCoords(PlayerPedId())
   if interior then list[1]={id='interior',x=pos.x,y=pos.y,z=pos.z,range=3,label='Building interior',detail='Manage or exit',event='frontier_interaction:property',data={action='interior'},icon='camp'}
   else
    if not furnitureMode then serviceTargets(pos,list)end
    local edits={};local counterNearby=false
    for _,o in pairs(objects)do
     local d=o.data;local p=o.actual or vector3(d.x,d.y,d.z);local n=promptNames[d.action]
     if furnitureMode and d.sid==furnitureMode.sid and d.action=='fixture' and #(pos-p)<=C.InteractionDistance then counterNearby=true end
     if furnitureMode and d.sid==furnitureMode.sid and d.editable and d.furnitureItem and DoesEntityExist(o.handle) then
      local distance=#(pos-p)
      if distance<=C.InteractionDistance then
       edits[#edits+1]={distance=distance,id='edit:'..d.key,x=p.x,y=p.y,z=p.z,range=C.InteractionDistance,label=d.label or C.Furniture[d.furnitureItem].name,detail='Manage furniture · Move or pick up',event='frontier_interaction:property',data={action='furnitureEdit',sid=d.sid,fid=d.key},priority=1,icon='object'}
      end
     end
     if not furnitureMode and n and not (d.action=='storageFixture' and serviceFeed and GetGameTimer()<=feedUntil and serviceFeed.pickup and serviceFeed.pickup.id==d.key and R.near(pos,serviceFeed.pickup,3.5)) and #(pos-p)<=(d.interaction or C.InteractionDistance)+1 then
      list[#list+1]={id=d.key,x=p.x,y=p.y,z=p.z,range=d.interaction or C.InteractionDistance,label=d.label or n[1],detail=d.action=='doorToggle' and (d.doorOpen and 'Close door' or d.doorLocked and 'Locked door' or 'Open door') or n[2],event='frontier_interaction:property',data=d,icon=n[3]}
     end
    end
    table.sort(edits,function(a,b)if a.distance==b.distance then return a.id<b.id end;return a.distance<b.distance end)
    -- Primary functions retain precedence at the same object. Nearby editing entries
    -- are appended in distance order, within the interaction provider's 80 target limit.
    for i=1,math.min(#edits,8)do list[#list+1]=edits[i] end
    if furnitureMode and (#edits==0 or counterNearby)then list[#list+1]={id='finishFurniture',x=pos.x,y=pos.y,z=pos.z,range=3,label='Finish furniture editing',detail='Return to normal interactions',event='frontier_interaction:property',data={finishFurniture=true},priority=-1,icon='object'}end
    for i,shop in ipairs(C.Shops)do if not furnitureMode and atShop(pos,shop) then list[#list+1]={id='shop'..i,x=shop.x,y=shop.y,z=shop.z,range=C.ShopDistance,label=shop.name,detail='Browse supplies',event='frontier_interaction:property',data={shop=true},icon='shop'} end end
   end
  end
  exports.frontier_interaction:Block(preview~=nil or constructionWork~=nil)
  exports.frontier_interaction:Exclusive(venueEdit~=nil or furnitureMode~=nil)
  exports.frontier_interaction:Publish(list);Wait(150)
 end
end)
local function hint(msg)
    local str=FrontierVarString(10,'LITERAL_STRING',msg)
    SetTextScale(0.32,0.32); SetTextColor(255,255,255,255); SetTextCentre(true)
    DisplayText(str,0.5,0.88)
end
-- Color-coded screen labels use the existing placed object, not a second
-- collision object. If screen projection is unavailable the G prompt remains.
CreateThread(function()
 while true do
  if furnitureMode and not IsNuiFocused() and not IsPauseMenuActive() and not preview then
   hint(FrontierText('Furniture editing · G manage · /propertyedit exit'));Wait(0)
  elseif venueEdit and not IsNuiFocused() and not IsPauseMenuActive()then
   hint('LINK FURNITURE · G toggle · /propertyentrance · /propertyfinish')
   if type(GetScreenCoordFromWorldCoord)=='function'then
    for _,v in ipairs(venueLabels)do if DoesEntityExist(v.handle)then
     local ok,visible,x,y=pcall(GetScreenCoordFromWorldCoord,v.p.x,v.p.y,v.p.z+1.05)
     if ok and (visible==true or visible==1)and type(x)=='number'and type(y)=='number'then
      SetTextScale(.24,.24);SetTextColor(v.color[1],v.color[2],v.color[3],240);SetTextCentre(true)
      DisplayText(FrontierVarString(10,'LITERAL_STRING',v.state..' · '..v.name),x,y)
     end
    end end
   end
   Wait(0)
  else Wait(200)end
 end
end)
local retry={}
CreateThread(function()
    while true do
        Wait(500)
        local wanted={}
        for _,d in pairs(world.objects or {}) do wanted[d.key]=d end
        for key,o in pairs(objects) do
            local d=wanted[key]
            if d and DoesEntityExist(o.handle) then
                local pos=GetEntityCoords(PlayerPedId());local p=GetEntityCoords(o.handle)
                local dist=(pos.x-p.x)^2+(pos.y-p.y)^2+(pos.z-p.z)^2
                refreshObjectCollision(o,dist<60^2,GetGameTimer())
            end
            if d and d.action=='doorToggle' and o.data.action=='doorToggle' and DoesEntityExist(o.handle) and d.x==o.data.x and d.y==o.data.y and d.z==o.data.z and d.heading~=o.data.heading then SetEntityHeading(o.handle,d.heading+0.0);o.data.heading=d.heading end
            if d then o.data.doorLocked=d.doorLocked;o.data.doorOpen=d.doorOpen;o.data.action=d.action;o.data.interaction=d.interaction;o.data.label=d.label;o.data.furnitureItem=d.furnitureItem;o.data.editable=d.editable end
            if not d or not DoesEntityExist(o.handle) or d.model~=o.data.model or d.x~=o.data.x or d.y~=o.data.y or d.z~=o.data.z or d.heading~=o.data.heading then remove(o.handle); objects[key]=nil end
        end
        for key,d in pairs(wanted) do
            if not objects[key] and (not retry[key] or GetGameTimer()>retry[key]) then
                local h,reason,modelName=spawn(d,false)
                if h then
                    local actual=GetEntityCoords(h)
                    objects[key]={handle=h,data=d,actual=actual,modelName=modelName}
                    retry[key]=nil
                else retry[key]=GetGameTimer()+(reason=='terrain' and 1000 or 30000) end
            end
        end
        local p=GetEntityCoords(PlayerPedId()); local claim
        if not interior then for _,s in pairs(world.claims or {}) do if (p.x-s.x)^2+(p.y-s.y)^2<=s.radius^2 then claim=s; break end end end
        if (claim and claim.id or nil)~=inside then
            if claim then notice('Entering private property: '..claim.name) elseif inside then notice('Leaving private property.') end
            inside=claim and claim.id or nil
        end
        local mk={}
        for _,s in pairs(world.markers or {}) do
            mk[s.id]=true
            if not markers[s.id] then
                local blip=Citizen.InvokeNative(0x554D9D53F696D002,1664425300,s.x,s.y,s.z)
                SetBlipSprite(blip,GetHashKey('blip_ambient_home'),true)
                Citizen.InvokeNative(0x9CB1A1623062F402,blip,s.name); markers[s.id]=blip
            else Citizen.InvokeNative(0x9CB1A1623062F402,markers[s.id],s.name) end
        end
        for id,b in pairs(markers) do if not mk[id] then RemoveBlip(b); markers[id]=nil end end
    end
end)
local keys={left=0xA65EBAB4,right=0xDEB34313,up=0x6319DB71,down=0x05CA7C52,
    raise=0x446258B6,lower=0x3C3DD371,rotateL=0xDE794E3E,rotateR=0xE30CD707,confirm=0xC7B5340A,cancel=0x156F7119}
local function projectPreview(p)
 if preview~=p then return end
 for n,h in ipairs(p.handles)do if DoesEntityExist(h)then local q=R.transform(p,p.parts[n]);SetEntityCoordsNoOffset(h,q.x,q.y,q.z,false,false,false);SetEntityRotation(h,0.0,0.0,q.heading+0.0,2,false)end end
end
-- Surface ray from above for furniture: detects floor of a physical house,
-- instead of blindly using terrain below the floor. Ignore the ghost.
local function surfaceAt(p,x,y,z)
 local fn=StartShapeTestLosProbe or StartShapeTestRay
 if type(fn)=='function'then
  local ok,h=pcall(fn,x,y,z+1.5,x,y,z-2.5,17,(p.originalHandle and DoesEntityExist(p.originalHandle)) and p.originalHandle or p.handle,7)
  if ok and h and h~=0 then
   for i=1,10 do local ran,st,hit,point,normal=pcall(GetShapeTestResult,h)
    if not ran or st==0 then break end
    if st==2 then if (hit==1 or hit==true)and point and normal and normal.z>.65 then return point.z end;break end
    Wait(0)
   end
  end
 end
 return groundAt(x,y,z)
end
local function clearSupports(p)
 for _,h in ipairs(p.supportHandles or {})do remove(h)end
 p.supportHandles={};p.supports={}
end
local function foundationModel(p)
 if p.foundationCandidate then return p.foundationCandidate end
 local name=C.FoundationWallModel
 local h=name and model(name)
 if not h then return end
 local low,high=GetModelDimensions(h);SetModelAsNoLongerNeeded(h)
 local w,d=high.x-low.x,high.y-low.y;local height=high.z-low.z
 local span,thickness=math.max(w,d),math.min(w,d)
 if span<.5 or span>16 or thickness<.025 or thickness>2.5 or height<.25 or height>5 or thickness>=span*.7 then return end
 p.foundationCandidate={model=name,low=low,high=high,height=height,span=span,longY=d>w}
 return p.foundationCandidate
end
local function previewSupports(p,groups)
 clearSupports(p)
 p.foundationUnavailable=false;p.unsupportedGaps=0
 if not p.foundationEnabled then return end
 local chosen=foundationModel(p);if preview~=p then return end
 if not chosen then p.foundationUnavailable=true;return end
 for _,g in ipairs(groups)do
  local q=R.transform(p,p.parts[g.primary])
  local floor=p.z+(p.partHeights[g.id]or 0)+g.base
  local panels,short=R.foundationPanels(g.footprint,chosen.span)
  local function gapAt(x,y)
   local pt=R.transform(q,{x=x,y=y});local z=groundAt(pt.x,pt.y,floor)
   return z and floor-z
  end
  for _,e in ipairs(short)do
   local ga,gb,gc=gapAt(e[1],e[2]),gapAt(e[3],e[4]),gapAt((e[1]+e[3])/2,(e[2]+e[4])/2)
   if not ga or not gb or not gc or math.max(ga,gb,gc)>.15 then p.unsupportedGaps=p.unsupportedGaps+1 end
  end
  for _,v in ipairs(panels)do
   local half=chosen.span/2;local ga,gb,gc=gapAt(v.x-v.dx*half,v.y-v.dy*half),gapAt(v.x+v.dx*half,v.y+v.dy*half),gapAt(v.x,v.y)
   if not ga or not gb or not gc then p.unsupportedGaps=p.unsupportedGaps+1
   elseif math.max(ga,gb,gc)>.15 then
    if math.max(ga,gb,gc)+.015>chosen.height or #p.supports>=(C.MaxFoundationProps or 24)then p.unsupportedGaps=p.unsupportedGaps+1
    else
     local point=R.transform(q,{x=v.x,y=v.y,heading=v.heading-(chosen.longY and 90 or 0)})
     point.z=floor-chosen.high.z-.015
     -- Mesh origins need not lie at the middle of the visible panel.
     point=R.transform(point,{x=-(chosen.low.x+chosen.high.x)/2,y=-(chosen.low.y+chosen.high.y)/2})
     point.model=chosen.model
     local localQ=R.localPoint(p,point);localQ.model=chosen.model
     if math.sqrt(localQ.x^2+localQ.y^2)<=p.radius and math.abs(localQ.z)<=(C.MaxGroupHeight or 4)+3 then
      local h=spawn(point,true)
      if preview~=p then if h then remove(h)end;return end
      if h then p.supportHandles[#p.supportHandles+1]=h;p.supports[#p.supports+1]=localQ else p.unsupportedGaps=p.unsupportedGaps+1 end
     else p.unsupportedGaps=p.unsupportedGaps+1 end
    end
   end
  end
 end
end
alignPreview=function(p)
 if not p or preview~=p or p.aligning then return end
 p.aligning=true
 if p.terrainBuilding then
  local origin={x=p.x,y=p.y,z=p.z,heading=p.heading}
  local groups=R.groundGroups(p.parts);local roots={};local spread,reason=0,nil
  for _,g in ipairs(groups)do
   local part=p.parts[g.primary];local h=p.handles[g.primary];local low,high=GetModelDimensions(GetEntityModel(h));local q=R.transform(origin,part)
   g.base=(part.z or 0)+low.z;g.samples={}
   local heights={}
   local override=p.foundationFootprints[g.id] or (C.FoundationFootprints or {})[part.model]
   g.footprint=R.foundationFootprint(low,high,override)
   -- Sample the same outline used for the wall skirting.
   local f=g.footprint;local mx,my=f.x,f.y;local lx,hx=mx-f.width/2,mx+f.width/2;local ly,hy=my-f.depth/2,my+f.depth/2
   for _,xy in ipairs({{mx,my},{lx,ly},{lx,hy},{hx,ly},{hx,hy},{lx,my},{hx,my},{mx,ly},{mx,hy}})do
    local point=R.transform(q,{x=xy[1],y=xy[2]});local z=groundAt(point.x,point.y,q.z)
    if not z then reason='Terrain not fully streamed';break end
    heights[#heights+1]=z;g.samples[#g.samples+1]={x=point.x,y=point.y,ground=z}
   end
   if reason then break end
   local result,err=R.foundationProfile(heights,C.MaxFoundationSlope)
   if not result then reason=err;break end
   -- Skirting fills gaps at the selected floor height; never raises the house.
   local level=result.level
   roots[g.id]=level-g.base;spread=math.max(spread,result.spread)
  end
  if preview~=p then p.aligning=false;return end
  local ok=not reason
  if ok then
   local root=roots[groups[1].id]+(p.manualHeight or 0)+(p.groupManual[groups[1].id]or 0)
   local offsets={}
   for _,g in ipairs(groups)do
    local z=roots[g.id]+(p.manualHeight or 0)+(p.groupManual[g.id]or 0)-root
    if math.abs(z)>(C.MaxGroupHeight or 4)then ok=false;reason='Independent buildings are too far apart in height';break end
    offsets[g.id]=z
   end
   if ok then
    p.z=root;p.partHeights=offsets;p.unsnapped=nil;projectPreview(p)
    p.groundGroups=groups
    previewSupports(p,groups)
   end
  end
  if not ok then clearSupports(p)end
  p.terrainOkay=ok
  p.terrainMessage=ok and (FrontierText('Terrain variation')..(' %.2fm · '):format(spread)..(p.selectedGroup and (FrontierText('Group')..' '..p.selectedGroup)or FrontierText('All parts'))..' · '..#p.supports..' '..FrontierText('supports')..(p.foundationEnabled and p.foundationUnavailable and (' · '..FrontierText('No suitable support model'))or '')..(p.foundationEnabled and (p.unsupportedGaps or 0)>0 and (' · '..FrontierText('Some gaps need manual adjustment'))or ''))or FrontierText(reason)
 elseif p.furniture then
  local z=surfaceAt(p,p.x,p.y,p.z);if z and preview==p and DoesEntityExist(p.handle)then local min=GetModelDimensions(GetEntityModel(p.handle));p.z=z-min.z;p.unsnapped=nil;projectPreview(p)end
 else
  local z=groundAt(p.x,p.y,p.z);if z then local min=GetModelDimensions(GetEntityModel(p.handle));p.z=z-min.z;projectPreview(p)end
 end
 p.aligning=false;p.terrainDirty=false
end
local function aimPoint(p)
 local fn=StartShapeTestLosProbe or StartShapeTestRay;if type(fn)~='function'then return end
 local a=GetGameplayCamCoord();local rot=GetGameplayCamRot(2)
 local pitch,yaw=math.rad(rot.x),math.rad(rot.z);local d=vector3(-math.sin(yaw)*math.cos(pitch),math.cos(yaw)*math.cos(pitch),math.sin(pitch))
 local b=a+d*12.0
 local ok,h=pcall(fn,a.x,a.y,a.z,b.x,b.y,b.z,17,(p.originalHandle and DoesEntityExist(p.originalHandle)) and p.originalHandle or p.handle,7);if not ok or not h then return end
 for i=1,8 do local ran,st,hit,q,n=pcall(GetShapeTestResult,h);if not ran or st==0 then return end
  if st==2 then if (hit==true or hit==1)and q and n and n.z>.65 then return q end;return end
  Wait(0)
 end
end
local function adjust(k)
    local p=preview; if not p then return end
    local h=math.rad(GetEntityHeading(PlayerPedId()))
    if p.aligning then return end
    if p.unsnapped and not p.terrainBuilding then p.x,p.y,p.z,p.heading=p.unsnapped.x,p.unsnapped.y,p.unsnapped.z,p.unsnapped.heading end
    local coarse=p.coarse or IsDisabledControlPressed(0,joaat('INPUT_SPRINT'));local fine=p.fine or IsDisabledControlPressed(0,joaat('INPUT_DUCK'))
    local step=coarse and .45 or fine and .025 or .15
    local lift=coarse and .20 or fine and .01 or .05
    local rotate=coarse and 10 or fine and .5 or 2
    if p.terrainBuilding and (k=='raise' or k=='lower')then
     local amount=(k=='raise' and lift or -lift);local limit=C.MaxManualHeight or 1.5
     if p.selectedGroup then
      local old=p.groupManual[p.selectedGroup]or 0;local new=math.max(-limit,math.min(limit,old+amount));p.groupManual[p.selectedGroup]=new
     else p.manualHeight=math.max(-limit,math.min(limit,(p.manualHeight or 0)+amount))end
     p.terrainDirty=true;p.terrainOkay=false;return
    end
    if k=='up' then p.x=p.x-math.sin(h)*step;p.y=p.y+math.cos(h)*step
    elseif k=='down' then p.x=p.x+math.sin(h)*step;p.y=p.y-math.cos(h)*step
    elseif k=='left' then p.x=p.x-math.cos(h)*step;p.y=p.y-math.sin(h)*step
    elseif k=='right' then p.x=p.x+math.cos(h)*step;p.y=p.y+math.sin(h)*step
    elseif k=='raise' then p.z=p.z+lift elseif k=='lower' then p.z=p.z-lift
    elseif k=='rotateL' then p.heading=(p.heading-rotate)%360 elseif k=='rotateR' then p.heading=(p.heading+rotate)%360 end
    p.unsnapped={x=p.x,y=p.y,z=p.z,heading=p.heading}
    if p.snapEnabled and p.snapLength and (k=='up' or k=='down' or k=='left' or k=='right') then
        local snap=R.snapFence(p,p.snaps,p.snapLength,.25);if snap then p.x,p.y,p.z,p.heading=snap.x,snap.y,snap.z,snap.heading end
    end
    if p.grid and not p.snapLength and (k=='up' or k=='down' or k=='left' or k=='right') then p.x=math.floor(p.x/p.grid+.5)*p.grid;p.y=math.floor(p.y/p.grid+.5)*p.grid end
    if k=='up' or k=='down' or k=='left' or k=='right' or k=='raise' or k=='lower' then p.follow=false end
    if p.terrainBuilding then p.terrainDirty=true;p.terrainOkay=false end
    projectPreview(p)
end
for _,k in ipairs({'up','down','left','right','raise','lower','rotateL','rotateR'}) do
    RegisterCommand('property_'..k,function() adjust(k) end,false)
end
local function validPreview(p)
    local pos=GetEntityCoords(PlayerPedId())
    if not R.near(pos,p,C.PlacementDistance) or math.abs(pos.z-p.z)>C.MaxHeightOffset then return false,'Move closer to the placement.' end
    if p.furniture then return p.claim and R.distance(p.claim,p)<=p.claim.radius and R.distance(p.claim,pos)<=p.claim.radius end
    if p.claim and p.radius then
        local s=p.claim; s.buildings=p.blockers or {}
        return R.fits(s,p,p.radius)
    end
    return false
end
local function confirm()
    local p=preview;if not p or p.aligning then return end
    if p.terrainBuilding and (p.terrainDirty or not p.terrainOkay)then alignPreview(p)end
    if p.terrainBuilding and not p.terrainOkay then notice(p.terrainMessage or 'Terrain unsuitable');return end
    local valid,why=validPreview(p);if not valid then notice(why or 'Invalid placement.'); return end
    local d={x=p.x,y=p.y,z=p.z,heading=p.heading,repeatPlace=p.repeatPlace==true,partHeights=p.partHeights,supports=p.supports,foundationFootprints=p.foundationFootprints}
    cancel(false);action('place',d)
end
RegisterCommand('property_confirm',confirm,false)
RegisterCommand('property_cancel',function() cancel(true) end,false)
RegisterCommand('propertysnap',function() if preview then preview.snapEnabled=not preview.snapEnabled;preview.unsnapped=nil;notice(preview.snapEnabled and 'Fence snap enabled' or 'Fence snap disabled') end end,false)
RegisterCommand('propertyfine',function() if preview then preview.fine=not preview.fine;preview.coarse=false;notice(preview.fine and 'Fine placement enabled' or 'Normal placement enabled') end end,false)
RegisterCommand('propertycoarse',function()if preview then preview.coarse=not preview.coarse;preview.fine=false;notice(preview.coarse and 'Coarse placement enabled' or 'Normal placement enabled')end end,false)
RegisterCommand('propertygrid',function()if preview and not preview.snapLength then preview.grid=not preview.grid and .25 or nil;preview.unsnapped=nil;notice(preview.grid and 'Grid snap enabled' or 'Grid snap disabled')end end,false)
RegisterCommand('propertyground',function()if preview then preview.manualHeight=0;preview.groupManual={};alignPreview(preview)end end,false)
RegisterCommand('propertygroup',function()
 local p=preview;if not p or not p.terrainBuilding then return end
 local groups=R.groundGroups(p.parts);if #groups<2 then return end
 local selected=0;for n,g in ipairs(groups)do if g.id==p.selectedGroup then selected=n;break end end
 p.selectedGroup=groups[selected+1]and groups[selected+1].id or nil
 notice(p.selectedGroup and ('Foundation group: '..p.selectedGroup)or 'All foundation groups selected')
end,false)
RegisterCommand('propertyfoundation',function()
 local p=preview;if not p or not p.terrainBuilding or p.aligning then return end
 p.foundationEnabled=not p.foundationEnabled;p.terrainDirty=true;p.terrainOkay=false
 notice(FrontierText(p.foundationEnabled and 'Optional stone wall foundation enabled; inspect the preview.' or 'Optional stone wall foundation disabled.'))
end,false)
-- Calibrate one independent structure with its own local rectangle. This is
-- persisted alongside its skirting, not a claim that the mesh outline is exact.
RegisterCommand('propertyoutline',function(_,args)
 local p=preview;if not p or not p.terrainBuilding or p.aligning then return end
 args=args or {};local groups=R.groundGroups(p.parts)
 local id=p.selectedGroup or (#groups==1 and groups[1].id)
 if not id then notice(FrontierText('Select a building group with /propertygroup first.'));return end
 if args[1]=='reset'then p.foundationFootprints[id]=nil
 elseif not args[1]then
  for _,g in ipairs(p.groundGroups or {})do if g.id==id then
   local f=g.footprint
   print(('[frontier_property] group %s: /propertyoutline %.2f %.2f %.2f %.2f'):format(id,f.width,f.depth,f.x,f.y))
  end end
  notice(FrontierText('Current outline in F8. Usage: /propertyoutline width depth [x y] or reset.'));return
 else
  local f={width=tonumber(args[1]),depth=tonumber(args[2]),x=args[3] and tonumber(args[3])or 0,y=args[4] and tonumber(args[4])or 0}
  if (args[3] and not tonumber(args[3])) or (args[4] and not tonumber(args[4])) or not R.validFootprint(f,p.radius) then notice(FrontierText('Invalid outline. Use dimensions in metres within the building footprint.'));return end
  p.foundationFootprints[id]=f
 end
 p.terrainDirty=true;p.terrainOkay=false
 notice(FrontierText('Foundation outline updated. Inspect the preview.'))
end,false)
-- Read-only native measurements, no inventory, persistence or network spawn.
RegisterCommand('propertymeasure',function(_,args)
 local name=args and args[1]
 if type(name)~='string' or not name:match('^[%w_]+$') or #name>96 then notice(FrontierText('Usage: /propertymeasure model'));return end
 if scanning then return end;scanning=true
 CreateThread(function()
  local h=model(name)
  if h then
   local lo,hi=GetModelDimensions(h);local q=GetEntityCoords(PlayerPedId())
   requestObjectCollision(h,q.x,q.y,q.z)
   Wait(250)
   local ready=HasCollisionForModelLoaded(h)
   print(('[frontier_property] %s: %.3f x %.3f x %.3f m (X/Y/Z); min (%.3f, %.3f, %.3f); max (%.3f, %.3f, %.3f); collision %s'):format(name,hi.x-lo.x,hi.y-lo.y,hi.z-lo.z,lo.x,lo.y,lo.z,hi.x,hi.y,hi.z,(ready==true or ready==1)and 'native ready'or 'unconfirmed'))
   SetModelAsNoLongerNeeded(h)
   notice(FrontierText('Model dimensions printed in F8. Collision may remain unconfirmed until spawned.'))
  else notice('Model unavailable.')end
  scanning=false
 end)
end,false)
RegisterCommand('propertyrepeat',function() if preview and preview.mode=='furniture' then preview.repeatPlace=not preview.repeatPlace;notice(preview.repeatPlace and 'Repeat placement enabled' or 'Repeat placement disabled') end end,false)
CreateThread(function()
    while true do
        Wait(0)
        if preview then
            local p=preview
            local controls={joaat('INPUT_SPRINT'),joaat('INPUT_DUCK'),joaat('INPUT_INTERACT_OPTION1'),joaat('INPUT_SWITCH_SHOULDER'),joaat('INPUT_MELEE_ATTACK')}
            for _,c in ipairs(controls)do DisableControlAction(0,c,true)end
            if IsDisabledControlJustPressed(0,controls[3])then p.manualHeight=0;p.groupManual={};alignPreview(p)end
            if IsDisabledControlJustPressed(0,controls[4])then if p.snapLength then p.snapEnabled=not p.snapEnabled else p.grid=not p.grid and .25 or nil end end
            if IsDisabledControlJustPressed(0,controls[5])and p.furniture then p.follow=not p.follow end
            if p.follow and p.furniture and not p.aiming and GetGameTimer()>=(p.nextAim or 0)then
             p.nextAim=GetGameTimer()+80;p.aiming=true
             local q=aimPoint(p);if preview==p and q then local min=GetModelDimensions(GetEntityModel(p.handle));p.x,p.y,p.z=q.x,q.y,q.z-min.z;if p.grid then p.x=math.floor(p.x/p.grid+.5)*p.grid;p.y=math.floor(p.y/p.grid+.5)*p.grid end;projectPreview(p)end;p.aiming=false
            end
            if p.terrainBuilding and p.terrainDirty and not p.aligning and GetGameTimer()>=(p.nextTerrain or 0)then p.nextTerrain=GetGameTimer()+400;alignPreview(p)end
            for _,k in ipairs({'up','down','left','right','raise','lower','rotateL','rotateR'}) do
                DisableControlAction(0,keys[k],true)
                if IsDisabledControlPressed(0,keys[k]) and GetGameTimer()>=(preview.nextAdjust or 0) then adjust(k);preview.nextAdjust=GetGameTimer()+45 end
            end
            DisableControlAction(0,keys.confirm,true); DisableControlAction(0,keys.cancel,true)
            if IsDisabledControlJustPressed(0,keys.confirm) then confirm()
            elseif IsDisabledControlJustPressed(0,keys.cancel) then cancel(true) end
            if preview then local fit,why=validPreview(preview);hint((fit and (not preview.terrainBuilding or preview.terrainOkay) and FrontierText('VALID') or FrontierText('INVALID'))..' | '..(not fit and why and FrontierText(why) or preview.terrainMessage or '')..' | Arrows / Q R / PgUp PgDn | Shift / Ctrl | G align | X snap | F aim | Enter / Esc'..(preview.mode=='furniture' and ' | /propertyrepeat' or '')..(preview.snapLength and ' | /propertysnap' or '')..(preview.terrainBuilding and ' | /propertyfoundation · /propertygroup · /propertyoutline' or '')) end
        else Wait(100)
        end
    end
end)
AddEventHandler('onClientResourceStop',function(r)
    if r==GetCurrentResourceName() then close();cancel(false);clear();for _,b in pairs(markers) do RemoveBlip(b) end end
end)

AddEventHandler('frontier_property:openSite',function(sid,bid)if not focused and not IsNuiFocused() then action('site',{sid=sid,bid=bid}) end end)

RegisterNetEvent(E..'constructionChallenge',function(d)
 if source~=65535 then return end
 constructionWork={seq=d.seq,target=d.target,width=d.width,sweep=d.sweep,started=GetGameTimer()+d.lead,progress=d.progress,total=d.total,label=d.label,expires=GetGameTimer()+6000}
end)
RegisterNetEvent(E..'constructionResult',function(seq,ok)
 if source==65535 and constructionWork and constructionWork.seq==seq then constructionWork.result=ok and 'Good strike' or 'Missed — try again' end
end)
local function stopLocalConstruction()
 constructionWork=nil;exports.frontier_interaction:Work(false);exports.frontier_interaction:Block(false)
end
RegisterNetEvent(E..'constructionEnd',function(msg)if source==65535 then stopLocalConstruction();notice(msg) end end)
CreateThread(function()
 while true do
  local w=constructionWork
  if w then
   if GetGameTimer()>w.expires or IsPedDeadOrDying(PlayerPedId(),true) or IsNuiFocused() then stopLocalConstruction();action('stopWork')
   else
    local elapsed=GetGameTimer()-w.started
    DisableControlAction(0,0xD9D0E1C0,true);DisableControlAction(0,0x156F7119,true)
    if IsDisabledControlJustPressed(0,0x156F7119) then stopLocalConstruction();action('stopWork')
    elseif not w.sent and elapsed>=0 and elapsed<=w.sweep and IsDisabledControlJustPressed(0,0xD9D0E1C0) then w.sent=true;TriggerServerEvent(E..'constructionStrike',w.seq,elapsed) end
    if constructionWork then exports.frontier_interaction:Work({label=w.label,progress=w.progress,total=w.total,marker=math.max(0,math.min(1,elapsed/w.sweep)),target=w.target,width=w.width,result=w.result or (elapsed<0 and 'Ready...' or 'SPACE · Strike in the gold zone')}) end
   end
   Wait(0)
  else Wait(100) end
 end
end)

RegisterNetEvent(E..'facilityRoute',function(p,label)
 if source~=65535 or not R.point(p) then return end
 pcall(function()Citizen.InvokeNative(0x9E0AB9AAEE87CE28);Citizen.InvokeNative(0x3D3D15AF7BCAAF83,joaat('COLOR_RED'),true,true);Citizen.InvokeNative(0x64C59DD6834FA942,p.x+0.0,p.y+0.0,p.z+0.0,false);Citizen.InvokeNative(0x4426D65E029A4DC0,true)end)
 notice('Marked: '..tostring(label))
end)
RegisterNetEvent(E..'openFacility',function(sid,fid,kind,item)
 if source~=65535 then return end;close()
 SetTimeout(150,function()
  if kind=='farm' then TriggerEvent('frontier_farming:manageSign',fid)
  elseif kind=='production' then TriggerEvent('frontier_production:stationOpen',sid,fid)
  else action(R.role(item,C)=='storage' and 'storageFixture' or 'fixture',{sid=sid,bid=fid}) end
 end)
end)

-- Persistent land preparation is cosmetic world projection only: no wood or
-- XP reward. Server accepts only gathering's known tree models on owned land.
local clearedModels={}
local function applyClears(rows)
 for id,v in pairs(clearedModels)do if not rows[id] then
  pcall(Citizen.InvokeNative,0x3F38A98576F6213A,v.x,v.y,v.z,1.1,v.model,true);clearedModels[id]=nil
 end end
 for id,v in pairs(rows)do if not clearedModels[id] and R.point(v) and type(v.model)=='number'then
  pcall(Citizen.InvokeNative,0x069848B3FB3C4426,v.x,v.y,v.z,1.1,v.model,true);clearedModels[id]=v
 end end
end
CreateThread(function()
 while true do
  applyClears(LocalPlayer.state.IsInSession and not interior and world.cleared or {})
  Wait(750)
 end
end)
RegisterCommand('propertyclear',function()
 if preview or IsNuiFocused()then return end
 local fn=StartShapeTestLosProbe or StartShapeTestRay
 if type(fn)~='function'then return notice('Tree selection native unavailable.')end
 local a=GetGameplayCamCoord();local rot=GetGameplayCamRot(2)
 local pitch,yaw=math.rad(rot.x),math.rad(rot.z)
 local b=a+vector3(-math.sin(yaw)*math.cos(pitch),math.cos(yaw)*math.cos(pitch),math.sin(pitch))*15
 local ok,h=pcall(fn,a.x,a.y,a.z,b.x,b.y,b.z,17,PlayerPedId(),7)
 if not ok or not h then return end
 for i=1,20 do
  local ran,st,hit,q,n,entity=pcall(GetShapeTestResult,h)
  if not ran or st==0 then break end
  if st==2 then
   if (hit==true or hit==1)and entity and entity~=0 and DoesEntityExist(entity)then
    local pos=GetEntityCoords(entity);local model=GetEntityModel(entity)&0xffffffff
    return action('clearVegetation',{x=pos.x,y=pos.y,z=pos.z,model=model})
   end
   break
  end
  Wait(25)
 end
 notice('Aim at the trunk of a supported tree and try again.')
end,false)
RegisterCommand('propertyrestore',function()if not IsNuiFocused()then action('restoreVegetation')end end,false)
RegisterCommand('propertyentrance',function()if not IsNuiFocused()then if not venueEdit then return notice('Open your registered counter > Establishment > Link furniture first.')end;action('hospitalityEntrance')end end,false)
RegisterCommand('propertyentrace',function()ExecuteCommand('propertyentrance')end,false)
RegisterCommand('propertyfinish',function()if venueEdit then releaseVenueEdit(true);notice('Furniture links saved. Return to your service counter.')end end,false)
-- Short-lived server visits are replayed in the regular property snapshot.
-- Local actors are cosmetic and cannot initiate purchases or chip payouts.
local visitStats={received=0,spawned=0,arrived=0,fallback=0,failed=0,last='No visit received'}
local function report(reason,failed)
 visitStats.last=reason;if failed then visitStats.failed=visitStats.failed+1 end
end
local function removeCustomer(id)
 local a=customers[id];if a and a.ped and DoesEntityExist(a.ped)then DeleteEntity(a.ped)end;customers[id]=nil
end
local function nearPoint(pos,p,r)return (pos.x-p.x)^2+(pos.y-p.y)^2+(pos.z-p.z)^2<=r*r end
local function walk(ped,target,ms)
 return pcall(Citizen.InvokeNative,0x15D3A79D4E44B913,ped,target.x+0.0,target.y+0.0,target.z+0.0,1.0,ms,.85,0,(target.heading or 0)+0.0)
end
local function walkTo(a,id,target,timeout,radius)
 local ped=a.ped;local deadline=GetGameTimer()+timeout;local progress=GetGameTimer();local previous=GetEntityCoords(ped);local retried=false
 walk(ped,target,timeout)
 while customers[id]==a and DoesEntityExist(ped) and GetGameTimer()<deadline do
  local q=GetEntityCoords(ped)
  if nearPoint(q,target,radius)then return true end
  if not nearPoint(q,previous,.35)then previous=q;progress=GetGameTimer()
  elseif GetGameTimer()-progress>=2800 then
   ClearPedTasks(ped)
   if retried then return false end
   retried=true;progress=GetGameTimer();walk(ped,target,math.max(1000,deadline-GetGameTimer()))
  end
  Wait(400)
 end
 return false
end
local function customerVisit(d)
 if not LocalPlayer.state.IsInSession or type(d)~='table' or type(d.id)~='string' or visitsSeen[d.id] or not R.point(d.entrance) or type(d.chairs)~='table'then return end
 local pos=GetEntityCoords(PlayerPedId());if not nearPoint(pos,d.entrance,70)then return end
 local G=C.HospitalityGaming;local gambling=d.kind=='gambling'
 local count,diners,gamblers,occupied=0,0,0,{}
 for _,a in pairs(customers)do count=count+1;if a.venue==d.venue then if a.kind=='gambling'then gamblers=gamblers+1 else diners=diners+1 end;occupied[a.seat]=true end end
 if count>=G.clientTotal or gambling and gamblers>=G.patronsPerVenue or not gambling and diners>=G.dinersPerVenue then return end
 local remaining=math.min(240000,tonumber(d.remainingMs)or G.visitSeconds*1000)
 if gambling and remaining<30000 then return end
 local chair
 for _,c in ipairs(d.chairs)do if R.point(c) and not occupied[c.id] and not nearPoint(pos,c,.85)then chair=c;break end end
 if not chair then return end
 visitsSeen[d.id]=GetGameTimer()+180000;visitStats.received=visitStats.received+1
 local a={kind=d.kind,order=d.order,item=d.item,venue=d.venue,seat=chair.id,entrance=d.entrance,lastSeen=GetGameTimer(),expires=GetGameTimer()+remaining};customers[d.id]=a
 CreateThread(function()
  local ok,err=pcall(function()
   -- Use known town pedestrians already supported by RedM, with a fallback.
   if gambling then Wait(math.max(0,math.min(8000,tonumber(d.arrivalDelay)or 0)))end
   if customers[d.id]~=a then return end
   local models={'A_F_M_VALTOWNFOLK_01','A_M_M_VALTOWNFOLK_01','S_M_M_VALCOWPOKE_01','A_M_M_BLWTOWNFOLK_01'}
   local index=math.max(1,math.min(4,math.floor(tonumber(d.patronIndex)or 1)))
   local profileModels={worker='S_M_M_VALCOWPOKE_01',traveler='A_M_M_BLWTOWNFOLK_01',wealthy='A_M_M_SDTOWNFOLK_01',high_roller='A_M_M_SDTOWNFOLK_01',vip='A_M_M_SDTOWNFOLK_01'}
   local h=(profileModels[d.customerType] and model(profileModels[d.customerType])) or model(models[index])or model('A_F_M_VALTOWNFOLK_01')or model('S_M_M_UNIBUTCHERS_01')
   if not h then report('No valid patron model',true);return end
   if customers[d.id]~=a then SetModelAsNoLongerNeeded(h);return end
   -- The saved entrance is a player-confirmed walkable position. Do not
   -- abort just because a custom interior has no terrain-height result.
   local ground=groundAt(d.entrance.x,d.entrance.y,d.entrance.z)
   local z=ground and math.abs(ground-d.entrance.z)<.8 and ground or d.entrance.z
   local ped=CreatePed(h,d.entrance.x+0.0,d.entrance.y+0.0,z+0.0,(d.entrance.heading or 0)+0.0,false,false,false,false)
   SetModelAsNoLongerNeeded(h)
   if not ped or ped==0 or not DoesEntityExist(ped)then report('CreatePed failed',true);return end
   a.ped=ped;visitStats.spawned=visitStats.spawned+1;report('Patron spawned')
   SetEntityAsMissionEntity(ped,true,true);pcall(Citizen.InvokeNative,0x283978A15512B2FE,ped,true)
   pcall(SetEntityVisible,ped,true);pcall(SetEntityAlpha,ped,255,false);pcall(SetBlockingOfNonTemporaryEvents,ped,true);pcall(SetEntityInvincible,ped,true)
   local sx,sy,sz=chair.x,chair.y,chair.z
   local heading=(chair.heading or 0)+180.0
   local target=chair
   if not chair.standing then
    local o=objects[chair.id];if o and DoesEntityExist(o.handle)then local q=GetEntityCoords(o.handle);sx,sy,sz=q.x,q.y,q.z end
    local dx,dy=(chair.tableX or sx)-sx,(chair.tableY or sy)-sy;local length=math.sqrt(dx*dx+dy*dy)
    if length>.1 then heading=math.deg(math.atan(-dx,dy));target={x=sx-dx/length*.65,y=sy-dy/length*.65,z=sz};sx=sx+dx/length*.035;sy=sy+dy/length*.035 end
    sz=sz+((C.HospitalitySeatHeight or {})[chair.item] or .47)
   end
   local arrived=walkTo(a,d.id,target,18000,1.15)
   if customers[d.id]~=a or not DoesEntityExist(ped)then return end
   if arrived then visitStats.arrived=visitStats.arrived+1;report('Patron reached service point')
   else
    -- Custom streamed buildings often lack usable navmesh. Retain the
    -- visible patron at the entrance rather than deleting it invisibly.
    -- For a linked chair with a streamed prop, fall back to its verified saved
    -- placement rather than relying on the custom building navmesh.
    visitStats.fallback=visitStats.fallback+1;ClearPedTasks(ped)
    local o=objects[chair.id]
    if (chair.standing or o and DoesEntityExist(o.handle)) and not nearPoint(GetEntityCoords(PlayerPedId()),chair,.9) then
     SetEntityCoordsNoOffset(ped,target.x+0.0,target.y+0.0,target.z+0.0,false,false,false);arrived=true;report('Path blocked; direct seating fallback')
    else
     report('Path blocked; retrying when seat becomes accessible')
     visitsSeen[d.id]=GetGameTimer()+15000;return
    end
   end
   a.arrived=arrived
   local sitMs=gambling and 240000 or d.kind=='waiting' and 240000 or 40000
   if arrived and not chair.standing then
    ClearPedTasks(ped)
    local scenario=joaat(d.kind=='gambling' and 'GENERIC_SEAT_CHAIR_TABLE_SCENARIO' or 'PROP_HUMAN_SEAT_CHAIR_TABLE_DRINKING')
    -- RDR3 native takes a scenario hash and 12 parameters.
    pcall(Citizen.InvokeNative,0x4D1F61FC34AF3CD1,ped,scenario,sx+0.0,sy+0.0,sz+0.0,heading,sitMs,true,true,'',0.0,false)
   elseif arrived then ClearPedTasks(ped)end
   local sitUntil=GetGameTimer()+sitMs
   while customers[d.id]==a and DoesEntityExist(ped) and GetGameTimer()<math.min(sitUntil,a.expires-10000) do if d.kind=='waiting' and a.kind=='served'then Wait(8000);break end;Wait(500)end
   if customers[d.id]~=a or not DoesEntityExist(ped)then return end
   ClearPedTasks(ped);walkTo(a,d.id,d.entrance,12000,1.5)
  end)
  if not ok then report('Native error: '..tostring(err),true);print('[frontier_property/customer] '..tostring(err))end
  if customers[d.id]==a then removeCustomer(d.id)end
 end)
end
RegisterNetEvent(E..'customerVisit',function(d)if source==65535 then customerVisit(d)end end)
CreateThread(function()
 while true do
  local pos=GetEntityCoords(PlayerPedId());local now=GetGameTimer()
  for id,a in pairs(customers)do if not LocalPlayer.state.IsInSession or not nearPoint(pos,a.entrance,95) or a.expires<now or now-a.lastSeen>6000 then removeCustomer(id);if a.kind=='gambling' and a.expires>now then visitsSeen[id]=nil end end end
  for id,untilAt in pairs(visitsSeen)do if now>=untilAt then visitsSeen[id]=nil end end
  if LocalPlayer.state.IsInSession and not interior then for _,d in pairs(world.customers or {})do if customers[d.id]then customers[d.id].kind=d.kind;customers[d.id].order=d.order;customers[d.id].expires=now+(tonumber(d.remainingMs)or 0);customers[d.id].lastSeen=now else customerVisit(d)end end end
  Wait(750)
 end
end)
RegisterCommand('propertycustomers',function()
 local active=0;for _ in pairs(customers)do active=active+1 end
 local queued=0;for _ in pairs(world.customers or {})do queued=queued+1 end
 print(('[frontier_property/customer] queued=%d active=%d received=%d spawned=%d arrived=%d blocked=%d failed=%d last=%s'):format(queued,active,visitStats.received,visitStats.spawned,visitStats.arrived,visitStats.fallback,visitStats.failed,visitStats.last))
 notice(('Customers: %d active · %d nearby visits · %s (details in F8)'):format(active,queued,visitStats.last))
end,false)
AddEventHandler('onClientResourceStop',function(r)if r==GetCurrentResourceName()then releaseVenueEdit(false);applyClears({});for id in pairs(customers)do removeCustomer(id)end end end)

CreateThread(function()
 while true do
  local labels={}
  if serviceFeed and GetGameTimer()<=feedUntil and LocalPlayer.state.IsInSession and not IsNuiFocused() and not IsPauseMenuActive() and type(GetScreenCoordFromWorldCoord)=='function'then
   local pos=GetEntityCoords(PlayerPedId());local orders={}
   for _,o in ipairs(serviceFeed.orders or {})do orders[o.id]=o end
   local function label(ped,o)
    if not ped or ped==0 or not DoesEntityExist(ped)then return end
    local q=GetEntityCoords(ped);if not nearPoint(pos,q,14)then return end
    local ok,visible,x,y=pcall(GetScreenCoordFromWorldCoord,q.x,q.y,q.z+1.10)
    if ok and (visible==true or visible==1)then labels[#labels+1]={id=o.id,item=o.item,quantity=o.quantity,ready=o.ready,x=x,y=y}end
   end
   for id,a in pairs(customers)do if a.venue==serviceFeed.venue and a.arrived and orders[a.order or id]then label(a.ped,orders[a.order or id])end end
   for _,o in pairs(orders)do if o.source=='Player' and o.target then local idx=GetPlayerFromServerId(o.target);if idx~=-1 then label(GetPlayerPed(idx),o)end end end
  end
  TriggerEvent('frontier_hud:hospitalityLabels',labels)
  Wait(serviceFeed and 100 or 600)
 end
end)
