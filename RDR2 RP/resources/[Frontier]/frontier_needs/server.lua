local C,M=FrontierNeedsConfig,FrontierNeedsModel
local core=exports.frontier_core
local ready=true
local states,consumptions,labour={},{},{}
local function fresh()return {hunger=1000,thirst=1000,energy=1000,stamina=1000,capacity=1000,locked=false,alcohol=0}end
local cooldown,requests,knownDead={}, {}, {}
local runtime={}
local visuals={}
local visualSeq=0
local activityNames={idle=true,walk=true,jog=true,sprint=true,swim=true,mounted=true,unknown=true}
local function cid(src) return core:GetPlayerCharacterId(src) end
local function legacyRunning()
 local state=GetResourceState('vorp_metabolism')
 return state=='started' or state=='starting'
end
local function read(id)
 if not states[id] then states[id]=fresh() end
 return states[id]
end
exports('GetNeeds',function(id)
 if GetInvokingResource()~='frontier_medical' or type(id)~='string' then return nil end
 local s=read(id);return {hunger=s.hunger,thirst=s.thirst,energy=s.energy,stamina=s.stamina}
end)
local function native(name,...)
 local fn=_G[name];if type(fn)~='function' then return nil end
 local ok,v=pcall(fn,...);if ok then return v end
end
local function truth(v) return v==true or v==1 end
local function dead(p,src)
 -- Known RedM issue: server-side entity health can report zero for alive peds.
 -- Keep the tested character-provider death state until Core owns lifecycle.
 local ok,v=pcall(function()
  local vorp=exports.vorp_core:GetCore()
  local user=vorp.getUser(src);if not user then return nil end
  local character=user.getUsedCharacter;if not character then return nil end
  return character.isdead
 end)
 if ok and v~=nil then return truth(v) or v=='1' or v=='true' end
 v=native('IsPedDeadOrDying',p,true)
 return v~=nil and truth(v) or false
end
local function currentPed(src)
 local p=GetPlayerPed(src)
 return p~=0 and DoesEntityExist(p) and p or nil
end
local function endVisual(src,v)
 if not v then return end
 if visuals[src]==v then visuals[src]=nil end
 for target in pairs(v.observers or {})do TriggerClientEvent('frontier_needs:observedConsumptionEnd',target,src,v.token)end
end
RegisterNetEvent('frontier_needs:consumptionVisual',function(action,token)
 local src=source;local v=visuals[src];local now=GetGameTimer()
 if not v or token~=v.token or cid(src)~=v.id or now>v.expires then return end
 if action=='end' then endVisual(src,v);return end
 if action~='begin' or v.started then return end
 local ped=currentPed(src);if not ped or dead(ped,src) then return end
 v.started=true;v.expires=now+5000
 local p=GetEntityCoords(ped);local bucket=GetPlayerRoutingBucket(src)
 for _,other in pairs(core:GetPlayers())do
  local target=other.source
  if target~=src and GetPlayerRoutingBucket(target)==bucket then
   local entity=currentPed(target)
   if entity then local q=GetEntityCoords(entity)
    if (p.x-q.x)^2+(p.y-q.y)^2+(p.z-q.z)^2<=45^2 then
     v.observers[target]=true
     TriggerClientEvent('frontier_needs:observedConsumption',target,src,v.item,v.token)
    end
   end
  end
 end
end)
local function session(src,id)
 local r=runtime[src]
 if not r or r.id~=id then r={id=id,phase=0,activity='unknown',sampleAt=0};runtime[src]=r end
 return r
end
local function values(row)
 return {hunger=tonumber(row.hunger),thirst=tonumber(row.thirst),energy=tonumber(row.energy),stamina=tonumber(row.stamina),alcohol=tonumber(row.alcohol) or 0}
end
RegisterNetEvent('frontier_needs:request',function(sequence,activity)
 local src=source
 if type(sequence)~='number' or sequence%1~=0 or sequence<1 or sequence>2147483646 or not ready or legacyRunning() then return end
 local now=GetGameTimer();if requests[src] and now-requests[src]<750 then return end;requests[src]=now
 local id=cid(src);if not id then return end
 local r=session(src,id)
 -- Only an activity hint; clients cannot submit needs values or restore amounts.
 r.activity=type(activity)=='string' and activityNames[activity] and activity or 'unknown'
 r.sampleAt=now
 if cid(src)==id then TriggerClientEvent('frontier_needs:state',src,sequence,read(id)) end
end)
local function consumptionState(id)
 local elapsed=cooldown[id] and math.max(0,GetGameTimer()-cooldown[id]) or C.consumeCooldownMs
 return {remaining=math.max(0,C.consumeCooldownMs-elapsed),duration=C.consumeCooldownMs}
end
exports('ConsumptionCooldown',function(src,id)
 if GetInvokingResource()~='frontier_inventory' or cid(src)~=id then return nil end
 return consumptionState(id)
end)
exports('QueueConsumption',function(src,id,item,key,actor,fp)
 if GetInvokingResource()~='frontier_inventory' or not ready or legacyRunning() or cid(src)~=id or actor~='player:'..id then return false,'forbidden' end
 local e=C.effects[item]
 if not e or type(key)~='string' or #key>80 or type(fp)~='string' or #fp>8192 then return false,'invalid_request' end
 local p=currentPed(src)
 if not p or dead(p,src) then return false,'restricted' end
 local old=consumptions[key]
 if old then return old.id==id and old.item==item and old.actor==actor and old.fp==fp,'request_conflict' end
 local now=GetGameTimer()
 if cooldown[id] and now-cooldown[id]<C.consumeCooldownMs then
  TriggerClientEvent('frontier_inventory:consumptionCooldown',src,consumptionState(id));return false,'busy'
 end
 consumptions[key]={id=id,item=item,actor=actor,fp=fp,at=now}
 cooldown[id]=now
 TriggerClientEvent('frontier_inventory:consumptionCooldown',src,consumptionState(id))
 return true
end)
-- The inventory resource emits this server-local event only after the actual
-- item debit commits. No database needs receipt or idle polling is required.
AddEventHandler('frontier:inventoryItemUsed',function(src,id,item,key)
 local o=consumptions[key]
 if not o or o.id~=id or o.item~=item or o.applied then return end
 o.applied=true
 local s=read(id);local e=C.effects[item]
 s.hunger=math.min(C.maximum,s.hunger+e.hunger)
 s.thirst=math.min(C.maximum,s.thirst+e.thirst)
 s.energy=math.min(C.maximum,s.energy+e.energy)
 s.alcohol=math.min(C.maximum,(s.alcohol or 0)+(e.alcohol or 0))
 if cid(src)==id then
  endVisual(src,visuals[src])
  visualSeq=visualSeq%2147483646+1
  visuals[src]={id=id,item=item,token=visualSeq,expires=GetGameTimer()+8000,observers={}}
  TriggerClientEvent('frontier_needs:consumed',src,item,visualSeq)
 end
 if e.kind=='food' then if GetResourceState('frontier_character')=='started' then pcall(function()exports.frontier_character:QuestProgress(id,'eat')end)end elseif e.kind=='drink' and (e.alcohol or 0)==0 then if GetResourceState('frontier_character')=='started' then pcall(function()exports.frontier_character:QuestProgress(id,'drink')end)end end
end)
AddEventHandler('frontier:inventoryUseReplay',function(src,id,key)
 local o=consumptions[key];if o and o.id==id and not o.applied then TriggerEvent('frontier:inventoryItemUsed',src,id,o.item,key) end
end)
-- Emergency nutrition is a game effect after the medic's actual item debit.
exports('EmergencyNutrition',function(src,id,item,key)
 if GetInvokingResource()~='frontier_medical' or cid(src)~=id or legacyRunning() or (item~='bread' and item~='water') or type(key)~='string' or not key:match('^medfood:') or #key>80 then return false end
 if consumptions[key] then return false end
 local p=currentPed(src);if not p or dead(p,src) then return false end
 consumptions[key]={id=id,item=item,applied=true,at=GetGameTimer()}
 local s=read(id);local e=C.effects[item]
 if not e then return false end
 s.hunger=math.min(C.maximum,s.hunger+math.min(250,e.hunger or 0))
 s.thirst=math.min(C.maximum,s.thirst+math.min(250,e.thirst or 0))
 return true
end)
-- Only trusted server resources decide labour type, cost and operation identity.
local function labourCost(owner,kind,units)
 local costs=C.labour[owner];if not costs or type(kind)~='string' then return nil end
 if type(units)~='number' or units%1~=0 or units<1 or units>10 then return nil end
 local cost=costs[kind] or costs.default
 if cost then return math.min(C.maximum,cost*units) end
end
local function workState(src,owner,kind,units)
 local cost=labourCost(owner,kind,units)
 if not cost then return nil,'Invalid work type' end
 if not ready or legacyRunning() then return nil,'Needs unavailable' end
 local id=cid(src);local p=currentPed(src)
 if not id or not p or dead(p,src) then return nil,'Character unavailable' end
 if GetResourceState('frontier_medical')=='started' then
  local ok,why=exports.frontier_medical:CanWork(src)
  if not ok then return nil,why or 'Too injured to work' end
 end
 return id,cost
end
exports('CanWork',function(src,kind,units)
 local id,cost=workState(src,GetInvokingResource(),kind,units or 1)
 if not id then return false,cost end
 local row=read(id)
 if not row then return false,'Needs loading; retry shortly' end
 if tonumber(row.stamina)<cost then return false,('Too exhausted: need %d%% stamina'):format(math.ceil(cost/10)) end
 return true
end)
exports('SpendLabour',function(src,kind,key,units)
 local owner=GetInvokingResource()
 if not owner or type(key)~='string' or #key>64 or not key:match('^[%w_:%-]+$') then return false,'Invalid work key' end
 local id,cost=workState(src,owner,kind,units or 1)
 if not id then return false,cost end
 key=owner..':'..key
 local existing=labour[key]
 if existing then return existing.id==id and existing.cost==cost,'Work receipt conflict' end
 local s=read(id)
 if s.stamina<cost then return false,'Too exhausted' end
 s.stamina=s.stamina-cost
 labour[key]={id=id,cost=cost}
 return true
end)
local function activityFor(ped,r)
 local recent=GetGameTimer()-r.sampleAt<3500 and r.sampleAt>0
 local activity=recent and r.activity or 'unknown'
 if activity=='idle' then return 'idle' end
 -- Prefer reliable client movement classification for RDR3-only natives.
 -- Corroborate clearly fast on-foot movement when server speed exists.
 if activity=='mounted' or truth(native('IsPedOnMount',ped)) or truth(native('IsPedInAnyVehicle',ped,false)) then return 'mounted' end
 if activity=='swim' or truth(native('IsPedSwimming',ped)) then return 'swim' end
 local speed=tonumber(native('GetEntitySpeed',ped))
 if speed and speed>=C.sprintSpeed then return 'sprint' end
 if speed and speed>=C.jogSpeed and (activity=='idle' or activity=='walk' or activity=='unknown') then return 'jog' end
 if activity=='unknown' and speed and speed>=C.walkSpeed then return 'walk' end
 return activity
end
local function tick(p)
 local src,id=p.source,p.frontierCharacterId
 if cid(src)~=id then return end
 local ped=currentPed(src);if not ped then return end
 local r=session(src,id)
 if dead(ped,src) then knownDead[id]=true;return end
 if knownDead[id] then
  states[id]=fresh();knownDead[id]=nil;r.value=nil;r.phase=0;r.locked=false;r.damageAt=nil
  return
 end
 local row=read(id)
 local old=values(row)
 for _,v in pairs(old) do if type(v)~='number' then return end end
 if old.stamina==nil or old.hunger==nil or old.thirst==nil or old.energy==nil then return end
 local phase=(r.phase+1)%C.basalEvery
 local activity=activityFor(ped,r)
 local locked=r.locked
 if old.stamina==0 then locked=true elseif locked==nil then locked=old.stamina<C.resumeSprint end
 local next=M.step(old,activity,phase==0,locked)
 if cid(src)~=id or runtime[src]~=r then return end
 states[id]=next
 if cid(src)~=id or runtime[src]~=r or currentPed(src)~=ped then return end
 r.value=next;r.phase=phase;r.locked=next.locked;r.lastActivity=activity
 local pct=M.damage(next.hunger,next.thirst)
 local now=GetGameTimer()
 if pct==0 then r.damageAt=nil
 elseif not r.damageAt then r.damageAt=now
 elseif now-r.damageAt>=C.damageIntervalMs then
  r.damageAt=now
  if not dead(ped,src) then
   if GetResourceState('frontier_medical')=='started' then
    -- Medical owns physiological consequences; never damage its native buffer.
    local ok,applied=pcall(function() return exports.frontier_medical:ApplyDeprivation(src,id,pct) end)
    if not ok or not applied then print('[frontier_needs] Medical deprivation not applied; retry at next interval') end
   else TriggerClientEvent('frontier_needs:consequence',src,pct) end
  end
 end
end
local function clear(src)
 requests[src]=nil;runtime[src]=nil;endVisual(src,visuals[src])
end
AddEventHandler('playerDropped',function() clear(tonumber(source) or source) end)
AddEventHandler('frontier:playerUnloaded',function(p) clear(p.source) end)
RegisterCommand('frontierneedsstatus',function(src)
 if src==0 then print('[frontier_needs] Run /frontierneedsstatus in-game.');return end
 local id=cid(src);local r=runtime[src]
 local v=r and r.id==id and r.value
 local msg=v and ('Activity=%s | Stamina=%d/%d | Energy=%d | Food=%d | Water=%d | Sprint locked=%s'):format(r.lastActivity or 'unknown',v.stamina,v.capacity,v.energy,v.hunger,v.thirst,tostring(v.locked))
  or ('No state yet | ready=%s | legacy=%s | character=%s'):format(tostring(ready),tostring(legacyRunning()),tostring(id~=nil))
 TriggerClientEvent('frontier_needs:diagnostic',src,msg)
end,false)
CreateThread(function()
 local nextCleanup=0
 while true do
  Wait(C.tickMs)
  local now=GetGameTimer();for src,v in pairs(visuals)do if now>v.expires then endVisual(src,v)end end;if now>=nextCleanup then nextCleanup=now+60000;for k,o in pairs(consumptions)do if now-o.at>600000 then consumptions[k]=nil end end end
  if legacyRunning() then
   -- Do not let clients continue using stale state while legacy needs is active.
   runtime={}
  else
   for _,p in pairs(core:GetPlayers()) do
    local ok,err=pcall(tick,p)
    if not ok then print('[frontier_needs] Tick failed: '..tostring(err)) end
   end
  end
 end
end)
