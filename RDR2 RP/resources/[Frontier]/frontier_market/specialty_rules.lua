-- Fictional game-economy values, expressed in cents. No real-world weapon statistics.
MarketSpecialtyRules={}
local R=MarketSpecialtyRules
local function num(v,default,lo,hi)
 v=tonumber(v)
 if not v or v~=v then return default end
 return math.max(lo,math.min(hi,v))
end
local tools={axe=true,pickaxe=true,shovel=true,pan=true,knife=true,rod=true,sickle=true}
local tiers={crude=180,iron=450,steel=850,hardened=1450}
local horses={morgan=3000,kentucky=3800,shire=6500}
function R.category(item,m)
 if type(item)~='string' or type(m)~='table' then return end
 if item:match('^weapon_') and m.crafted==true and type(m.quality)=='number' and not m.checkout and (tonumber(m.loaded) or 0)==0 then return 'weapon' end
 local kind,tier=item:match('^gather_([^_]+)_([^_]+)$')
 if tools[kind] and tiers[tier] and type(m.quality)=='number' and type(m.maxUses)=='number' then return 'tool' end
end
local profiles={
 weapon={
  citizen={quality=35,mult=1.0},rancher={quality=45,mult=1.15,stat='durability'},hunter={quality=55,mult=1.2,stat='handling'},
  sheriff={quality=65,mult=1.35,stat='service'},collector={quality=75,mult=1.5,cosmetic=true}
 },
 tool={worker={quality=30,mult=1.0},craftsman={quality=55,mult=1.2},industrial={quality=70,mult=1.35}},
 horse={rancher={quality=35,mult=1.0},traveller={quality=45,mult=1.1},breeder={quality=60,mult=1.3}}
}
local regional={
 valentine={weapon={'rancher','citizen','sheriff'},tool={'worker','craftsman'},horse={'rancher','breeder'}},
 saint_denis={weapon={'collector','sheriff','citizen'},tool={'industrial','craftsman'},horse={'traveller','breeder'}},
 blackwater={weapon={'sheriff','rancher'},tool={'craftsman','industrial'},horse={'traveller','breeder'}},
 rhodes={weapon={'rancher','citizen'},tool={'worker','craftsman'},horse={'rancher','breeder'}},
 annesburg={weapon={'citizen','rancher'},tool={'worker','industrial'},horse={'rancher','traveller'}},
 strawberry={weapon={'hunter','rancher'},tool={'craftsman','worker'},horse={'traveller','rancher'}},
 tumbleweed={weapon={'citizen','rancher'},tool={'worker','craftsman'},horse={'rancher','traveller'}}
}
regional.armadillo=regional.tumbleweed;regional.vanhorn=regional.blackwater;regional.emerald_ranch=regional.valentine
function R.quote(category,item,m,region)
 local list=regional[region] and regional[region][category]
 if not list or type(m)~='table' then return nil,'Unsupported category or region' end
 local q,base,condition
 if category=='horse' then
  local genes=m.genes or {};local sum,n=0,0
  for _,k in ipairs({'speed','stamina','health'}) do if type(genes[k])=='number' then sum=sum+num(genes[k],0,0,100);n=n+1 end end
  if n~=3 then return nil,'Missing horse genes' end
  q=sum/n;condition=num(m.health,0,0,100)/100
  if condition<.75 then return nil,'Horse needs care' end
  base=(horses[m.breed] or 5000)*(.65+q/100+num(m.training,0,0,100)/200)
 elseif category==R.category(item,m) then
  q=num(m.quality,0,0,100);condition=num(m.condition,0,0,100)/100
  if condition<.65 then return nil,'Condition too low' end
  if category=='weapon' then
   base=(item:find('revolver',1,true) or item:find('cattleman',1,true) or item:find('schofield',1,true) or item:find('doubleaction',1,true)) and 2200 or 4200
   base=base*(.55+q/100)
  else
   local _,tier=item:match('^gather_([^_]+)_([^_]+)$')
   base=tiers[tier]*(.65+q/100)
   condition=condition*math.max(0,math.min(1,num(m.uses,0,0,100000)/math.max(1,num(m.maxUses,1,1,100000))))
  end
 else return nil,'Not a crafted specialty item' end
 local best,chosen=0,nil
 for _,name in ipairs(list) do
  local p=profiles[category][name]
  if q>=p.quality then
   local bonus=1
   if p.stat then bonus=num((m.craftStats or {})[p.stat],100,70,150)/100 end
   if p.cosmetic then
    local decorated=false;for _,v in pairs(type(m.cosmetics)=='table' and m.cosmetics or {}) do if v=='Gold' or v=='Silver' or v=='Brass' then decorated=true end end
    if not decorated then bonus=.75 end
   end
   local v=math.floor(base*condition*p.mult*bonus)
   if v>best then best,chosen=v,name end
  end
 end
 if not chosen or best<1 then return nil,'No customer quality match' end
 return best,chosen
end
-- Count pending purchases as committed so a slow settlement cannot evade limits.
function R.available(category,used,identical,spend,amount,cfg)
 local cap=cfg[category]
 return cap and used<cap.units and identical<cap.identical and spend+amount<=cap.budget
end

-- Commissions validate the same server-owned item metadata used for valuation.
function R.commissionMatch(req,item,m)
 if type(req)~='table' or type(m)~='table' then return false,'Invalid commission or metadata' end
 local quality,condition
 if req.category=='horse' then
  local g=m.genes or {};if type(g.speed)~='number' or type(g.stamina)~='number' or type(g.health)~='number' then return false,'Missing horse genes' end
  quality=(g.speed+g.stamina+g.health)/3;condition=num(m.health,0,0,100)
 else
  if R.category(item,m)~=req.category then return false,'Wrong product category' end
  quality=num(m.quality,0,0,100);condition=num(m.condition,0,0,100)
  if req.category=='tool' then condition=math.min(condition,100*num(m.uses,0,0,100000)/math.max(1,num(m.maxUses,1,1,100000))) end
 end
 if quality<tonumber(req.min_quality) then return false,'Quality requirement not met' end
 if condition<tonumber(req.min_condition) then return false,'Condition requirement not met' end
 if req.category=='weapon' then
  local p=profiles.weapon[req.profile]
  if p and p.stat and num((m.craftStats or {})[p.stat],0,0,200)<95 then return false,'Customer requires '..p.stat..' rating of 95' end
  if p and p.cosmetic then
   local decorated=false;for _,v in pairs(type(m.cosmetics)=='table' and m.cosmetics or {}) do if v=='Gold' or v=='Silver' or v=='Brass' then decorated=true end end
   if not decorated then return false,'Collector requires a decorative finish' end
  end
 end
 return true
end
function R.reputation(delta)return math.max(0,math.min(100,50+(tonumber(delta) or 0))) end

-- Quality increases the NPC price ceiling for hospitality, not ordinary retail.
function R.counterCeiling(product,harbour,policy,layout)
 local factor=layout and layout.kind~='store' and num(layout.priceFactor,1,.85,1.30)or 1
 return math.ceil(math.max(product.base,harbour and harbour.bid*1.12*1.65 or 0)*policy.pricePremium*factor)
end

-- Cuisine profiles select real offers; they do not generate money or bypass stock.
R.restaurantProfiles={
 {id='worker',weight=36,price=.88,quantity=2},
 {id='local',weight=34,price=1,quantity=2},
 {id='traveler',weight=22,price=1.06,quantity=3},
 {id='wealthy',weight=7,price=1.20,quantity=3,quality=35,rep=12},
 {id='vip',weight=1,price=1.30,quantity=4,quality=65,rep=35}
}
function R.restaurantCustomer(item,quality,rep,roll)
 local basic=({bread=true,water=true,cooked_meat=true,apple=true,saloon_beer=true,prod_meal=true})[item]
 local food=item:match('^saloon_') or basic
 if not food then return nil end
 local premium=item:find('wine',1,true) or item:find('brandy',1,true) or item:find('steak',1,true) or item:find('roast',1,true) or item:find('whiskey',1,true)
 local eligible,total={},0
 for _,p in ipairs(R.restaurantProfiles)do
  if quality>=(p.quality or 0) and rep>=(p.rep or 0) then
   local weight=p.weight
   if premium then weight=({worker=10,["local"]=60,traveler=70,wealthy=100,vip=3})[p.id]
   elseif basic then weight=({worker=52,["local"]=32,traveler=24,wealthy=2,vip=0})[p.id] end
   if weight>0 then total=total+weight;eligible[#eligible+1]={profile=p,limit=total}end
  end
 end
 if total==0 then return nil end
 local selected=math.floor((roll or math.random())*total)+1
 for _,v in ipairs(eligible)do if selected<=v.limit then return v.profile end end
 return eligible[#eligible].profile
end
