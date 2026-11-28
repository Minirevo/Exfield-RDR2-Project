local C,R=GatherConfig,GatherRules
local E='frontier_gathering:'
local models={}
for _,s in ipairs(C.trees) do models[GetHashKey(s)&0xffffffff]='logging' end
for _,s in ipairs(C.rocks) do models[GetHashKey(s)&0xffffffff]='mining' end
for s in pairs(C.herbs) do models[GetHashKey(s)&0xffffffff]='herbalism' end
local wildlife={}
for s in pairs(C.animals) do wildlife[GetHashKey(s)&0xffffffff]=true end
local candidate,work,prop,waterMode,waiting=nil,nil,nil,'prospecting',0
local hidden={}
local equippedTool,heldProp,heldPed,heldKind=nil,nil,nil,nil
local syncEquipped -- defined below, also receives periodic authoritative state
local carryModels={axe='p_axe02x',pickaxe='p_pickaxe01x',shovel='p_shovel01x'}
local carryPed,lookupCursor,lookupAt,lookupOrigin=nil,1,0,nil
local lookupCache={}
local staticCursor,staticOrigin,staticAt,staticCache=1,nil,0,{}
local function notice(s)TriggerEvent('chat:addMessage',{args={'Gathering',s}})end
local function ui(d)SendNUIMessage(d)end
local function usable()
 local ped=PlayerPedId()
 return not IsNuiFocused() and not IsPauseMenuActive() and not IsPedDeadOrDying(ped,true) and not IsPedOnMount(ped) and not IsPedInAnyVehicle(ped,false) and not IsPedSwimming(ped)
end
local function restore(id)
 local e=hidden[id];if not e then return end
 if e.mod then Citizen.InvokeNative(0x9CF1836C03FB67A2,Citizen.PointerValueIntInitialized(e.mod),0) end
 if e.model and e.model~=0 then pcall(Citizen.InvokeNative,0x3F38A98576F6213A,e.x,e.y,e.z,1.2,e.model,true) end
 if e.stump and DoesEntityExist(e.stump) then DeleteEntity(e.stump) end
 hidden[id]=nil
end
local function hide(row)
 if hidden[row.id] then return end
 local e={x=row.x,y=row.y,z=row.z,model=tonumber(row.model),action=row.action}
 hidden[row.id]=e
 if row.action=='logging' or row.action=='herbalism' then
  pcall(Citizen.InvokeNative,0x069848B3FB3C4426,e.x,e.y,e.z,1.2,e.model,true)
  if row.action=='logging' then
   local ok,m=pcall(Citizen.InvokeNative,0xFA50F79257745E74,e.x,e.y,e.z,1.1,1,64,0,Citizen.ResultAsInteger())
   if ok and m and m~=0 then e.mod=m end
   CreateThread(function()
    for _,name in ipairs(C.stumpModels) do
     local h=GetHashKey(name)
     if IsModelValid(h) then
      RequestModel(h);local t=GetGameTimer()+1200
      while not HasModelLoaded(h) and GetGameTimer()<t do Wait(20) end
      if hidden[row.id]~=e then SetModelAsNoLongerNeeded(h);return end
      if HasModelLoaded(h) then
       local ok,z=GetGroundZFor_3dCoord(e.x,e.y,e.z+5,false)
       local ground=((ok==true or ok==1) and type(z)=='number' and math.abs(z-e.z)<6) and z or e.z
       local obj=CreateObject(h,e.x,e.y,ground,false,false,false,false,false)
       if obj and obj~=0 and DoesEntityExist(obj) then
        local good,lo=pcall(GetModelDimensions,h)
        if good and lo and type(lo.z)=='number' then SetEntityCoordsNoOffset(obj,e.x,e.y,ground-lo.z,false,false,false) end
        SetEntityCollision(obj,false,false);FreezeEntityPosition(obj,true);e.stump=obj
        SetModelAsNoLongerNeeded(h);return
       end
      end
      SetModelAsNoLongerNeeded(h)
     end
    end
   end)
  end
 end
end
RegisterNetEvent(E..'depleted',function(row)
 if source~=65535 then return end
 local p=GetEntityCoords(PlayerPedId());if #(p-vector3(row.x,row.y,row.z))<C.stream then hide(row) end
end)
RegisterNetEvent(E..'world',function(rows,active)
 if source~=65535 then return end
 if active~=nil then syncEquipped(active) end
 local seen={};for _,row in ipairs(rows) do seen[row.id]=true;hide(row) end
 for id in pairs(hidden) do if not seen[id] then restore(id) end end
end)
local function waterNearby(ped,p)
 if IsEntityInWater(ped) and not IsPedSwimming(ped) then return true end
 local ok,z=pcall(GetWaterMapZoneAtCoords,p.x,p.y,p.z)
 return ok and z and z~=0
end
local function permitted(a)
 local tool=C.actions[a].tool
 return not tool or (equippedTool and equippedTool.kind==tool)
end
local function depletedNode(a,h,v)
 local key=R.nodeKey(a,v.x,v.y,v.z,h)
 if hidden[key] then return true end
 if a=='logging' then return R.sameTree(hidden[R.key(a,v.x,v.y,v.z)],{model=h,x=v.x,y=v.y,z=v.z}) end
 return false
end
local function scan(mode,debugScan)
 local ped=PlayerPedId();local p=GetEntityCoords(ped)
 local best,distance=nil,math.huge
 local forward=GetEntityForwardVector(ped)
 local seen,nearby={},{}
 local function consider(entity,contact,confirmedHash)
  if not entity or entity==0 or entity==heldProp or entity==prop or seen[entity] then return end;seen[entity]=true
  local ok,h,v=pcall(function()return GetEntityModel(entity)&0xffffffff,GetEntityCoords(entity) end)
  if not ok or not h or not v then return end
  -- Only use a supplied hash when the model-specific native returned the exact ray entity.
  if h==0 and confirmedHash then h=confirmedHash end
  if h==0 then return end
  local a=models[h];local d=#(p-v)
  local reason
  if not a then reason='unlisted model'
  elseif mode and mode~=a then reason='other activity'
  elseif not debugScan and not permitted(a) then reason='wrong tool'
  elseif not R.inReach(a,p,v) then reason='out of reach (origin)'
  elseif a=='logging' and not contact and not R.treeOriginNearby(p,v) then reason='large origin offset; need trunk contact'
  elseif a=='logging' and R.protected(v.x,v.y) then reason='protected town'
  elseif depletedNode(a,h,v) then reason='depleted' end
  if debugScan and d<18 then nearby[#nearby+1]={hash=h,kind=a or 'unknown',distance=d,reason=reason or 'eligible',x=v.x,y=v.y,z=v.z} end
  if reason then return end
  local score=contact and a=='logging' and (contact-20) or (debugScan and d or R.focusScore(p,v,forward,a))
  if not score or score>=distance then return end
  best={action=a,model=h,x=v.x,y=v.y,z=v.z};distance=score
 end
 local logging=mode=='logging' or (not mode and equippedTool and equippedTool.kind=='axe') or debugScan
 local function query(center,radius)
  local itemset=CreateItemset(true)
  if not IsItemsetValid(itemset) then return end
  local ok,size=pcall(Citizen.InvokeNative,0x59B57C4B06531E1E,center,radius,itemset,3,Citizen.ResultAsInteger())
  if ok then for i=0,(size or 0)-1 do consider(GetIndexedItemInItemset(i,itemset)) end end
  DestroyItemset(itemset)
 end
 query(p,logging and C.treeScanRadius or C.rockReach+3)
 if logging then query(vector3(p.x+forward.x*2,p.y+forward.y*2,p.z+1),C.treeScanRadius) end
 -- Some static props are visible through the object pool but not the itemset.
 for _,obj in ipairs(GetGamePool('CObject')) do consider(obj) end
 -- Static vegetation is not consistently exposed by the itemset/object pool.
 -- Use a rolling native model lookup, bounded per scan, with short-lived results.
 if logging and type(GetClosestObjectOfType)=='function' then
  local now=GetGameTimer()
  if not lookupOrigin or #(p-lookupOrigin)>8 then lookupOrigin=p;lookupCache={};lookupCursor=1;lookupAt=0 end
  if debugScan or now>=lookupAt then
   lookupAt=now+500
   local count=debugScan and #C.trees or C.treeLookupBatch
   for i=1,count do
    local name=C.trees[lookupCursor];lookupCursor=lookupCursor%#C.trees+1
    local ok,obj=pcall(GetClosestObjectOfType,p.x,p.y,p.z,C.treeScanRadius,GetHashKey(name),false,false,false)
    if ok and obj and obj~=0 then lookupCache[obj]=now+6000 end
   end
  end
  for obj,untilAt in pairs(lookupCache) do if untilAt<now or not DoesEntityExist(obj) then lookupCache[obj]=nil else consider(obj) end end
 end
 -- Probe the trunk at several heights and headings; keep the canonical
 -- entity origin for persistent node IDs, not the varying collision point.
 if logging and type(StartShapeTestRay)=='function' and type(GetShapeTestResult)=='function' then
  local rays,staticHits={},{}
  for _,probe in ipairs({{1.1,0,273},{.55,0,273},{1.65,0,273},{1.1,-.28,273},{1.1,.28,273},{1.1,0,256},{1.1,0,16}}) do
   local angle=probe[2];local c,s=math.cos(angle),math.sin(angle)
   local dx,dy=forward.x*c-forward.y*s,forward.x*s+forward.y*c
   local from=vector3(p.x,p.y,p.z+probe[1])
   local to=vector3(from.x+dx*C.treeContactReach,from.y+dy*C.treeContactReach,from.z)
   local ok,ray=pcall(StartShapeTestRay,from.x,from.y,from.z,to.x,to.y,to.z,probe[3],ped,7)
   if ok and ray and ray~=0 then rays[#rays+1]={handle=ray,from=from,angle=angle,height=probe[1],flags=probe[3]} end
  end
  for frame=1,8 do
   if #rays==0 then break end
   Wait(0)
   for i=#rays,1,-1 do
    local ray=rays[i]
    local good,status,hit,point,_,obj=pcall(GetShapeTestResult,ray.handle)
    if not good or status==0 or status==2 then
     table.remove(rays,i)
     if good and status==2 and (hit==true or hit==1) then
      local model=0
      if obj and obj~=0 then
       local readable,h=pcall(GetEntityModel,obj)
       if readable and h then model=h&0xffffffff end
      end
      local dist=point and #(point-ray.from) or C.treeContactReach
      if debugScan then print(('[frontier_gathering] trunk ray flags=%d height=%.2f angle=%.2f hit=%.2fm entity=%s model=%s kind=%s point=%s'):format(ray.flags,ray.height,ray.angle,dist,tostring(obj),model,models[model] or 'unlisted/no entity',tostring(point))) end
      if model~=0 and models[model]=='logging' and dist<=C.treeContactReach+.05 then
       seen[obj]=nil;consider(obj,dist+math.abs(ray.angle))
      elseif model==0 and point and dist<=C.treeContactReach+.05 and ray.flags~=16 then
       staticHits[#staticHits+1]={entity=obj,point=point,score=dist+math.abs(ray.angle),flags=ray.flags}
      end
     end
    end
   end
  end
  if debugScan and #rays>0 then print(('[frontier_gathering] %d trunk rays still pending'):format(#rays)) end
  -- Some world collisions return a handle but no model. Search the static
  -- building pool by known tree hash, plus a contact-centred object lookup.
  -- Never turn unidentified collision geometry into a harvestable node.
  if #staticHits>0 and (distance>=0 or debugScan) then
   table.sort(staticHits,function(a,b)
    if (a.flags==256)~=(b.flags==256) then return a.flags==256 end
    return a.score<b.score
   end)
   local hit=staticHits[1];local q=hit.point;local now=GetGameTimer()
   if not staticOrigin or #(q-staticOrigin)>2 then staticOrigin=q;staticCursor=1;staticAt=0;staticCache={} end
   local function match(obj,h,method)
    if not obj or obj==0 or obj==heldProp or obj==prop then return false end
    local ok,m,v=pcall(function()return GetEntityModel(obj)&0xffffffff,GetEntityCoords(obj) end)
    if not ok or not v or not m or not R.inReach('logging',p,v) then return false end
    local exact=false
    for _,r in ipairs(staticHits) do if r.entity and r.entity~=0 and obj==r.entity then exact=true;break end end
    if m~=h and not (m==0 and exact) then return false end
    local dx,dy=v.x-q.x,v.y-q.y
    if not exact and (dx*dx+dy*dy>2.5^2 or math.abs(v.z-q.z)>C.treeHeight) then return false end
    if debugScan then print(('[frontier_gathering] static tree match via %s hash=%s entity=%s exact=%s origin=%s'):format(method,h,obj,tostring(exact),tostring(v))) end
    seen[obj]=nil;consider(obj,hit.score+(exact and 0 or .5),exact and h or nil)
    return true
   end
   for obj,e in pairs(staticCache) do
    if e.untilAt<now or not match(obj,e.hash,e.method) then staticCache[obj]=nil end
   end
   if debugScan or now>=staticAt then
    staticAt=now+500
    local count=debugScan and #C.trees or math.min(24,#C.trees)
    for i=1,count do
     local name=C.trees[staticCursor];staticCursor=staticCursor%#C.trees+1
     local h=GetHashKey(name)&0xffffffff
     local ok,obj=pcall(Citizen.InvokeNative,0x66B2B83B94B22458,h,Citizen.ResultAsInteger())
     if ok and match(obj,h,'building pool') then staticCache[obj]={hash=h,method='building pool',untilAt=now+6000} end
     if type(GetClosestObjectOfType)=='function' then
      local found,ent=pcall(GetClosestObjectOfType,q.x,q.y,p.z,4.0,h,false,true,true)
      if found and match(ent,h,'contact lookup') then staticCache[ent]={hash=h,method='contact lookup',untilAt=now+6000} end
     end
     if not debugScan and distance<0 then break end
    end
   end
   if debugScan and distance>=0 then print('[frontier_gathering] static collision unresolved: no verified tree model at contact') end
  end
 end
 -- A manual mining search additionally tries the known models directly.
 if mode=='mining' and not best and type(GetClosestObjectOfType)=='function' then
  for _,name in ipairs(C.rocks) do
   local ok,obj=pcall(GetClosestObjectOfType,p.x,p.y,p.z,C.rockReach+3,GetHashKey(name),false,false,false)
   if ok then consider(obj) end
  end
 end
 if debugScan then
  table.sort(nearby,function(x,y)return x.distance<y.distance end)
  print(('[frontier_gathering] client position %.2f %.2f %.2f; nearby objects=%d'):format(p.x,p.y,p.z,#nearby))
  for i=1,math.min(12,#nearby) do local n=nearby[i];print(('[frontier_gathering] model=%s kind=%s distance=%.1f | %s | %.2f %.2f %.2f'):format(n.hash,n.kind,n.distance,n.reason,n.x,n.y,n.z)) end
  print('[frontier_gathering] nearest compatible model (ignoring equipment): '..(best and best.action or 'none'))
 end
 if best then return best end
 local river=mode or (equippedTool and equippedTool.kind=='pan' and 'prospecting' or (waterMode=='sand' and 'sand' or 'clay'))
 if (river=='prospecting' or river=='clay' or river=='sand') and permitted(river) and R.region(p.x,p.y) and waterNearby(ped,p) and not hidden[R.key(river,p.x,p.y,p.z)] then
  return {action=river,model=0,x=p.x,y=p.y,z=p.z}
 end
end
local resetCarry
local function clear()
 if resetCarry then resetCarry() end
 if work then ClearPedTasksImmediately(PlayerPedId()) end
 if prop and DoesEntityExist(prop) then DetachEntity(prop,true,true);DeleteEntity(prop) end
 work,prop=nil,nil;waiting=0;ui({type='end'})
end
RegisterNetEvent(E..'notice',function(s)if source==65535 then waiting=0;notice(s) end end)
RegisterNetEvent(E..'end',function()if source==65535 then clear() end end)
resetCarry=function()
 if not carryPed then return end
 local ped=carryPed;carryPed=nil
 if DoesEntityExist(ped) then
  pcall(Citizen.InvokeNative,0x58F7DB5BD8FA2288,ped)
  pcall(ClearPedDesiredLocoForModel,ped)
  pcall(ClearPedDesiredLocoMotionType,ped)
 end
end
local function carryPose(ped,obj)
 if carryPed~=ped then resetCarry() end
 pcall(Citizen.InvokeNative,0x923583741DC87BCE,ped,'arthur_healthy')
 pcall(Citizen.InvokeNative,0x89F5E7ADECCCB49C,ped,'carry_pitchfork')
 pcall(Citizen.InvokeNative,0x2208438012482A1A,ped,true,true)
 pcall(ForceEntityAiAndAnimationUpdate,obj,true)
 pcall(Citizen.InvokeNative,0x3A50753042B6891B,ped,'PITCH_FORKS')
 carryPed=ped
end
local function removeHeld()
 resetCarry()
 if heldProp and DoesEntityExist(heldProp) then DetachEntity(heldProp,true,true);DeleteEntity(heldProp) end
 heldProp,heldPed,heldKind=nil,nil,nil
end
syncEquipped=function(state)
 local nextTool=type(state)=='table' and state or nil
 if (equippedTool and equippedTool.instance)==(nextTool and nextTool.instance) then return end
 equippedTool=nextTool
 candidate=nil;ui({type='hint'});removeHeld()
end
RegisterNetEvent('frontier_inventory:equipped',function(state)
 if source~=65535 then return end
 syncEquipped(state)
end)
CreateThread(function()
 while true do
  Wait(300)
  local ped=PlayerPedId();local kind=equippedTool and equippedTool.kind;local name=kind and carryModels[kind]
  if work then
   -- Work owns its own prop and carry posture until clear().
   if heldProp then removeHeld() end
  elseif not name or IsPedDeadOrDying(ped,true) or IsPedOnMount(ped) or IsPedSwimming(ped) or IsPedInAnyVehicle(ped,false) then removeHeld()
  elseif not heldProp or not DoesEntityExist(heldProp) or heldPed~=ped or heldKind~=kind then
   removeHeld();local h=GetHashKey(name);if IsModelValid(h) then
    RequestModel(h);local deadline=GetGameTimer()+1000
    while not HasModelLoaded(h) and GetGameTimer()<deadline do Wait(20) end
    if HasModelLoaded(h) and equippedTool and equippedTool.kind==kind and not work then
     local p=GetEntityCoords(ped);local obj=CreateObject(h,p.x,p.y,p.z,false,false,false,false,false)
     if obj and obj~=0 then SetEntityCollision(obj,false,false);AttachEntityToEntity(obj,ped,GetPedBoneIndex(ped,7966),0.0,0.0,0.0,0.0,0.0,0.0,false,false,false,false,2,true,false,false);heldProp,heldPed,heldKind=obj,ped,kind;carryPose(ped,obj) end
    end
    SetModelAsNoLongerNeeded(h)
   end
  end
 end
end)
local function startAnim(d)
 removeHeld()
 local ped=PlayerPedId();local a=C.actions[d.action] or {scenario='WORLD_HUMAN_HAMMER'}
 if d.point then
  local p=GetEntityCoords(ped);local dx,dy=d.point.x-p.x,d.point.y-p.y
  if dx*dx+dy*dy>.04 then SetEntityHeading(ped,GetHeadingFromVector_2d(dx,dy));Wait(100) end
  if work~=d then return end
 end
 if a.prop and (d.action=='logging' or d.action=='mining') then
  local h=GetHashKey(a.prop)
  if IsModelValid(h) then
   RequestModel(h);local deadline=GetGameTimer()+600
   while not HasModelLoaded(h) and GetGameTimer()<deadline do Wait(10) end
   if work~=d then SetModelAsNoLongerNeeded(h);return end
   if HasModelLoaded(h) then
    local p=GetEntityCoords(ped);prop=CreateObject(h,p.x,p.y,p.z,false,false,false,false,false)
    if prop and prop~=0 then AttachEntityToEntity(prop,ped,GetPedBoneIndex(ped,7966),0.0,0.0,0.0,0.0,0.0,0.0,false,false,false,false,2,true,false,false);carryPose(ped,prop) end
   end
   SetModelAsNoLongerNeeded(h)
  end
 end
 local dict=d.action=='logging' and 'amb_work@world_human_tree_chop_new@working@pre_swing@male_a@trans' or d.action=='mining' and 'amb_work@world_human_pickaxe_new@working@male_a@trans'
 if dict then
  RequestAnimDict(dict);local deadline=GetGameTimer()+700
  while not HasAnimDictLoaded(dict) and GetGameTimer()<deadline do Wait(10) end
  if work==d and HasAnimDictLoaded(dict) then d.swingDict=dict;return end
 end
 if work==d then pcall(TaskStartScenarioInPlace,ped,GetHashKey(a.scenario),d.ms,true,false,false,false) end
end
RegisterNetEvent(E..'work',function(d)
 if source~=65535 then return end
 if not usable() or work then waiting=0;notice('Cannot start work: close menus, dismount and stand on land or in shallow water');TriggerServerEvent(E..'cancel');return end
 waiting=0;work=d;d.started=GetGameTimer()+(d.lead or C.workLead);d.hits={}
 ui({type='work',label=d.label,ms=d.ms,roundMs=d.roundMs,sweepMs=d.sweepMs,targets=d.targets,stages=d.stages,width=d.width,qte=d.qte,elapsed=GetGameTimer()-d.started})
 CreateThread(function()startAnim(d)end)
 CreateThread(function()
  local lastSync=-1000
  while work==d do
   local elapsed=GetGameTimer()-d.started
   if elapsed-lastSync>=100 then lastSync=elapsed;ui({type='clock',elapsed=elapsed}) end
   if IsPedDeadOrDying(PlayerPedId(),true) or IsControlJustPressed(0,0x156F7119) then TriggerServerEvent(E..'cancel');clear();return end
   if d.point and not R.inReach(d.action,GetEntityCoords(PlayerPedId()),d.point) then TriggerServerEvent(E..'cancel');clear();notice('Moved away from the resource');return end
   DisableControlAction(0,0xD9D0E1C0,true)
   if d.qte and elapsed>=0 then
    local round=math.floor(elapsed/d.roundMs)+1;local relative=elapsed-(round-1)*d.roundMs
    if round<=#d.targets and relative<=d.sweepMs and not d.hits[round] and IsDisabledControlJustPressed(0,0xD9D0E1C0) then
     d.hits[round]=true;if d.swingDict then TaskPlayAnim(PlayerPedId(),d.swingDict,'pre_swing_trans_after_swing',4.0,2.0,1600,0,0,false,0,false,'',true) end;TriggerServerEvent(E..'strike',d.token,round,elapsed);ui({type='strike',round=round,position=relative/d.sweepMs})
    end
   end
   if elapsed>=d.ms+200 then TriggerServerEvent(E..'finish',d.token);clear();return end
   Wait(0)
  end
 end)
end)
RegisterNetEvent(E..'strikeResult',function(token,round,score)
 if source==65535 and work and work.token==token then ui({type='result',round=round,score=score}) end
end)
local function begin(mode,chosen)
 if work then return notice('Already working') end
 if not usable() then return notice('Cannot gather in this state: close menus, dismount and stand on land or in shallow water') end
 if GetGameTimer()<waiting then return notice('Waiting for gathering server response') end
 if mode and not permitted(mode) then return notice('Equip the required '..C.actions[mode].tool..' first') end
 local n=chosen or scan(mode)
 if n and (not permitted(n.action) or not R.inReach(n.action,GetEntityCoords(PlayerPedId()),n) or depletedNode(n.action,n.model,n)) then n=nil end
 if not n then return notice('No compatible '..(mode or 'natural')..' resource nearby. /gatherdebug for diagnostics.') end
 waiting=GetGameTimer()+10000;local request=waiting;TriggerServerEvent(E..'begin',n)
 SetTimeout(10000,function()if waiting==request and not work then waiting=0;notice('No gathering server response. Check frontier_gathering startup and server console.') end end)
end
RegisterCommand('gather',function(_,args)
 local mode=args[1];if mode and not C.actions[mode] then return notice('Use /gather or /gather mining, logging, herbalism, prospecting, clay, sand') end
 begin(mode)
end,false)
RegisterCommand('gatherdebug',function()
 scan(nil,true);local actual=scan()
 print(('[frontier_gathering] equipped=%s usable=%s waiting=%s actual interaction=%s'):format(equippedTool and equippedTool.kind or 'none',tostring(usable()),tostring(GetGameTimer()<waiting),actual and actual.action or 'none'))
 TriggerServerEvent(E..'debug');notice('Gathering diagnostics printed in F8 and server console.')
end,false)
-- Diagnostic only: no reward, database write, network event, or server-side node.
-- Use the actual map collision point, even if no script entity can identify it.
local treeProbeMod,treeProbeBusy=nil,false
local treeProbeHides={}
local function clearTreeProbe()
 for _,e in ipairs(treeProbeHides) do pcall(Citizen.InvokeNative,0x3F38A98576F6213A,e.x,e.y,e.z,e.radius,e.hash,true) end
 treeProbeHides={}
 if treeProbeMod then
  pcall(Citizen.InvokeNative,0x9CF1836C03FB67A2,Citizen.PointerValueIntInitialized(treeProbeMod),0)
  treeProbeMod=nil
 end
end
local function probeRay(ped,from,to,flags)
 local ok,ray=pcall(StartShapeTestRay,from.x,from.y,from.z,to.x,to.y,to.z,flags,ped,7)
 if not ok or not ray or ray==0 then return end
 for i=1,30 do
  Wait(0)
  local good,status,hit,point,normal,material,entity=pcall(function()
   return Citizen.InvokeNative(0x4301E10C,ray,Citizen.PointerValueInt(),Citizen.PointerValueVector(),Citizen.PointerValueVector(),Citizen.PointerValueInt(),Citizen.PointerValueInt(),Citizen.ReturnResultAnyway())
  end)
  if not good then return nil,'material native failed: '..tostring(status) end
  if status==0 then return end
  if status==2 then
   if hit==true or hit==1 then return {point=point,normal=normal,material=material,entity=entity} end
   return
  end
 end
end
RegisterCommand('gathertreeprobe',function(_,args)
 if not C.nativeDebug or treeProbeBusy or work or not usable() then return end
 if treeProbeMod or #treeProbeHides>0 then clearTreeProbe();return notice('Temporary vegetation test restored') end
 treeProbeBusy=true
 local ok,err=pcall(function()
  local ped=PlayerPedId();local p=GetEntityCoords(ped);local f=GetEntityForwardVector(ped)
  local contact
  for _,flags in ipairs({1,16,256,273}) do
   local from=vector3(p.x,p.y,p.z+1.1);local to=from+f*3.5
   local hit,why=probeRay(ped,from,to,flags)
   if hit and hit.point then
    local entity=hit.entity or 0;local model,rawModel,coords=0,0,'unavailable'
    if entity~=0 then
     local good,h=pcall(GetEntityModel,entity);if good and type(h)=='number' then model=h&0xffffffff end
     local raw,v=pcall(Citizen.InvokeNative,0xDA76A9F39210D365,entity,Citizen.ResultAsInteger())
     if raw and type(v)=='number' then rawModel=v&0xffffffff end
     local read,pos=pcall(GetEntityCoords,entity);if read then coords=tostring(pos) end
    end
    print(('[frontier_gathering] treeprobe flags=%d point=%s normal=%s material=%s entity=%s model=%s rawModel=%s origin=%s'):format(flags,tostring(hit.point),tostring(hit.normal),tostring(hit.material),tostring(entity),model,rawModel,coords))
    if flags==273 or (not contact and flags==1) then contact=hit.point end
   else print(('[frontier_gathering] treeprobe flags=%d no hit (%s)'):format(flags,tostring(why or 'none'))) end
  end
  if not contact then return notice('Tree probe found no nearby world collision. Face the trunk.') end
  if args[1]~='cull' and args[1]~='hide' then return notice('Tree probe printed in F8. Use /gathertreeprobe cull or /gathertreeprobe hide for temporary tests.') end
  local radius=math.max(.5,math.min(6.0,tonumber(args[2]) or 4.0))
  -- Centre at the actual trunk impact height; the old ground query could land
  -- below the placement origin on uneven terrain.
  local x,y,z=contact.x+f.x*.55,contact.y+f.y*.55,contact.z
  if R.protected(x,y) then return notice('Vegetation test not allowed in protected towns') end
  if args[1]=='hide' then
   local hashes={}
   for _,name in ipairs(C.trees) do
    if name:find('pine',1,true) or name:find('cedar',1,true) or name:find('fir',1,true) or name:find('spruce',1,true) then
     local h=GetHashKey(name)&0xffffffff
     if not hashes[h] then
      hashes[h]=true
      local good=pcall(Citizen.InvokeNative,0x069848B3FB3C4426,x,y,z,radius,h,true)
      if good then treeProbeHides[#treeProbeHides+1]={x=x,y=y,z=z,radius=radius,hash=h} end
     end
    end
   end
   local active=treeProbeHides
   print(('[frontier_gathering] treeprobe hide %d conifer model hashes center=%.3f %.3f %.3f radius=%.2f'):format(#active,x,y,z,radius))
   notice('Temporary local conifer model-hide test active for 15 seconds; no reward.')
   SetTimeout(15000,function()if treeProbeHides==active then clearTreeProbe();notice('Temporary vegetation test restored') end end)
   return
  end
  local handle=Citizen.InvokeNative(0xFA50F79257745E74,x,y,z,radius,1,64,0,Citizen.ResultAsInteger())
  if not handle or handle==0 then return notice('Tree-only vegetation cull returned no handle') end
  treeProbeMod=handle
  print(('[frontier_gathering] treeprobe cull handle=%s center=%.3f %.3f %.3f radius=%.2f'):format(handle,x,y,z,radius))
  notice('Local tree-only cull active for 15 seconds. Check whether the mature tree disappears; no wood awarded.')
  SetTimeout(15000,function()if treeProbeMod==handle then clearTreeProbe();notice('Temporary vegetation test restored') end end)
 end)
 treeProbeBusy=false
 if not ok then print('[frontier_gathering] treeprobe failed: '..tostring(err));clearTreeProbe() end
end,false)
RegisterCommand('gatherwater',function(_,args)
 local mode=args[1];if mode~='prospecting' and mode~='clay' and mode~='sand' then return notice('Use /gatherwater prospecting, clay or sand') end
 waterMode=mode;candidate=nil;notice('River activity: '..C.actions[mode].name)
end,false)
RegisterCommand('gatherrecover',function()TriggerServerEvent(E..'recover')end,false)
RegisterCommand('gathersurvey',function()local n=scan();if n then TriggerServerEvent(E..'survey',n) else notice('No compatible resource nearby') end end,false)
RegisterCommand('fish',function()
 if not C.nativeFishing or not usable() or work then return end
 if not equippedTool or equippedTool.kind~='rod' then return notice('Equip the Frontier fishing rod first') end
 local ped=PlayerPedId();local _,weapon=GetCurrentPedWeapon(ped,true,0,false)
 if weapon~=GetHashKey('WEAPON_FISHINGROD') or not waterNearby(ped,GetEntityCoords(ped)) then return notice('Equip your native fishing rod and stand at the water edge') end
 TriggerServerEvent(E..'fishStart')
end,false)
CreateThread(function()
 while true do
  Wait(600)
  if not work and usable() and equippedTool and GetGameTimer()>=waiting then candidate=scan();ui({type='hint',label=candidate and C.actions[candidate.action].name or nil,river=candidate and candidate.model==0}) else candidate=nil;ui({type='hint'}) end
 end
end)
CreateThread(function()
 while true do
  if candidate and not work and usable() and (IsControlJustPressed(0,C.interactControl) or IsDisabledControlJustPressed(0,C.interactControl)) then begin(nil,candidate) end
  Wait(candidate and 0 or 150)
 end
end)
CreateThread(function()while true do TriggerServerEvent(E..'world');Wait(5000) end end)
CreateThread(function()
 if not C.nativeHunting then return end
 while true do
  Wait(0)
  if not work then for i=0,GetNumberOfEvents(0)-1 do
   if GetEventAtIndex(0,i)==GetHashKey('EVENT_LOOT_COMPLETE') then
    local d=DataView.ArrayBuffer(24)
    if Citizen.InvokeNative(0x57EC5FA4D4D6AFCA,0,i,d:Buffer(),3) and d:GetInt32(0)==PlayerPedId() and d:GetInt32(16)==1 then
     local ped=d:GetInt32(8)
     if DoesEntityExist(ped) and wildlife[GetEntityModel(ped)&0xffffffff] then
      local model=GetEntityModel(ped)&0xffffffff
      local dead=IsEntityDead(ped) or IsPedDeadOrDying(ped,true)
      if NetworkGetEntityIsNetworked(ped) then
       TriggerServerEvent(E..'skin',NetworkGetNetworkIdFromEntity(ped),model,dead==true or dead==1)
      else
       notice('This animal is not networked; its reward cannot be verified.')
      end
     end
    end
   end
  end end
 end
end)
AddEventHandler('onResourceStop',function(name)
 if name~=GetCurrentResourceName() then return end
 clearTreeProbe();clear();removeHeld();for id in pairs(hidden) do restore(id) end
end)

RegisterCommand('smith',function(_,args)
 if usable() and not work then TriggerServerEvent(E..'smithBegin',args[1],args[2],false) end
end,false)
RegisterCommand('repair',function(_,args)
 if usable() and not work then TriggerServerEvent(E..'smithBegin',args[1],nil,true) end
end,false)
