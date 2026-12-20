local _ENV=PropertyRuntime
function public(s)
    return {id=s.id,name=s.name,x=s.x,y=s.y,z=s.z,radius=s.radius,map=s.map==true}
end
function occupied(sid)
    for _,v in pairs(visits) do if v.sid==sid then return true end end
    return false
end
function view(src,kind,s,b)
    local id=cid(src)
    if not id then return end
    local catalogue={};for key,e in pairs(C.Exteriors)do local copy={};for k,v in pairs(e)do copy[k]=v end;copy.available=R.exteriorAvailable(e);catalogue[key]=copy end
    local data={kind=kind,catalogue=catalogue,interiors=C.Interiors,permissions=C.Permissions,shop={C.Kit},market={}}
    for key,t in pairs(C.Tools) do data.shop[#data.shop+1]={id=key,name=t.name,grams=t.grams,price=t.price} end
    for key,t in pairs(C.Furniture) do data.shop[#data.shop+1]={id=key,name=t.name,grams=t.grams,price=t.price} end
    if s then
        if owner(s,id) then if GetResourceState('frontier_character')=='started' then pcall(function()exports.frontier_character:QuestProgress(id,'plot_claim')end)end;if next(s.buildings or {}) then if GetResourceState('frontier_character')=='started' then pcall(function()exports.frontier_character:QuestProgress(id,'plot_build')end)end end;if next(s.furniture or {}) then if GetResourceState('frontier_character')=='started' then pcall(function()exports.frontier_character:QuestProgress(id,'plot_furnish')end)end end end
        data.settlement=public(s); data.settlement.debt=s.debt; data.settlement.tax=R.tax(s,C)
        data.settlement.expansion=R.expansion(s,C); data.settlement.owner=owner(s,id)==true; data.settlement.primaryOwner=s.primary==id
        data.settlement.rights={}; for _,perm in ipairs(C.Permissions) do data.settlement.rights[perm]=allowed(s,id,perm)==true end
        if allowed(s,id,'members') then data.settlement.members=s.members; data.settlement.owners=s.owners end
        data.settlement.listing=s.listing
        data.furniture={};data.legacyFurniture={};data.furnitureCatalogue={}
        for item,def in pairs(C.Furniture)do local copy={};for k,v in pairs(def)do copy[k]=v end;copy.venuePotential=R.hospitalityPotential(item,C);data.furnitureCatalogue[item]=copy end
        if kind=='camp' and owner(s,id) and GetResourceState('frontier_business')=='started' then data.facilities,data.facilityCompanies=facilityLedger(s,id) end
        if allowed(s,id,'furnish') then
            local pos=position(src)
            for fid,f in pairs(s.furniture or {}) do
                local distance=pos and pos.bucket==0 and math.sqrt(R.distance(pos,f)^2+(pos.z-f.z)^2) or nil
                data.furniture[fid]={item=f.item,name=C.Furniture[f.item].name,x=f.x,y=f.y,z=f.z,heading=f.heading,distance=distance,nearby=distance~=nil and distance<=C.InteractionDistance}
            end
            for bid,x in pairs(s.buildings) do for fid,f in pairs(x.furniture) do data.legacyFurniture[fid]={item=f.item,bid=bid} end end
        end
        data.buildings={}; if kind~='site' then for _,x in pairs(s.buildings) do
            local info=buildingInfo(x); info.furniture=nil;info.contract=contractInfo(s,x,id); data.buildings[#data.buildings+1]=info
        end end
        if owner(s,id) and GetResourceState('frontier_business')=='started' then data.contractCompanies=exports.frontier_business:ConstructionCompanies() end
        if b then data.building=buildingInfo(b);data.building.contract=contractInfo(s,b,id); if kind~='interior' then data.building.furniture=nil end end
        if kind=='site' and b then data.settlement.rights.work=siteRight(s,b,id,'work');data.settlement.rights.deliver=siteRight(s,b,id,'deliver') end
    end
    if kind=='market' then
        for _,x in pairs(S.settlements) do if x.status=='active' and x.listing and x.listing.active then
            data.market[#data.market+1]={id=x.id,name=x.name,radius=x.radius,price=x.listing.price,buildings=(function() local n=0; for _ in pairs(x.buildings) do n=n+1 end; return n end)()}
        end end
    end
    TriggerClientEvent(E..'menu',src,data)
end
function nearCamp(src,s) return s and s.status=='active' and close(src,s) end
function nearShop(src)
    local pos=position(src)
    if not pos or pos.bucket~=0 then return false end
    for _,p in ipairs(C.Shops) do
        if R.distance(pos,p)<=C.ShopDistance and math.abs(pos.z-p.z)<=C.ShopHeightTolerance then return true end
    end
    return false
end

exports('ShopCatalog',function()
 if GetInvokingResource()~='frontier_shops' then return false,'forbidden' end
 local out={}
 out[C.Kit.id]={id=C.Kit.id,name=C.Kit.name,category='Settlement',buy=C.Kit.price}
 for id,d in pairs(C.Tools) do out[id]={id=id,name=d.name,category=id:match('^gather_') and 'Tools' or 'Settlement',buy=d.price} end
 for id,d in pairs(C.Furniture) do out[id]={id=id,name=d.name,category=d.category or 'Furniture',buy=d.price} end
 return true,out
end)

-- Owner-facing ledger: use persisted registrations, not nearby object discovery.
function facilityLedger(s,who)
 local list,owners={},{}
 local business=exports.frontier_business
 local choices=business:PropertyFacilityCompanies(who,s.id) or {}
 for _,c in ipairs(choices.all or {})do owners[c.id]=c.name end
 local farm,production,fixtures={},{},{}
 if GetResourceState('frontier_farming')=='started' then
  for _,f in ipairs(MySQL.query.await('SELECT id,owner_type,owner_id,storage FROM ff_facilities WHERE plot=?',{s.id}) or {})do farm[f.id]=f end
 end
 if GetResourceState('frontier_production')=='started' then
  for _,f in ipairs(MySQL.query.await('SELECT id,owner_type,owner_id,input_stock,output_stock FROM frontier_production_stations WHERE plot_id=?',{s.id}) or {})do production[f.id]=f end
 end
 for _,f in ipairs(MySQL.query.await('SELECT id,owner_type,owner_id,kind FROM fb_fixtures WHERE property_id=?',{s.id}) or {})do fixtures[f.id]=f end
 local function append(id,name,kind,point,reg,online)
  local company=reg and reg.owner_type=='company'
  list[#list+1]={id=id,name=name,kind=kind,x=point.x,y=point.y,z=point.z,registered=reg~=nil,ownerType=reg and reg.owner_type,
   ownerId=reg and reg.owner_id,ownerName=company and (owners[reg.owner_id] or 'Other company') or (reg and 'Private operation' or 'Unregistered'),
   canAssign=online and (not reg or (company and choices.owned and choices.owned[reg.owner_id]==true) or (reg.owner_type=='character' and reg.owner_id==who)),
   linked=reg and ((reg.storage and reg.storage~='') or (reg.input_stock and reg.input_stock~='' and reg.output_stock~='')) and true or false}
 end
 for id,b in pairs(s.buildings)do local e=C.Exteriors[b.exterior];if b.complete and e.farm then append(id,e.label,'farm',b,farm[id],GetResourceState('frontier_farming')=='started') end end
 for id,f in pairs(s.furniture or {})do local d=C.Furniture[f.item]
  if d.station then append(id,d.name,'production',f,production[id],GetResourceState('frontier_production')=='started')
  elseif R.isFixture(f.item,C) then append(id,d.name,'storage',f,fixtures[id],false) end
 end
 table.sort(list,function(a,b)if a.kind==b.kind then return a.name<b.name end;return a.kind<b.kind end)
 return list,choices
end
