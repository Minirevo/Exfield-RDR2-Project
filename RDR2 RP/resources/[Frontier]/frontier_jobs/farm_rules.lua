FarmWorkRules={}
local R=FarmWorkRules
local defs={
 plant={label='Plant',mode='sequence',priority=55,steps=5,next='water',wait=8,bonus=5},
 water={label='Water',mode='pressure',priority=80,steps=3,next='fertilize',wait=8,bonus=6},
 fertilize={label='Fertilize',mode='rhythm',priority=50,steps=6,next='harvest',wait=120,bonus=6},
 harvest={label='Harvest',mode='rhythm',priority=85,steps=6,next='plant',wait=8,bonus=9,count=8},
 feed={label='Feed cattle',mode='pressure',priority=100,steps=3,wait=95,bonus=6},
 drink={label='Water livestock',mode='pressure',priority=105,steps=3,wait=110,bonus=6},
 eggs={label='Collect eggs',mode='sequence',priority=70,steps=5,wait=105,bonus=6,item='farm_egg',count=6},
 milk={label='Milk cattle',mode='rhythm',priority=72,steps=6,wait=120,bonus=7,item='farm_milk',count=5},
 manure={label='Collect manure',mode='sequence',priority=45,steps=5,wait=100,bonus=5,item='farm_manure',count=6},
 wool={label='Shear sheep',mode='sequence',priority=60,steps=5,wait=150,bonus=8,item='farm_wool',count=4},
 slaughter={label='Process livestock',mode='rhythm',priority=60,steps=6,wait=180,bonus=9,item='farm_meat',count=5}
}
function R.task(row)
 local d=defs[row.phase];if not d then return nil end
 local t={};for k,v in pairs(d)do t[k]=v end
 t.kind=row.phase;t.lane=row.lane;t.revision=tonumber(row.revision)
 if row.crop and row.crop~='' then
  t.label=t.label..' '..row.crop..' / Field '..(row.lane:match('%d+$') or row.lane)
  if t.kind=='harvest' then t.item='farm_'..row.crop end
 end
 return t
end
function R.choose(rows,stock,locked,last,now)
 local candidates={}
 for _,row in ipairs(rows)do
  local t=R.task(row)
  if t and tonumber(row.ready_at)<=now and not locked[row.lane] and (not t.item or (stock[t.item] or 0)+t.count<=240) then
   local priority=t.priority+math.min(20,math.floor((now-math.max(tonumber(row.ready_at),now-300))/15))
   if last then
    if t.kind==last.kind then priority=priority-60 elseif t.mode==last.mode then priority=priority-35 end
    if t.lane==last.lane then priority=priority-20 end
   end
   candidates[#candidates+1]={task=t,priority=priority}
  end
 end
 table.sort(candidates,function(a,b)if a.priority==b.priority then return a.task.lane<b.task.lane end;return a.priority>b.priority end)
 return candidates[1] and candidates[1].task
end
function R.challenge(task,level,random)
 random=random or math.random
 local d={mode=task.mode,keys={},tolerance=math.floor(450+math.max(0,math.min(99,level-1))*1.5)}
 for i=1,task.steps do
  if d.mode=='pressure' then d.keys[i]='SPACE'
  elseif d.mode=='rhythm' then d.keys[i]=i%2==1 and 'A' or 'D'
  else d.keys[i]=({'W','A','S','D'})[random(1,4)] end
 end
 d.target=d.mode=='pressure' and random(1000,1300) or 1000
 d.period=d.target+d.tolerance+500
 return d
end
function R.input(challenge,index,edge,key,elapsed,held)
 if key~=challenge.keys[index] or elapsed<0 or elapsed>20000 then return false end
 if challenge.mode=='pressure' then
  if edge=='down' and not held and elapsed>=60 then return 'hold' end
  if edge=='up' and held and elapsed-held>=challenge.target-challenge.tolerance and elapsed-held<=challenge.target+challenge.tolerance then return 'step' end
  return false
 end
 if edge~='down' or elapsed<60 then return false end
 if challenge.mode=='rhythm' and index>1 and math.abs(elapsed%challenge.period-challenge.target)>challenge.tolerance then return false end
 return 'step'
end
function R.bonus(task,quality,remaining,misses)
 local base=task.bonus+math.floor(math.max(0,quality-30)/25)
 local penalty=math.min(math.floor(base/2),math.floor((misses or 0)/2))
 return math.max(0,math.min(30,base-penalty,remaining))
end
