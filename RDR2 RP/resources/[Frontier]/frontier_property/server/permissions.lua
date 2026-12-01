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
  if (not plot or plot==sid) and allowed(s,who,'work') and not s.listing and R.distance(p,s)<=s.radius+C.StreamDistance then
   for _,b in pairs(s.buildings) do
    local e=C.Exteriors[b.exterior]
    if b.complete and e and e.transport then
     local a=math.rad(b.heading or 0)
     local point={id=b.id,plot=s.id,name=(s.name or 'Settlement')..' stable',x=b.x,y=b.y,z=b.z,heading=b.heading or 0,horses=e.transport.horses,wagons=e.transport.wagons,private=true,spawn={x=b.x-math.sin(a)*12,y=b.y+math.cos(a)*12,z=b.z,heading=b.heading or 0}}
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
   (SELECT COUNT(*) FROM fl_jobs WHERE state IN ('purchase','assemble') AND JSON_UNQUOTE(JSON_EXTRACT(payload,'$.stable'))=?)+
   (SELECT COUNT(*) FROM frontier_horse_orders WHERE state IN ('payment','apply','refund') AND JSON_UNQUOTE(JSON_EXTRACT(payload,'$.stable'))=?)]],{b.id,b.id,b.id,b.id}))
 end)
 return not ok or not n or n>0
end
function plotTransportBound(s)
 for _,b in pairs(s.buildings) do if transportBound(b) then return true end end
 return false
end
