OutlawRules={}
local R=OutlawRules
function R.int(n,a,b)return type(n)=='number' and n==n and n%1==0 and n>=a and n<=b end
function R.text(s,min,max)return type(s)=='string' and #s>=min and #s<=max and utf8.len(s)~=nil and not s:find('[%c<>]')end
function R.clamp(n,a,b)return math.max(a,math.min(b,n))end
function R.share(own,total)return math.floor(100*own/math.max(100,total))end
function R.price(base,stock,demand,max)
 local factor=R.clamp(1+(demand-stock)/math.max(1,max)*.25,.75,1.35)
 return math.ceil(base*factor*1.25),math.max(1,math.floor(base*factor*.72))
end
function R.feud(a,b)if a>b then return b,a end;return a,b end
function R.feudLabel(n)return n>=90 and 'Leadership challenge' or n>=75 and 'Open conflict' or n>=50 and 'Feud' or n>=25 and 'Hostile' or 'Neutral'end
function R.standing(n)return n>=600 and 'Notorious' or n>=300 and 'Established' or n>=100 and 'Outlaw' or n>=25 and 'Known' or 'Unknown'end
function R.protection(share,fame,heat)return share>=60 and fame>=100 and heat<75 end
function R.policeAllowed(major,count,min)return not major or count>=min end
function R.raidStep(now,deadline,connected,nearby,capable,law)
 if not connected or not nearby or not capable or not law then return 'abort' end
 if now>deadline+90 then return 'abort' end
 return now>=deadline and 'complete' or 'wait'
end
function R.raidStatus(reserve,nextRaid,now)
 if nextRaid>now then return 'cooldown',nextRaid-now end
 if reserve<100 then return 'depleted',0 end
 return 'available',0
end
function R.npcRaidAmount(reserve,requested,floor)
 return math.max(0,math.min(requested,reserve-floor))
end
function R.challengePower(fame,points,captain)return math.min(100,fame/10)+points*.5+(captain or 50)end
function R.npc(name,surname,trait,rank,random)
 random=random or math.random
 return {name=name..' '..surname,trait=trait,rank=rank,combat=random(35,90),leadership=random(35,90),loyalty=random(30,95),ambition=random(30,95),grudge=0}
end

-- Generic fear progression for managed NPCs. Server timestamps, not client durations.
function R.fearStep(fear,aim,shot,settings)
 local delta=(aim and settings.aimGain or 0)+(shot and settings.shotGain or 0)
 if delta==0 then delta=-settings.decay end
 return R.clamp(fear+delta,0,100)
end
function R.fearStage(fear,threshold)
 if fear>=threshold then return 'complying' end
 if fear>=math.ceil(threshold*.55) then return 'frightened' end
 if fear>0 then return 'nervous' end
 return 'calm'
end
function R.canDemand(fear,threshold,age,expiry,armed)
 return armed==true and age>=0 and age<=expiry and fear>=threshold
end

function R.shopReward(cash,reserve,major,random)
 local lo=major and cash.majorMin or cash.minorMin
 local hi=major and cash.majorMax or cash.minorMax
 if reserve<lo then return nil end
 return (random or math.random)(lo,math.min(hi,reserve))
end
