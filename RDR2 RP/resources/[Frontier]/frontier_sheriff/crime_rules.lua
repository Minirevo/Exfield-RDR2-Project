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

-- Normalize signed and unsigned 32-bit hashes across RedM client/server.
function R.hash(v)
 if type(v)~='number' or v~=v or v%1~=0 or v < -2147483648 or v>4294967295 then return 0 end
 return v & 0xffffffff
end
function R.ambientPopulation(n)
 return type(n)=='number' and n%1==0 and n>=1 and n<=5
end
-- Unknown server population/model may occur on valid synced peds.
-- RedM may report an ambient ped as mission (6) after networking.
-- Accept that transition only with matching allowlisted model and owner evidence.
-- Other mission/permanent/replay entities remain excluded.
function R.civilian(serverModel,serverPopulation,nativeHuman,clientModel,clientPopulation,ownerConfirmed,models)
 local m,c=R.hash(serverModel),R.hash(clientModel)
 if nativeHuman==false then return false,'not human' end
 if serverPopulation==6 then
  if ownerConfirmed and m~=0 and m==c and models[m] and R.ambientPopulation(clientPopulation) then return true,m end
  return false,'mission population without matching ambient owner evidence'
 end
 if serverPopulation~=nil and serverPopulation~=0 and not R.ambientPopulation(serverPopulation) then return false,'non-ambient population' end
 if m~=0 then
  if not models[m] and not (nativeHuman==true and R.ambientPopulation(serverPopulation)) then return false,'model not in civilian catalogue' end
  if c~=0 and c~=m then return false,'model mismatch' end
  if R.ambientPopulation(serverPopulation) or models[m] then return true,m end
 end
 if m==0 and ownerConfirmed and models[c] and (R.ambientPopulation(serverPopulation) or R.ambientPopulation(clientPopulation)) then
  return true,c
 end
 return false,'model or population not synchronized'
end

function R.xyz(p)
 if type(p)~='table' then return nil end
 for _,k in ipairs({'x','y','z'})do local n=p[k];if type(n)~='number' or n~=n or math.abs(n)>10000 then return nil end end
 return {x=p.x,y=p.y,z=p.z}
end
function R.localEligible(reason,model,pop,models)
 return C.localFallback and reason=='missing' and models[R.hash(model)]==true and R.ambientPopulation(pop)
end
function R.localKey(model,p)
 return ('local:%s:%d:%d:%d'):format(R.hash(model),math.floor(p.x/3),math.floor(p.y/3),math.floor(p.z/3))
end

function R.clientPopulation(n,model,claim,models)
 if n==nil or n==0 or R.ambientPopulation(n) then return true end
 return n==6 and type(claim)=='table' and R.ambientPopulation(claim.population) and R.hash(model)~=0 and R.hash(model)==R.hash(claim.model) and models[R.hash(model)]==true
end

-- Looking at a player is ordinary ambient AI behavior, not proof of a crime.
-- One candidate gets one notice roll per successful attempt; proximity is not certainty.
function R.witnessChance(distance,clean)
 if type(distance)~='number' or distance~=distance or distance<0 or distance>C.witnessRange then return 0 end
 if distance<=C.witnessCloseRange then return clean and C.cleanWitnessClose or C.witnessClose end
 return clean and C.cleanWitnessFar or C.witnessFar
end
function R.precise(elapsed,round,target,width)
 if not R.hit(elapsed,round,target,width)then return false end
 return math.abs(elapsed-(round-1)*C.roundMs-target)<=width*C.cleanTimingFraction+C.latencyMs
end
function R.victimChance(success,clean,localOnly)
 if not success then return 100 end
 if clean then return C.cleanVictimNoticeChance end
 return localOnly and C.localNoticeChance or C.victimNoticeChance
end
function R.hitCount(hits)
 local n=0;for i=1,C.rounds do if hits[i]then n=n+1 end end;return n
end

function R.violenceOffence(dead,law)
 if dead then return law and 'officer_attack' or 'murder' end
 return 'assault'
end
function R.violenceProgress(previous,dead)
 if previous=='dead' or (previous=='hurt' and not dead) then return nil end
 return dead and 'dead' or 'hurt'
end
function R.assetMoved(start,current)
 if not start or not current then return false end
 local dx,dy,dz=current.x-start.x,current.y-start.y,current.z-start.z
 return dx*dx+dy*dy+dz*dz>=C.assetDistance*C.assetDistance
end

function R.npcResponse(stars)
 stars=tonumber(stars) or 0
 if stars>=5 then return 3,'lethal' elseif stars>=4 then return 2,'lethal' elseif stars>=2 then return 1,'capture' end
 return 0,nil
end
function R.patrolPoints(old,offence,witnessed)
 local points=R.points(old,offence)
 if not points then return nil end
 if witnessed and offence~='weapon_display' then return math.max(C.thresholds[2],points) end
 return points
end
function R.npcSpawnDistance(n)return type(n)=='number' and n>=12 and n<=55 end

-- Time is eligible online gameplay, not elapsed wall time.
R.decaySeconds={1800,900,1200,1500,1800}
function R.decayEligible(stars,origin,region,populated,pursued,capable)
 return capable and not pursued and (stars<=2 or stars==3 and origin~=region or stars>=4 and not populated)
end
function R.surrenderSeconds(stars)
 return ({60,90,150,240,360})[stars]
end

function R.reportableInjury(dead,intent,verified,hp,maxhp,loss)
 if dead then return true end
 local deficit=type(hp)=='number' and type(maxhp)=='number' and maxhp>0 and maxhp-hp or 0
 if intent~=true and verified~=true then return false end
 -- Known zero health loss is not a new injury. When no prior sample is
 -- available, require attack attribution and a meaningful current deficit.
 if type(loss)=='number' then return loss==loss and loss>=5 end
 return deficit>=5
end
