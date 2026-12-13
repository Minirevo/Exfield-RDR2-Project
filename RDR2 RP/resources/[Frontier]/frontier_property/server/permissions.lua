local _ENV=PropertyRuntime
function allowed(s,id,perm)
    return s and s.status=='active' and id and (s.owners[id] or (s.members[id] and s.members[id][perm]==true))
end
function owner(s,id) return s and s.status=='active' and id and s.owners[id] end
function settlement(id) return type(id)=='string' and S.settlements[id] end
function chestId(id) return 'property_'..id end

-- Physical workshop authorization for the gathering smith. No client-provided workshop identity.
exports('GatheringWorkshop',function(src)
 if GetInvokingResource()~='frontier_gathering' or not ready then return nil end
 local id=cid(src);if not id then return nil end
 for _,s in pairs(S.settlements) do
  if allowed(s,id,'work') and not (s.listing and s.listing.active) then
   for _,b in pairs(s.buildings) do
    if b.complete and b.exterior=='workshop' and close(src,b,6) then return {id=b.id,name=s.name or 'Workshop',equipment=75} end
   end
  end
 end
end)

-- Read-only station discovery for the next production integration. No job or storage authority is granted here.
exports('GetProductionStations',function(src)
 if GetInvokingResource()~='frontier_production' or not ready then return {} end
 local id=cid(src);local pos=position(src);if not id or not pos or pos.bucket~=0 then return {} end
 local out={}
 for _,s in pairs(S.settlements) do
  if allowed(s,id,'work') and not (s.listing and s.listing.active) and R.distance(pos,s)<=s.radius+C.StreamDistance then
   for fid,f in pairs(s.furniture or {}) do
    local def=C.Furniture[f.item]
    if def and def.station and close(src,f,C.InteractionDistance) then
     out[#out+1]={id=fid,plot=s.id,kind=def.station,skill=def.skill,name=def.name,x=f.x,y=f.y,z=f.z,heading=f.heading}
    end
   end
  end
 end
 table.sort(out,function(a,b)return a.id<b.id end);return out
end)

-- Resolve saved station identity and plot ownership; never trust client coordinates.
exports('ProductionStation',function(src,sid,fid,grantor)
 if GetInvokingResource()~='frontier_production' or not ready or next(S.jobs) then return end
 local s=settlement(sid);local f=s and s.furniture and s.furniture[fid];local d=f and C.Furniture[f.item]
 if not s or s.status~='active' or (s.listing and s.listing.active) or not d or not d.station then return end
 if grantor and not owner(s,grantor) then return end
 local who=src and cid(src)
 if src and (not who or not close(src,f,C.InteractionDistance)) then return end
 return {id=fid,plot=sid,kind=d.station,skill=d.skill,name=d.name,plotName=s.name,equipment=75,primary=s.primary,
  isOwner=who and owner(s,who) and true or false,canWork=who and allowed(s,who,'work') and true or false,x=f.x,y=f.y,z=f.z}
end)

exports('LogisticsNearbyStorage',function(src)
 if GetInvokingResource()~='frontier_logistics' or not ready then return {} end
 local who,pos=cid(src),position(src);if not who or not pos or pos.bucket~=0 then return {} end
 local out={}
 for _,s in pairs(S.settlements) do
  if allowed(s,who,'storage') and not (s.listing and s.listing.active) and close(src,{x=s.x+2,y=s.y,z=s.z},C.InteractionDistance) then
   out[#out+1]={id=chestId(s.id),name=(s.name or 'Settlement')..' camp chest',x=s.x+2,y=s.y,z=s.z}
  end
 end
 return out
end)
exports('LogisticsBench',function(src,sid,fid)
 if GetInvokingResource()~='frontier_logistics' or not ready or next(S.jobs) then return end
 local s=settlement(sid);local f=s and s.furniture and s.furniture[fid]
 if s and f and f.item=='property_wagon_bench' and not (s.listing and s.listing.active) and allowed(s,cid(src),'work') and close(src,f,C.InteractionDistance) then
  return {id=fid,plot=sid,name=s.name,x=f.x,y=f.y,z=f.z,heading=f.heading,owner=owner(s,cid(src)) and true or false}
 end
end)

-- Resolve private stable location and permission from the property record.
exports('TransportStables',function(src,plot)
 local caller=GetInvokingResource()
 if (caller~='frontier_horses' and caller~='frontier_logistics') or not ready or busy or next(S.jobs) then return {} end
 local who=cid(src);local p=position(src)
 if not who or not p or p.bucket~=0 then return {} end
 local out={}
 for sid,s in pairs(S.settlements) do
  if (not plot or plot==sid) and s.status=='active' and not s.listing and R.distance(p,s)<=s.radius+C.StreamDistance then
   for _,b in pairs(s.buildings) do
    local e=C.Exteriors[b.exterior]
    if b.complete and e and e.transport and (allowed(s,who,'work') or (not plot and b.transport and b.transport.public)) then
     local a=math.rad(b.heading or 0)
     local point={id=b.id,plot=s.id,name=(s.name or 'Settlement')..' stable',x=b.x,y=b.y,z=b.z,heading=b.heading or 0,horses=e.transport.horses,wagons=e.transport.wagons,private=true,spawn={x=b.x-math.sin(a)*12,y=b.y+math.cos(a)*12,z=b.z,heading=b.heading or 0}}
     local settings=b.transport or {};point.name=settings.name or point.name;point.spawn=settings.spawn or point.spawn
     point.manage=owner(s,who) and true or false;point.work=allowed(s,who,'work') and true or false;point.public=settings.public==true
     if plot or close(src,point,8) or close(src,point.spawn,12) then out[#out+1]=point end
    end
   end
  end
 end
 table.sort(out,function(a,b)return a.id<b.id end)
 return out
end)
function transportBound(b)
 local e=C.Exteriors[b.exterior];if not e or not e.transport then return false end
 local ok,n=pcall(function()
  return tonumber(MySQL.scalar.await([[SELECT
   (SELECT COUNT(*) FROM frontier_horses WHERE stable=? AND status IN ('stored','out'))+
   (SELECT COUNT(*) FROM fl_wagons WHERE stable_id=? AND state<>'destroyed')+
   (SELECT COUNT(*) FROM fl_jobs WHERE (state IN ('purchase','assemble') OR (kind='transfer' AND state='transport_service')) AND JSON_UNQUOTE(JSON_EXTRACT(payload,'$.stable'))=?)+
   (SELECT COUNT(*) FROM frontier_horse_orders WHERE state IN ('payment','apply','refund') AND JSON_UNQUOTE(JSON_EXTRACT(payload,'$.stable'))=?)+
   (SELECT COUNT(*) FROM fl_transport_offers WHERE stable=? AND state IN ('open','payment'))+
   (SELECT COUNT(*) FROM fl_transport_rentals WHERE home=? AND state IN ('active','returning'))]],{b.id,b.id,b.id,b.id,b.id,b.id}))
 end)
 return not ok or not n or n>0
end
function plotTransportBound(s)
 for _,b in pairs(s.buildings) do if transportBound(b) then return true end end
 return false
end

exports('ConfigureTransportStable',function(src,id,mode,value)
 if GetInvokingResource()~='frontier_logistics' or not ready or busy or next(S.jobs) then return false,'Property busy' end
 local who,p=cid(src),position(src);if not who or not p or p.bucket~=0 then return false,'No character' end
 for _,s in pairs(S.settlements) do
  local b=s.buildings[id];local e=b and C.Exteriors[b.exterior]
  if b and b.complete and e and e.transport and owner(s,who) and not s.listing then
   if mode=='spawn' then
    if not R.near(p,b,35) or R.distance(p,s)>s.radius-4 or R.distance(p,b)<8 or math.abs(p.z-b.z)>5 then return false,'Stand on clear ground 8-35 m from stable, inside plot' end
    for other,x in pairs(s.buildings) do if other~=id and R.distance(p,x)<math.max(4,x.radius or 4) then return false,'Spawn overlaps another building' end end
   elseif not close(src,b,8) then return false,'Approach the stable' end
   if mode=='name' and (type(value)~='string' or #value<1 or #value>48 or value:find('[%c<>]') or not utf8.len(value)) then return false,'Invalid name' end
   if mode=='public' and type(value)~='boolean' then return false,'Invalid setting' end
   if mode~='spawn' and mode~='name' and mode~='public' then return false,'Invalid setting' end
   if mode=='public' and not value and (MySQL.scalar.await("SELECT id FROM frontier_horses WHERE stable=? AND JSON_EXTRACT(record,'$.rental.home') IS NOT NULL LIMIT 1",{id}) or MySQL.scalar.await("SELECT id FROM fl_transport_rentals WHERE home=? AND state='active' LIMIT 1",{id}) or MySQL.scalar.await("SELECT id FROM fl_transport_offers WHERE stable=? AND state IN ('open','payment') LIMIT 1",{id})) then return false,'Cancel offers and return active rentals first' end
   busy=true;local ok,why=pcall(function()
    b.transport=b.transport or {}
    if mode=='spawn' then
     local heading=GetEntityHeading(GetPlayerPed(src));b.transport.spawn={x=p.x,y=p.y,z=p.z,heading=heading}
    elseif mode=='name' then b.transport.name=value else b.transport.public=value end
    save()
   end);busy=false
   if not ok then pcall(load);return false,tostring(why) end
   return true,'Stable settings saved'
  end
 end
 return false,'Property owner required'
end)

-- Read-only public table lookup. No property management permissions granted.
exports('NearbySocialTable',function(src)
 if GetInvokingResource()~='frontier_character' or not ready then return nil end
 local pos=position(src);if not pos or pos.bucket~=0 or not cid(src) then return nil end
 for _,s in pairs(S.settlements)do
  if s.status=='active' and not (s.listing and s.listing.active) and R.distance(pos,s)<=s.radius+5 then
   for fid,f in pairs(s.furniture or {})do
    if f.item=='property_card_table' and close(src,f,5)then local owner,count=nil,0;for who in pairs(s.owners or {})do owner=who;count=count+1 end;return {id=fid,name=(s.name or 'Settlement')..' · Card table',owner=count==1 and owner or nil}end
   end
  end
 end
end)

exports('HospitalityLayout',function(sid,fid)
 if GetInvokingResource()~='frontier_business' or not ready then return nil end
 local s=settlement(sid);if not s or s.status~='active' or s.listing then return nil end
 return R.hospitalityLayout(s,C,fid)
end)
exports('SetHospitalityOpen',function(src,sid,fid,on)
 if GetInvokingResource()~='frontier_business' or not ready or busy or next(S.jobs) or type(on)~='boolean' then return false end
 local s=settlement(sid);local f=s and s.furniture[fid]
 if not s or s.status~='active' or s.listing or not f or f.item~='property_counter' or not close(src,f,20)then return false end
 busy=true
 local ok,e=pcall(function()
  s.venues=s.venues or {};s.venues[fid]=s.venues[fid] or {};s.venues[fid].open=on;save()
 end)
 if not ok then print('[frontier_property] Venue settings: '..tostring(e));if not pcall(load)then ready=false end end
 busy=false;return ok
end)
