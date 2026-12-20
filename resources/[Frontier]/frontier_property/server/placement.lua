local _ENV=PropertyRuntime
function plotAt(src,id)
    local pos=position(src)
    if not pos or pos.bucket~=0 then return end
    for _,s in pairs(S.settlements) do
        if s.status=='active' and R.distance(s,pos)<=s.radius and allowed(s,id,'furnish') then return s end
    end
end
function beginPreview(src,s,b,exterior,interior,mode,fid,itemId,nextOrigin)
    previews[src]=nil
    local id=cid(src)
    local isFurniture=mode=='furniture' or mode=='moveFurniture'
    local e=not isFurniture and C.Exteriors[exterior]
    if not isFurniture and not R.exteriorAvailable(e) then return notice(src,'This structure requires an installed asset resource.') end
    previews[src]={sid=s.id,bid=b and b.id,exterior=exterior,mode=mode,fid=fid,item=itemId,actor=id,untilTime=os.time()+600}
    local model=isFurniture and C.Furniture[itemId].model or e.model
    local origin=b and mode=='move' and {x=b.x,y=b.y,z=b.z,heading=b.heading,partHeights=b.partHeights,partTilts=b.partTilts,legacySupports=#(b.supports or {})>0} or nil
    if mode=='moveFurniture' then
        local old=s.furniture[fid]
        origin={x=old.x,y=old.y,z=old.z,heading=old.heading,pitch=old.pitch or 0,roll=old.roll or 0}
        previews[src].original=origin
    elseif nextOrigin then origin=nextOrigin end
    local blockers={}
    if not isFurniture then for k,v in pairs(s.buildings) do if mode~='move' or k~=b.id then blockers[k]={x=v.x,y=v.y,z=v.z,radius=math.max(v.radius,(C.Exteriors[v.exterior] or {}).radius or 0)} end end end
    local f=isFurniture and C.Furniture[itemId]
    local snaps={};if f and f.snapLength then for k,v in pairs(s.furniture or {})do if v.item==itemId and k~=fid then snaps[#snaps+1]={x=v.x,y=v.y,z=v.z,heading=v.heading} end end end
    TriggerClientEvent(E..'preview',src,{snapLength=f and f.snapLength,snaps=snaps,model=model,parts=e and R.parts(e,C) or nil,mode=mode,fid=fid,origin=origin,claim=public(s),blockers=blockers,radius=e and e.radius or nil,furniture=isFurniture,furnitureItem=isFurniture and itemId or nil,terrainBuilding=e and not e.farm and not e.transport,description=e and e.description})
end
