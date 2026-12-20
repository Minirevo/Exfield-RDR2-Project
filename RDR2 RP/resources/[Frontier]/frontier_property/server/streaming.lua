local _ENV=PropertyRuntime
local markerCache={}
local function companyMarkers(who)
 if GetResourceState('frontier_business')~='started' then markerCache[who]=nil;return {} end
 local now=GetGameTimer();local cached=markerCache[who]
 if not cached or now>=cached.untilAt then
    local ok,rows=pcall(function()return exports.frontier_business:PropertyMapGrants(who)end)
    local plots={}
    if ok and type(rows)=='table'then for _,row in ipairs(rows)do
      if type(row.property_id)=='string' and type(row.grantor)=='string'then
       plots[row.property_id]=plots[row.property_id] or {};plots[row.property_id][row.grantor]=true
      end
    end end
    cached={plots=plots,untilAt=now+(ok and (C.CompanyMarkerCacheMs or 30000) or 10000)};markerCache[who]=cached
    -- Character-scoped cache: drop entries for expired inactive characters.
    for id,v in pairs(markerCache)do if id~=who and now-v.untilAt>60000 then markerCache[id]=nil end end
 end
 return cached.plots
end
function world(src)
    local p=position(src);local who=cid(src); if not p or not who then return end
    local data={claims={},objects={},markers={},cleared={}}; local v=visits[src]
    local function obj(key,model,x,y,z,h,action,sid,bid,ground)
        data.objects[#data.objects+1]={key=key,model=model,x=x,y=y,z=z,heading=h or 0,action=action,sid=sid,bid=bid,ground=ground==true}
    end
    if p.bucket==0 then
        data.customers=nearbyVenueVisits(p)
        local grants=companyMarkers(who)
        for sid,s in pairs(S.settlements) do if s.status=='active' then
            local kind=owner(s,who) and 'owner' or ((s.members or {})[who] and 'member' or nil)
            if not kind then for grantor in pairs(grants[sid] or {})do if owner(s,grantor)then kind='company';break end end end
            if kind or s.map then local m=public(s);m.kind=kind or 'public';data.markers[#data.markers+1]=m end
            if R.distance(p,s)<=s.radius+C.StreamDistance then
                data.claims[#data.claims+1]=public(s)
                for id,v in pairs(s.cleared or {})do if R.distance(p,v)<=120 then data.cleared[id]=v end end
                if R.distance(p,s)<=C.StreamDistance then
                    obj(sid..'fire',C.Camp.fire,s.x,s.y,s.z,0,'camp',sid,nil,true);data.objects[#data.objects].label=s.name
                    obj(sid..'tent',C.Camp.tent,s.x-3,s.y,s.z,0,nil,sid,nil,true)
                    obj(sid..'chest',C.Camp.chest,s.x+2,s.y,s.z,0,'chest',sid,nil,true)
                end
                for bid,b in pairs(s.buildings) do if R.distance(p,b)<=C.StreamDistance then
                    if b.complete then
                        local e=C.Exteriors[b.exterior]
                        if e then local parts=R.parts(e,C);for n,part in ipairs(parts) do
                            local q=R.buildingPart(b,part,parts)
                            obj(bid..':'..n,q.model,q.x,q.y,q.z,q.heading,part.farmSign and 'farmManage' or nil,sid,bid,false)
                            local o=data.objects[#data.objects];o.terrain=q.terrain;o.anchorZ=q.anchorZ;o.offsetZ=q.offsetZ;o.pitch=q.pitch;o.roll=q.roll
                            if part.farmSign or (e.farm=='well' and n==1) then o.interaction=2.5;o.action='farmManage';o.label=e.label end
                            if e.transport and n==1 and (allowed(s,cid(src),'work') or (b.transport and b.transport.public)) then o.interaction=8;o.action='transportStable';o.label='Private stable' end
                        end end
                        for n,part in ipairs(b.supports or {})do local q=R.transform(b,part);obj(bid..':foundation:'..n,q.model,q.x,q.y,q.z,q.heading,nil,sid,bid,false)end
                    else
                         obj(bid,C.Camp.construction,b.x,b.y,b.z,b.heading,'site',sid,bid,true)
                         data.objects[#data.objects].label=C.Exteriors[b.exterior].label..' · construction'
                         data.objects[#data.objects].interaction=5
                         for n,offset in ipairs({{x=2.2,y=0},{x=-2.2,y=0},{x=0,y=-2.5}})do
                          local q=R.transform(b,offset);obj(bid..':supplies:'..n,C.Camp.site,q.x,q.y,q.z,q.heading,nil,sid,bid,true)
                         end
                     end
                end end
                for fid,f in pairs(s.furniture or {}) do if R.distance(p,f)<=C.StreamDistance then obj(fid,C.Furniture[f.item].model,f.x,f.y,f.z,f.heading,R.role(f.item,C)=='storage' and 'storageFixture' or R.role(f.item,C)=='counter' and 'fixture' or C.Furniture[f.item].station and 'production' or R.role(f.item,C)=='wagon' and 'wagonBench' or R.role(f.item,C)=='card' and 'socialTable' or R.isDiningTable(f.item,C) and 'hospitalityOrder' or nil,sid,fid,false);local o=data.objects[#data.objects];o.label=C.Furniture[f.item].name;o.furnitureItem=f.item;o.pitch=f.pitch;o.roll=f.roll;o.editable=not (s.listing and s.listing.active) and allowed(s,who,'furnish')==true and R.distance(p,s)<=s.radius;if C.Furniture[f.item].door then local q=R.doorTransform(f);o.x=q.x;o.y=q.y;o.z=q.z;o.heading=q.heading;o.pitch=q.pitch;o.roll=q.roll;o.action='doorToggle';o.interaction=3.5;o.doorLocked=not R.doorPublic(s,C,fid);o.doorOpen=f.doorOpen==true;o.label=C.Furniture[f.item].name end;if o.action=='hospitalityOrder' and not R.diningCounter(s,C,fid)then o.action=nil end;if o.action=='socialTable' then local linked=R.linkOwner(s,fid,C);local l=linked and R.hospitalityLayout(s,C,linked);if linked and (not l or not l.open or not l.gambling or not R.activeLink(s,C,linked,fid))then o.action=nil end end end end
            end
        end end
    elseif v and v.actor==cid(src) then
        local s,b=findVisit(src)
        if b then for fid,f in pairs(b.furniture) do obj(fid,C.Furniture[f.item].model,f.x,f.y,f.z,f.heading,nil,s.id,b.id);data.objects[#data.objects].furnitureItem=f.item end end
    end
    TriggerClientEvent(E..'world',src,data)
end
