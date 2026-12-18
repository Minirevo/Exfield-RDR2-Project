-- Session-only lane locks. SQL also checks the lane revision and shift.
FarmWork={}
local F,R=FarmWork,FarmWorkRules
local Q,V,U=MySQL.query.await,MySQL.scalar.await,MySQL.update.await
local core=exports.frontier_core
local E='frontier_jobs:'
local sessions,locks,busy,lastStart={}, {}, {}, {}
local function now()return os.time()end
local function tell(src,msg)TriggerClientEvent(E..'farmEnd',src,{message=tostring(msg)})end
local function current(src)return core:GetPlayerCharacterId(src)end
local function release(w)
 if w and w.task then local k=w.merchant..':'..w.task.lane;if locks[k]==w then locks[k]=nil end end
end
function F.busy(worker)
 for _,w in pairs(sessions)do if w.worker==worker then return true end end
 for _,w in pairs(busy)do if w.worker==worker then return true end end
 return false
end
function F.stop(src,msg,silent)
 local w=sessions[src] or busy[src];if not w then return end
 w.cancelled=true
 if busy[src] then return end
 release(w);sessions[src]=nil
 if not silent then tell(src,msg or ('Farm work stopped · '..w.completed..' tasks · +'..w.earned..' cents bonuses')) end
end
local function nextTask(src,w)
 local ok,a=EmploymentV2.farmAssignment(src)
 if not ok then return false,a end
 if w.cancelled or current(src)~=w.worker or a.shift~=w.shift then return false,'Duty changed' end
 if GetResourceState('frontier_needs')~='started' then return false,'Needs unavailable' end
 local rows=Q('SELECT lane,crop,phase,ready_at,revision FROM frontier_employment_farm_lanes WHERE merchant=?',{a.merchant})
 local counts=Q('SELECT item_id,quantity FROM frontier_stock_quantities WHERE container_id=?',{'mkt_'..a.merchant})
 if not rows or not counts then return false,'Farm stock unavailable' end
 if not V('SELECT 1 FROM frontier_inventory_containers WHERE id=?',{'mkt_'..a.merchant}) then return false,'Farm warehouse is not ready yet' end
 local stock,held={},{}
 for _,v in ipairs(counts)do stock[v.item_id]=tonumber(v.quantity) or 0 end
 for _,row in ipairs(rows)do if locks[a.merchant..':'..row.lane] then held[row.lane]=true end end
 local task=R.choose(rows,stock,held,w.last,now())
 if not task then return false,'No available chores right now. Try again shortly.' end
 -- Reserve before yielding for needs/UUID so a second employee picks another lane.
 local lock=a.merchant..':'..task.lane
 if locks[lock] then return false,'Another worker claimed that task; start again.' end
 w.task=task;w.merchant=a.merchant;locks[lock]=w
 local fit,why=exports.frontier_needs:CanWork(src,'farm_'..task.kind,1)
 if not fit then return false,why end
 local id=V('SELECT LOWER(UUID())')
 if not JobsRules.uuid(id) or w.cancelled or current(src)~=w.worker then return false,'Work unavailable' end
 w.previous=w.id;w.id=id;w.challenge=R.challenge(task,a.level);w.step=1;w.held=nil;w.misses=0
 w.started=GetGameTimer();w.stepAt=w.started;sessions[src]=w
 TriggerClientEvent(E..'farmTask',src,{id=id,task=task.label,location=a.name,mode=w.challenge.mode,keys=w.challenge.keys,target=w.challenge.target,tolerance=w.challenge.tolerance,period=w.challenge.period,step=1,completed=w.completed,earned=w.earned,lastBonus=w.lastBonus or 0})
 return true
end
local function finish(src,w)
 local ok,a=EmploymentV2.farmAssignment(src)
 if not ok or a.shift~=w.shift or w.cancelled or current(src)~=w.worker then return false,ok and 'Duty changed' or a end
 local bonus=a.kind=='permanent' and R.bonus(w.task,a.quality,a.remaining,w.misses) or 0
 local seconds=math.max(1,math.min(30,math.floor((GetGameTimer()-w.started)/1000)))
 local fit,why=exports.frontier_needs:SpendLabour(src,'farm_'..w.task.kind,w.id,1)
 if not fit then return false,why end
 if w.cancelled or current(src)~=w.worker then return false,'Work stopped' end
 local result=Q('CALL frontier_employment_farm_finish(?,?,?,?,?,?,?,?)',{w.id,w.shift,w.worker,w.merchant,w.task.lane,w.task.revision,bonus,seconds})
 local row=result and result[1] and result[1][1]
 if not row or row.code~='ok' then return false,'Task not settled: '..tostring(row and row.code or 'database_error') end
 local q=({plant='farm_plant',water='farm_water',harvest='farm_harvest'})[w.task.kind]
 if q and GetResourceState('frontier_character')=='started' then pcall(function()exports.frontier_character:QuestProgress(w.worker,q)end)end
 w.completed=w.completed+1;w.earned=w.earned+bonus;w.lastBonus=bonus;w.last=w.task
 release(w);w.task=nil
 if w.cancelled then return false,'Work stopped' end
 return nextTask(src,w)
end
local function run(src,w,fn)
 if busy[src] then return end
 busy[src]=w
 local ok,result,msg=pcall(fn)
 busy[src]=nil
 if not ok then print('[frontier_jobs/farm] '..tostring(result));msg='Farm work unavailable; check server console.' end
 if not ok or not result or w.cancelled then
  release(w);if sessions[src]==w then sessions[src]=nil end
  if current(src)==w.worker then tell(src,(msg or 'Work stopped')..' · '..w.completed..' tasks completed · +'..w.earned..' cents bonuses') end
 end
end
RegisterNetEvent(E..'farmStart',function()
 local src=source
 if sessions[src] or busy[src] then return end
 local t=GetGameTimer();if lastStart[src] and t-lastStart[src]<750 then tell(src,'Wait a moment before restarting.');return end
 lastStart[src]=t
 local worker=current(src);if not worker then return end
 local w={worker=worker,completed=0,earned=0}
 run(src,w,function()
  local ok,a=EmploymentV2.farmAssignment(src);if not ok then return false,a end
  w.shift=a.shift;w.merchant=a.merchant
  return nextTask(src,w)
 end)
end)
RegisterNetEvent(E..'farmInput',function(id,index,key,edge)
 local src=source;local w=sessions[src]
 if not w or w.cancelled or busy[src] or id~=w.id or index~=w.step or current(src)~=w.worker then return end
 if GetGameTimer()-w.stepAt>20000 then F.stop(src,'Farm work inactive');return end
 local elapsed=GetGameTimer()-w.stepAt
 local status=R.input(w.challenge,w.step,edge,key,elapsed,w.held)
 if not status then
  -- Keep the lane, task and previously completed steps. No reward or stamina charge for a miss.
  -- Bounded inactivity remains enforced; verified time per completed task stays capped at 30s.
  w.misses=w.misses+1;w.held=nil;w.stepAt=GetGameTimer()
  TriggerClientEvent(E..'farmStep',src,{id=id,step=w.step,holding=false,retry=true,misses=w.misses})
  return
 end
 if status=='hold' then
  w.held=elapsed
  TriggerClientEvent(E..'farmStep',src,{id=id,step=w.step,holding=true})
  return
 end
 w.step=w.step+1;w.held=nil;w.stepAt=GetGameTimer()
 if w.step<=#w.challenge.keys then
  TriggerClientEvent(E..'farmStep',src,{id=id,step=w.step,holding=false})
  return
 end
 run(src,w,function()return finish(src,w)end)
end)
RegisterNetEvent(E..'farmCancel',function(id)
 local src=source;local w=sessions[src] or busy[src]
 if w and (id==w.id or id==w.previous) then F.stop(src) end
end)
AddEventHandler('playerDropped',function()lastStart[source]=nil end)
function F.tick()
 for src,w in pairs(sessions)do
  if not busy[src] and (current(src)~=w.worker or GetGameTimer()-w.stepAt>20000) then F.stop(src,'Farm work timed out') end
 end
 for _,r in ipairs(FrontierState.scan('SELECT id,worker FROM frontier_employment_farm_receipts WHERE xp_applied=0 ORDER BY id LIMIT 20') or {})do
  if exports.frontier_skills:GrantXP(r.worker,'farming',20,r.id) then U('UPDATE frontier_employment_farm_receipts SET xp_applied=1 WHERE id=?',{r.id}) end
 end
end
