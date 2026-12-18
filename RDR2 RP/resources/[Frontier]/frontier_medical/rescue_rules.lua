-- Fictional gameplay stabilization; never resets a life or revives native death.
FrontierMedicalRescueRules={}
local R,C,M=FrontierMedicalRescueRules,FrontierMedicalConfig,FrontierMedicalModel
function R.due(now,opened,available,claimed)
 if claimed then return false end
 return now-opened >= (available and C.rescue.unansweredMs or C.rescue.noMedicMs)
end
function R.distance(a,b)
 if not a or not b then return math.huge end
 return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2)
end
function R.stabilize(s,now)
 if not s or not s.down or s.dead or s.blood<=0 or s.oxygen<=0 or s.trauma>=C.max or s.deprivation>=C.max then return false end
 for _,w in pairs(s.wounds)do
  w.bleed=0;w.internal=0;w.tourniquet=nil;w.tourniquetTicks=nil
  if w.fracture then w.splinted=true end
  -- Retain injuries, foreign bodies, fractures and infection; stabilize severe
  -- organ injuries enough to avoid immediate collapse from the oxygen cap.
  if w.organ then w.organ=math.min(w.organ,35)end
 end
 s.blood=math.max(s.blood,650);s.pain=math.min(s.pain,500)
 s.trauma=math.min(s.trauma,400);s.oxygen=math.max(s.oxygen,900)
 s.deprivation=math.min(s.deprivation,500);s.shock=math.min(s.shock,250)
 s.lastDrowning=0
 M.updateDown(s,now)
 if not s.down and not s.dead then M.treat(s,'tonic','unknown',now)end
 return not s.down and not s.dead
end
function R.spawnDistance(d)
 return type(d)=='number' and d>=C.rescue.spawnMin-5 and d<=C.rescue.spawnMax+8
end
