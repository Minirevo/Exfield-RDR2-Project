-- Pure rules shared by the lab and future server-authoritative logistics worker.
LogisticsRules={}
local R,C=LogisticsRules,LogisticsConfig
function R.integer(n,min,max)
    return type(n)=='number' and n==n and n%1==0 and n>=min and n<=max
end
function R.loadingSeconds(grams,units,level)
    assert(R.integer(grams,0,100000000) and R.integer(units,0,1000000))
    assert(R.integer(level,1,100))
    if units==0 then return 0 end
    local l=C.Loading
    local raw=l.baseSeconds+grams/1000*l.secondsPerKg+units*l.secondsPerUnit
    local multiplier=1-.4*(level-1)/99
    return math.max(l.minSeconds,math.min(l.maxSeconds,math.ceil(raw*multiplier)))
end
-- Deterministic per-stack stochastic rounding: only one random draw per stack.
-- For a unique item this becomes a 10% loss chance; aggregate expectation is 90%.
-- The persistent destruction journal must freeze all loss decisions BEFORE inventory commit.
function R.recoverQuantity(quantity,random)
    assert(R.integer(quantity,1,10000))
    local numerator=quantity*C.RecoveryPercent
    local keep=math.floor(numerator/100)
    local remainder=numerator%100
    if remainder>0 and (random or math.random)(1,100)<=remainder then keep=keep+1 end
    return keep,quantity-keep
end
function R.fillCount(grams,limit,maxProps)
    assert(R.integer(grams,0,100000000) and R.integer(limit,1,100000000) and R.integer(maxProps,1,20))
    return math.min(maxProps,math.ceil(grams/limit*maxProps))
end
function R.assemblyQuality(components)
    local weighted,total=0,0
    for _,part in ipairs(components) do
        assert(R.integer(part.quality,0,100) and R.integer(part.quantity,1,10000))
        weighted=weighted+part.quality*part.quantity
        total=total+part.quantity
    end
    assert(total>0)
    return math.floor(weighted/total+.5)
end

-- RedM OneSync can report model 0 for animal peds (citizenfx/fivem#2944).
-- A nonzero mismatch is always rejected; wagons require a verified server model.
-- The narrow horse fallback is only used after entity ownership/type/position checks.
function R.networkModel(serverModel,expected,clientModel,isHorse)
 if type(expected)~='number' or expected==0 or expected%1~=0 then return false end
 if type(clientModel)~='number' or clientModel%1~=0 or (clientModel&0xffffffff)~=(expected&0xffffffff) then return false end
 if type(serverModel)~='number' or serverModel%1~=0 then return false end
 if serverModel==0 then return isHorse==true,isHorse==true end
 return (serverModel&0xffffffff)==(expected&0xffffffff),false
end

-- Routine servicing consumes fewer components than a major overhaul.
function R.repairQuote(condition)
 condition=tonumber(condition)
 if not condition or condition~=condition or condition<0 or condition>=100 then return nil end
 if condition>=80 then return {logistics_fittings=1} end
 if condition>=40 then return {logistics_fittings=1,logistics_wheel=1} end
 return {logistics_fittings=2,logistics_wheel=2,logistics_axle=1}
end

-- Dispatch selection is deterministic and purely advisory; contract acceptance rechecks capacity and permissions.
function R.dispatchRank(candidates,pos,now)
 local out={}
 for _,c in ipairs(candidates)do
  local p=c.point;local due=tonumber(c.deadline)
  if p and due and due>now and type(p.x)=='number' and type(p.y)=='number' and type(p.z)=='number' then
   local dist=(pos.x-p.x)^2+(pos.y-p.y)^2+(pos.z-p.z)^2
   out[#out+1]={id=c.id,distance=dist,deadline=due}
  end
 end
 table.sort(out,function(a,b)
  if a.distance~=b.distance then return a.distance<b.distance end
  if a.deadline~=b.deadline then return a.deadline<b.deadline end
  return a.id<b.id
 end)
 return out
end

-- Minimum plausible road travel time, not an idle reward or a client claim.
function R.employmentTravelTime(distance,elapsed)
 return type(distance)=='number' and distance>=0 and distance<math.huge and type(elapsed)=='number'
  and elapsed>=math.max(5,math.ceil(distance/30)) and elapsed<=7200
end

function R.rentalQuote(rate,deposit,hours)
 if not R.integer(rate,1,100000) or not R.integer(deposit,0,1000000) then return nil end
 local valid=false;for _,n in ipairs(C.RentalHours) do if hours==n then valid=true end end
 if not valid then return nil end
 return rate*hours+deposit,rate*hours
end
function R.rentalSettlement(r,now,condition)
 local rate,deposit=tonumber(r.rate),tonumber(r.deposit)
 local remaining=math.min(math.floor(tonumber(r.fee)/rate),math.floor(math.max(0,tonumber(r.expires)-now)/3600))
 local late=math.min(720,math.ceil(math.max(0,now-tonumber(r.expires))/3600))
 local damage=math.max(0,tonumber(r.initial_condition)-condition)
 local damageCost=math.floor(tonumber(r.value_minor)*damage/100+.5)
 local refund=deposit+remaining*rate-late*rate-damageCost
 return math.max(0,refund),math.max(0,-refund),math.max(0,tonumber(r.fee)-remaining*rate)+late*rate+damageCost
end

local function routeDist(a,b)return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2)end
function R.courierOffers(pos,last,seed,level)
 local points=C.CourierPoints;local origin,near
 for _,p in ipairs(points)do local d=routeDist(pos,p);if not near or d<near then near=d;origin=p end end
 local dest={}
 for _,p in ipairs(points)do local d=routeDist(origin,p);if p.id~=origin.id and d>=100 and not (last and ((last.origin==p.id and last.destination==origin.id) or (last.origin==origin.id and last.destination==p.id))) then dest[#dest+1]={p=p,d=d}end end
 table.sort(dest,function(a,b)return a.d==b.d and a.p.id<b.p.id or a.d<b.d end)
 if #dest==0 then return {}end
 local out={}
 local indices={1,math.max(1,math.ceil(#dest/2)),#dest}
 for i,index in ipairs(indices)do
  local target=dest[index];local stops={target.p};local distance=target.d
  if i==3 and #dest>=3 then
   local via=dest[2].p
   if via.id~=target.p.id and routeDist(origin,via)+routeDist(via,target.p)<target.d*1.6 then stops={via,target.p};distance=routeDist(origin,via)+routeDist(via,target.p)end
  end
  local urgent=i==2 and (seed or 0)%3==0
  local bonus=math.min(1500,math.max(150,math.floor((distance/6+100*#stops+(urgent and 150 or 0))*(1+math.min(100,math.max(0,tonumber(level) or 0))*.002))))
  out[#out+1]={cargo=({'Sealed correspondence','Supply parcels','Registered packages'})[i],origin=origin,stops=stops,destination=stops[1],distance=math.floor(distance),bonus=bonus,kind=i==1 and 'Local parcels' or i==2 and (urgent and 'Priority dispatch' or 'Regional supplies') or (#stops>1 and 'Multi-stop parcels' or 'Long-distance dispatch'),urgent=urgent}
 end
 return out
end
