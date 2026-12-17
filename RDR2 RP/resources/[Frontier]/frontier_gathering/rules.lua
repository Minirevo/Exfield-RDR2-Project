GatherRules={}
local R,C=GatherRules,GatherConfig
function R.renewable(action)return C.actions[action] and C.actions[action].renewable==true end
function R.staticTreeMaterial(m)
 return C.allowStaticTreeMaterial and not C.strictSurvey and type(m)=='number' and math.tointeger(m)~=nil and C.staticTreeMaterials[m&0xffffffff]==true
end
function R.trunkPair(a,b)
 if a.material~=b.material or a.entity~=b.entity or math.abs(a.height-b.height)<.4 then return false end
 local dx,dy=a.point.x-b.point.x,a.point.y-b.point.y
 return dx*dx+dy*dy<=.4^2
end
function R.clamp(x,lo,hi)return math.max(lo,math.min(hi,x)) end
-- Rock origins can be underground or inside a large outcrop.
function R.inReach(action,a,b)
 local dx,dy,dz=a.x-b.x,a.y-b.y,a.z-b.z
 if action=='mining' then return dx*dx+dy*dy<=C.rockReach^2 and math.abs(dz)<=C.rockHeight end
 if action=='logging' and b.material then return dx*dx+dy*dy<=C.treeContactReach^2 and math.abs(dz)<=2.5 end
 if action=='logging' then return dx*dx+dy*dy<=C.treeReach^2 and math.abs(dz)<=C.treeHeight end
 return dx*dx+dy*dy+dz*dz<=C.reach^2
end
function R.treeOriginNearby(a,b)
 local dx,dy,dz=a.x-b.x,a.y-b.y,a.z-b.z
 return dx*dx+dy*dy<=C.treeOriginReach^2 and math.abs(dz)<=C.treeOriginHeight
end
function R.quality(material,q,maker)
 local m=C.materials[material];if not m then return end
 q=math.floor(R.clamp(q,0,100));local durability,yield=1,1
 if q<20 then durability,yield=.65,.8 elseif q<40 then durability,yield=.85,.9 elseif q<60 then durability,yield=1,1 elseif q<80 then durability,yield=1.25,1.15 elseif q<95 then durability,yield=1.5,1.3 else durability,yield=1.8,1.5 end
 local uses=math.floor(m.uses*durability+.5)
 return {material=m.label,materialId=material,quality=q,maxUses=uses,uses=uses,condition=100,yield=m.yield*yield,manufacturer=maker}
end
function R.key(action,x,y,z)
 local size=(action=='clay' or action=='sand' or action=='prospecting') and 8 or C.cell
 local function cell(v)return math.floor(v/size+.5) end
 return table.concat({action,cell(x),cell(y),cell(z)},':')
end
function R.region(x,y)
 for _,r in ipairs(C.rivers) do if (x-r.x)^2+(y-r.y)^2<=r.r^2 then return r end end
end
function R.protected(x,y)
 for _,r in ipairs(C.protected) do if (x-r.x)^2+(y-r.y)^2<=r.r^2 then return true end end
 return false
end
function R.reward(action,node,score,skill,tool,roll)
 local c=C.actions[action];local scale=(.65+.7*score)*skill.yield*(tool and tool.yield or 1)
 local count=math.max(1,math.floor(c.base*scale+.5))
 if action=='logging' then return 'wood',count end
 if action=='mining' then
  local coal=node.x>2300 and node.y>500
  if roll<.025*skill.rare then return 'gather_gold_ore',1 end
  if roll<.12*skill.rare then return 'gather_copper_ore',count end
  if roll<(coal and .65 or .30) then return 'coal',count end
  if roll<.80 then return 'iron_ore',count end
  return 'gather_stone',count
 end
 if action=='prospecting' then
  local region=R.region(node.x,node.y);local bonus=R.clamp((region and region.gold or .4)*skill.rare*(tool and tool.yield or 1)*(.75+.5*score),.25,2)
  if roll<.03*bonus then return 'gather_gold_nugget',1 end
  if roll<.20*bonus then return 'gather_gold_flakes',1 end
  if roll<.55*bonus then return 'gather_gold_dust',1 end
  return nil,0
 end
 if action=='herbalism' then return R.herbReward(node,skill,roll),count end
 return 'gather_'..action,count
end

-- Stable definition JSON: Inventory compares registered definitions byte for byte.
function R.encodeQuality(material,q,maker)
 local m=R.quality(material,q,maker)
 return ('{"condition":100,"material":%s,"materialId":%s,"quality":%d,"maxUses":%d,"uses":%d,"yield":%.4f,"manufacturer":%s}'):format(json.encode(m.material),json.encode(m.materialId),m.quality,m.maxUses,m.uses,m.yield,json.encode(m.manufacturer))
end

function R.workTiming(action,window)
 local p=C.workProfiles[action]
 if not p then return C.herbMs,0,0,0,{} end
 local width=R.clamp(p.width*(tonumber(window) or 1),.08,.24)
 local round=p.sweep+C.stagePause
 return round*#p.labels,round,p.sweep,width,p.labels
end
function R.strikeScore(elapsed,round,roundMs,sweep,target,width)
 local relative=elapsed-(round-1)*roundMs
 if relative<0 or relative>sweep then return nil end
 local distance=math.abs(relative/sweep-target)
 if distance>width+1e-9 then return 0 end
 return .25+.75*math.max(0,1-distance/width)
end
function R.captureTime(received,claimed,ping)
 if type(claimed)~='number' or claimed%1~=0 or claimed<0 then return nil end
 local budget=math.max(100,math.min(350,(tonumber(ping) or 0)+100))
 if received-claimed < -25 or received-claimed>budget then return nil end
 return claimed
end
function R.workScore(w)
 if not w.targets or #w.targets==0 then return .65 end
 local total=0
 for i=1,#w.targets do total=total+(w.hits[i] or 0) end
 return total/#w.targets
end
function R.focusScore(p,v,forward,action)
 local dx,dy=v.x-p.x,v.y-p.y
 local d=math.sqrt(dx*dx+dy*dy)
 if action=='herbalism' and d>C.focusDistance then return nil end
 local dot=d>.05 and (dx*forward.x+dy*forward.y)/d or 1
 if action~='logging' and dot<.10 and d>1.4 then return nil end
 return d+(1-dot)*2
end

-- Separate adjacent trees that previously shared a three-metre depletion cell.
-- Keep R.key for legacy rows and every other resource.
function R.nodeKey(action,x,y,z,model)
 if action~='logging' then return R.key(action,x,y,z) end
 local function cell(v)return math.floor(v*2+.5) end
 return table.concat({'tree',model,cell(x),cell(y),cell(z)},':')
end
function R.sameTree(a,b)
 if not a or not b or tonumber(a.model)~=tonumber(b.model) then return false end
 return (a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2<=.75^2
end

function R.herbOptions(node)
 local preferred=node.item or 'gather_herbs'
 local x,y=tonumber(node.x) or 0,tonumber(node.y) or 0
 local regional=x<-2500 and y<-1200 and 'gather_cactus' or y>1200 and 'gather_roots' or x>1700 and y<0 and 'gather_aromatics' or 'gather_berries'
 -- Generic bushes use the regional plant pool instead of weighting herbs twice.
 if preferred=='gather_herbs' then preferred=regional end
 return {preferred,'gather_herbs',regional,'gather_roots'}
end
function R.herbReward(node,skill,roll)
 local items=R.herbOptions(node)
 local rare=math.min(.18,.06*math.max(1,tonumber(skill.rare) or 1))
 if roll<rare then return items[4] elseif roll<rare+.15 then return items[3] elseif roll<rare+.4 then return items[2] else return items[1]end
end
