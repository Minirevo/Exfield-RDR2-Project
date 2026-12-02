HorseRules={}
local R=HorseRules
function R.id(id) return type(id)=='string' and #id<=32 and #id>0 and id:match('^[a-f0-9]+$')~=nil end
function R.distance(a,b) if not a or not b then return math.huge end;return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2) end
function R.ride(h) return h and h.health>=30 and h.age>=HorseConfig.adultAge and h.gear and h.gear.saddle and not h.listed end
function R.draft(h,model) return h and not h.rental and h.health>=60 and h.age>=HorseConfig.adultAge and model=='a_c_horse_shire_darkbay' and not h.listed end
function R.name(s) return type(s)=='string' and #s>=1 and #s<=48 and not s:find('[%c<>]') and utf8.len(s)~=nil end

function R.makeOffer(site,rand)
 rand=rand or math.random
 local c=HorseConfig;local region=assert(c.market.regions[site]);local keys={}
 for k in pairs(region.weights) do keys[#keys+1]=k end;table.sort(keys)
 local total=0;for _,k in ipairs(keys) do total=total+region.weights[k] end
 local pick=rand(1,total);local breed
 for _,k in ipairs(keys) do pick=pick-region.weights[k];if pick<=0 then breed=k;break end end
 local b,p=c.breeds[breed],c.market.profiles[breed];local genes={}
 for _,k in ipairs({'speed','stamina','health'}) do genes[k]=math.max(15,math.min(88,b.genes[k]+rand(-9,9))) end
 genes.handling=math.max(15,math.min(88,p.handling+rand(-9,9)));genes.strength=math.max(15,math.min(92,p.strength+rand(-9,9)))
 local tags={p.tags[1],p.tags[2]}
 if breed~='shire' then
  if genes.speed-genes.stamina>=10 then tags[1]='Scout' elseif genes.stamina-genes.speed>=10 then tags[1]='Traveller' end
  if tags[1]==tags[2] then tags[2]='All-rounder' end
 end
 local delta=genes.speed+genes.stamina+genes.health-b.genes.speed-b.genes.stamina-b.genes.health
 local price=math.floor(b.price*(1+delta/180+rand(-4,4)/100)+.5)
 return {breed=breed,breedName=b.name,name=c.market.names[rand(1,#c.market.names)],model=p.coats[rand(1,#p.coats)],sex=rand(1,2)==1 and 'female' or 'male',years=rand(4,9),age=c.adultAge,genes=genes,tags=tags,health=100,care=100,training=rand(0,12),price=price}
end
function R.rentalQuote(rate,deposit,hours)
 if type(rate)~='number' or rate<1 or type(deposit)~='number' or deposit<0 then return nil end
 for _,n in ipairs(HorseConfig.rentalHours) do if hours==n then return rate*hours+deposit end end
end
function R.rentalRefund(r,now,health)
 local unused=math.min(math.floor(r.fee/r.rate),math.floor(math.max(0,r.expires-now)/3600))
 local overdue=math.min(720,math.ceil(math.max(0,now-r.expires)/3600))
 local damage=math.floor(r.value*math.max(0,(r.initialHealth or 100)-health)/100+.5)
 local balance=r.deposit+unused*r.rate-overdue*r.rate-damage
 return math.max(0,balance),math.max(0,-balance)
end
