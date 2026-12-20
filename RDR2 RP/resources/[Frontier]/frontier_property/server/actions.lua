local _ENV=PropertyRuntime
local function furnitureEditBlock(f,fid)
    local def=f and C.Furniture[f.item]
    if not def then return 'Furniture is no longer available.' end
    if def.station and (GetResourceState('frontier_production')~='started' or exports.frontier_production:StationBound(fid)) then return 'Release production station first.' end
    if R.isFixture(f.item,C) and (GetResourceState('frontier_business')~='started' or exports.frontier_business:FixtureBound(fid)) then return 'Unregister and empty functional furniture before moving or picking it up.' end
end
function request(src,action,d)
    local id=cid(src)
    if not id or type(d)~='table' then return end
    local s=settlement(d.sid); local b=s and type(d.bid)=='string' and s.buildings[d.bid] or nil
    if action=='clearVegetation' or action=='restoreVegetation' then
        local plot=plotAt(src,id);local pos=position(src)
        if not plot or not owner(plot,id) or plot.listing or not pos then return notice(src,'Clear vegetation on your own settlement only.')end
        plot.cleared=plot.cleared or {}
        if action=='restoreVegetation'then
            local best,dist
            for key,v in pairs(plot.cleared)do local n=R.distance(pos,v);if n<=8 and (not dist or n<dist)then best,dist=key,n end end
            if not best then return notice(src,'No cleared tree within 8m.')end
            plot.cleared[best]=nil;save();return notice(src,'Vegetation restored.')
        end
        local model=tonumber(d.model)
        if not R.point(d) or not model or model%1~=0 or model<=0 or model>4294967295 or not R.near(pos,d,12) or R.distance(plot,d)+1>plot.radius then return notice(src,'Tree must be within your property and nearby.')end
        local ok,allowedModel=pcall(function()return exports.frontier_gathering:IsPropertyClearModel(model)end)
        if not ok or not allowedModel then return notice(src,'Only supported tree models can be cleared.')end
        local count=0
        for _,v in pairs(plot.cleared)do count=count+1;if v.model==model and R.near(v,d,1.3)then return notice(src,'Tree already cleared.')end end
        if count>=200 then return notice(src,'Land clearing limit reached (200). Restore unused entries first.')end
        plot.cleared[uuid()]={x=d.x,y=d.y,z=d.z,model=model};save();return notice(src,'Tree cleared permanently from your plot.')
    end
    if action=='doorToggle' or action=='doorLock' then return doorAction(src,s,d.bid,action)end
    if action=='hospitalityEntrance' or action=='venueToggle' or action=='venueEnd'then return venueEditAction(src,action,d)end
    if action=='hospitalityOrder'then
        local tableItem=s and s.furniture and s.furniture[d.bid]
        if not s or s.status~='active' or s.listing or not tableItem or not close(src,tableItem,4) then return end
        local counter=R.diningCounter(s,C,d.bid)
        if counter then TriggerEvent('frontier_business:fixture',src,s.id,counter,d.bid)
        else notice(src,'This dining table is not linked to an open establishment.')end
        return
    end
    if action=='market' then view(src,'market'); return end
    if action=='shop' then
        if GetResourceState('frontier_shops')=='started' then return notice(src,'Use /shop at the general store.') end
        if nearShop(src) then view(src,'shop') else notice(src,'Approach a property general store (Valentine, Rhodes or Blackwater).') end
        return
    end
    if action=='exit' then exit(src); return end
    if action=='cancelPreview' then previews[src]=nil; return end
    if action=='interior' then local x,y=findVisit(src); if x then view(src,'interior',x,y) end; return end
    if action=='camp' then if s and s.status=='active' and (nearCamp(src,s) or plotAt(src,id)==s) and (owner(s,id) or s.members[id]) then view(src,'camp',s) end; return end
    if action=='chest' then
        if s and not (s.listing and s.listing.active) and allowed(s,id,'storage') and close(src,{x=s.x+2,y=s.y,z=s.z},C.InteractionDistance) then inv:OpenStorage(src,chestId(s.id)) end; return
    end
    if action=='site' then
        if b and s.status=='active' and close(src,b,C.InteractionDistance) and (siteRight(s,b,id,'work') or siteRight(s,b,id,'deliver') or owner(s,id) or contractor(id,b,true)) then view(src,'site',s,b) else notice(src,'No construction permission at this site') end; return
    end
    if action=='fixture' or action=='storageFixture' then
        local f=s and s.furniture and s.furniture[d.bid]
        if s and s.status=='active' and f and (action=='storageFixture' and R.role(f.item,C)=='storage' or action=='fixture' and R.role(f.item,C)=='counter') and close(src,f,C.InteractionDistance) and GetResourceState('frontier_business')=='started' then
            TriggerEvent('frontier_business:fixture',src,s.id,d.bid)
        end
        return
    end
    if action=='enter' then return end
    if action=='furnitureMode' then
        local plot=plotAt(src,id)
        if not plot or (d.sid and plot.id~=d.sid) or plot.listing then return notice(src,'Stand on an authorized settlement first.')end
        TriggerClientEvent(E..'furnitureMode',src,{sid=plot.id,center=public(plot),radius=plot.radius})
        return
    end
    if action=='furnitureMenu' then local plot=plotAt(src,id);if plot then view(src,'furnitureMenu',plot) end;return end
    if action=='buyItem' then
        if GetResourceState('frontier_shops')=='started' then return notice(src,'Use the general store for new purchases.') end
        if not nearShop(src) then return notice(src,'You are too far from the general store.') end
        if type(d.item)~='string' then return notice(src,'Select a shop item.') end
        local def=d.item==C.Kit.id and C.Kit or C.Tools[d.item] or C.Furniture[d.item]
        if not def then return notice(src,'This item is not sold here.') end
        local a=account(src,id);if not a then return notice(src,'Your bank account is unavailable.') end
        queue({kind='shop',actor=id,src=src,item=d.item,account=a,amount=def.price})
        notice(src,'Purchase queued: '..def.name)
        return
    end
    if action=='buySettlement' then
        if not s or s.status~='active' or not s.listing or not s.listing.active or owner(s,id) or occupied(s.id) or s.debt>0 then return end
        if plotTransportBound(s) then return notice(src,'Resolve stable assets before selling this plot.') end
        if GetResourceState('frontier_business')=='started' and exports.frontier_business:PlotHasBusinessFixtures(s.id) then return notice(src,'Resolve registered commercial furniture before selling this plot.') end
        for fid,f in pairs(s.furniture or {}) do if C.Furniture[f.item].station and (GetResourceState('frontier_production')~='started' or exports.frontier_production:StationBound(fid)) then return notice(src,'Release production stations before transferring this plot.') end end
        if tonumber(d.price)~=s.listing.price then return end
        local a=account(src,id); local payments=shares(s,s.listing.price)
        if a and payments then queue({kind='sale',actor=id,src=src,sid=s.id,account=a,amount=s.listing.price,payouts=payments}) end
        return
    end
    if action=='place' then
        local p=previews[src]; previews[src]=nil
        if not p or p.actor~=id or p.untilTime<os.time() or not R.point(d) or not R.finite(d.heading) then return end
        s=settlement(p.sid); b=s and p.bid and s.buildings[p.bid] or nil
        if not s or s.status~='active' or (s.listing and s.listing.active) then return notice(src,'Settlement is unavailable or listed for sale.') end
        local pos=position(src)
        if not pos or not R.near(pos,d,C.PlacementDistance) or math.abs(pos.z-d.z)>C.MaxHeightOffset then return notice(src,'Invalid placement range.') end
        if p.mode=='furniture' or p.mode=='moveFurniture' then
            if pos.bucket~=0 or not allowed(s,id,'furnish') or R.distance(s,d)>s.radius or R.distance(s,pos)>s.radius then return notice(src,'Furniture must remain on your plot.') end
            local f=C.Furniture[p.item];if not f then return end
            s.furniture=s.furniture or {}
            for k,v in pairs(s.furniture) do
                if k~=p.fid then
                    local other=C.Furniture[v.item]
                    if f.station or (other and other.station) then
                        local function axes(def,h)
                            local a=math.rad(h or 0);local x,y=math.cos(a),math.sin(a)
                            local z=def and def.dimensions or {0.5,0.5,0.5}
                            return {{x=x,y=y,r=z[1]/2+.15},{x=-y,y=x,r=z[2]/2+.15}},z[3]
                        end
                        local A,ah=axes(f,d.heading);local B,bh=axes(other,v.heading)
                        local dx,dy=v.x-d.x,v.y-d.y
                        local function separated(u)
                            local function extent(t) return math.abs(t[1].x*u.x+t[1].y*u.y)*t[1].r+math.abs(t[2].x*u.x+t[2].y*u.y)*t[2].r end
                            return math.abs(dx*u.x+dy*u.y)>=extent(A)+extent(B)
                        end
                        if math.abs(v.z-d.z)<math.max(ah,bh) and not separated(A[1]) and not separated(A[2]) and not separated(B[1]) and not separated(B[2]) then return notice(src,'Production station footprint overlaps furniture.') end
                    elseif R.near(v,d,(f.role=='construction' and other and other.role=='construction') and .05 or .5) then return notice(src,'Furniture overlaps.') end
                end
            end
            local pitch,roll=d.pitch==nil and 0 or d.pitch,d.roll==nil and 0 or d.roll
            if not R.validTilt(pitch,roll,C.MaxPlacementTilt or 8)then return notice(src,'Invalid placement tilt.')end
            local furniture={item=p.item,x=d.x,y=d.y,z=d.z,heading=d.heading%360,pitch=pitch,roll=roll}
            if p.mode=='moveFurniture' then
                local old=s.furniture[p.fid]
                if not old or old.item~=p.item then return notice(src,'Furniture is no longer available.') end
                local original=p.original
                if not original or old.x~=original.x or old.y~=original.y or old.z~=original.z or old.heading~=original.heading or (old.pitch or 0)~=(original.pitch or 0) or (old.roll or 0)~=(original.roll or 0) then return notice(src,'Furniture changed. Open its controls again.') end
                local blocked=furnitureEditBlock(old,p.fid);if blocked then return notice(src,blocked) end
                if f.door then furniture.doorLocked=old.doorLocked;furniture.doorOpen=false end
                s.furniture[p.fid]=furniture;save();notice(src,'Furniture moved.')
            else
                 local j={kind='furniture',actor=id,src=src,sid=s.id,fid=uuid(),item=p.item,furniture=furniture,physical=true,repeatPlace=d.repeatPlace==true}
                 if p.purchase then
                  if not owner(s,id) then return notice(src,'Only the owner can buy furniture directly')end
                  local a=account(src,id);if not a then return notice(src,'Bank account unavailable')end
                  j.kind='furniturePurchase';j.account=a;j.amount=f.price;j.repeatPlace=false
                 end
                 queue(j)
             end
            return
        end
        local e=C.Exteriors[p.exterior]; local i=nil
        if pos.bucket~=0 or not allowed(s,id,p.mode=='move' and 'move' or 'build') or not R.exteriorAvailable(e) or not R.fits(s,d,e.radius,p.mode=='move' and p.bid or nil) then return notice(src,'Building must fit inside the claim and avoid other structures.') end
        -- No new automatic supports may be created by a client.
        local partHeights=R.buildingTerrain(e,C,d.partHeights,nil,nil)
        local partTilts=R.placementTilts(e,C,d.partTilts)
        if not partHeights or not partTilts then return notice(src,'Invalid building alignment.')end
        if p.mode=='move' then
            if not b or not b.complete or occupied(s.id) or b.exterior~=p.exterior then return end
            -- Furniture is plot-owned and stays at its world position on relocation.
            if transportBound(b) then return notice(src,'Empty the stable before moving.') end
            b.x,b.y,b.z,b.heading=d.x,d.y,d.z,d.heading%360;b.partHeights=partHeights;b.partTilts=partTilts;b.supports=nil;b.foundationFootprints=nil
            if b.transport then b.transport.spawn=nil end
        else
            local bid=uuid(); if i then
                S.nextBucket=S.nextBucket+1
                if S.nextBucket>C.InteriorBucketLimit then error('bucket range exhausted') end
            end
            s.buildings[bid]={id=bid,exterior=p.exterior,interior=nil,x=d.x,y=d.y,z=d.z,heading=d.heading%360,radius=e.radius,partHeights=partHeights,partTilts=partTilts,
                stages=buildingStages(e,i),stage=1,delivered={},progress=0,complete=false,capacity=R.capacity(e,i),
                furniture={},bucket=S.nextBucket,locked=true,value=e.value+(i and i.value or 0)}
        end
        save(); if p.mode~='move' then if GetResourceState('frontier_character')=='started' then pcall(function()exports.frontier_character:QuestProgress(id,'plot_build')end)end end;notice(src,'Placement saved.'); return
    end
    if action=='stopWork' then stopConstruction(src,'Construction stopped.'); return end
    if not s or s.status~='active' then return end
    if s.listing and s.listing.active and action~='unlist' and action~='approve' and action~='tax' then return notice(src,'Cancel the market listing before changing this settlement.') end
    if action=='facilityAssign' or action=='facilityMark' or action=='facilityOpen' or action=='furniturePlace' then return propertyLedgerAction(src,s,id,action,d) end
    if action=='contractOffer' or action=='contractAccept' or action=='contractCancel' then return contractAction(src,s,b,id,action,d) end
    if action=='deliver' or action=='work' then
        if not b or b.complete or not close(src,b) then return end
        local stage=b.stages[b.stage]; if not stage then return end
        if action=='deliver' and siteRight(s,b,id,'deliver') then
            local count=tonumber(d.quantity)
            if type(d.item)~='string' or not count or count%1~=0 or count<1 or count>(stage.materials[d.item] or 0)-(b.delivered[d.item] or 0) then return end
            queue({kind='deliver',actor=id,src=src,sid=s.id,bid=b.id,item=d.item,qty=count})
        elseif action=='work' and siteRight(s,b,id,'work') then
            for player,w in pairs(workers)do if player~=src and w.bid==b.id then return notice(src,'Another worker is already at this site') end end
            workers[src]={sid=s.id,bid=b.id,actor=id,seq=0,lastHit=GetGameTimer()};TriggerClientEvent(E..'close',src);notice(src,'Construction work started. Complete the timing challenges.')
        end
        return
    end
    if action=='furnitureEdit' or action=='furnitureMark' or action=='moveFurniture' or action=='removeFurniture' then
        if not allowed(s,id,'furnish') or type(d.fid)~='string' then return end
        local f=(s.furniture or {})[d.fid]
        if f then
            if plotAt(src,id)~=s then return notice(src,'Stand on an authorized settlement first.') end
            local def=C.Furniture[f.item];if not def then return notice(src,'Furniture is no longer available.') end
            if action=='furnitureMark' then
                TriggerClientEvent(E..'close',src)
                TriggerClientEvent(E..'facilityRoute',src,{x=f.x,y=f.y,z=f.z},def.name)
                return
            end
            if not close(src,f,C.InteractionDistance) then return notice(src,'Approach the furniture and use G to manage it.') end
            local blocked=furnitureEditBlock(f,d.fid)
            if action=='furnitureEdit' then
                TriggerClientEvent(E..'menu',src,{kind='furnitureEdit',settlement=public(s),target={id=d.fid,name=def.name,item=f.item,blocked=blocked}})
                return
            end
            if blocked then return notice(src,blocked) end
            if action=='moveFurniture' then beginPreview(src,s,nil,nil,nil,action,d.fid,f.item)
            else
                queue({kind=action,actor=id,src=src,sid=s.id,fid=d.fid,item=f.item,physical=true})
                TriggerClientEvent(E..'close',src)
            end
        elseif action=='removeFurniture' and b and b.furniture[d.fid] and nearCamp(src,s) then
            queue({kind=action,actor=id,src=src,sid=s.id,bid=b.id,fid=d.fid,item=b.furniture[d.fid].item})
        else notice(src,'Furniture is no longer available.') end
        return
    end
    if not nearCamp(src,s) and not ((action=='plan' or action=='move') and plotAt(src,id)==s) then return end
    if action=='plan' and allowed(s,id,'build') then
        local e=type(d.exterior)=='string' and C.Exteriors[d.exterior]
        if not e then return end
        beginPreview(src,s,nil,d.exterior,nil,'build')
    elseif action=='rename' and allowed(s,id,'members') then
        if type(d.name)~='string' or #d.name<1 or #d.name>60 or not utf8.len(d.name) or d.name:find('%c') then return end
        s.name=d.name; save()
    elseif action=='map' and owner(s,id) then s.map=not s.map; save()
    elseif action=='member' and allowed(s,id,'members') then
        local target=tonumber(d.target); local other=target and target%1==0 and target>0 and cid(target)
        if type(d.character)=='string' and s.members[d.character] then other=d.character end
        if not other or other==id or s.owners[other] then return end
        if not owner(s,id) and s.members[other] then for _,k in ipairs(C.Permissions) do if s.members[other][k] and not allowed(s,id,k) then return notice(src,'Cannot manage a member with higher permissions.') end end end
        local rights={}; if type(d.rights)=='table' then for _,k in ipairs(C.Permissions) do if d.rights[k]==true and allowed(s,id,k) then rights[k]=true end end end
        if d.remove==true then s.members[other]=nil else s.members[other]=rights end
        save()
    elseif action=='coowner' and owner(s,id) and s.primary==id and not s.listing then
        local target=tonumber(d.target); local other=target and target%1==0 and target>0 and cid(target)
        if other and other~=id and bank(other) then s.owners[other]=true; s.members[other]=nil; save() end
    elseif action=='removeCoowner' and owner(s,id) and s.primary==id and not s.listing then
        -- Ownership is an economic right; removal is voluntary, never unilateral.
        notice(src,'Co-owners must relinquish their own share.')
    elseif action=='relinquish' and owner(s,id) and s.primary~=id and not s.listing then
        if d.confirm~='RELINQUISH' then return end
        s.owners[id]=nil; s.members[id]=nil; save()
    elseif action=='expand' and allowed(s,id,'expand') then
        local radius=s.radius+C.ExpansionStep
        local ok,err=R.claim(s,radius,S.settlements,s.id,C); if not ok then return notice(src,err) end
        local a=account(src,id); if a then queue({kind='expand',actor=id,src=src,sid=s.id,radius=radius,account=a,amount=R.expansion(s,C)}) end
    elseif action=='tax' and allowed(s,id,'finance') and s.debt>0 then
        local a=account(src,id); if a then queue({kind='tax',actor=id,src=src,sid=s.id,account=a,amount=s.debt}) end
    elseif action=='list' and owner(s,id) and s.debt==0 and not occupied(s.id) then
        if plotTransportBound(s) then return notice(src,'Empty or relocate stable horses and wagons first.') end
        if plotHasContracts(s) then return notice(src,'Resolve construction contracts before listing the settlement') end
        if GetResourceState('frontier_business')=='started' and exports.frontier_business:PlotHasBusinessFixtures(s.id) then return notice(src,'Unregister commercial furniture before listing this plot.') end
        for fid,f in pairs(s.furniture or {}) do if C.Furniture[f.item].station and (GetResourceState('frontier_production')~='started' or exports.frontier_production:StationBound(fid)) then return notice(src,'Release production stations before transferring this plot.') end end
        for _,b in pairs(s.buildings) do if C.Exteriors[b.exterior].farm and (GetResourceState('frontier_farming')~='started' or exports.frontier_farming:FacilityBound(b.id)) then return notice(src,'Release farm facilities before listing.') end end
        local price=tonumber(d.price)
        if not price or price%1~=0 or price<1 or price>100000000 then return end
        s.listing={price=price,approvals={[id]=true},active=false}
        local all=true; for who in pairs(s.owners) do if not s.listing.approvals[who] then all=false end end
        s.listing.active=all; save()
    elseif action=='approve' and owner(s,id) and s.listing then
        s.listing.approvals[id]=true; local all=true; for who in pairs(s.owners) do if not s.listing.approvals[who] then all=false end end
        s.listing.active=all; save()
    elseif action=='unlist' and owner(s,id) then s.listing=nil; save()
    elseif action=='abandon' and owner(s,id) and s.primary==id and not occupied(s.id) then
        if plotTransportBound(s) then return notice(src,'Empty or relocate stable horses and wagons first.') end
        if plotHasContracts(s) then return notice(src,'Resolve construction contracts before abandoning the settlement') end
        if GetResourceState('frontier_business')=='started' and exports.frontier_business:PlotHasBusinessFixtures(s.id) then return notice(src,'Resolve registered commercial furniture before abandoning this plot.') end
        for fid,f in pairs(s.furniture or {}) do if C.Furniture[f.item].station and (GetResourceState('frontier_production')~='started' or exports.frontier_production:StationBound(fid)) then return notice(src,'Release production stations before transferring this plot.') end end
        for _,b in pairs(s.buildings) do if C.Exteriors[b.exterior].farm and (GetResourceState('frontier_farming')~='started' or exports.frontier_farming:FacilityBound(b.id)) then return notice(src,'Release farm facilities before abandoning.') end end
        local count=0; for _ in pairs(s.owners) do count=count+1 end
        if count~=1 or s.debt>0 then return notice(src,'Co-owned or indebted settlements cannot be abandoned.') end
        if d.confirm~='ABANDON' then return end
        s.status='abandoned'; s.listing=nil; save()
    elseif action=='upgrade' and b and b.complete and allowed(s,id,'build') and not occupied(s.id) then
        if transportBound(b) then return notice(src,'Empty the stable before upgrading.') end
        local e=C.Exteriors[b.exterior]; local n=type(d.exterior)=='string' and C.Exteriors[d.exterior]
        local i=b.interior and C.Interiors[b.interior]
        if not R.exteriorAvailable(n) or n.category~=e.category or n.slots<=e.slots or n.interior~=e.interior or not R.fits(s,b,n.radius,b.id) then return notice(src,'Invalid upgrade.') end
        b.exterior=d.exterior; b.radius=n.radius; b.capacity=R.capacity(n,i); b.value=n.value+(i and i.value or 0)
        b.stages=buildingStages(n,nil); b.stage=1; b.delivered={}; b.progress=0; b.complete=false; save()
    elseif action=='move' and b and b.complete and allowed(s,id,'move') then if transportBound(b) then return notice(src,'Empty the stable before moving.') end; if C.Exteriors[b.exterior].farm then return notice(src,'Farm structures cannot be moved in this release.') end; beginPreview(src,s,b,b.exterior,b.interior,'move')
    elseif action=='demolish' and b and allowed(s,id,'demolish') and not occupied(s.id) and d.confirm=='DEMOLISH' then
        if transportBound(b) then return notice(src,'Empty the stable before demolition.') end
        if contractLocked(b) then return notice(src,'Resolve the funded construction contract before demolition') end
        if C.Exteriors[b.exterior].farm and (GetResourceState('frontier_farming')~='started' or exports.frontier_farming:FacilityBound(b.id)) then return notice(src,'Release the farming facility first.') end
        if next(b.furniture) then return notice(src,'Recover legacy furniture at camp before demolition.') end
        s.buildings[b.id]=nil; save()
    elseif action=='lock' then return notice(src,'Place a door kit and use G to open it. Use /propertydoorlock beside the door to change its lock.')
    end
    if action~='plan' and action~='move' and s.status=='active' and (owner(s,id) or s.members[id]) then view(src,'camp',s) elseif s.status~='active' then TriggerClientEvent(E..'close',src) end
end
RegisterNetEvent(E..'action',function(action,d)
    local src=tonumber(source); if not src or src<=0 or type(action)~='string' or #action>32 then return end
    local now=GetGameTimer(); if rate[src] and now-rate[src]<200 then return end; rate[src]=now
    if action=='venueEnd' then endVenueEdit(src);return end
    run(src,function() request(src,action,d) end,action=='exit')
end)
AddEventHandler('frontier:inventoryItemUsed',function(src,id,itemId)
    if itemId~=C.Kit.id and not C.Furniture[itemId] then return end
    CreateThread(function()
        run(src,function()
            if cid(src)~=id then return end
            local p=position(src); if not p or not R.point(p) then return end
            if itemId==C.Kit.id then
                if p.bucket~=0 then return end
                local ok,err=R.claim(p,C.InitialRadius,S.settlements,nil,C); if not ok then return notice(src,err) end
                local sid=uuid()
                local claim={id=sid,name='New settlement',x=p.x,y=p.y,z=p.z,radius=C.InitialRadius,owners={[id]=true},primary=id,
                    members={},buildings={},furniture={},status='active',debt=0,nextTax=os.time()+C.TaxPeriod}
                queue({kind='claim',actor=id,src=src,sid=sid,item=itemId,claim=claim})
            else
                local s=plotAt(src,id)
                if not s or (s.listing and s.listing.active) then return notice(src,'Stand on an authorized settlement first.') end
                TriggerClientEvent('frontier_inventory:close',src)
                beginPreview(src,s,nil,nil,nil,'furniture',nil,itemId)
            end
        end)
    end)
end)
exports('CanAccessCampStorage',function(src,storage)
    if not ready or next(S.jobs) or type(storage)~='string' then return false end
    local s=settlement(storage:match('^property_([a-f0-9]+)$'))
    return s and not (s.listing and s.listing.active) and allowed(s,cid(src),'storage') and close(src,{x=s.x+2,y=s.y,z=s.z},C.InteractionDistance) or false
end)
exports('GetProperty',function(id) local s=ready and settlement(id); if s and s.status=='active' then return public(s) end end)
exports('CanAccessProperty',function(id,sid,permission) return ready and allowed(settlement(sid),id,permission)==true end)

exports('GetBusinessFixture',function(sid,fid)
    if GetInvokingResource()~='frontier_business' or not ready then return end
    local s=settlement(sid);local f=s and s.furniture and s.furniture[fid]
    if not s or s.status~='active' or (s.listing and s.listing.active) or not f or not R.isFixture(f.item,C) then return end
    return {item=f.item,kind=R.role(f.item,C),x=f.x,y=f.y,z=f.z,heading=f.heading}
end)
exports('GetOwnedPlots',function(who)
    if GetInvokingResource()~='frontier_business' or not ready then return {} end
    local out={};for id,s in pairs(S.settlements) do if owner(s,who) then out[#out+1]=public(s) end end;return out
end)

exports('GetBusinessFixtureRecovery',function(sid,fid)
    if GetInvokingResource()~='frontier_business' or not ready then return end
    local s=settlement(sid);local f=s and s.furniture and s.furniture[fid]
    if not f or not R.isFixture(f.item,C) then return end
    return {item=f.item,kind=R.role(f.item,C),x=f.x,y=f.y,z=f.z,heading=f.heading}
end)

exports('GetFarmBuildings',function(src)
    if GetInvokingResource()~='frontier_farming' or not ready then return {} end
    local p=position(src);if not p or p.bucket~=0 then return {} end
    local result={}
    for sid,s in pairs(S.settlements) do if s.status=='active' and not s.listing and R.distance(p,s)<=s.radius+C.StreamDistance then
        for bid,b in pairs(s.buildings) do local e=C.Exteriors[b.exterior]
            if b.complete and e and e.farm and R.distance(p,b)<=C.StreamDistance then
                result[#result+1]={id=bid,plot=sid,x=b.x,y=b.y,z=b.z,heading=b.heading,kind=e.farm,size=e.size,width=e.width,length=e.length,personalOwner=s.primary}
            end
        end
    end end
    return result
end)
exports('FarmBuilding',function(sid,bid,who)
    if GetInvokingResource()~='frontier_farming' or not ready then return end
    local s=settlement(sid);local b=s and s.buildings[bid];local e=b and C.Exteriors[b.exterior]
    if not s or s.status~='active' or s.listing or not b or not b.complete or not e or not e.farm then return end
    return {id=bid,plot=sid,x=b.x,y=b.y,z=b.z,heading=b.heading,kind=e.farm,size=e.size,width=e.width,length=e.length,personalOwner=s.primary,owned=owner(s,who)==true}
end)

-- Resolve company workplace identity from persisted property geometry, even when the employee is far away.
exports('CompanyWorkplace',function(sid,bid,grantor)
 if GetInvokingResource()~='frontier_business' or not ready then return nil end
 local s=settlement(sid)
 if not s or not owner(s,grantor) or s.listing then return nil end
 local b=s.buildings[bid];local e=b and C.Exteriors[b.exterior]
 if b and b.complete and e and e.farm then
  return {id=bid,plot=sid,plotName=s.name,x=b.x,y=b.y,z=b.z,heading=b.heading,kind=e.farm,size=e.size,width=e.width,length=e.length}
 end
 local f=s.furniture and s.furniture[bid];local d=f and C.Furniture[f.item]
 if f and d and d.station then return {id=bid,plot=sid,plotName=s.name,x=f.x,y=f.y,z=f.z,heading=f.heading,kind='production',stationKind=d.station,name=d.name,width=2,length=2} end
end)

-- Read-only ledger projection scoped to the caller's loaded character.
exports('LedgerOwnedPlots',function(src)
 if GetInvokingResource()~='frontier_character' or not ready then error('Property registry unavailable') end
 local who=exports.frontier_core:GetPlayerCharacterId(src);if not who then error('Character unavailable') end
 local out={};for _,p in pairs(S.settlements) do if owner(p,who) then out[#out+1]={name=p.name,radius=p.radius,status=p.status} end end
 table.sort(out,function(a,b)return tostring(a.name)<tostring(b.name)end);return out
end)

exports('OwnerAtCamp',function(src,sid)
 local caller=GetInvokingResource()
 if caller~='frontier_farming' and caller~='frontier_production' and caller~='frontier_business' then return false end
 local s=ready and settlement(sid);local who=cid(src)
 return s and owner(s,who) and not s.listing and nearCamp(src,s) and true or false
end)
function propertyLedgerAction(src,s,who,a,d)
 if (not nearCamp(src,s) and not (a=='furniturePlace' and plotAt(src,who)==s)) or not owner(s,who) or s.listing then return notice(src,'Approach your property as its owner') end
 if a=='furniturePlace' then
  if type(d.item)~='string' or not C.Furniture[d.item] then return notice(src,'Select a valid furniture kit') end
  beginPreview(src,s,nil,nil,nil,'furniture',nil,d.item)
  if d.purchase==true and previews[src]then previews[src].purchase=true end
  return
 end
 local function resolve(id)
  if type(id)~='string' or #id~=32 then return end
  local b=s.buildings[id];local e=b and C.Exteriors[b.exterior]
  if b and b.complete and e and e.farm then return b,'farm',e.label end
  local f=s.furniture[id];local v=f and C.Furniture[f.item]
  if v and v.station then return f,'production',v.name end
  if v and R.isFixture(f.item,C) then return f,'storage',v.name end
 end
 if a=='facilityAssign' then
  if d.confirm~='ASSIGN' or type(d.company)~='string' or type(d.ids)~='table' or #d.ids<1 or #d.ids>32 then return notice(src,'Select 1–32 facilities and confirm assignment') end
  local done,failed,seen=0,{},{}
  for _,fid in ipairs(d.ids)do
   if type(fid)=='string' and not seen[fid] then
    seen[fid]=true;local f,kind,label=resolve(fid)
    local ok,result,msg=false,false,'Facility unavailable'
    if f and kind=='farm' and GetResourceState('frontier_farming')=='started' then ok,result,msg=pcall(function()return exports.frontier_farming:AssignPropertyFacility(src,s.id,fid,d.company)end)
    elseif f and kind=='production' and GetResourceState('frontier_production')=='started' then ok,result,msg=pcall(function()return exports.frontier_production:AssignPropertyStation(src,s.id,fid,d.company)end) end
    if ok and result then done=done+1 else failed[#failed+1]=(label or 'Facility')..': '..tostring(ok and msg or result) end
   end
  end
  view(src,'camp',s);return notice(src,done..' facility assignments saved.'..(#failed>0 and ' Failed: '..table.concat(failed,'; ') or ' Relink storage where needed.'))
 end
 local f,kind,label=resolve(d.id)
 if not f then return notice(src,'Facility not available') end
 if a=='facilityMark' then TriggerClientEvent(E..'facilityRoute',src,{x=f.x,y=f.y,z=f.z},label);return end
 if a=='facilityOpen' then
  if not close(src,f,kind=='farm' and math.min(20,math.max(C.Exteriors[f.exterior].width or 2,C.Exteriors[f.exterior].length or 2)/2+2) or C.InteractionDistance) then return notice(src,'Approach the marked facility first') end
  TriggerClientEvent(E..'openFacility',src,s.id,d.id,kind,f.item);return
 end
end
