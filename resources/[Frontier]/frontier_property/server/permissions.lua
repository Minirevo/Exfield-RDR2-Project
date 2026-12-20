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
    if b.complete and (b.exterior=='workshop' or b.exterior=='annex_workyard') and close(src,b,b.exterior=='annex_workyard' and 18 or 6) then return {id=b.id,name=s.name or 'Workshop',equipment=75} end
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
 if s and f and R.role(f.item,C)=='wagon' and not (s.listing and s.listing.active) and allowed(s,cid(src),'work') and close(src,f,C.InteractionDistance) then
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
exports('NearbySocialTable',function(src,preferred)
 if GetInvokingResource()~='frontier_character' or not ready then return nil end
 local pos=position(src);if not pos or pos.bucket~=0 or not cid(src) then return nil end
 local best,dist
 for _,s in pairs(S.settlements)do
  if s.status=='active' and not (s.listing and s.listing.active) and R.distance(pos,s)<=s.radius+5 then
   for fid,f in pairs(s.furniture or {})do
    if R.role(f.item,C)=='card' and close(src,f,5)then
     local linked=R.linkOwner(s,fid,C);local l=linked and R.hospitalityLayout(s,C,linked)
     if not linked or (l and l.open and l.gambling and R.activeLink(s,C,linked,fid) and (GetResourceState('frontier_business')~='started' or exports.frontier_business:HospitalityGamingTableOpen(linked,fid)))then
      local owner,count=nil,0;for who in pairs(s.owners or {})do owner=who;count=count+1 end
      local entry={id=fid,name=(s.name or 'Settlement')..' · Card table',owner=count==1 and owner or nil,sid=s.id,venue=linked}
      if fid==preferred then return entry end
      local d=R.distance(pos,f);if not best or d<dist or d==dist and tostring(fid)<tostring(best.id)then best,dist=entry,d end
     end
    end
   end
  end
 end
 return best
end)

exports('HospitalityLayout',function(sid,fid)
 if GetInvokingResource()~='frontier_business' or not ready then return nil end
 local s=settlement(sid);if not s or s.status~='active' or s.listing then return nil end
 return R.hospitalityLayout(s,C,fid)
end)
exports('SetHospitalityOpen',function(src,sid,fid,on)
 if GetInvokingResource()~='frontier_business' or not ready or busy or next(S.jobs) or type(on)~='boolean' then return false end
 local s=settlement(sid);local f=s and s.furniture[fid]
 if not s or s.status~='active' or s.listing or not f or R.role(f.item,C)~='counter' or not close(src,f,20)then return false end
 busy=true
 local ok,e=pcall(function()
  s.venues=s.venues or {};s.venues[fid]=s.venues[fid] or {};s.venues[fid].open=on;if not on then for door in pairs(s.venues[fid].links or {})do local f=s.furniture[door];if f and C.Furniture[f.item].door then f.doorOpen=false end end end;save()
 end)
 if not ok then print('[frontier_property] Venue settings: '..tostring(e));if not pcall(load)then ready=false end end
 busy=false;return ok
end)

-- Begin from an already-authorized registered counter. The property resource
-- independently checks plot ownership, physical range and immutable IDs.
local function venueOwner(src,sid,fid)
 local s=settlement(sid);local f=s and s.furniture[fid];local who=cid(src)
 if not s or not who or not owner(s,who) or s.listing or not f or R.role(f.item,C)~='counter' then return nil end
 return s,f,who
end
exports('BeginFurnitureMode',function(src,sid,fid)
 if GetInvokingResource()~='frontier_business' then return false end
 local s=settlement(sid);local f=s and s.furniture[fid];local who=cid(src)
 if not s or not who or not f or R.role(f.item,C)~='counter' or s.status~='active' or s.listing or not allowed(s,who,'furnish') or plotAt(src,who)~=s or not close(src,f,C.InteractionDistance)then return false,'Furniture permission required' end
 TriggerClientEvent(E..'furnitureMode',src,{sid=s.id,center=public(s),radius=s.radius})
 return true
end)
local function venueEditData(src,s,fid)
 local v=s.venues[fid];local counter=s.furniture[fid];local occupied={}
 for id,other in pairs(s.venues or {})do
  if id~=fid and s.furniture[id] then for key,on in pairs(type(other.links)=='table' and other.links or {})do if on==true then occupied[key]=true end end end
 end
 TriggerClientEvent(E..'venueEdit',src,{sid=s.id,fid=fid,center={x=counter.x,y=counter.y,z=counter.z},radius=C.HospitalityRadius,links=v.links or {},occupied=occupied,entrance=v.entrance,kind=v.kind,seconds=900})
end
function endVenueEdit(src)
 venueEdits[src]=nil;TriggerClientEvent(E..'venueEdit',src,false)
end
function currentVenueEdit(src)
 local e=venueEdits[src]
 if not e then return nil end
 local s,f,who=venueOwner(src,e.sid,e.fid);local pos=position(src)
 if not s or who~=e.actor or e.untilTime<os.time() or not pos or pos.bucket~=0 or R.distance(s,pos)>s.radius or not R.near(pos,f,C.HospitalityRadius+5)then endVenueEdit(src);return nil end
 return e,s,f,who,pos
end
function venueEditAction(src,action,d)
 if action=='venueEnd'then endVenueEdit(src);return true end
 local e,s,f,who,pos=currentVenueEdit(src)
 if not e then notice(src,'Open the registered counter and start Link furniture first.');return true end
 -- Revalidate the registration and retail permission every mutation.
 local ok,allowedCounter=pcall(function()return exports.frontier_business:CanConfigureVenue(src,s.id,e.fid)end)
 if not ok or not allowedCounter then endVenueEdit(src);notice(src,'Counter registration or permission changed.');return true end
 -- The business authorization can yield; revalidate session and position.
 if venueEdits[src]~=e then return true end
 local fresh,plot,counter,actor,newPos=currentVenueEdit(src)
 if fresh~=e or actor~=who then return true end
 pos=newPos
 local v=s.venues[e.fid];if not v then endVenueEdit(src);return true end
 if action=='hospitalityEntrance'then
  if not R.linkRange(s,C,e.fid,pos)then notice(src,'Entrance must be on your plot within 40m of the counter.');return true end
  v.entrance={x=pos.x,y=pos.y,z=pos.z,heading=GetEntityHeading(GetPlayerPed(src))}
  save();notice(src,'Customer entrance saved.')
 elseif action=='venueToggle'then
  local target=type(d.fid)=='string' and s.furniture[d.fid]
  if not target or not close(src,target,4) or not R.linkable(target.item,C)then notice(src,'Approach the furniture to link or unlink it.');return true end
  local on=not (v.links and v.links[d.fid])
  local changed,why=R.setVenueLink(s,C,e.fid,d.fid,on)
  if not changed then notice(src,why);return true end
  save();notice(src,(on and 'Linked: 'or 'Unlinked: ')..C.Furniture[target.item].name)
 end
 if venueEdits[src]==e then e.untilTime=os.time()+900;venueEditData(src,s,e.fid)end;return true
end
exports('ConfigureHospitality',function(src,sid,fid,mode,value)
 if GetInvokingResource()~='frontier_business' or not ready or busy or next(S.jobs)then return false,'Property busy' end
 local s,f,who=venueOwner(src,sid,fid)
 if not s or not close(src,f,C.InteractionDistance+1)then return false,'Approach the counter as property owner' end
 if mode~='type' and mode~='begin' and mode~='unlink' and mode~='reset' and mode~='gambling'then return false,'Invalid configuration' end
 if (mode=='type' or mode=='begin' and value~=nil) and not R.venueType(value)then return false,'Invalid establishment type' end
 if mode=='gambling' and type(value)~='boolean'then return false,'Invalid gambling setting'end
 if mode=='unlink' and type(value)~='string'then return false,'Invalid furniture' end
 busy=true
 local ok,err=pcall(function()
  s.venues=s.venues or {}
  if mode=='reset'then s.venues[fid]=nil;save();return end
  local v=s.venues[fid] or {};s.venues[fid]=v;v.links=type(v.links)=='table' and v.links or {}
  if mode=='type'then v.kind=value
  elseif mode=='gambling'then v.gambling=value
  elseif mode=='unlink'then v.links[value]=nil
  elseif mode=='begin'then v.kind=value or (R.venueType(v.kind) and v.kind or 'saloon') end
  save()
  if mode=='begin'then
   venueEdits[src]={sid=sid,fid=fid,actor=who,untilTime=os.time()+900}
   venueEditData(src,s,fid)
  end
 end)
 if not ok then print('[frontier_property] Venue configuration: '..tostring(err));if not pcall(load)then ready=false end end
 busy=false;return ok,ok and 'Saved' or 'Unable to save venue configuration'
end)
exports('ValidateHospitalityTable',function(src,sid,fid,tableId)
 if GetInvokingResource()~='frontier_business' or not ready or type(tableId)~='string'then return false end
 local s=settlement(sid);local f=s and s.furniture[tableId]
 return cid(src)~=nil and s and s.status=='active' and not s.listing and f and close(src,f,4) and R.diningCounter(s,C,tableId)==fid or false
end)

-- Recent server-owned visits: streamed with the existing property snapshot.
-- Never create a financial transaction from a client acknowledgement.
venueVisits={}
local gamblingSession={}
local nextGambling={}
local G=C.HospitalityGaming
local function soleOwner(s)
 local who,count=nil,0
 for id,on in pairs(s.owners or {})do if on then who=id;count=count+1 end end
 return count==1 and who or nil
end
local function pruneVisits(t,humanTables)
 for id,v in pairs(venueVisits)do
  local s=settlement(v.sid);local f=s and s.furniture[v.venue];local settings=s and s.venues and s.venues[v.venue]
  local kind=s and settings and R.venueKind(s,v.venue)
  local invalid=v.untilAt<=t or not s or s.status~='active' or s.listing or not f or not settings or settings.open==false or kind=='store'
  if not invalid and v.kind=='gambling'then
   invalid=settings.gambling==false or settings.gambling==nil and kind~='saloon' or not R.activeLink(s,C,v.venue,v.tableId)
   if not invalid then for _,chair in ipairs(v.chairs or {})do if not R.activeLink(s,C,v.venue,chair.id)then invalid=true;break end end end
   if humanTables and humanTables[v.tableId]then invalid=true end
  end
  if invalid then venueVisits[id]=nil end
 end
end
local function occupancy()
 local out={}
 for _,v in pairs(venueVisits)do
  local o=out[v.venue]or {diners=0,gamblers=0,seats={},tables={},tableCount=0};out[v.venue]=o
  if v.kind=='gambling'then
   o.gamblers=o.gamblers+1
   if v.tableId and not o.tables[v.tableId]then o.tables[v.tableId]=true;o.tableCount=o.tableCount+1 end
  else o.diners=o.diners+1 end
  for _,chair in ipairs(v.chairs or {})do o.seats[chair.id]=true end
 end
 return out
end
local function addVisit(sid,fid,id,item,kind,customerType,quantity,remaining)
 local s=settlement(sid);local l=s and R.hospitalityLayout(s,C,fid)
 if not s or s.status~='active' or s.listing or not l or not l.open or l.kind=='store' or not l.entrance then return false end
 local t=os.time();pruneVisits(t)
 for gid,v in pairs(venueVisits)do
  if v.venue==fid and v.kind=='gambling' and v.order==id then
   if kind=='purchase'then v.order=nil;v.drinkServed=true;local ok,expires=exports.frontier_business:HospitalityGamingService(fid,gid);if ok and expires then v.untilAt=expires else v.servicePending=true end;return true end
   return false
  end
 end
 if kind=='waiting'then
  local ok,def=exports.frontier_inventory:HospitalityItemDefinition(item)
  if ok and def and def.classification=='drink'then
   for _,v in pairs(venueVisits)do if v.venue==fid and v.kind=='gambling' and not v.drinkServed and not v.order and not v.drinkAttempt and v.untilAt>t+30 then
    v.drinkAttempt=true;if math.random(100)<= (v.drink or 40)then v.order=id;v.orderItem=item;v.quantity=quantity;return true end
   end end
  end
 end
 if venueVisits[id]then local v=venueVisits[id];if v.kind=='waiting' and kind=='purchase'then v.kind='served';v.untilAt=t+35;return true end;return false end
 local o=occupancy()[fid]or {diners=0,seats={}}
 if o.diners>=G.dinersPerVenue then return false end
 local spots={}
 for _,p in ipairs(l.chairs)do if not o.seats[p.id]then spots[1]=p;break end end
 if #spots==0 then
  if o.seats[fid..':bar']then return false end
  local a,b=l.center,l.entrance;local dx,dy=b.x-a.x,b.y-a.y;local n=math.sqrt(dx*dx+dy*dy)
  if n<.1 then dx,dy,n=1,0,1 end
  spots[1]={id=fid..':bar',x=a.x+dx/n*1.6,y=a.y+dy/n*1.6,z=a.z,heading=(a.heading or 0)+180,standing=true}
 end
 venueVisits[id]={id=id,sid=sid,venue=fid,item=item,kind=kind,entrance=l.entrance,chairs=spots,customerType=customerType,quantity=quantity,untilAt=t+(kind=='waiting' and math.min(240,tonumber(remaining)or 240) or 100)}
 return true
end
exports('QueueHospitalityVisit',function(sid,fid,id,item,waiting,customerType,quantity,remaining)
 if GetInvokingResource()~='frontier_business' or not ready or type(id)~='string' or #id>100 then return false end
 return addVisit(sid,fid,id,item,waiting and 'waiting' or 'purchase',customerType,quantity,remaining)
end)
local function serviceGuest(src,sid,fid,id,byOrder)
 local v=venueVisits[id]
 if byOrder and not v then for _,entry in pairs(venueVisits)do if entry.order==id then v=entry;break end end end
 if not v or v.sid~=sid or v.venue~=fid or v.untilAt<=os.time() or byOrder and v.kind~='waiting' and v.order~=id then return nil end
 local s=settlement(sid);local l=s and R.hospitalityLayout(s,C,fid)
 if not l or not l.open or not l.entrance then return nil end
 if not src then return v end
 for _,chair in ipairs(v.chairs or {})do if close(src,chair,2.8)then return v end end
end
exports('ValidateHospitalityVisit',function(src,sid,fid,id)
 return GetInvokingResource()=='frontier_business' and serviceGuest(src,sid,fid,id,true)~=nil
end)
exports('HospitalityVisitExists',function(sid,fid,id)
 return GetInvokingResource()=='frontier_business' and serviceGuest(nil,sid,fid,id,true)~=nil
end)
exports('HospitalityGuest',function(src,sid,fid,id)
 if GetInvokingResource()~='frontier_business'then return nil end
 local v=serviceGuest(src,sid,fid,id,false);return v and {order=v.order or (v.kind=='waiting' and v.id or nil)}
end)
exports('DismissHospitalityGuest',function(sid,fid,id)
 if GetInvokingResource()~='frontier_business'then return false end
 local v=venueVisits[id];if v and v.sid==sid and v.venue==fid then venueVisits[id]=nil;return true end
 return false
end)
function nearbyVenueVisits(p)
 local out={};local t=os.time();pruneVisits(t)
 for _,v in pairs(venueVisits)do if R.near(p,v.entrance,70)then
  local copy={};for k,x in pairs(v)do copy[k]=x end
  copy.remainingMs=math.max(0,(v.untilAt-t)*1000);out[#out+1]=copy
 end end
 table.sort(out,function(a,b)local d,e=R.distance(p,a.entrance),R.distance(p,b.entrance);if d==e then return a.id<b.id end;return d<e end)
 while #out>G.streamMax do out[#out]=nil end
 return out
end
exports('HospitalityVisitCount',function(fid)
 if GetInvokingResource()~='frontier_business'then return 0 end
 pruneVisits(os.time());local o=occupancy()[fid];return o and o.diners+o.gamblers or 0
end)

-- Schedule whole groups at individual linked tables. More chairs/tables
-- actually increase patron throughput; dining and gaming have separate caps.
-- Fair ordering favors tables which have waited longest.
function runNpcGambling(t)
 local humanTables=exports.frontier_character:ActiveVenueTables()or {}
 local previous={};for _,v in pairs(venueVisits)do if v.kind=='gambling'then previous[v.venue]=true end end
 pruneVisits(t,humanTables)
 local nearby={}
 for _,player in pairs(core:GetPlayers())do local pos=position(player.source);if pos and pos.bucket==0 then nearby[#nearby+1]=pos end end
 for fid in pairs(previous)do
  local visible={}
  for gid,v in pairs(venueVisits)do if v.venue==fid and v.kind=='gambling'then
   if v.servicePending then local ok,expires=exports.frontier_business:HospitalityGamingService(fid,gid);if ok then v.servicePending=nil;if expires then v.untilAt=expires end end end
   for _,pos in ipairs(nearby)do if R.near(pos,v.entrance,70)then visible[gid]=true;break end end
  end end
  local ok,guests=exports.frontier_business:HospitalityGamingTick(fid,visible)
  if ok and type(guests)=='table'then for gid,v in pairs(venueVisits)do if v.venue==fid and v.kind=='gambling'then
   local g=guests[gid];if g then v.untilAt=g.untilAt;v.chips=g.chips else venueVisits[gid]=nil end
  end end end
 end
 if #nearby==0 then return end
 local active=occupancy();local candidates={}
 for sid,s in pairs(S.settlements)do
  if s.status=='active' and not s.listing then
   local who=soleOwner(s) or ''
   if who then for fid,v in pairs(s.venues or {})do
    if R.venueKind(s,fid)~='store' and v.open~=false and s.furniture[fid] and R.point(v.entrance)then
     local closePlayer=false;for _,pos in ipairs(nearby)do if R.near(pos,v.entrance,70)then closePlayer=true;break end end
     if closePlayer then
      local l=R.hospitalityLayout(s,C,fid)
      if l and l.gambling and l.entrance then
       local o=active[fid]or {diners=0,gamblers=0,seats={},tables={},tableCount=0};active[fid]=o
       if o.gamblers<G.patronsPerVenue-1 and o.tableCount<G.tablesPerVenue then
        for _,group in ipairs(R.gamingGroups(l))do
         if not o.tables[group.id] and not humanTables[group.id] and (nextGambling[group.id]or 0)<=t then
          local seats={}
          for _,chair in ipairs(group.seats)do
           local occupied=o.seats[chair.id]
           for _,pos in ipairs(nearby)do if R.near(pos,chair,.85)then occupied=true;break end end
           if not occupied then seats[#seats+1]=chair end
          end
          if #seats>=2 and exports.frontier_business:HospitalityGamingTableOpen(fid,group.id)then candidates[#candidates+1]={sid=sid,fid=fid,who=who,tableId=group.id,seats=seats,layout=l}end
         end
        end
       end
      end
     end
    end
   end end
  end
 end
 table.sort(candidates,function(a,b)local x,y=nextGambling[a.tableId]or 0,nextGambling[b.tableId]or 0;if x==y then return a.tableId<b.tableId end;return x<y end)
 local budget=G.startBudget;local registrations,ownerBlocked={},{}
 for _,v in ipairs(candidates)do
  if budget<=0 then break end
  local o=active[v.fid]
  if not ownerBlocked[v.fid] and not o.tables[v.tableId] and o.tableCount<G.tablesPerVenue and o.gamblers<G.patronsPerVenue-1 then
   local seats={}
   for _,chair in ipairs(v.seats)do if not o.seats[chair.id] and  #seats<math.min(4,G.patronsPerVenue-o.gamblers) then seats[#seats+1]=chair end end
   if #seats>=2 then
    budget=budget-1
    if registrations[v.fid]==nil then local ok,recipient,reputation=exports.frontier_business:VenueGamblingRegistered(v.sid,v.fid);registrations[v.fid]=ok and (recipient or v.who~='' and v.who) and {recipient=recipient or v.who,reputation=reputation or 0} or false end
    if registrations[v.fid]then
     -- Registration lookup may yield. Revalidate the actual open layout,
     -- recipient and exact seats before issuing the durable commission.
     local live=settlement(v.sid)
     local layout=live and live.status=='active' and not live.listing and (soleOwner(live) or '')==v.who and R.hospitalityLayout(live,C,v.fid)
     local valid=layout and layout.open and layout.gambling and layout.entrance
     if valid then
      local current={};for _,chair in ipairs(layout.gameSeats)do if chair.table==v.tableId then current[chair.id]=chair end end
      for _,seat in ipairs(seats)do local c=current[seat.id];if not c or not R.near(c,seat,.01) or c.heading~=seat.heading then valid=false;break end end
     end
     local paid,result
     if valid then v.layout=layout;local reg=registrations[v.fid];paid,result=exports.frontier_business:HospitalityGamingStart(v.sid,v.fid,v.tableId,#seats,layout.quality,reg.reputation)end
     if paid and type(result)=='table'then
      nextGambling[v.tableId]=result.nextAt or t+150
      if result.profile then pcall(function()exports.frontier_business:RecordVenueEventVisit(v.fid,v.tableId..':'..tostring(result.slot),result.patrons,result.profile)end)end
      local g=gamblingSession[v.fid]or {rounds=0,chips=0,guests=0}
      g.rounds=g.rounds+1;g.chips=g.chips+result.commission;g.guests=g.guests+result.patrons;gamblingSession[v.fid]=g
      o.tables[v.tableId]=true;o.tableCount=o.tableCount+1
      for n,guest in ipairs(result.guests or {})do
       local seat=seats[n];local id=guest.id
       venueVisits[id]={id=id,sid=v.sid,venue=v.fid,tableId=v.tableId,item='gambling',kind='gambling',entrance=v.layout.entrance,chairs={seat},untilAt=guest.untilAt,arrivalDelay=o.gamblers*850,patronIndex=n,customerType=guest.profile,drink=guest.drink,chips=guest.chips}
       o.seats[seat.id]=true;o.gamblers=o.gamblers+1
      end
     else
      nextGambling[v.tableId]=t+30
      if result=='NPC daily budget reached'then ownerBlocked[v.fid]=true;nextGambling[v.tableId]=t+120 end
     end
    elseif v.who~='' then nextGambling[v.tableId]=t+60 end
   end
  end
 end
 for fid,at in pairs(nextGambling)do if t-at>86400 then nextGambling[fid]=nil end end
end
CreateThread(function()
 while true do
  Wait(G.scanMs)
  if ready and not busy and not next(S.jobs) and GetResourceState('frontier_business')=='started' and GetResourceState('frontier_character')=='started'then
   local ok,err=pcall(runNpcGambling,os.time())
   if not ok then print('[frontier_property/gambling] '..tostring(err))end
  end
 end
end)
exports('HospitalityGamblingStats',function(fid,sid,recipient)
 if GetInvokingResource()~='frontier_business'then return nil end
 pruneVisits(os.time());local o=occupancy()[fid];local g=gamblingSession[fid]or {}
 local s=settlement(sid);local who=recipient or s and soleOwner(s)
 local cap=nil -- Hospitality V3 reserve view reports actual funds and outcomes
 return {rounds=g.rounds or 0,chips=g.chips or 0,guests=g.guests or 0,active=o and o.gamblers or 0,activeTables=o and o.tableCount or 0,
  maxPatrons=G.patronsPerVenue,limit=cap and cap.limit,remaining=cap and cap.remaining,premiumRemaining=cap and cap.premiumRemaining,premiumLimit=cap and cap.premiumLimit,eligible=who~=nil}
end)

exports('SetHospitalityServiceMode',function(src,sid,fid,mode)
 if GetInvokingResource()~='frontier_business' or not ready or busy or next(S.jobs) or (mode~='manual' and mode~='automatic')then return false end
 local s=settlement(sid);local f=s and s.furniture[fid];local v=s and s.venues and s.venues[fid]
 if not v or not f or s.listing or s.status~='active' or R.venueKind(s,fid)=='store' or not close(src,f,6)then return false end
 busy=true;local ok,e=pcall(function()v.serviceMode=mode;save()end);busy=false
 if not ok then print('[frontier_property/service] '..tostring(e));if not pcall(load)then ready=false end end
 return ok
end)
function doorAction(src,s,fid,mode)
 local f=s and s.furniture and s.furniture[fid];local who=cid(src)
 if not who or not s or s.status~='active' or s.listing or not f or not C.Furniture[f.item].door or not close(src,f,3.5)then return end
 if mode=='doorLock' then
  if not owner(s,who) then return notice(src,'Only the property owner may change door locks.')end
  local linked=R.linkOwner(s,fid,C);if linked and R.activeLink(s,C,linked,fid) and R.venueKind(s,linked)~='store'then return notice(src,'Linked door access follows the establishment opening hours.')end
  f.doorLocked=not f.doorLocked;if f.doorLocked then f.doorOpen=false end;save()
  return notice(src,f.doorLocked and 'Door locked' or 'Door unlocked')
 end
 local staff=false;local linked=R.linkOwner(s,fid,C)
 if linked and R.activeLink(s,C,linked,fid) and GetResourceState('frontier_business')=='started'then
  local ok,result=pcall(function()return exports.frontier_business:HospitalityDoorAccess(s.id,linked,who)end);staff=ok and result
 end
 if not (R.doorPublic(s,C,fid) or owner(s,who) or s.members[who] or staff)then return notice(src,'Door locked')end
 f.doorOpen=not f.doorOpen;save()
end

-- Workstation resolution for the underworld queue. IDs/positions are saved
-- property data, never supplied by a client as authority.
exports('UnderworldStation',function(src,plot,fixture,observe)
 if GetInvokingResource()~='frontier_outlaw' or not ready or next(S.jobs) then return end
 local who=cid(src);if not who then return end
 local function resolve(s,fid)
  local f=s and s.furniture and s.furniture[fid];local d=f and C.Furniture[f.item]
  if not d or not d.station or s.status~='active' or (s.listing and s.listing.active) then return end
  if not observe and not allowed(s,who,'work') then return end
  if not close(src,f,observe and 4 or C.InteractionDistance) then return end
  return {plot=s.id,fixture=fid,kind=d.station,name=d.name,plotName=s.name,primary=s.primary,x=f.x,y=f.y,z=f.z}
 end
 if plot and fixture then return resolve(settlement(plot),fixture) end
 if observe then return end
 for _,s in pairs(S.settlements)do
  if allowed(s,who,'work') then
   for fid in pairs(s.furniture or {})do local f=resolve(s,fid);if f and ({brewery=true,apothecary=true,carpentry=true,gunsmith=true})[f.kind] then return f end end
  end
 end
end)
exports('UnderworldProperty',function(src,plot,ownerOnly)
 if GetInvokingResource()~='frontier_outlaw' or not ready then return end
 local who=cid(src);local s=plot and settlement(plot) or (who and plotAt(src,who))
 if not s or not who or s.status~='active' or not close(src,s,ownerOnly and C.InteractionDistance+4 or s.radius+5) then return end
 if ownerOnly and not owner(s,who) then return end
 return {id=s.id,name=s.name,primary=s.primary,x=s.x,y=s.y,z=s.z}
end)

-- Used only by the outlaw case registry after sheriff authorization.
-- Never exposes private furniture to ordinary client events.
exports('UnderworldCasePoint',function(plot,fixture)
 if GetInvokingResource()~='frontier_outlaw' or not ready then return end
 local s=settlement(plot);local f=s and s.furniture and s.furniture[fixture]
 if not s or s.status~='active' or not f then return end
 return {x=f.x,y=f.y,z=f.z}
end)
