MarketRetailRules={}
function MarketRetailRules.total(p,lines,pricing)
 if type(lines)~='table' or #lines<1 or #lines>20 then return nil end
 local amount,seen=0,{}
 local priced
 for _,l in ipairs(lines) do
  local d=type(l)=='table' and p.items[l.id]
  if not d or seen[l.id] or type(l.quantity)~='number' or l.quantity%1~=0 or l.quantity<1 or l.quantity>100 then return nil end
  local frozen=l.unitMinor~=nil
  if priced~=nil and priced~=frozen then return nil end
  priced=frozen
  local price=d.retail
  if frozen then
   if not pricing or type(l.unitMinor)~='number' or l.unitMinor%1~=0
      or l.unitMinor<math.max(1,math.floor(d.retail*pricing.retailFloor+.5))
      or l.unitMinor>math.floor(d.retail*pricing.retailCeiling+.5) then return nil end
   price=l.unitMinor
  end
  seen[l.id]=true;amount=amount+price*l.quantity
 end
 return amount
end
function MarketRetailRules.consume(stock,demand,budget,price)
 return math.max(0,math.min(stock,demand,math.floor(budget/price),100))
end
function MarketRetailRules.procure(stock,target,balance,reserved,price)
 return math.max(0,math.min(target-stock,math.floor(math.max(0,balance-reserved)/price),1000))
end

function MarketRetailRules.demand(pop,rate)
 return math.max(1,math.floor(pop*rate/100))
end
function MarketRetailRules.stockPolicy(demand,c)
 return math.ceil(demand*c.targetTicks*c.playerBuffer),
  math.ceil(demand*c.reorderTicks*c.playerBuffer),math.max(1,demand*c.minOrderTicks)
end
function MarketRetailRules.orderQuantity(stock,incoming,open,balance,reserved,price,target,minimum,minOrder,maxOrders,critical,physicalTrigger)
 local position=stock+incoming
 if (position>minimum and (not physicalTrigger or stock>minimum)) or open>=maxOrders then return 0 end
 local n=MarketRetailRules.procure(position,target,balance,reserved,price)
 if n<minOrder and stock>critical then return 0 end
 return n
end

-- Critical coverage only includes actual stock and goods already in delivery,
-- not a promise from an unassigned or player-held procurement request.
function MarketRetailRules.urgentNeed(stock,committed,demand,c)
 if stock+committed>demand*c.criticalTicks then return 0 end
 return math.max(0,demand*c.emergencyTargetTicks-stock-committed)
end
function MarketRetailRules.extraEmergency(stock,committed,demand,c,open,available,emergency,balance,reserved,price)
 if open<1 or open>c.maxOpenOrders or available>0 or emergency>0 or committed>0 then return 0 end
 return math.min(MarketRetailRules.urgentNeed(stock,committed,demand,c),math.floor(math.max(0,balance-reserved)/price))
end

-- Actual physical inventory relative to the merchant's target. No shadow supply.
local function round(n)return math.floor(n+.5) end
local function clamp(n,lo,hi)return math.max(lo,math.min(hi,n)) end
local function desired(base,ratio,normal,lo,hi)
 local multiplier
 if ratio<normal then multiplier=1+(hi-1)*(1-ratio/normal)
 else multiplier=1-(1-lo)*math.min(1,(ratio-normal)/(1.25-normal)) end
 return clamp(round(base*multiplier),math.max(1,round(base*lo)),round(base*hi))
end
local function move(old,wanted,base,step)
 local delta=math.max(1,round(base*step))
 return clamp(wanted,old-delta,old+delta)
end
function MarketRetailRules.prices(d,stock,target,previous,c,premium,demandFactor)
 local ratio=math.max(0,stock/math.max(1,target))
 -- Forecast coverage at the current demand intensity; preserve the actual
 -- physical stock ratio for diagnostics and the unchanged safety-stock policy.
 local coverage=ratio/math.max(.1,demandFactor or 1)
 local wholesale=move(previous.wholesale or d.wholesale,desired(d.wholesale,coverage,c.normalRatio,c.wholesaleFloor,c.wholesaleCeiling),d.wholesale,c.step)
 wholesale=clamp(wholesale,math.max(1,round(d.wholesale*c.wholesaleFloor)),round(d.wholesale*c.wholesaleCeiling))
 local cap=math.ceil(wholesale*premium)
 local retail
 if d.retail then
  local high=round(d.retail*c.retailCeiling)
  -- Keep the *new* import reserve affordable relative to the current retail
  -- price. If necessary, constrain the bid, not the customer's price jump.
  local floor=math.max(1,round(d.retail*c.retailFloor))
  retail=clamp(move(previous.retail or d.retail,desired(d.retail,coverage,c.normalRatio,c.retailFloor,c.retailCeiling),d.retail,c.step),floor,high)
  local maxBid=math.floor((retail-c.minMargin)/premium)
  wholesale=math.max(1,math.min(wholesale,maxBid))
  cap=math.ceil(wholesale*premium)
 end
 return {wholesale=wholesale,cap=cap,retail=retail,ratio=ratio}
end

-- Simulation clock: 96 15-minute ticks per day. Normal clock uses UTC,
-- accelerated sessions start at synthetic midnight; region offsets stagger peaks.
function MarketRetailRules.tickIndex(cycle)
 if type(cycle)~='string' then return 0 end
 local normal=cycle:match('^n:(%d+)$')
 if normal then return tonumber(normal) end
 local accelerated=cycle:match('^t:[a-f0-9]+:(%d+)$')
 return accelerated and math.max(0,tonumber(accelerated)-1) or 0
end
local function factorAt(t,pattern)
 local segment=math.floor(t/12)
 local fraction=(t%12)/12
 local a,b=pattern.knots[segment+1],pattern.knots[(segment+1)%8+1]
 return a+(b-a)*fraction
end
function MarketRetailRules.demandProfile(cycle,region,base,pattern)
 local t=(MarketRetailRules.tickIndex(cycle)+(pattern.offsets[region] or 0))%96
 local sum=0
 for i=0,t-1 do sum=sum+factorAt(i,pattern) end
 local factor=factorAt(t,pattern)
 -- Carry fractional demand deterministically within each day so small towns
 -- can have quiet ticks without permanently losing fractional purchases.
 local quantity=math.floor((sum+factor)*base+1e-8)-math.floor(sum*base+1e-8)
 return factor,math.max(0,quantity),t
end
