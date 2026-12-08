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

-- Raw entity health is not the persistent 0-100 stable condition. RedM may
-- return zero before replication; never infer death from a single server read.
function R.healthSample(m,h,dead,now)
 if type(h)~='number' or h~=h or h<0 or h>10000 or type(dead)~='boolean' then return false end
 if m.sampleAt and now-m.sampleAt<800 then return false end
 if m.sampleAt and now-m.sampleAt>5000 then m.liveSamples=0;m.deadSamples=0 end
 m.sampleAt=now;m.lastHealth=h;m.lastDead=dead
 if not dead and h>0 then
  m.liveSamples=(m.liveSamples or 0)+1
  if m.liveSamples>=2 then m.live=true;m.baseline=math.max(m.baseline or 0,h) end
  m.deadSamples=0
 elseif dead and m.live and now-(m.acceptedAt or now)>=15000 and (h==0 or h<(m.baseline or 0)) then
  m.deadSamples=(m.deadSamples or 0)+1
 else m.liveSamples=0;m.deadSamples=0 end
 return true
end
function R.deathConfirmed(m,now,serverHealth)
 if not m.live or not m.lastDead or (m.deadSamples or 0)<3 or not m.sampleAt or now-m.sampleAt>5000 then return false end
 if m.serverBaseline and type(serverHealth)=='number' and serverHealth>=m.serverBaseline*.5 then return false end
 return true
end
function R.recentAlive(m,now)
 return m.live and m.sampleAt and now-m.sampleAt<=5000 and m.lastDead==false and (m.lastHealth or 0)>0
end
