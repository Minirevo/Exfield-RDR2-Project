LogisticsRuntime={}
local L=LogisticsRuntime
L.C=LogisticsConfig;L.R=LogisticsRules
L.I=exports.frontier_inventory;L.B=exports.frontier_business;L.P=exports.frontier_property
L.ECO=exports.frontier_economy;L.K=exports.frontier_skills;L.Core=exports.frontier_core
L.Q=MySQL.query.await;L.S=MySQL.single.await;L.U=MySQL.update.await;L.V=MySQL.scalar.await
L.Scan=FrontierState and FrontierState.scan or L.Q
L.Snapshot=FrontierState and FrontierState.snapshot or L.Q
L.orphanLoads={}
L.E='frontier_logistics:'
L.ready=false;L.busy=false;L.views={};L.loads={};L.leases={};L.entities={};L.last={};L.lockTests={}
function L.now() return os.time() end
function L.check(ok,msg)if not ok then error(msg or 'Denied',0) end;return ok end
function L.id(id)return type(id)=='string' and #id==32 and id:match('^[a-f0-9]+$')~=nil end
function L.uuid(full)
 local raw=FrontierState and FrontierState.uuid() or L.V('SELECT UUID()');L.check(type(raw)=='string','UUID unavailable')
 if full then return raw end
 local id=raw:gsub('-',''):lower();L.check(L.id(id),'UUID invalid');return id
end
function L.cid(src)return L.Core:GetPlayerCharacterId(src) end
function L.tell(src,msg)if src then TriggerClientEvent(L.E..'notice',src,tostring(msg)) else print('[frontier_logistics] '..tostring(msg)) end end
function L.run(src,fn)
 if not L.ready then if src then L.tell(src,'Logistics not ready; check SQL migrations') end;return end
 if L.busy then if src then L.tell(src,'Logistics busy, try again') end;return end
 L.busy=true;local ok,err=pcall(fn);L.busy=false
 if not ok then L.tell(src,err) end
end
function L.pos(src)
 if not src or GetPlayerRoutingBucket(src)~=0 or not L.cid(src) then return end
 local ped=GetPlayerPed(src);if ped==0 or not DoesEntityExist(ped) then return end
 local p=GetEntityCoords(ped);return {x=p.x,y=p.y,z=p.z,ped=ped}
end
function L.dist(a,b)
 if not a or not b then return math.huge end
 return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2)
end
function L.near(src,p,r)return L.dist(L.pos(src),p)<=r end
function L.rentalView(w)
 if not w or not w.rental_id or w.rental_id=='' then return w end
 local r=L.S("SELECT * FROM fl_transport_rentals WHERE id=? AND state='active'",{w.rental_id})
 if not r then return nil end
 w.legal_type,w.legal_id=w.owner_type,w.owner_id
 w.owner_type,w.owner_id=r.renter_type,r.renter_id
 w.rental={id=r.id,expires=tonumber(r.expires),rate=tonumber(r.rate),deposit=tonumber(r.deposit),home=r.home,private=tonumber(r.provider_bank)>0}
 return w
end
function L.wagon(id)return L.id(id) and L.rentalView(L.S('SELECT * FROM fl_wagons WHERE id=?',{id})) end
function L.route(id)return 'lg_w_'..id end
function L.crateRoute(id)return 'lg_c_'..id end
function L.freightRoute(id)return 'lg_f_'..id:gsub('-','') end
function L.bag(src)
 local who=L.cid(src);if not who then return end
 local ok,box=L.I:GetInventory(src);if ok then return 'p_'..who,box end
end
function L.account(src,typ,id,perm)
 local who=L.cid(src)
 if typ=='employment' then local a=L.employmentAuthorized and L.employmentAuthorized(src,id);return a and tonumber(a.bank_id) end
 if typ=='character' and who==id then
  local ok,a=L.ECO:GetCharacterAccounts(src);if ok then return a.bank.id end
 elseif typ=='company' then return L.B:GetCompanyAccount(id,who,perm or 'finance') end
end
function L.right(src,w,perm)
 local who=L.cid(src);if not who or not w then return false end
 if w.owner_type=='employment' then return (not perm or perm=='trade') and L.employmentAuthorized and L.employmentAuthorized(src,w.owner_id,w.id)~=nil end
 if w.rental_id and w.rental_id~='' and not w.rental then return false end
 if w.owner_type=='character' then return w.owner_id==who end
 return L.B:HasCompanyPermission(w.owner_id,who,perm or 'trade')==true
end
function L.licensed(typ,id)
 if typ=='employment' then return L.employmentLease and L.employmentLease(id)~=nil end
 return L.B:VerifyLicense(typ,id,'transport')==true
end
function L.point(w)
 local e=L.entities[w.id]
 if e and DoesEntityExist(e.vehicle) then local p=GetEntityCoords(e.vehicle);return {x=p.x,y=p.y,z=p.z} end
end
function L.stationary(w)
 local e=L.entities[w.id];return e and DoesEntityExist(e.vehicle) and GetEntitySpeed(e.vehicle)<.5
end
function L.access(src,w,perm)
 if w and w.owner_type=='employment' then return false end
 if not w or w.state~='world' or not L.near(src,L.point(w),L.C.InteractionDistance) or not L.stationary(w) then return false end
 if L.right(src,w,'trade') then return L.right(src,w,perm) end
 return tonumber(w.locked)==0
end
function L.freight(wid)
 return L.Q("SELECT * FROM fl_contracts WHERE wagon_id=? AND state IN ('pickup','in_transit','deliver','wreck','steal') ORDER BY id",{wid})
end
function L.freightCapacity(wid)
 local grams,slots=0,0
 for _,c in ipairs(L.freight(wid)) do
  local ok,box=L.I:LogisticsRead(L.freightRoute(c.id))
  L.check(ok,'Reserved freight unavailable')
  grams=grams+box.weight;slots=slots+#box.slots
 end
 return grams,slots
end
function L.job(id)return L.S('SELECT * FROM fl_jobs WHERE id=?',{id})end
function L.jobState(j,state,issue)
 L.U('UPDATE fl_jobs SET state=?,issue=? WHERE id=? AND state=?',{state,tostring(issue or ''):sub(1,255),j.id,j.state})
end
function L.newJob(kind,actor,wagon,payload,state)
 local id=L.uuid()
 L.U('INSERT INTO fl_jobs(id,kind,actor,wagon_id,state,payload,created_at) VALUES(?,?,?,?,?,?,?)',{id,kind,actor,wagon or '',state or 'pending',json.encode(payload),L.now()})
 return id
end
function L.wagonBusy(id)
 return L.V("SELECT id FROM fl_jobs WHERE wagon_id=? AND state IN ('loading','commit','wreck','purchase','assemble','repair','transport_service','rent_extend') LIMIT 1",{id})~=nil
  or L.V("SELECT x.delivery_id FROM ft_wagon_deliveries x JOIN frontier_trade_deliveries d ON d.id=x.delivery_id WHERE x.wagon_id=? AND d.state='stock' LIMIT 1",{id})~=nil
  or (GetResourceState('frontier_market')=='started' and L.exchangeReady and L.V("SELECT id FROM frontier_market_exchange_orders WHERE wagon_id=? AND state IN ('pay','goods') LIMIT 1",{id})~=nil)
end

function L.dealer(src)
    for _,p in ipairs(L.C.Depots) do
        if L.near(src,p,L.C.DepotDistance) then
            return p
        end

        if p.spawn and L.near(
            src,p.spawn,L.C.DepotDistance
        ) then
            return p
        end
    end
end

function L.storageYard(src)
 local public=L.dealer(src);if public then return public end
 if GetResourceState('frontier_property')=='started' then
  local best,dist=nil,math.huge
  for _,s in ipairs(L.P:TransportStables(src)) do
   local d=math.min(L.dist(L.pos(src),s),L.dist(L.pos(src),s.spawn));if d<dist then best,dist=s,d end
  end
  if best then return best end
 end
 if GetResourceState('frontier_horses')=='started' then return exports.frontier_horses:TransportPublicSite(src) end
end
function L.stableSpace(s,wid)
 if not s or not s.private then return true end
 local n=tonumber(L.V("SELECT COUNT(*) FROM fl_wagons WHERE stable_id=? AND state<>'destroyed' AND id<>?",{s.id,wid or ''})) or s.wagons
 local pending=tonumber(L.V("SELECT COUNT(*) FROM fl_jobs j LEFT JOIN fl_wagons w ON w.id=j.wagon_id WHERE ((j.state IN ('purchase','assemble') AND w.id IS NULL) OR (j.kind='transfer' AND j.state='transport_service' AND w.stable_id<>JSON_UNQUOTE(JSON_EXTRACT(j.payload,'$.stable')))) AND JSON_UNQUOTE(JSON_EXTRACT(j.payload,'$.stable'))=? AND j.wagon_id<>?",{s.id,wid or ''})) or s.wagons
 return n+pending<s.wagons
end
function L.horses(src)
 if GetResourceState('frontier_horses')~='started' then return {} end
 return exports.frontier_horses:DraftCandidates(src)
end
function L.assignments(id,w)
 if L.employmentTeam and (not w or w.owner_type=='employment') then local team=L.employmentTeam(id);if team then return team end end
 return L.Q('SELECT horse_id,slot_no,model,provider_id,character_id FROM fl_harnesses WHERE wagon_id=? ORDER BY slot_no',{id})
end
function L.ownerWagons(src)
 local who=L.cid(src);local out={}
 for _,raw in ipairs(L.Q("SELECT w.*,(SELECT COUNT(*) FROM fl_harnesses h WHERE h.wagon_id=w.id) AS draftAssigned FROM fl_wagons w WHERE w.owner_type IN ('character','company') AND w.state<>'destroyed' ORDER BY w.name,w.id")) do
  local w=L.rentalView(raw)
  if w and (w.owner_type=='character' and w.owner_id==who or w.owner_type=='company' and L.right(src,w,'trade')) then
   w.draftAssigned=tonumber(raw.draftAssigned);w.spawnStatus=(L.spawnStatus or {})[w.id];w.spawned=L.entities[w.id]~=nil;w.listed=L.V("SELECT id FROM fl_transport_offers WHERE active_asset=? AND state IN ('open','payment')",{w.id});out[#out+1]=w
  end
 end
 return out
end
function L.validateStorage(src,id,direction,w)
 if type(id)~='string' then return false end
 local p=L.point(w)
 for _,v in ipairs(L.P:LogisticsNearbyStorage(src)) do
  if v.id==id and L.dist(v,p)<=L.C.LoadDistance then return true end
 end
 for _,v in ipairs(L.B:LogisticsStock(src,false)) do
  if v.id==id and L.dist(v,p)<=L.C.LoadDistance and (direction=='from' and v.retrieve or direction=='to' and v.deposit or direction=='view') then return true end
 end
 return false
end
function L.broadcastWagon(w)
 if w.rental_id and w.rental_id~='' and not w.rental then w=L.rentalView(w);if not w then return end end
 local e=L.entities[w.id];if not e or not DoesEntityExist(e.vehicle) then return end
 local ok,box=L.I:LogisticsRead(L.route(w.id));if not ok then return end
 local freight=0
 for _,c in ipairs(L.freight(w.id)) do if c.state=='in_transit' or c.state=='deliver' or c.state=='steal' then local ok,f=L.I:LogisticsRead(L.freightRoute(c.id));if ok then freight=freight+f.weight end end end
 Entity(e.vehicle).state:set('frontierWagon',{id=w.id,model=w.model,locked=tonumber(w.locked)==1,stolen=tonumber(w.stolen)==1,weight=box.weight+freight,limit=box.weightLimit,name=w.name,condition=tonumber(w.condition_value),team=L.C.Wagons[w.model].horses,rental=w.rental and w.rental.expires or nil},true)
end

-- Market exchange: legal owner/authorised company member only; no stolen or
-- freight-reserved cargo. The Market validates its own depot coordinates.
local function exchangeWagon(src,w,direction)
 if not L.ready or not L.exchangeReady or L.busy or not w or w.owner_type=='employment' or w.state~='world' or not L.right(src,w,'trade')
  or not L.right(src,w,direction=='buy' and 'deposit' or 'retrieve')
  or not L.stationary(w) or not L.near(src,L.point(w),L.C.InteractionDistance)
  or L.wagonBusy(w.id) or #L.freight(w.id)>0 then return nil end
 local point=L.point(w);local account=L.account(src,w.owner_type,w.owner_id,'trade')
 if not point or not account then return nil end
 return {id=w.id,name=w.name,ownerType=w.owner_type,ownerId=w.owner_id,account=account,point=point}
end
exports('MarketExchangeWagons',function(src)
 if GetInvokingResource()~='frontier_market' or not L.ready then return {} end
 local out={}
 for _,w in ipairs(L.ownerWagons(src)) do
  local buy=exchangeWagon(src,w,'buy')
  local sell=exchangeWagon(src,w,'export')
  local a=buy or sell
  if a then out[#out+1]={id=a.id,name=a.name,ownerType=a.ownerType,
   licensed=L.B:VerifyLicense(a.ownerType,a.ownerId,'commerce')==true,
   canBuy=buy~=nil,canExport=sell~=nil} end
 end
 return out
end)
exports('AuthorizeMarketExchangeWagon',function(src,id,direction)
 if GetInvokingResource()~='frontier_market' or not L.id(id) or (direction~='buy' and direction~='export') then return nil end
 return exchangeWagon(src,L.wagon(id),direction)
end)

MySQL.ready(function()
 local ok=pcall(L.V,"SELECT id FROM frontier_market_exchange_orders LIMIT 1")
 L.exchangeReady=ok
end)

exports('CrimeUnauthorizedUse',function(src,entity)
 if GetInvokingResource()~='frontier_sheriff' or not L.ready or not L.cid(src) then return nil end
 for id,e in pairs(L.entities)do
  if e.vehicle==entity and DoesEntityExist(entity) then
   local w=L.wagon(id);if not w then return nil end
   return not L.right(src,w,'trade'),w.name
  end
 end
 return false
end)
