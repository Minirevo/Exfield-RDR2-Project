PropertyRules={}
local R=PropertyRules
function R.finite(n) return type(n)=='number' and n==n and math.abs(n)<100000 end
function R.point(p) return type(p)=='table' and R.finite(p.x) and R.finite(p.y) and R.finite(p.z) end
function R.distance(a,b) return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2) end
function R.near(a,b,d) return R.distance(a,b)^2+(a.z-b.z)^2<=d*d end
function R.claim(p,r,claims,ignore,c)
    if not R.point(p) or r<c.InitialRadius or r>c.MaxRadius then return false,'Invalid territory' end
    for _,group in ipairs({c.Towns,c.ExtraExclusions}) do
        for _,z in ipairs(group) do if R.distance(p,z)<=r+z.r+(z.clearance or c.TownClearance) then return false,'Protected area: '..(z.name or 'restricted') end end
    end
    for id,s in pairs(claims) do if id~=ignore and s.status~='abandoned' and R.distance(p,s)<=r+s.radius then return false,'Territory overlaps another settlement' end end
    return true
end
function R.expansion(s,c) return math.floor(c.ExpansionBase*c.ExpansionMultiplier^((s.radius-c.InitialRadius)/c.ExpansionStep)+0.5) end
function R.tax(s,c) return math.floor(c.TaxBase*(s.radius/c.InitialRadius)^2+0.5) end
function R.foreclosure(value,debt,c)
    local remainder=value-math.floor(value*c.ForeclosureDeduction/100)
    local paid=math.min(remainder,debt)
    local surplus=remainder-paid
    return surplus-math.floor(surplus*c.ForeclosurePenalty/100),paid,debt-paid
end
function R.capacity(exterior,interior) return exterior.slots+(interior and interior.slots or 0) end
function R.fits(s,p,r,ignore)
    if not R.point(p) then return false,'Invalid placement.'end
    if R.distance(s,p)+r>s.radius then return false,'Building footprint exceeds the plot boundary.'end
    if R.distance(s,p)<r+6 then return false,'Building footprint overlaps the settlement camp.'end
    for id,b in pairs(s.buildings) do
        local e=PropertyConfig and PropertyConfig.Exteriors and PropertyConfig.Exteriors[b.exterior]
        local radius=math.max(b.radius,e and e.radius or 0)
        if id~=ignore and R.distance(b,p)<r+radius+1 then return false,'Building footprint overlaps another structure.'end
    end
    return true
end

function R.transform(o,p)
    local a=math.rad(o.heading or 0);local x,y=p.x or 0,p.y or 0
    return {x=o.x+x*math.cos(a)-y*math.sin(a),y=o.y+x*math.sin(a)+y*math.cos(a),z=o.z+(p.z or 0)+(p.groundGroup and o.partHeights and o.partHeights[tostring(p.groundGroup)] or 0),heading=((o.heading or 0)+(p.heading or 0))%360,model=p.model,terrain=p.terrain,anchorZ=o.z,offsetZ=p.z or 0}
end
-- SetEntityRotation uses order 2 (Z-X-Y). Keep the same matrix in preview,
-- persisted streaming and indoor volume tests, including rotated child parts.
local function basis(pitch,roll,heading)
 local x,y,z=math.rad(pitch or 0),math.rad(roll or 0),math.rad(heading or 0)
 local sx,cx,sy,cy,sz,cz=math.sin(x),math.cos(x),math.sin(y),math.cos(y),math.sin(z),math.cos(z)
 return {{cz*cy-sz*sx*sy,sz*cy+cz*sx*sy,-cx*sy},{-sz*cx,cz*cx,sx},{cz*sy+sz*sx*cy,sz*sy-cz*sx*cy,cx*cy}}
end
local function apply(m,x,y,z)
 return m[1][1]*x+m[2][1]*y+m[3][1]*z,m[1][2]*x+m[2][2]*y+m[3][2]*z,m[1][3]*x+m[2][3]*y+m[3][3]*z
end
local function degrees(m)
 return math.deg(math.asin(math.max(-1,math.min(1,m[2][3])))),math.deg(math.atan(-m[1][3],m[3][3])),math.deg(math.atan(-m[2][1],m[2][2]))%360
end
function R.pose(o,p)
 if (o.pitch or 0)==0 and (o.roll or 0)==0 and (p.pitch or 0)==0 and (p.roll or 0)==0 then
  local q=R.transform(o,p);q.pitch=0;q.roll=0;return q
 end
 local m=basis(o.pitch,o.roll,o.heading)
 local x,y,z=apply(m,p.x or 0,p.y or 0,p.z or 0)
 local q=basis(p.pitch,p.roll,p.heading)
 for i=1,3 do q[i]={apply(m,q[i][1],q[i][2],q[i][3])}end
 local pitch,roll,heading=degrees(q)
 return {x=o.x+x,y=o.y+y,z=o.z+z,heading=heading,pitch=pitch,roll=roll,model=p.model,terrain=p.terrain}
end
function R.localPoint(o,p)
    if (o.pitch or 0)~=0 or (o.roll or 0)~=0 then
        local m=basis(o.pitch,o.roll,o.heading);local x,y,z=p.x-o.x,p.y-o.y,p.z-o.z
        local function dot(i)return x*m[i][1]+y*m[i][2]+z*m[i][3]end
        return {x=dot(1),y=dot(2),z=dot(3),heading=((p.heading or 0)-(o.heading or 0))%360}
    end
    local a=math.rad(o.heading or 0);local x,y=p.x-o.x,p.y-o.y
    return {x=x*math.cos(a)+y*math.sin(a),y=-x*math.sin(a)+y*math.cos(a),z=p.z-o.z,heading=((p.heading or 0)-(o.heading or 0))%360}
end
function R.parts(e,c)
    return e.assembly and c.Assemblies[e.assembly].parts or {{model=e.model,x=0,y=0,z=0,heading=0}}
end
function R.groundGroups(parts)
 local groups={}
 for n,part in ipairs(parts)do
  local id=tostring(part.groundGroup or 1)
  if not groups[id]then groups[id]={id=id,primary=n,indices={}}end
  groups[id].indices[#groups[id].indices+1]=n
 end
 local out={};for _,g in pairs(groups)do out[#out+1]=g end
 table.sort(out,function(a,b)return a.primary<b.primary end);return out
end
-- Tilt each independent building around its own primary model, not the
-- center of the whole compound. Interior/roof offsets rotate as a rigid unit.
function R.buildingPart(o,part,parts)
 local id=tostring(part.groundGroup or 1)
 local t=o.partTilts and o.partTilts[id]
 if not t or ((t.pitch or 0)==0 and (t.roll or 0)==0) then return R.transform(o,part)end
 local primary;for _,v in ipairs(parts)do if tostring(v.groundGroup or 1)==id then primary=v;break end end
 if not primary then return R.transform(o,part)end
 local anchor=R.transform(o,primary);anchor.pitch=t.pitch;anchor.roll=t.roll
 local offset=R.localPoint(primary,part);offset.model=part.model;offset.terrain=part.terrain
 local q=R.pose(anchor,offset);q.anchorZ=o.z;q.offsetZ=part.z or 0;return q
end
function R.validTilt(pitch,roll,limit)
 if not R.finite(pitch) or not R.finite(roll) or math.abs(pitch)>limit+.00001 or math.abs(roll)>limit+.00001 then return false end
 return math.deg(math.acos(math.max(-1,math.min(1,math.cos(math.rad(pitch))*math.cos(math.rad(roll))))))<=limit+.0001
end
function R.placementTilts(e,c,values)
 if values==nil then return {} end
 if type(values)~='table' then return nil end
 local allowed={};if not e.farm and not e.transport then for _,g in ipairs(R.groundGroups(R.parts(e,c)))do allowed[g.id]=true end end
 local out={};for k,v in pairs(values)do
  if type(k)~='string' or not allowed[k] or type(v)~='table' or not R.validTilt(v.pitch,v.roll,c.MaxPlacementTilt or 8)then return nil end
  if math.abs(v.pitch)>.00001 or math.abs(v.roll)>.00001 then out[k]={pitch=v.pitch,roll=v.roll}end
 end
 return out
end
-- Least-squares plane in the primary model's local XY coordinates.
function R.fitSlope(samples,limit)
 if #samples<3 then return end
 local mx,my,mz=0,0,0
 for _,s in ipairs(samples)do if not R.point(s)then return end;mx=mx+s.x;my=my+s.y;mz=mz+s.z end
 mx,my,mz=mx/#samples,my/#samples,mz/#samples
 local xx,xy,yy,xz,yz=0,0,0,0,0
 for _,s in ipairs(samples)do local x,y,z=s.x-mx,s.y-my,s.z-mz;xx=xx+x*x;xy=xy+x*y;yy=yy+y*y;xz=xz+x*z;yz=yz+y*z end
 local det=xx*yy-xy*xy;if det<.0000001 then return end
 local a,b=(xz*yy-yz*xy)/det,(yz*xx-xz*xy)/det
 local pitch,roll,angle=R.slopeAngles(a,b,limit)
 return {pitch=pitch,roll=roll,angle=angle,z=mz-a*mx-b*my}
end
function R.slopeAngles(a,b,limit)
 local length=math.sqrt(a*a+b*b);local angle=math.deg(math.atan(length))
 local cap=math.tan(math.rad(limit));if length>cap then a=a*cap/length;b=b*cap/length end
 local norm=math.sqrt(1+a*a+b*b)
 return math.deg(math.atan(b,1)),math.deg(math.asin(-a/norm)),angle
end
function R.surfaceTilt(n,heading,limit)
 if not n or not R.finite(n.z) or n.z<=.65 or not R.finite(n.x) or not R.finite(n.y)then return 0,0,0 end
 local h=math.rad(heading or 0);local x=n.x*math.cos(h)+n.y*math.sin(h);local y=-n.x*math.sin(h)+n.y*math.cos(h)
 return R.slopeAngles(-x/n.z,-y/n.z,limit)
end
-- Treat the foundation as a rigid level surface. Bias toward the lower edge
-- to minimize floating instead of raising the entire building to a high spot.
function R.foundationProfile(samples,limit)
 local result,err,spread=R.terrainProfile(samples,limit)
 if not result then return nil,err,spread end
 result.level=result.low+math.min(.18,result.spread*.35)-.035
 return result
end
-- Local footprint, not a world-space bounding rectangle. Explicit calibrated
-- dimensions win; otherwise inset the mesh bounds to discount roof overhangs.
function R.validFootprint(v,radius)
 return type(v)=='table' and R.finite(v.width) and R.finite(v.depth) and R.finite(v.x) and R.finite(v.y)
  and v.width>=.5 and v.depth>=.5 and math.sqrt((math.abs(v.x)+v.width/2)^2+(math.abs(v.y)+v.depth/2)^2)<=radius
end
function R.foundationFootprint(low,high,override)
 if override then return override end
 local w,d=high.x-low.x,high.y-low.y
 return {width=math.max(.5,w*.84),depth=math.max(.5,d*.84),x=(low.x+high.x)/2,y=(low.y+high.y)/2}
end
-- Whole wall meshes only. Fit full-length panels entirely along each side,
-- with modest overlap rather than scaling or leaving an overhanging last panel.
-- Return too-short edges as uncovered so the preview can warn the builder.
function R.foundationPanels(f,span)
 local x1,x2=f.x-f.width/2,f.x+f.width/2;local y1,y2=f.y-f.depth/2,f.y+f.depth/2
 local edges={{x1,y1,x2,y1},{x2,y1,x2,y2},{x2,y2,x1,y2},{x1,y2,x1,y1}}
 local panels,short={},{}
 if not R.finite(span) or span<.25 then return panels,edges end
 for _,e in ipairs(edges)do
  local dx,dy=e[3]-e[1],e[4]-e[2];local length=math.sqrt(dx*dx+dy*dy)
  if length<span then short[#short+1]=e
  else
   local count=math.ceil(length/span)
   for i=1,count do
    local center=span/2+(count>1 and (length-span)*(i-1)/(count-1) or 0)
    panels[#panels+1]={x=e[1]+dx*center/length,y=e[2]+dy*center/length,heading=math.deg(math.atan(dy,dx)),dx=dx/length,dy=dy/length}
   end
  end
 end
 return panels,short
end
-- Client height choices are bounded and strictly limited to configured groups.
-- Support model names/coordinates are not arbitrary client spawn requests.
function R.buildingTerrain(e,c,heights,supports,footprints)
 if e.farm or e.transport then return {},{},{}end
 if footprints~=nil and type(footprints)~='table'then return nil end
 if heights~=nil and type(heights)~='table' or supports~=nil and type(supports)~='table'then return nil end
 local allowed={};for _,v in ipairs(R.groundGroups(R.parts(e,c)))do allowed[v.id]=true end
 local validated={}
 for k,v in pairs(heights or {})do
  if type(k)~='string' or not allowed[k] or not R.finite(v) or math.abs(v)>(c.MaxGroupHeight or 4) or k=='1' and math.abs(v)>.001 then return nil end
  validated[k]=v
 end
 local models={};for _,m in ipairs(c.FoundationModels or {})do models[m]=true end
 if c.FoundationWallModel then models[c.FoundationWallModel]=true end
 local props={};local count=0
 for n,v in pairs(supports or {})do
  count=count+1
  if count>(c.MaxFoundationProps or 24) or type(n)~='number' or n%1~=0 or n<1 or n>#supports or not R.point(v) or not models[v.model] or not R.finite(v.heading) or math.sqrt(v.x*v.x+v.y*v.y)>e.radius or math.abs(v.z)>(c.MaxGroupHeight or 4)+3 then return nil end
  props[n]={model=v.model,x=v.x,y=v.y,z=v.z,heading=v.heading%360}
 end
 local outlines={}
 for k,v in pairs(footprints or {})do
  if type(k)~='string' or not allowed[k] or not R.validFootprint(v,e.radius)then return nil end
  outlines[k]={width=v.width,depth=v.depth,x=v.x,y=v.y}
 end
 return validated,props,outlines
end
function R.indoor(b,p,c)
    local e=c.Exteriors[b.exterior]
    if not b.complete or not e or not e.interior then return false end
    local parts=R.parts(e,c)
    for _,i in ipairs(e.indoorParts or {e.indoorPart or 1}) do
        local part=parts[i];local bounds=part and c.IndoorBounds[part.model]
        if bounds then
            local q=R.localPoint(R.buildingPart(b,part,parts),p)
            if q.x>=bounds.min.x and q.x<=bounds.max.x and q.y>=bounds.min.y and q.y<=bounds.max.y and q.z>=bounds.min.z and q.z<=bounds.max.z then return true end
        end
    end
    return false
end
function R.buildingAt(s,p,c)
    local best,dist
    for id,b in pairs(s.buildings or {}) do
        if R.indoor(b,p,c) then local d=R.distance(b,p);if not dist or d<dist or (d==dist and id<best) then best,dist=id,d end end
    end
    return best
end

function R.fenceNext(p,length)
 local a=math.rad(p.heading or 0)
 return {x=p.x+math.cos(a)*length,y=p.y+math.sin(a)*length,z=p.z,heading=p.heading or 0}
end
function R.snapFence(p,neighbors,length,tolerance)
 local best,dist
 for _,n in ipairs(neighbors or {})do
  for _,sign in ipairs({-1,1})do
   local candidate=R.fenceNext(n,length*sign);local d=R.distance(candidate,p)
   if d<=tolerance and (not dist or d<dist) then best,dist=candidate,d end
  end
 end
 return best
end

-- Existing stages keep their saved work units; adjust progress per successful
-- strike so old and new buildings both benefit without migrating paid work.
function R.constructionStrike(units)
 return math.max(4,math.ceil(math.max(1,tonumber(units)or 1)/math.max(2,math.min(18,math.ceil((tonumber(units)or 1)/24)))))
end
function R.terrainProfile(samples,limit)
 if type(samples)~='table' or #samples<5 then return nil,'Terrain not fully streamed' end
 local low,high=math.huge,-math.huge
 for _,v in ipairs(samples)do if not R.finite(v)then return nil,'Terrain not fully streamed'end;low=math.min(low,v);high=math.max(high,v)end
 if high-low>(limit or .65)then return nil,'Terrain too uneven; select a flatter site',high-low end
 return {low=low,high=high,level=low-.035,spread=high-low}
end
function R.venueAt(s,p,c)
 local bid=R.buildingAt(s,p,c);if bid then return bid end
 for id,b in pairs(s.buildings or {})do local e=c.Exteriors[b.exterior]
  if b.complete and e and e.venueBounds then local q=R.localPoint(b,p);local v=e.venueBounds
   if math.abs(q.x)<=v.x and math.abs(q.y)<=v.y and math.abs(q.z)<=v.z then return id end
  end
 end
end
local legacyRoles={property_storage='storage',property_counter='counter',property_card_table='card',property_wagon_bench='wagon',property_chair='seat',property_saloon_chair='seat',property_bench='seat',property_saloon_bench='seat',property_dining_table='dining',property_round_table='dining',property_picnic_table='dining',property_piano='piano'}
function R.role(item,c)
 local cfg=c or PropertyConfig;local d=cfg and cfg.Furniture and cfg.Furniture[item]
 return d and (d.role or (d.door and 'door') or (d.station and 'station')) or legacyRoles[item] or 'decor'
end
function R.isFixture(item,c) local role=R.role(item,c);return role=='counter' or role=='storage' end
function R.isDiningTable(item,c)return R.role(item,c)=='dining'end
function R.exteriorAvailable(e)
 return e~=nil and (not e.requiresResource or (type(GetResourceState)=='function' and GetResourceState(e.requiresResource)=='started'))
end
-- Business membership is explicitly assigned by the owner. Never infer it
-- from model origins, interiors or building bounds.
function R.venueType(v)
 return v=='saloon' or v=='restaurant' or v=='cafe' or v=='store'
end
function R.venueKind(s,fid)
 local v=s.venues and s.venues[fid]
 return v and R.venueType(v.kind) and v.kind or 'store'
end
function R.linkable(item,c)
 return type(item)=='string' and R.role(item,c)~='counter' and R.role(item,c)~='construction' and c.Furniture[item]~=nil
end
function R.linkRange(s,c,fid,f)
 local counter=s.furniture and s.furniture[fid]
 return counter and R.role(counter.item,c)=='counter' and R.point(f) and R.distance(s,f)<=s.radius and R.near(counter,f,c.HospitalityRadius or 40) or false
end
function R.linkOwner(s,fid,c)
 local best
 for counter,v in pairs(s.venues or {})do
  if s.furniture[counter] and R.role(s.furniture[counter].item,c)=='counter' and type(v.links)=='table' and v.links[fid]==true and (not best or counter<best)then best=counter end
 end
 return best
end
function R.activeLink(s,c,counter,fid)
 local f=s.furniture and s.furniture[fid]
 return f and R.linkable(f.item,c) and R.linkOwner(s,fid,c)==counter and R.linkRange(s,c,counter,f) or false
end
function R.diningCounter(s,c,fid)
 local f=s.furniture and s.furniture[fid];if not f or not R.isDiningTable(f.item,c)then return nil end
 local counter=R.linkOwner(s,fid,c)
 local v=counter and s.venues[counter]
 if v and v.open~=false and R.venueKind(s,counter)~='store' and R.activeLink(s,c,counter,fid)then return counter end
end
function R.setVenueLink(s,c,counter,fid,on)
 local base=s.furniture and s.furniture[counter]
 if not base or R.role(base.item,c)~='counter' or type(fid)~='string' or type(on)~='boolean' then return false,'Invalid furniture link' end
 local v=s.venues and s.venues[counter]
 if not v then return false,'Configure the establishment first' end
 v.links=type(v.links)=='table' and v.links or {}
 if not on then v.links[fid]=nil;return true end
 local f=s.furniture[fid]
 if not f or not R.linkable(f.item,c)then return false,'Furniture not available' end
 if not R.linkRange(s,c,counter,f)then return false,'Furniture must be within 40m on the same property' end
 local other=R.linkOwner(s,fid,c);if other and other~=counter then return false,'Furniture already belongs to another establishment' end
 local count=0;for _ in pairs(v.links)do count=count+1 end
 if not v.links[fid] and count>=(c.HospitalityMaxLinks or 128)then return false,'Establishment furniture limit reached' end
 v.links[fid]=true;if c.Furniture[f.item].door and v.open==false then f.doorOpen=false end;return true
end
function R.removeVenueFurniture(s,fid)
 if not s.venues then return end
 s.venues[fid]=nil
 for _,v in pairs(s.venues)do if type(v.links)=='table'then v.links[fid]=nil end end
end
-- Furniture catalogue potential and live contributions use the same role classification.
function R.hospitalityPotential(item,c)
 local f=c.Furniture[item];if not f then return 'none'end
 local role=R.role(item,c)
 if role=='seat' or role=='dining' or role=='card' or role=='piano' or role=='storage' or role=='counter'then return role end
 if ({stove=true,oven=true,prep=true,coffee=true,bar=true,brewery=true,grill=true})[f.station]then return 'kitchen'end
 if not f.station and role~='construction' then return 'decor'end
 return 'none'
end
function R.hospitalityLayout(s,c,fid)
 local counter=s.furniture and s.furniture[fid];if not counter or R.role(counter.item,c)~='counter'then return nil end
 local settings=s.venues and s.venues[fid]or {}
 local kind=R.venueKind(s,fid)
 local tables,chairs,decor,entertainment,kitchen,storage={},{},{},{},0,0
 local gaming={}
 local links,active={},0
 for id,on in pairs(type(settings.links)=='table' and settings.links or {})do
  local f=s.furniture[id]
  if on==true and f then
   local valid=R.activeLink(s,c,fid,id)
   links[#links+1]={id=id,name=c.Furniture[f.item] and c.Furniture[f.item].name or f.item,item=f.item,role=R.role(f.item,c),station=c.Furniture[f.item] and c.Furniture[f.item].station,active=valid==true}
   if valid then
    active=active+1
    if R.isDiningTable(f.item,c)then tables[#tables+1]={id=id,f=f}
    elseif R.role(f.item,c)=='seat'then chairs[#chairs+1]={id=id,f=f}
    elseif R.role(f.item,c)=='card'then entertainment.property_card_table=true;gaming[#gaming+1]={id=id,x=f.x,y=f.y,z=f.z,heading=f.heading}
    elseif R.role(f.item,c)=='piano'then entertainment.property_piano=true
    elseif R.role(f.item,c)=='storage'then storage=storage+1
    elseif c.Furniture[f.item] and ({stove=true,oven=true,prep=true,coffee=true,bar=true,brewery=true,grill=true})[c.Furniture[f.item].station] then kitchen=kitchen+1
    elseif c.Furniture[f.item] and not c.Furniture[f.item].station then decor[f.item]=true end
   end
  end
 end
 table.sort(links,function(a,b)return a.id<b.id end)
 table.sort(tables,function(a,b)return a.id<b.id end)
 table.sort(chairs,function(a,b)return a.id<b.id end)
 local seats,used={},{}
 for _,chair in ipairs(chairs)do
  local t,dist;local gameDist
  for _,v in ipairs(gaming)do local d=R.distance(chair.f,v);if d>=.55 and d<=2.1 and math.abs(chair.f.z-v.z)<.75 and (not gameDist or d<gameDist)then gameDist=d end end
  for _,v in ipairs(tables)do local d=R.distance(chair.f,v.f);if d>=.55 and d<=2.1 and math.abs(chair.f.z-v.f.z)<.75 and (used[v.id]or 0)<4 and (not dist or d<dist)then t,dist=v,d end end
  local crowded=false;for _,p in ipairs(seats)do if R.distance(p,chair.f)<.65 and math.abs(p.z-chair.f.z)<.75 then crowded=true;break end end
  if t and not crowded and (not gameDist or dist<gameDist) then used[t.id]=(used[t.id]or 0)+1;seats[#seats+1]={id=chair.id,x=chair.f.x,y=chair.f.y,z=chair.f.z,heading=chair.f.heading,table=t.id,item=chair.f.item,tableX=t.f.x,tableY=t.f.y}end
  if #seats>=32 then break end
 end
 local function count(t)local n=0;for _ in pairs(t)do n=n+1 end;return n end
 local ent,dec=count(entertainment),count(decor)
 local gambling=kind~='store' and (settings.gambling==true or settings.gambling==nil and kind=='saloon')
 local gameSeats={};local gameUsed={};local dining={};for _,p in ipairs(seats)do dining[p.id]=true end
 table.sort(gaming,function(a,b)return a.id<b.id end)
 for _,chair in ipairs(chairs)do if not dining[chair.id]then
  local t,dist
  for _,v in ipairs(gaming)do local d=R.distance(chair.f,v);if d>=.55 and d<=2.1 and math.abs(chair.f.z-v.z)<.75 and (gameUsed[v.id]or 0)<4 and (not dist or d<dist)then t,dist=v,d end end
  local crowded=false;for _,p in ipairs(gameSeats)do if R.near(p,chair.f,.65)then crowded=true;break end end
  for _,p in ipairs(seats)do if R.near(p,chair.f,.65)then crowded=true;break end end
  if t and not crowded then gameUsed[t.id]=(gameUsed[t.id]or 0)+1;gameSeats[#gameSeats+1]={id=chair.id,x=chair.f.x,y=chair.f.y,z=chair.f.z,heading=chair.f.heading,table=t.id,item=chair.f.item,tableX=t.x,tableY=t.y}end
 end end
 -- Assign the existing capped bonuses to specific linked furniture. A duplicate
 -- does not magically boost quality; all physical seat capacities remain intact.
 local diningIndex,gameIndex={},{};for n,v in ipairs(seats)do diningIndex[v.id]=n end
 for _,v in ipairs(gameSeats)do gameIndex[v.id]=true end
 local creditedDecor,seenEntertainment={},{};local qKitchen,qDecor=0,0
 local breakdown={base=kind=='store' and 50 or 20,quality=0,demand=0}
 for _,v in ipairs(links)do
  local role=R.hospitalityPotential(v.item,c);local fx={kind=role,rating=0,demand=0,status='functional'}
  v.effects=fx
  if not v.active then fx.status='inactive'
  elseif kind=='store'then fx.status='store'
  elseif role=='seat'then
   local n=diningIndex[v.id]
   if n then fx.rating=n<=12 and 3 or 0;fx.demand=n<=16 and 2.5 or 0;fx.status='diningSeat'
   elseif gameIndex[v.id]then fx.status='gamingSeat'
   else fx.status='unseated'end
  elseif role=='kitchen'then
   qKitchen=qKitchen+1;if qKitchen<=2 then fx.rating=7;fx.demand=5.5 else fx.status='cap'end
  elseif role=='decor'then
   if creditedDecor[v.item]or qDecor>=6 then fx.status='duplicateOrCap'
   else creditedDecor[v.item]=true;qDecor=qDecor+1;fx.rating=3;fx.demand=2.5 end
  elseif role=='piano' or role=='card'then
   if seenEntertainment[role]then fx.status='duplicateOrCap'
   else seenEntertainment[role]=true;fx.demand=6;fx.rating=(role=='piano' or gambling and #gameSeats>=2)and 6 or 0 end
  end
  breakdown.quality=breakdown.quality+fx.rating;breakdown.demand=breakdown.demand+fx.demand
 end
 local quality=kind=='store'  and 50 or math.min(100,20+math.min(12,#seats)*3+math.min(2,kitchen)*7+math.min(6,dec)*3+(entertainment.property_piano and 6 or 0)+(gambling and #gameSeats>=2 and 6 or 0))
 local priceFactor=kind=='store' and 1 or (.85+quality*.0045)
 local mult=kind=='store' and 1 or math.max(.6,math.min(1.4,.65+math.min(16,#seats)*.025+math.min(2,kitchen)*.055+ent*.06+math.min(6,dec)*.025))
 return {serviceMode=settings.serviceMode=='manual' and 'manual' or 'automatic',kind=kind,configured=R.venueType(settings.kind),center={x=counter.x,y=counter.y,z=counter.z,heading=counter.heading},entrance=R.linkRange(s,c,fid,settings.entrance) and settings.entrance or nil,open=settings.open~=false,seats=#seats,tables=#tables,kitchen=kitchen,storage=storage,entertainment=ent,decor=dec,multiplier=mult,quality=quality,priceFactor=priceFactor,gambling=gambling,gamingTables=gaming,gameSeats=gameSeats,chairs=seats,links=links,breakdown=breakdown,linked=#links,active=active,radius=c.HospitalityRadius or 40}
end

-- A linked entrance is publicly usable while the venue is open.
-- Closing the venue never opens a private door or changes its manual lock.
function R.doorPublic(s,c,fid)
 local f=s.furniture[fid];if not f or not c.Furniture[f.item].door then return false end
 local linked=R.linkOwner(s,fid,c)
 if linked and R.activeLink(s,c,linked,fid) and R.venueKind(s,linked)~='store' then
  return s.venues[linked].open~=false
 end
 return f.doorLocked~=true
end
function R.doorTransform(f)
 return R.pose(f,{heading=f.doorOpen and 90 or 0})
end

-- Each linked chair can belong to just one table. A table must have at least
-- two distinct functional seats; only four can participate in one session.
function R.gamingGroups(layout)
 local by,groups,seen={},{},{}
 for _,chair in ipairs(layout and layout.gameSeats or {})do
  if not seen[chair.id]then
   seen[chair.id]=true;local g=by[chair.table]or {id=chair.table,seats={}};by[chair.table]=g
   if #g.seats<4 then g.seats[#g.seats+1]=chair end
  end
 end
 for _,g in pairs(by)do if #g.seats>=2 then groups[#groups+1]=g end end
 table.sort(groups,function(a,b)return a.id<b.id end)
 return groups
end
