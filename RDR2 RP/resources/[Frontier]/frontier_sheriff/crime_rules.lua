SheriffCrimeRules={}
local R,C=SheriffCrimeRules,SheriffCrimeConfig
function R.level(points)
 local n=0;for i,v in ipairs(C.thresholds)do if points>=v then n=i end end
 return n,C.bounties[n] or 0
end
function R.points(old,offence)
 local d=C.offences[offence];if not d then return nil end
 return math.min(C.thresholds[5],math.max(0,tonumber(old) or 0)+d.points)
end
function R.visible(stars,origin,department)return tonumber(stars)>=4 or origin==department end
function R.hit(elapsed,round,target,width)
 return type(elapsed)=='number' and elapsed>=0 and math.abs(elapsed-(round-1)*C.roundMs-target)<=width+C.latencyMs
end
function R.facing(heading,from,to)
 local dx,dy=to.x-from.x,to.y-from.y;local d=math.sqrt(dx*dx+dy*dy)
 if d<1.5 then return true end
 local h=math.rad(heading);return (-math.sin(h)*dx+math.cos(h)*dy)/d>=.35
end
function R.loot(roll)for _,v in ipairs(C.loot)do roll=roll-v.weight;if roll<=0 then return v.item end end end
