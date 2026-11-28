MarketRules={}
local R=MarketRules
local function clamp(n,a,b)return math.max(a,math.min(b,n)) end
local function round(n)return math.floor(n*100+.5)/100 end
local function positive(n)return math.max(0,tonumber(n) or 0) end
function R.epoch(now,c)return math.floor(now/c.tickSeconds) end
function R.project(c,previous,observed,epoch)
 local out={epoch=epoch,mode='observation',regions={},products={},merchants={}}
 for id,p in pairs(c.products) do out.products[id]={name=p.name,base=p.base} end
 for id,m in pairs(c.merchants) do out.merchants[id]=m end
 for id,r in pairs(c.regions) do
  local region={name=r.name,population=r.population,focus=r.focus,items={}}
  local availability,count=0,0
  for item,p in pairs(c.products) do
   local pr=previous and previous.regions and previous.regions[id]
   local prior=pr and pr.items and pr.items[item]
   local signal=observed[id] and observed[id][item] or {}
   local demand=p.demand*r.population/100*c.tickSeconds/900
   local target=math.max(1,demand*c.targetTicks)
   local production=demand*(r.supply[item] or p.supply)
   local starting=prior and positive(prior.shadowStock) or target*c.initialStock
   local consumed=math.min(demand,starting+production)
   local stock=clamp(starting+production-consumed,0,target*2)
   local offers,requests=positive(signal.offers),positive(signal.requests)
   local coverage=stock/target
   local pressure=clamp((requests-offers)/target,-1,1)*.2
   local desired=clamp(1+(1-coverage)*.65+pressure,c.priceFloor,c.priceCeiling)
   local last=prior and tonumber(prior.reference) or p.base
   local nextPrice=clamp(last+(p.base*desired-last)*c.priceSmoothing,last*(1-c.priceStep),last*(1+c.priceStep))
   nextPrice=clamp(nextPrice,p.base*c.priceFloor,p.base*c.priceCeiling)
   region.items[item]={shadowStock=round(stock),target=round(target),demand=round(demand),production=round(production),unmet=round(demand-consumed),
    offers=offers,requests=requests,reference=nextPrice,price=math.max(1,math.floor(nextPrice+.5)),availability=round(clamp(coverage,0,1)*100),shortage=round(math.max(0,target-stock))}
   availability=availability+clamp(coverage,0,1)*100;count=count+1
  end
  region.availability=round(availability/math.max(1,count));out.regions[id]=region
 end
 return out
end
