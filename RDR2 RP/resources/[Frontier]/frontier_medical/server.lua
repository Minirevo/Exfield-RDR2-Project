local C,M,Q=FrontierMedicalConfig,FrontierMedicalModel,FrontierMedicalQTE
local core,inv=exports.frontier_core,exports.frontier_inventory
local E='frontier_medical:'
local ready=false
local physiology,treatments,treated,xpPending,chargePending={},{},{},{},{}
local bootLife=os.time()
local cache,views,working,reports,lastOpen,lastAction={},{},{},{},{},{}
local reportCounter=0
local D=FrontierMedicalDispatch
local board=D.new()
local H=FrontierHospital
local N=FrontierMedicalRescue
local dispatchPublish,dispatchClear,dispatchTick
local testMedics,operations,patientLocks,testAt={},{},{},{}
local downSince={}
local finishOperation,beginOperation,sendStage
local function ace(src,permission)
 if src<=0 then return false end
 local value=IsPlayerAceAllowed(src,permission)
 return value==true or value==1
end
local function admin(src) return ace(src,C.adminAce) end
local function testing(src)
 local grant=testMedics[src]
 local id=core:GetPlayerCharacterId(src)
 return grant~=nil and id~=nil and grant.id==id and (grant.console==true or admin(src))
end
local function medic(src)
 local id=core:GetPlayerCharacterId(src)
 return id~=nil and (ace(src,C.medicAce) or testing(src) or (type(GetResourceKvpInt)=='function' and GetResourceKvpInt('medic:member:'..id)==1))
end
local function selfTest(src,v) return src==v.target and testing(src) end
local function db(method,sql,args)
 local ok,v=pcall(MySQL[method].await,sql,args)
 if not ok then print('[frontier_medical] Database error: '..method);return nil end
 return v
end
local function cid(src) return core:GetPlayerCharacterId(src) end
local function adminGod(src,id)
 if GetResourceState('frontier_admin')~='started' then return false end
 local ok,v=pcall(function()return exports.frontier_admin:IsTestImmortal(src,id) end)
 return ok and v==true
end
local function legacy()
 local x=GetResourceState('vorp_medic')
 return (x=='started' or x=='starting') and GetResourceMetadata('vorp_medic','frontier_retired',0)~='medical-v1'
end
local function death(src)
 local ok,v=pcall(function()
  local u=exports.vorp_core:GetCore().getUser(src)
  local c=u and u.getUsedCharacter
  if c then return c.isdead end
 end)
 if not ok or v==nil then return nil end
 return v==true or v==1 or v=='1' or v=='true'
end
local function copy(s)return json.decode(json.encode(s)) end
local function read(id)
 local r=physiology[id]
 if not r and id:sub(1,4)=='npc:' then return nil end
 if not r then r={state=M.new(bootLife),revision=0};physiology[id]=r end
 return copy(r.state),r.revision
end
local function write(id,s,rev)
 local r=physiology[id]
 if not r or r.revision~=rev then return false end
 r.state=copy(s);r.revision=rev+1;return true
end
local function notify(src,msg) TriggerClientEvent(E..'notice',src,tostring(msg)) end
local function reportSession(src,id,life)
 local q=reports[src]
 if not q or q.id~=id or q.life~=life then
  reportCounter=reportCounter+1
  q={id=id,life=life,token=('%d:%d:%d:%d'):format(src,os.time(),GetGameTimer(),reportCounter)}
  reports[src]=q
 end
 return q
end
local function publish(src,id,s,rev)
 if cid(src)~=id then return end
 local previous=cache[src]
 if previous and previous.id==id and previous.revision>rev then return end
 local q=reportSession(src,id,s.life)
 local r=M.restrictions(s)
 r.life=s.life;r.token=q.token;r.seq=s.reportToken==q.token and (s.reportSeq or 0) or 0
 r.dead=s.dead==true;r.fatal=r.dead and not s.nativeSeen
 if r.down and not r.dead then local d=downSince[src];if not d or d.id~=id or d.life~=s.life then downSince[src]={id=id,life=s.life,at=os.time()} end else downSince[src]=nil end
 r.symptoms=M.symptoms(s,os.time())
 cache[src]={id=id,state=s,revision=rev,publishedAt=GetGameTimer()}
 if s.dead and (not previous or previous.id~=id or previous.state.life~=s.life or not previous.state.dead) and type(TriggerEvent)=='function' then TriggerEvent('frontier:confirmedDeath',src,id,s.life)end
 TriggerClientEvent(E..'state',src,r)
 if dispatchPublish then
  local ok,err=pcall(dispatchPublish,src,id,s)
  if not ok then print('[frontier_medical] Dispatch publication failed: '..tostring(err)) end
 end
end
local function nearby(a,b)
 if not cid(a) or not cid(b) or GetPlayerRoutingBucket(a)~=GetPlayerRoutingBucket(b) then return false end
 local p,q=GetPlayerPed(a),GetPlayerPed(b)
 if p==0 or q==0 or not DoesEntityExist(p) or not DoesEntityExist(q) then return false end
 local x,y=GetEntityCoords(p),GetEntityCoords(q)
 return x and y and (x.x-y.x)^2+(x.y-y.y)^2+(x.z-y.z)^2<=C.reach^2
end
local function capable(src)
 if GetResourceState('frontier_sheriff')=='started' then
  local ok,held=pcall(function()return exports.frontier_sheriff:IsRestrained(src)end)
  if ok and held==true then return false,'In law enforcement custody' end
 end
 if not ready or legacy() or death(src) then return false,'Medical unavailable or character dead' end
 local v=cache[src]
 if not v or v.id~=cid(src) then return false,'Medical state loading' end
 local r=M.restrictions(v.state)
 if r.down then return false,'Unconscious' end
 return true,r
end
exports('CanWork',function(src)
 local ok,r=capable(src);if not ok then return false,r end
 if r.arms or r.legs then return false,'Stabilise your fracture before physical work' end
 return true
end)
exports('CanAct',function(src)
 local ok,r=capable(src);return ok,ok and nil or r
end)
exports('LawPatientAlive',function(src)
 if GetInvokingResource()~='frontier_sheriff' then return false end
 local v=cache[src];return ready and not legacy() and v~=nil and v.id==cid(src) and not v.state.dead and not death(src)
end)
-- One bounded, sequenced batch per 500ms; only the victim's own character.
-- Apply the batch and its receipt in the same revision CAS, including retries.
RegisterNetEvent(E..'damageBatch',function(token,seq,hits,drowning)
 local src=source;local q=reports[src]
 if not ready or legacy() or death(src) or not q or q.token~=token or q.id~=cid(src) or q.busy then return end
 if type(seq)~='number' or seq%1~=0 or seq<1 or seq>2147483646 or not M.validReport(hits,drowning) then return end
 local now=GetGameTimer()
 if q.lastAt and now-q.lastAt<C.reportMinMs then return end
 q.lastAt=now;q.busy=true
 local ok,err=pcall(function()
  for i=1,5 do
   local s,rev=read(q.id)
   if not s or reports[src]~=q or cid(src)~=q.id or s.life~=q.life then return end
   local last=s.reportToken==q.token and (s.reportSeq or 0) or 0
   if seq<=last then TriggerClientEvent(E..'damageAck',src,token,seq);return end
   if seq~=last+1 or s.dead or death(src) then return end
   local timestamp=os.time()
   local protected=adminGod(src,q.id)
   if not protected then
    for _,hit in ipairs(hits) do if not s.dead then M.applyRaw(s,hit.region,hit.kind,hit.raw,timestamp,hit.count) end end
    if drowning and not s.dead then M.drown(s,timestamp) end
   end
   s.reportToken=q.token;s.reportSeq=seq
   if write(q.id,s,rev) then
    if reports[src]==q and cid(src)==q.id then
     publish(src,q.id,s,rev+1);TriggerClientEvent(E..'damageAck',src,token,seq)
     if not protected and not s.dead and not s.down then
      local message=M.hitDescription(hits,drowning)
      if message then TriggerClientEvent(E..'injuryFeedback',src,q.token,message) end
     end
    end
    return
   end
  end
 end)
 q.busy=false
 if not ok then print('[frontier_medical] Damage batch failed: '..tostring(err)) end
end)
-- Trusted Needs server calls this on its existing starvation/dehydration cadence.
exports('ApplyDeprivation',function(src,id,pct)
 if GetInvokingResource()~='frontier_needs' or not ready or legacy() or cid(src)~=id or death(src) then return false end
 if type(pct)~='number' or pct%1~=0 or pct<1 or pct>5 then return false end
 if adminGod(src,id) then return true end
 for i=1,5 do
  local s,rev=read(id);if not s or cid(src)~=id or s.dead then return false end
  if not M.deprive(s,pct,os.time()) then return false end
  if write(id,s,rev) then publish(src,id,s,rev+1);return true end
 end
 return false
end)
local function queue(id,s,item,region,key,actor,fp)
 if not M.eligible(s,item,region,os.time()) then return false,'No eligible injury' end
 local old=treatments[key]
 if old then return old.patient==id and old.life==s.life and old.item==item and old.region==region and old.actor==actor and old.fp==fp,'Treatment receipt conflict' end
 treatments[key]={patient=id,life=s.life,item=item,region=region,actor=actor,fp=fp,at=os.time()}
 return true
end
exports('QueueConsumption',function(src,id,item,key,actor,fp)
 if GetInvokingResource()~='frontier_inventory' or not C.items[item] or cid(src)~=id or actor~='player:'..id then return false,'forbidden' end
 if type(key)~='string' or #key>80 or type(fp)~='string' or #fp>8192 then return false,'invalid_request' end
 if not capable(src) or working[src] then return false,'restricted' end
 local s=read(id);if not s then return false,'not_ready' end
 local region=M.choose(s,item,os.time())
 if not region then return false,'no_injury' end
 local ok=queue(id,s,item,region,key,actor,fp)
 return ok==true,ok and nil or 'use_failed'
end)
local function recordCharge(key)
 chargePending[key]=true
 local n=db('update','UPDATE frontier_medical_charges SET eligible=TRUE WHERE request_key=?',{key})
 if n~=nil then chargePending[key]=nil end
end
local function applyTreatment(key)
 local t=treatments[key]
 if not t or t.applied then return false end
 t.applied=true
 local s,rev=read(t.patient)
 if not s or s.life~=t.life or not M.treat(s,t.item,t.region,os.time()) or not write(t.patient,s,rev) then return false end
 treated[t.patient]=(treated[t.patient] or 0)+1
 for _,p in pairs(core:GetPlayers())do if p.frontierCharacterId==t.patient then publish(p.source,t.patient,s,rev+1);notify(p.source,C.items[t.item]..' applied') end end
 if t.actor=='resource:frontier_medical' then recordCharge(key) end
 return true
end
AddEventHandler('frontier:inventoryItemUsed',function(src,id,item,key)
 local t=treatments[key]
 if t and t.patient==id and t.item==item and t.actor=='player:'..id then applyTreatment(key) end
end)
AddEventHandler('frontier:inventoryUseReplay',function(src,id,key)
 local t=treatments[key];if t and t.patient==id and t.actor=='player:'..id and not t.applied then applyTreatment(key) end
end)
local function validRegion(region)
 for _,r in ipairs(C.regions) do if r==region then return true end end
 return false
end
local function validView(src,v)
 if not v or views[src]~=v or v.expires<=GetGameTimer() or cid(src)~=v.actor or not capable(src) then return false end
 if v.npc then
  if board.duty[src]~=v.actor or not medic(src) or GetResourceState('frontier_events')~='started' then return false end
  local ok,allowed=pcall(function()return exports.frontier_events:EventPatientAccess(src,v.event,v.index,v.net)end)
  return ok and allowed==true
 end
 return cid(v.target)==v.patient and nearby(src,v.target)
end
local nutritionAt={}
local function snapshot(src,v)
 if not validView(src,v) then return end
 v.snapshotSeq=(v.snapshotSeq or 0)+1
 local seq=v.snapshotSeq
 local s=read(v.patient);if not s or v.snapshotSeq~=seq or not validView(src,v) then return end
 if v.life and v.life~=s.life then
  if operations[src] then finishOperation(src,operations[src],'failed') end
  views[src]=nil;working[src]=nil;TriggerClientEvent(E..'closeView',src,v.ticket);return
 end
 v.life=s.life
 local now=os.time()
 local visible,wounds,actions,findings,procedures={},{},{},{},{}
 local licensed=medic(src)
 local billing=licensed and H.canBill(src,v) or false
 if billing and (not v.debtAt or GetGameTimer()-v.debtAt>=15000) then
  v.debt=H.debt(v.patient);v.debtAt=GetGameTimer()
  if v.snapshotSeq~=seq or not validView(src,v) then return end
  billing=H.canBill(src,v);licensed=medic(src)
 end
 for _,r in ipairs(C.regions) do
  visible[r]=M.visible(s,r)
  local examined=v.examined[r]==true
  if examined then wounds[r]=M.exam(s,r,now) end
  actions[r]={}
  for item in pairs(C.items) do actions[r][item]=licensed and M.eligible(s,item,r,now) or M.observedTreatment(s,item,r,now,examined,src==v.target) end
  if licensed then
   if v.profExam[r] then findings[r]=M.professionalFindings(s,r) end;procedures[r]={}
   for id in pairs(C.procedures) do procedures[r][id]=(src~=v.target or selfTest(src,v)) and M.procedureEligible(s,r,id,now) end
  end
 end
 local status=s.dead and 'Dead' or s.down and 'Unconscious' or 'Conscious'
 local vitals
 if licensed and (v.vitals or v.temperature) then
  local all=M.vitals(s,now);vitals={}
  if v.vitals then vitals.pulse=all.pulse;vitals.respiration=all.respiration;vitals.circulation=all.circulation end
  if v.temperature then vitals.temperature=all.temperature end
 end
 TriggerClientEvent(E..'view',src,{ticket=v.ticket,target=v.target,npc=v.npc==true,patientName=v.npc and 'Incident patient' or nil,self=src==v.target,status=status,visible=visible,wounds=wounds,actions=actions,pulse=v.pulse and M.pulse(s,now) or 'Not checked',breathing=v.breathing and M.breathing(s) or 'Not checked',busy=working[src]~=nil,medic=licensed==true,billing=billing==true,debt=billing and v.debt or nil,findings=licensed and findings or nil,procedures=licensed and procedures or nil,vitals=vitals,selfTest=selfTest(src,v)==true})
end
RegisterNetEvent(E..'open',function(target)
 local src=source
 if type(target)~='number' or target%1~=0 or target<1 then return end
 local now=GetGameTimer();if lastOpen[src] and now-lastOpen[src]<1000 then return end;lastOpen[src]=now
 if not capable(src) or not nearby(src,target) or working[src] or H.isOpen(src) then return notify(src,'Patient unavailable or too far away') end
 local actor,patient=cid(src),cid(target)
 local ticket=(FrontierState and FrontierState.uuid() or db('scalar','SELECT UUID()'));if not ticket or cid(src)~=actor or cid(target)~=patient then return end
 local v={ticket=ticket,actor=actor,patient=patient,target=target,expires=now+C.viewMs,examined={},profExam={},pulse=false}
 views[src]=v;snapshot(src,v)
end)
RegisterNetEvent(E..'close',function(ticket)
 local src=source;local v=views[src]
 if v and v.ticket==ticket then
  if operations[src] then finishOperation(src,operations[src],'failed') end
  views[src]=nil;working[src]=nil
 end
end)
RegisterNetEvent(E..'action',function(ticket,action,region,item)
 local src=source;local v=views[src]
 if not v or v.ticket~=ticket or not validView(src,v) or working[src] then return end
 local now=GetGameTimer();if lastAction[src] and now-lastAction[src]<600 then return end;lastAction[src]=now
 if action=='examine' then
  if type(region)~='string' or not validRegion(region) then return end
  v.examined[region]=true;return snapshot(src,v)
 elseif action=='pulse' then v.pulse=true;return snapshot(src,v)
 elseif action=='breathing' then v.breathing=true;return snapshot(src,v)
 elseif action=='professional' then
  if not medic(src) or not validRegion(region) then return end
  v.profExam[region]=true;v.examined[region]=true;return snapshot(src,v)
 elseif action=='vitals' or action=='temperature' then
  if not medic(src) then return end
  local item=action=='vitals' and 'stethoscope' or 'thermometer'
  local ok,has=inv:HasItem(src,item,1)
  if not ok or not has then return notify(src,'Missing '..C.equipment[item]) end
  if not validView(src,v) or not medic(src) then return end
  v[action]=true;return snapshot(src,v)
 elseif action=='billing' or action=='issueBill' or action=='waiveCharges' then
  return H.chart(src,v,action)
 elseif action=='emergencyFood' or action=='emergencyWater' then
  if not medic(src) or board.duty[src]~=cid(src) or v.npc or src==v.target then return notify(src,'On-duty medic and another player required.') end
  local patient=read(v.patient);if not patient or patient.dead or patient.down then return notify(src,'Patient must be conscious for oral nutrition.') end
  if nutritionAt[v.patient] and os.time()-nutritionAt[v.patient]<30 then return notify(src,'Wait before giving more emergency nutrition.') end
  local food=action=='emergencyFood' and 'bread' or 'water'
  local key=FrontierState and FrontierState.uuid() or db('scalar','SELECT UUID()')
  if not key or not validView(src,v) or working[src] then return end
  key='medfood:'..key:gsub('-','');working[src]={view=v,key=key};nutritionAt[v.patient]=os.time()
  local ok,why=inv:RemoveItem(src,food,1,nil,key)
  if ok and cid(v.target)==v.patient and GetResourceState('frontier_needs')=='started' then
   local applied=exports.frontier_needs:EmergencyNutrition(v.target,v.patient,food,key)
   notify(src,applied and 'Emergency ration administered.' or 'Ration spent; patient nutrition unavailable.')
  else notify(src,ok and 'Ration spent; patient unavailable.' or tostring(why or 'Missing ration.')) end
  working[src]=nil;return snapshot(src,v)
 elseif action=='procedure' then return beginOperation(src,v,region,item)
 elseif action~='treat' or type(region)~='string' or not validRegion(region) or not C.items[item] then return end
 local s=read(v.patient)
 if not s or s.life~=v.life or not (medic(src) and M.eligible(s,item,region,os.time()) or M.observedTreatment(s,item,region,os.time(),v.examined[region],src==v.target)) then return notify(src,'No eligible observed injury for that treatment') end
 local ok,has=inv:HasItem(src,item,1);if not ok or not has then return notify(src,'Missing '..C.items[item]) end
 local key=(FrontierState and FrontierState.uuid() or db('scalar','SELECT UUID()'));if not key or not validView(src,v) or working[src] then return end
 key='med:'..key:gsub('-','')
 local w={view=v,key=key};working[src]=w;snapshot(src,v)
 SetTimeout(C.treatmentMs,function()
  if working[src]~=w then return end
  if not validView(src,v) then working[src]=nil;return notify(src,'Treatment interrupted') end
  local current=read(v.patient)
  if not current or current.life~=v.life or not (medic(src) and M.eligible(current,item,region,os.time()) or M.observedTreatment(current,item,region,os.time(),v.examined[region],src==v.target)) or not validView(src,v) then working[src]=nil;snapshot(src,v);return end
  -- Matches the inventory RemoveItem resource receipt exactly.
  local fp=json.encode({'change',false,v.actor,false,item,1,false})
  local queued=queue(v.patient,current,item,region,key,'resource:frontier_medical',fp)
  if queued and validView(src,v) then
   H.capture(src,v,key,item,region,current.life)
   if not validView(src,v) or working[src]~=w then return end
   local paid,why=inv:RemoveItem(src,item,1,nil,key)
   if not paid then notify(src,'Treatment not completed: '..tostring(why)) else applyTreatment(key);notify(src,'Treatment submitted') end
  else notify(src,'Treatment interrupted') end
  if working[src]==w then working[src]=nil end
  snapshot(src,v)
  SetTimeout(1500,function() if validView(src,v) then snapshot(src,v) end end)
 end)
end)
-- Durable operations are paid before the challenge begins. The outbox uses the
-- exact inventory receipt and a patient-life CAS; an unpaid attempt has no effect.
local function releaseOperation(src,o)
 if operations[src]==o then operations[src]=nil end
 if patientLocks[o.patient]==o then patientLocks[o.patient]=nil end
 if working[src]==o then working[src]=nil end
end
local function operationValid(src,o)
 return operations[src]==o and working[src]==o and medic(src) and validView(src,o.view)
  and (src~=o.view.target or selfTest(src,o.view)) and os.time()<o.expires
end
finishOperation=function(src,o,outcome)
 if operations[src]~=o or o.finishing then return end
 o.finishing=true
 if not o.key then releaseOperation(src,o);return end
 if Q.isSuccessful(outcome) and not operationValid(src,o) then outcome='failed' end
 local changed=false
 if o.paid then
  local s,rev=read(o.patient)
  changed=s and s.life==o.life and M.applyProcedure(s,o.region,o.id,outcome,os.time()) and write(o.patient,s,rev)
  if changed then
   if Q.isSuccessful(outcome) then
    treated[o.patient]=(treated[o.patient] or 0)+1
    if not o.testing then xpPending[o.key]={doctor=o.doctor,xp=Q.xp(o.def.xp,outcome)};recordCharge(o.key) end
   end
   for _,p in pairs(core:GetPlayers())do if p.frontierCharacterId==o.patient then publish(p.source,o.patient,s,rev+1);notify(p.source,Q.isSuccessful(outcome) and 'Professional treatment applied.' or 'Treatment complication.') end end
  end
 end
 releaseOperation(src,o)
 if cid(src)==o.doctor then
  TriggerClientEvent(E..'operationEnd',src,o.key)
  notify(src,changed and (Q.isSuccessful(outcome) and 'Procedure completed.' or 'Procedure complication.') or 'Procedure failed or interrupted.')
  if validView(src,o.view) then snapshot(src,o.view) end
 end
end
sendStage=function(src,o)
 if not operationValid(src,o) then return finishOperation(src,o,'failed') end
 o.stage=o.stage+1
 -- Vary the sweep slightly each stage. Keep both orange edges within the track.
 o.duration=math.max(1250,o.def.duration+math.random(-100,100)-(o.stage-1)*60)
 local margin=math.max(o.acceptable+90,math.floor(o.duration*.24))
 o.center=math.random(margin,o.duration-margin)
 o.ping=math.max(0,math.min(C.stagePingCapMs,tonumber(GetPlayerPing(src)) or 0))
 o.started=GetGameTimer()
 TriggerClientEvent(E..'operationStage',src,o.view.ticket,{key=o.key,stage=o.stage,total=o.def.stages,label=o.def.label,
  center=o.center,perfect=o.perfect,acceptable=o.acceptable,duration=o.duration,lead=C.stageLeadMs,previous=o.previous})
 local stage=o.stage
 SetTimeout(C.stageLeadMs+o.duration+o.ping+250,function()
  if operations[src]==o and o.stage==stage then finishOperation(src,o,'failed') end
 end)
end
beginOperation=function(src,v,r,id)
 local def=type(id)=='string' and C.procedures[id]
 if not def or not validRegion(r) or not medic(src) or (src==v.target and not selfTest(src,v)) then return notify(src,'Professional procedure unavailable.') end
 if working[src] or patientLocks[v.patient] then return notify(src,'A procedure is already in progress.') end
 -- Reserve the patient and actor before any yielding calls. Close/disconnect
 -- during setup cannot allow an unpaid challenge or a second operation.
 local o={view=v,patient=v.patient,doctor=v.actor,region=r,id=id,def=def,stage=0,expires=os.time()+C.operationSeconds}
 operations[src]=o;working[src]=o;patientLocks[v.patient]=o
 local function refuse(msg) releaseOperation(src,o);if cid(src)==v.actor then notify(src,msg) end end
 local current=read(v.patient)
 if not current or current.life~=v.life or not M.procedureEligible(current,r,id,os.time()) or not operationValid(src,o) then return refuse('Patient no longer eligible.') end
 local ok,has=inv:HasItem(src,def.supply,1)
 if not ok or not has then return refuse('Missing supply: '..def.supply) end
 if def.instrument then
  ok,has=inv:HasItem(src,def.instrument,1)
  if not ok or not has then return refuse('Missing instrument: '..def.instrument) end
 end
 local skillOk,skill=exports.frontier_skills:GetSkill(src,'doctoring')
 local level=skillOk and skill.level or 1
 o.perfect,o.acceptable=Q.windows(def,level)
 o.quality='success'
 local uuid=(FrontierState and FrontierState.uuid() or db('scalar','SELECT UUID()'))
 if not uuid or not operationValid(src,o) then return refuse('Procedure interrupted.') end
 o.key='op:'..uuid:gsub('-','')
 o.life=current.life
 o.testing=testing(src)
 H.capture(src,v,o.key,id,r,o.life)
 if not operationValid(src,o) then return finishOperation(src,o,'failed') end
 local paid,why=inv:RemoveItem(src,def.supply,1,nil,o.key)
 if not paid then
  finishOperation(src,o,'failed')
  if cid(src)==v.actor then notify(src,'Supply payment not confirmed: '..tostring(why)) end
  return
 end
 o.paid=true
 if not operationValid(src,o) then finishOperation(src,o,'failed');return end
 snapshot(src,v);sendStage(src,o)
end
RegisterNetEvent(E..'operationPress',function(key,stage)
 local src=source;local o=operations[src]
 if not o or o.key~=key or o.stage~=stage or not o.started or o.finishing then return end
 if not operationValid(src,o) then return finishOperation(src,o,'failed') end
 local elapsed=GetGameTimer()-o.started-C.stageLeadMs-o.ping;o.started=nil
 local result=Q.score(elapsed,o.center,o.perfect,o.acceptable,o.duration)
 if result=='failed' or result=='complication' then return finishOperation(src,o,result) end
 o.quality=Q.complete(o.quality,result);o.previous=result
 if o.stage>=o.def.stages then return finishOperation(src,o,o.quality) end
 sendStage(src,o)
end)
local function recoverActualCharges()
 for key in pairs(chargePending)do recordCharge(key) end
 for key,o in pairs(xpPending)do
  if o.xp<=0 or exports.frontier_skills:GrantXP(o.doctor,'doctoring',o.xp,key) then xpPending[key]=nil end
 end
 local now=os.time();for key,t in pairs(treatments)do if now-t.at>600 then treatments[key]=nil end end
end
-- The server console is an explicit trusted grant path. It does not depend
-- on transient player ACE principals. The grant is bound to one character
-- session and never grants any unrelated admin privileges.
local function testCommand(src,args)
 local target,mode
 if src==0 then
  target=tonumber(args[1]);mode=args[2]
  if not target or target%1~=0 or target<1 or (mode~='on' and mode~='off') then
   print('[frontier_medical] Usage: medictest <server ID> on|off');return
  end
 else
  target=src;mode=args[1]
  if not admin(src) then return notify(src,'Medic test access denied. Ask the server console to run medictest '..src..' on, or grant '..C.adminAce..'.') end
 end
 local id=cid(target)
 if not id then
  if src==0 then print('[frontier_medical] Player '..target..' has no loaded character.') else notify(src,'Load a character first.') end
  return
 end
 if operations[target] then
  if src==0 then print('[frontier_medical] Finish the operation first.') else notify(src,'Finish the operation first.') end
  return
 end
 if not mode then mode=testing(target) and 'off' or 'on' end
 if mode=='off' then testMedics[target]=nil
 elseif mode=='on' then testMedics[target]={id=id,console=src==0}
 else return notify(src,'Usage: /medictest on|off') end
 local message=mode=='on' and 'Temporary medic access enabled, including self-procedures.' or 'Temporary medic access disabled.'
 notify(target,message)
 print(('[frontier_medical] %s Player %d; professional=%s self-test=%s'):format(message,target,tostring(medic(target)),tostring(testing(target))))
 local view=views[target]
 if view and validView(target,view) then snapshot(target,view) end
end
RegisterCommand('medictest',testCommand,false)
RegisterCommand('medicaltest',testCommand,false)
RegisterCommand('medicstatus',function(src,args)
 local target=src==0 and tonumber(args[1]) or src
 if not target or target<=0 or target%1~=0 then print('[frontier_medical] Usage: medicstatus <server ID>');return end
 local message=('V2 professional access: %s | self-test: %s | medical admin ACE: %s | medic ACE: %s | character loaded: %s'):format(tostring(medic(target)),tostring(testing(target)),tostring(admin(target)),tostring(ace(target,C.medicAce)),tostring(cid(target)~=nil))
 print('[frontier_medical] Player '..target..' '..message)
 if src~=0 then notify(src,message) end
end,false)
RegisterCommand('medicalinjure',function(src,args)
 if src<=0 then return end
 if not admin(src) and not testing(src) then return notify(src,'Test injury access denied.') end
 if not ready or legacy() then return notify(src,'Medical system unavailable.') end
 local id=cid(src);if not id or death(src) or patientLocks[id] or working[src] then return notify(src,'Test character unavailable or undergoing treatment.') end
 local now=GetGameTimer();if testAt[src] and now-testAt[src]<1000 then return end;testAt[src]=now
 local r,kind=args[1],args[2]
 local reset=r=='reset'
 local raw=args[3] and tonumber(args[3]) or (not args[3] and 30)
 if not reset and (not validRegion(r) or type(kind)~='string' or type(raw)~='number' or raw%1~=0 or raw<1 or raw>200) then
  return notify(src,'Usage: /medicalinjure <region> <penetrating|blunt|fall|cut|burn|bite|fracture|internal|organ|bullet|splinter|deep|shock> [raw 1-200], or reset')
 end
 for _=1,5 do
  local state,rev=read(id)
  if not state or state.dead or cid(src)~=id then return notify(src,'Test reset cannot resurrect a dead character.') end
  if reset then
   local new=M.new(state.life)
   new.reportToken=state.reportToken;new.reportSeq=state.reportSeq;state=new
  elseif not M.testInjury(state,r,kind,raw,os.time()) then return notify(src,'Invalid preset for region.') end
  if write(id,state,rev) then
   publish(src,id,state,rev+1);notify(src,reset and 'Test injuries reset.' or ('Test injury: '..r..' / '..kind));return
  end
 end
 notify(src,'Test update conflicted; retry.')
end,false)
local function tick(p)
 local src,id=p.source,p.frontierCharacterId
 if cid(src)~=id then return end
 local s,rev=read(id);if not s then return end
 local before=json.encode(s)
 local providerDead=death(src)
 local wasDead=s.dead
 s=M.reconcileProvider(s,providerDead)
 if not wasDead and not s.dead and not adminGod(src,id) then
  local n=GetResourceState('frontier_needs')=='started' and exports.frontier_needs:GetNeeds(id) or nil
  M.tick(s,os.time(),n and tonumber(n.hunger)>100 and tonumber(n.thirst)>100)
 end
 if cid(src)~=id then return end
 if before~=json.encode(s) then if not write(id,s,rev) then return end;rev=rev+1 end
 publish(src,id,s,rev)
end
-- Emergency calls are independent of the medical chart, inventory, and native death UI.
-- No client can choose coordinates or declare someone unconscious.
local function position(src)
 local p=GetPlayerPed(src)
 if p==0 or not DoesEntityExist(p) then return end
 local c=GetEntityCoords(p)
 if not c then return end
 return {x=c.x,y=c.y,z=c.z}
end
local function downPatient(src)
 local v=cache[src]
 if not ready or legacy() or not v or cid(src)~=v.id or GetGameTimer()-(v.publishedAt or 0)>=C.stateTimeoutMs or not v.state.down or v.state.dead or death(src) then return end
 return v
end
local function responderReady(src)
 local v=cache[src]
 return board.duty[src]~=nil and board.duty[src]==cid(src) and v and GetGameTimer()-(v.publishedAt or 0)<C.stateTimeoutMs and medic(src) and capable(src)
end
exports('IsEventMedic',function(src)return responderReady(src)==true end)
-- A single unconscious passenger per registered horse. Server validates identity and range.
local transports={}
local function distance(a,b)
 if not a or not b then return math.huge end
 return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2)
end
local function releaseTransport(target)
 if transports[target] then transports[target]=nil;TriggerClientEvent(E..'transport',target,false) end
end
local function transportHorse(src)
 if GetResourceState('frontier_horses')~='started' then return nil end
 local ok,p=pcall(function()return exports.frontier_horses:SheriffTransportHorse(src)end)
 return ok and p and p~=0 and DoesEntityExist(p) and p or nil
end
local function inCustody(src)
 return GetResourceState('frontier_sheriff')=='started' and exports.frontier_sheriff:IsRestrained(src)
end
RegisterCommand('medictransport',function(src,args)
 if src<=0 or not responderReady(src) then return end
 local target=tonumber(args[2]);local op=args[1]
 if not target or target%1~=0 or target==src then return notify(src,'Usage: /medictransport load|unload PLAYER_ID') end
 local horse=transportHorse(src)
 if not horse or GetEntitySpeed(horse)>1.0 or distance(position(src),GetEntityCoords(horse))>5 then return notify(src,'Stand beside your stopped registered horse.') end
 if op=='unload' then
  local t=transports[target];if t and t.medic==src and t.horse==horse then releaseTransport(target);return notify(src,'Patient unloaded.') end
  return notify(src,'No matching passenger.')
 end
 local v=downPatient(target)
 if op~='load' or not v or inCustody(target) or transports[target] or GetPlayerRoutingBucket(target)~=GetPlayerRoutingBucket(src) or distance(position(target),GetEntityCoords(horse))>5 then return notify(src,'An unconscious, unrestrained patient must be beside the horse.') end
 for _,t in pairs(transports)do if t.horse==horse then return notify(src,'Horse already occupied.')end end
 local net=NetworkGetNetworkIdFromEntity(horse);if not net or net==0 then return end
 transports[target]={medic=src,medicId=cid(src),patient=v.id,life=v.state.life,horse=horse,net=net,bucket=GetPlayerRoutingBucket(src)}
 TriggerClientEvent(E..'transport',target,net);notify(src,'Patient loaded. Use /medictransport unload '..target)
end,false)
CreateThread(function()
 while true do
  for target,t in pairs(transports)do
   local v=downPatient(target)
   if not v or v.id~=t.patient or v.state.life~=t.life or cid(t.medic)~=t.medicId or not responderReady(t.medic) or inCustody(target) or GetPlayerRoutingBucket(target)~=t.bucket or GetPlayerRoutingBucket(t.medic)~=t.bucket or transportHorse(t.medic)~=t.horse or NetworkGetEntityFromNetworkId(t.net)~=t.horse then releaseTransport(target) end
  end
  Wait(next(transports) and 1000 or 3000)
 end
end)
AddEventHandler('playerDropped',function()
 local src=tonumber(source) or source;for target,t in pairs(transports)do if target==src or t.medic==src then releaseTransport(target)end end
end)
AddEventHandler('onResourceStop',function(resource)if resource==GetCurrentResourceName() then for target in pairs(transports)do releaseTransport(target)end end end)
-- Event patients share the existing chart, persistent physiology, receipt and QTE journals.
local function eventKey(id,index)
 if type(id)~='string' or #id~=32 or not id:match('^[a-f0-9]+$') or type(index)~='number' or index%1~=0 or index<1 or index>4 then return end
 return 'npc:'..id..':'..index
end
local function accessEvent(src,id,index,net)
 if not responderReady(src) or GetResourceState('frontier_events')~='started' then return false end
 local ok,v=pcall(function()return exports.frontier_events:EventPatientAccess(src,id,index,net)end)
 return ok and v==true
end
local function summary(s)
 local unresolved=M.bleed(s)>0 or M.internalBleed(s)>0 or s.down or s.blood<450 or (s.shock or 0)>350
 for _,w in pairs(s.wounds)do
  if (w.fracture and not w.aligned) or w.deep or w.dirty or (w.projectile or 0)>0 or (w.fragment or 0)>0 or (w.organ or 0)>0 then unresolved=true end
 end
 return {dead=s.dead==true,down=s.down==true,stable=not s.dead and not unresolved and M.pain(s,os.time())<100}
end
exports('RegisterEventPatient',function(id,index,case)
 if GetInvokingResource()~='frontier_events' or not ready then return false end
 local key=eventKey(id,index);if not key then return false end
 local seed=(tonumber(id:sub(1,6),16) or 0)+index*17
 local now=os.time();local state=M.new(1)
 if case=='riding_accident' then
  M.testInjury(state,seed%2==0 and 'left_leg' or 'right_leg','fracture',30,now)
  if seed%3==0 then M.testInjury(state,'chest','internal',10,now)end
  if seed%4==0 then M.testInjury(state,'head','blunt',18,now)end
 elseif case=='work_accident' then
  M.testInjury(state,seed%2==0 and 'left_arm' or 'right_arm',seed%3==0 and 'splinter' or 'deep',20,now)
  if seed%3==1 then M.testInjury(state,'abdomen','organ',20,now)end
 elseif case=='sick_resident' then
  state.pain=300+seed%150;state.shock=150+seed%180;state.blood=720+seed%80
 else return false end
 M.updateDown(state,now)
 if not physiology[key] then physiology[key]={state=state,revision=0} end
 local s=read(key);return s~=nil,s and summary(s)
end)
exports('ForgetEventPatients',function(id)
 if GetInvokingResource()~='frontier_events' then return end
 for i=1,4 do local key=eventKey(id,i);if key then physiology[key]=nil;treated[key]=nil end end
end)
exports('TickEventPatient',function(id,index,advance)
 if GetInvokingResource()~='frontier_events' or not ready then return false end
 local key=eventKey(id,index);if not key then return false end
 local s,rev=read(key);if not s then return false end
 if advance and not s.dead and not patientLocks[key] then
  local old=json.encode(s);M.tick(s,os.time(),false)
  if json.encode(s)~=old and not write(key,s,rev) then s=read(key);if not s then return false end end
 end
 local info=summary(s)
 -- Don't reward passive healing: at least one confirmed inventory-backed treatment is required.
 if info.stable then
  info.stable=(treated[key] or 0)>0
 end
 return true,info
end)
exports('PayEventDepartment',function(id,amount)
 if GetInvokingResource()~='frontier_events' or not ready or not eventKey(id,1) then return false,'forbidden' end
 local row=db('single',"SELECT template,reward,state FROM frontier_world_events WHERE id=?",{id})
 if not row or row.state~='paying' or not ({riding_accident=true,work_accident=true,sick_resident=true})[row.template] or tonumber(row.reward)~=amount then return false,'invalid_event' end
 local account=db('scalar',"SELECT id FROM frontier_economy_accounts WHERE owner_type='medical_service' AND owner_id='frontier_medical' AND account_type='treasury' AND currency='USD'")
 if not account then return false,'department_account' end
 return exports.frontier_economy:CreditAccount(tonumber(account),amount,{key='med-state:event:'..id,reason='NPC emergency treatment'})
end)
RegisterNetEvent(E..'openEventPatient',function(id,index,net)
 local src=source;local key=eventKey(id,index)
 if not key or working[src] or H.isOpen(src) or not accessEvent(src,id,index,net) then return notify(src,'Incident patient unavailable or too far away.')end
 local now=GetGameTimer();if lastOpen[src] and now-lastOpen[src]<1000 then return end;lastOpen[src]=now
 local ticket=(FrontierState and FrontierState.uuid() or db('scalar','SELECT UUID()'));local actor=cid(src)
 if not ticket or not actor or not accessEvent(src,id,index,net) then return end
 local v={ticket=ticket,actor=actor,patient=key,target=-net,npc=true,event=id,index=index,net=net,expires=now+C.viewMs,examined={},profExam={},pulse=false}
 views[src]=v;snapshot(src,v)
end)
local function marker(src,call)
 TriggerClientEvent(E..'dispatchMarker',src,call.number,call.pos)
end
local function clearMarker(src,call)
 TriggerClientEvent(E..'dispatchClear',src,call.number)
end
local function announce(call,except)
 local count=0
 for src in pairs(board.duty) do
  if src~=except and src~=call.source and responderReady(src) and GetPlayerRoutingBucket(src)==call.bucket then
   count=count+1
   notify(src,('Emergency #%d: unconscious patient (ID %d). Open /medicdesk or /medicaccept %d'):format(call.number,call.source,call.number))
  end
 end
 call.lastNotice=GetGameTimer()
 return count
end
local function closeCall(call,reason)
 if not D.close(board,call) then return end
 N.close(call.source,call)
 if call.responder and cid(call.responder)==call.responderId then
  clearMarker(call.responder,call);notify(call.responder,('Emergency #%d closed: %s.'):format(call.number,reason))
 end
 if cid(call.source)==call.patient then
  TriggerClientEvent(E..'dispatchPatient',call.source,false)
  notify(call.source,('Emergency #%d closed: %s.'):format(call.number,reason))
 end
end
local function releaseCall(call,reason)
 local src,id=D.release(call)
 if src and cid(src)==id then clearMarker(src,call);notify(src,('Emergency #%d released: %s.'):format(call.number,reason)) end
 if cid(call.source)==call.patient then
  TriggerClientEvent(E..'dispatchPatient',call.source,true,'Awaiting an available medic.')
  notify(call.source,'Your emergency call is awaiting another medic.')
 end
 announce(call,src)
end
local function openCall(src,v)
 local pos=position(src);if not pos then return end
 local bucket=GetPlayerRoutingBucket(src)
 local old=board.calls[src]
 if old and not D.same(old,v.id,v.state.life,bucket) then closeCall(old,'patient session changed') end
 local call,created=D.open(board,src,v.id,v.state.life,bucket,pos)
 if created then
  local count=announce(call)
  local msg=count>0 and 'Emergency call sent. Awaiting an available medic.' or 'Emergency call queued. No on-duty medic is currently available.'
  TriggerClientEvent(E..'dispatchPatient',src,true,msg);notify(src,msg)
 end
 return call,created
end
dispatchPublish=function(src,id,state)
 local call=board.calls[src]
 if not state.down or state.dead then
  if call then closeCall(call,state.dead and 'patient died' or 'patient regained consciousness') end
  return
 end
 if death(src) then if call then closeCall(call,'patient died') end;return end
 if C.dispatch.automatic then openCall(src,{id=id,state=state}) end
end
dispatchClear=function(src)
 local own=board.calls[src]
 if own then closeCall(own,'patient disconnected or changed character') end
 board.duty[src]=nil
 for _,call in pairs(board.calls) do if call.responder==src then releaseCall(call,'medic unavailable') end end
end
dispatchTick=function()
 for src in pairs(board.duty) do
  if board.duty[src]~=cid(src) or not medic(src) then board.duty[src]=nil;H.dutyStation[src]=nil;H.dutySince[src]=nil end
 end
 for _,call in pairs(board.calls) do
  local v=downPatient(call.source)
  if not v or not D.same(call,v.id,v.state.life,GetPlayerRoutingBucket(call.source)) then
   closeCall(call,'patient no longer unconscious or unavailable')
  else
   if call.responder and (not responderReady(call.responder) or call.responderId~=cid(call.responder) or GetPlayerRoutingBucket(call.responder)~=call.bucket) then
    releaseCall(call,'medic unavailable')
   end
   local pos=position(call.source)
   if pos then
    local a=call.pos;local distance=(a.x-pos.x)^2+(a.y-pos.y)^2+(a.z-pos.z)^2
    if distance>=C.dispatch.markerMove^2 then call.pos=pos;if call.responder then marker(call.responder,call) end end
   end
   if not call.responder and GetGameTimer()-(call.lastNotice or 0)>=C.dispatch.reminderMs then announce(call) end
   local nearest=nil;local available=0
   for src in pairs(board.duty)do if src~=call.source and responderReady(src) and GetPlayerRoutingBucket(src)==call.bucket then
    local d=distance(position(src),pos);available=available+1;if not nearest or d<nearest then nearest=d end
   end end
   local phase,range=N.status(call.source);local d=downSince[call.source]
   local left=d and math.max(0,C.giveUpSeconds-(os.time()-d.at)) or C.giveUpSeconds
   local assigned=call.responder and distance(position(call.responder),pos)
   local function metres(x)return x and x<math.huge and math.floor(x+.5) or nil end
   TriggerClientEvent(E..'downHud',call.source,{status=call.responder and 'Player medic responding' or phase=='treat' and 'NPC medic treating you' or phase and 'NPC medic responding' or 'Awaiting response',distance=metres(assigned or range or nearest),available=available,remaining=left,accepted=call.responder~=nil or phase~=nil,canGiveUp=left==0 and not call.responder and not N.treating(call.source) and not inCustody(call.source),number=call.number})
  end
 end
end
-- Real-time waiting period is server-owned, not a client health declaration.
RegisterCommand('giveup',function(src)
 if src<=0 then return end
 local v=downPatient(src);local d=downSince[src]
 if not v or not d or d.id~=v.id or d.life~=v.state.life then return notify(src,'You are not unconscious.') end
 local remaining=C.giveUpSeconds-(os.time()-d.at)
 if remaining>0 then return notify(src,('You may give up in %d seconds.'):format(remaining)) end
 if patientLocks[v.id] then return notify(src,'A medic is treating you.') end
 for actor,work in pairs(working)do if work.view and work.view.patient==v.id then return notify(src,'A medic is treating you.') end end
 local call=board.calls[src];if call and call.responder or N.treating(src) then return notify(src,'A medic is responding to your emergency.') end
 if GetResourceState('frontier_sheriff')=='started' and exports.frontier_sheriff:IsRestrained(src) then return notify(src,'You cannot give up while in custody.') end
 local s,rev=read(v.id);if not s or s.life~=d.life or not s.down or s.dead then return end
 s.dead=true;s.down=true;s.nativeSeen=false
 if write(v.id,s,rev) then publish(src,v.id,s,rev+1) end
end,false)
-- Persistent character-specific public-service management. Chief physician
-- is a single shared department role, appointed only by server admin.
local function chief(id)return id and GetResourceKvpString('medic:chief')==id end
local function manageMedics(src)return src==0 or admin(src) or chief(cid(src)) end
local function setMembership(src,target,mode,localOnly)
 if not manageMedics(src) or type(target)~='number' or target%1~=0 or target<=0 or (mode~='on' and mode~='off') then return false,'Medical management permission required.' end
 local id=cid(target)
 if not id then return false,'Character unavailable.' end
 if localOnly and (src==target or not nearby(src,target)) then return false,'Stand beside the candidate at the hospital.' end
 if mode=='off' then
  if board.duty[target] then return false,'Candidate must end medical duty first.' end
  if chief(id) then return false,'Administrator must remove chief physician appointment first.' end
  if ace(target,C.medicAce) then return false,'Character has separate ACE medic access; change server permissions.' end
 end
 SetResourceKvpInt('medic:member:'..id,mode=='on' and 1 or 0)
 notify(target,mode=='on' and 'Medical service membership granted.' or 'Medical service membership revoked.')
 print(('[frontier_medical] membership %s %s by %s'):format(id,mode,src==0 and 'console' or tostring(cid(src))))
 return true,mode=='on' and 'Character appointed as medic.' or 'Medical membership revoked.'
end
RegisterCommand('medicappoint',function(src,args)
 if src~=0 and not admin(src) then return end
 local ok,msg=setMembership(src,tonumber(args[1]),args[2] or 'on',false)
 if src==0 then print(msg)else notify(src,msg)end
end,false)
RegisterCommand('medicchief',function(src,args)
 if src~=0 and not admin(src) then return end
 local target=tonumber(args[1]);local id=target and target%1==0 and target>0 and cid(target)
 if args[1]=='clear' then DeleteResourceKvp('medic:chief');print('[frontier_medical] Chief physician appointment cleared.');return end
 if not id then print('Usage: medicchief <online player ID>|clear');return end
 SetResourceKvpInt('medic:member:'..id,1);SetResourceKvp('medic:chief',id)
 notify(target,'Appointed Chief Physician. Manage nearby medical personnel at the hospital.')
 print('[frontier_medical] Chief physician: '..id)
end,false)
RegisterCommand('mediccall',function(src,args)
 if src<=0 then return end
 local target=args[1] and tonumber(args[1]) or (not args[1] and src)
 if not target or target%1~=0 or target<1 then return notify(src,'Usage: /mediccall [patient ID]') end
 if target~=src and (not capable(src) or not nearby(src,target)) then return notify(src,'Stand beside the unconscious patient.') end
 local v=downPatient(target)
 if not v then return notify(src,'Only a living unconscious patient can request emergency help.') end
 local call,created=openCall(target,v)
 if not call then return notify(src,'Patient location unavailable.') end
 if not created and not call.responder and not N.status(target) and GetGameTimer()-(call.lastNotice or 0)>=15000 then announce(call)end
 if target~=src or not created then notify(src,('Emergency #%d %s.'):format(call.number,created and 'sent' or 'already active')) end
end,false)
-- Service state is session-local, but issued equipment is durable.
-- Recover interrupted duty on the next loaded character session.
local gearRecovered,gearBusy,gearRetry={},{},{}
local function policeDuty(src)
 if GetResourceState('frontier_sheriff')~='started' then return false end
 local ok,on=pcall(function()return exports.frontier_sheriff:IsOnDuty(src)end)
 local checked,pending=pcall(function()return exports.frontier_sheriff:IsLoadoutTransition(src)end)
 return not ok or not checked or on==true or pending==true
end
local function gear(src,mode)
 local who=cid(src);if not who then return false,'character unavailable' end
 if gearBusy[who] then return false,'equipment recovery in progress' end
 gearBusy[who]=true
 local called,ok,why=pcall(function()return inv:MedicalDutyGear(src,mode)end)
 gearBusy[who]=nil
 if not called then return false,tostring(ok) end
 if not ok then return false,why end
 if cid(src)~=who then return false,'character changed' end
 if mode=='store' then gearRecovered[src]=who end
 return true,why
end
exports('PreparePoliceDuty',function(src)
 if GetInvokingResource()~='frontier_sheriff' then return false,'forbidden' end
 if board.duty[src]==cid(src) and cid(src)~=nil then return false,'End medical duty first.' end
 if gearRecovered[src]==cid(src) and cid(src)~=nil then return true end
 return gear(src,'store')
end)
local function recoverMedicalGear()
 for _,player in pairs(core:GetPlayers())do
  local src=player.source;local who=cid(src)
  if who and gearRecovered[src]~=who and board.duty[src]~=who and not policeDuty(src) and GetGameTimer()>=(gearRetry[src] or 0) then
   gearRetry[src]=GetGameTimer()+10000
   local ok,moved=gear(src,'store')
   if ok and type(moved)=='number' and moved>0 then notify(src,'Medical equipment secured in your duty locker. Return to medical duty to retrieve it.') end
  end
 end
end
local function setDuty(src,mode,station)
 if src<=0 then return end
 if not medic(src) then return notify(src,'Medic licence or temporary medic access required.') end
 mode=mode or (board.duty[src] and 'off' or 'on')
 if mode=='off' then
  local ok,why=gear(src,'store');if not ok then return notify(src,'Could not secure medical equipment: '..tostring(why)..'. Retry shortly.') end
  board.duty[src]=nil;H.dutyStation[src]=nil;H.dutySince[src]=nil
  for _,call in pairs(board.calls) do if call.responder==src then releaseCall(call,'medic off duty') end end
  notify(src,'You are off duty. Medical equipment secured in your locker.');return true
 end
 if mode~='on' then return notify(src,'Usage: /medicduty on|off') end
 if not capable(src) then return notify(src,'You must be conscious to go on duty.') end
 if board.duty[src]==cid(src) then return true end
 if policeDuty(src) then return notify(src,'End police duty before entering medical service.') end
 local ok,why=gear(src,'restore')
 if not ok then return notify(src,'Could not retrieve medical equipment: '..tostring(why)..'. Free bag space or retry shortly.') end
 if policeDuty(src) then gear(src,'store');return notify(src,'End police duty before entering medical service.') end
 gearRecovered[src]=nil
 board.duty[src]=cid(src);H.dutyStation[src]=station or 'field';H.dutySince[src]=os.time();notify(src,'You are on duty. Open /medicdesk for the emergency board.')
 for _,call in pairs(board.calls) do
  if not call.responder and call.bucket==GetPlayerRoutingBucket(src) and downPatient(call.source) then
   notify(src,('Emergency #%d: unconscious patient (ID %d). Open /medicdesk or /medicaccept %d'):format(call.number,call.source,call.number))
  end
 end
 return true
end
RegisterCommand('medicduty',function(src,args)
 if src<=0 then return end
 if not testing(src) and not admin(src) then return notify(src,'Register for service at a hospital counter.') end
 setDuty(src,args[1])
end,false)
RegisterCommand('mediccalls',function(src)
 if src<=0 then return end
 if not responderReady(src) then return notify(src,'Register for duty at a hospital first.') end
 local count=0
 for _,call in pairs(board.calls) do
  if call.bucket==GetPlayerRoutingBucket(src) and downPatient(call.source) then
   count=count+1;notify(src,('Emergency #%d · patient ID %d · %s'):format(call.number,call.source,call.responder==src and 'assigned to you' or call.responder and 'assigned' or 'open'))
  end
 end
 if count==0 then notify(src,'No active emergencies in your area.') end
end,false)
local function acceptCall(src,id)
 if src<=0 then return end
 if not responderReady(src) then return notify(src,'Register for duty at a hospital first.') end
 local number=tonumber(id);local call=number and number%1==0 and number>0 and D.find(board,number)
 local v=call and downPatient(call.source)
 if not v or not D.same(call,v.id,v.state.life,GetPlayerRoutingBucket(call.source)) then return notify(src,'Emergency no longer available.') end
 local ok,why=D.claim(board,call,src,cid(src),GetPlayerRoutingBucket(src))
 if not ok then return notify(src,why=='busy' and 'Release your current call first.' or 'Emergency already assigned or unavailable.') end
 N.cancel(call.source,'Player medic accepted the call')
 local pos=position(call.source);if pos then call.pos=pos end
 marker(src,call);notify(src,('Emergency #%d accepted. Patient marked on your map. Use /medical %d when nearby.'):format(call.number,call.source))
 TriggerClientEvent(E..'dispatchPatient',call.source,true,'A medic has accepted your emergency call.')
 notify(call.source,'A medic has accepted your emergency call.')
 return true
end
RegisterCommand('medicaccept',function(src,args)acceptCall(src,args[1])end,false)
local function releaseAssignedCall(src)
 if src<=0 then return end
 for _,call in pairs(board.calls) do
  if call.responder==src and call.responderId==cid(src) then releaseCall(call,'medic released the call');return end
 end
 notify(src,'You have no assigned emergency.')
end
RegisterCommand('medicrelease',releaseAssignedCall,false)
local function clear(src)
 N.cancel(src,'Patient disconnected')
 gearRecovered[src]=nil;gearRetry[src]=nil
 dispatchClear(src);H.clear(src)
 local o=operations[src]
 if o then
  -- On disconnect the durable operation expires as a failure. No client
  -- identity or payment can be reused to finish it after reconnect.
  releaseOperation(src,o)
 end
 testMedics[src]=nil;testAt[src]=nil;downSince[src]=nil
 cache[src]=nil;views[src]=nil;working[src]=nil;reports[src]=nil;lastOpen[src]=nil;lastAction[src]=nil
end
AddEventHandler('playerDropped',function() clear(tonumber(source) or source) end)
AddEventHandler('frontier:playerUnloaded',function(p) clear(p.source) end)
-- NPC outpatient care uses the same medical model as player treatment.
local clinicFees={bandage=50,splint=150,tonic=75,suture=200,extract=250,haemostasis=350,repair=500,realign=250,disinfect=100,untourniquet=100,saline=150,morphine=200}
local function clinicQuote(src,scanned)
 local id=cid(src);local s=id and read(id)
 if not s or s.dead then return nil end
 local out={scanFee=100,scanned=scanned==true,lines={},findings={}}
 if not scanned then return out end
 M.normalize(s)
 local now=os.time()
 for _,r in ipairs(C.regions)do
  local w=s.wounds[r]
  if w then
   local details=M.professionalFindings(s,r)
   out.findings[#out.findings+1]={region=r,bleed=w.bleed or 0,bandages=w.bandages or 0,details=details}
  end
  for _,item in ipairs({'bandage','splint','tonic','suture','extract','haemostasis','repair','realign','disinfect','untourniquet','saline','morphine'})do
   local systemic=item=='tonic' or item=='saline' or item=='morphine'
   local basic=item=='bandage' or item=='splint' or item=='tonic'
   if (not systemic or r=='chest') and (basic and M.eligible(s,item,r,now) or not basic and M.procedureEligible(s,r,item,now))then
    local max=item=='bandage' and math.max(1,w.bandages or 1) or item=='extract' and ((w.projectile or 0)+(w.fragment or 0)) or 1
    out.lines[#out.lines+1]={id=r..':'..item,region=r,item=item,max=max,price=clinicFees[item]}
   end
  end
 end
 return out
end
local function clinicAction(src,v,action,id,count)
 local who=cid(src)
 if who~=v.actor or patientLocks[who] then return false,'Patient is being treated or unavailable.' end
 for _,w in pairs(working)do if w.view and w.view.patient==who then return false,'Patient already undergoing treatment.' end end
 local quote=clinicQuote(src,v.scanned)
 if not quote then return false,'Patient unavailable.' end
 local line,amount
 if action=='scan' and not v.scanned then amount=quote.scanFee
 elseif action=='clinicTreat' and v.scanned then
  count=tonumber(count)
  for _,x in ipairs(quote.lines)do if x.id==id then line=x;break end end
  if not line or not count or count%1~=0 or count<1 or count>line.max then return false,'Treatment changed. Review the current examination.' end
  amount=line.price*count
 else return false,'Invalid clinic request.' end
 local lock={clinic=true};patientLocks[who]=lock
 local ok,success,message=pcall(function()
  local s=read(who);if not s or s.dead then return false,'Patient unavailable.' end
  local life=s.life
  local eco=exports.frontier_economy
  local found,a=eco:GetCharacterAccounts(src)
  if not found or cid(src)~=who then return false,'Bank unavailable.' end
  local key=FrontierState and FrontierState.uuid() or db('scalar','SELECT UUID()')
  if not key then return false,'Could not create receipt.' end
  local paid,why=eco:DebitAccount(a.bank.id,amount,{key='clinic:'..key,reason='NPC outpatient care',reference=key})
  if not paid then return false,'Payment failed: '..tostring(why) end
  local current,rev=read(who)
  local applied=0
  if current and current.life==life and not current.dead and cid(src)==who then
   if action=='scan' then v.scanned=true;applied=1
   else
    for i=1,count do
     local basic=line.item=='bandage' or line.item=='splint' or line.item=='tonic'
     local done=basic and M.treat(current,line.item,line.region,os.time()) or not basic and M.applyProcedure(current,line.region,line.item,'success',os.time())
     if not done then break end;applied=applied+1
    end
    if applied>0 then if write(who,current,rev)then publish(src,who,current,rev+1)else applied=0 end end
   end
  end
  local refund=action=='scan' and (applied==0 and amount or 0) or (count-applied)*line.price
  if refund>0 then
   local refunded,err=eco:CreditAccount(a.bank.id,refund,{key='clinic-refund:'..key,reason='Unused outpatient treatment',reference=key})
   if not refunded then print('[clinic] Refund failed '..key..' '..tostring(err));return false,'Treatment changed; refund needs staff review. Receipt '..key end
  end
  print(('[clinic] player=%s operation=%s units=%s net=%s receipt=%s'):format(src,action,applied,amount-refund,key))
  return applied>0,applied>0 and (action=='scan' and 'Detailed examination completed.' or ('Completed '..applied..' treatment(s).')) or 'No treatment performed; payment refunded.'
 end)
 if patientLocks[who]==lock then patientLocks[who]=nil end
 if not ok then print('[clinic] '..tostring(success));return false,'Clinic request failed. Ask staff to check your receipt.' end
 return success,message
end
H.init({clinicQuote=clinicQuote,clinicAction=clinicAction,db=db,cid=cid,medic=medic,testing=testing,ace=ace,capable=capable,nearby=nearby,validView=validView,notify=notify,
 duty=function(src) return board.duty[src]~=nil and board.duty[src]==cid(src) and medic(src) end,setDuty=setDuty,
 snapshot=snapshot,legacy=legacy,position=position,views=views,working=working,board=board,responderReady=responderReady,acceptCall=acceptCall,releaseCall=releaseAssignedCall,manageMedics=manageMedics,setMembership=setMembership})
N.init({
 board=board,cid=cid,position=position,down=downPatient,ready=function()return ready and not legacy()end,
 responderReady=responderReady,notify=notify,
 busy=function(id)
  if patientLocks[id] then return true end
  for _,w in pairs(working)do if w.view and w.view.patient==id then return true end end
  return false
 end,
 uid=function()local id=FrontierState and FrontierState.uuid() or db('scalar','SELECT UUID()');return id and id:gsub('-','')end,
 treat=function(job)
  local v=downPatient(job.src)
  if not v or v.id~=job.patient or v.state.life~=job.life or board.calls[job.src]~=job.call or job.call.responder then return false end
  local s,rev=read(v.id);if not s or s.life~=job.life or not s.down or s.dead then return false end
  if not FrontierMedicalRescueRules.stabilize(s,os.time()) or not write(v.id,s,rev)then return false end
  publish(job.src,v.id,s,rev+1)
  return true
 end,
 bill=function(job)return H.rescueInvoice(job)end
})
MySQL.ready(function()
 while not ready do
  ready=H.schema()
  if not ready then print('[frontier_medical] Apply sql/migrations/001_medical.sql, 002_professional.sql, 003_hospital.sql and economy 007');Wait(5000) end
 end
 CreateThread(function() while true do if not legacy() then recoverActualCharges() end;Wait(15000) end end)
 while true do
  if not legacy() then
   for _,p in pairs(core:GetPlayers()) do local ok,err=pcall(tick,p);if not ok then print('[frontier_medical] '..tostring(err)) end end
  else cache={};reports={} end
  local recoveryOk,recoveryErr=pcall(recoverMedicalGear)
  if not recoveryOk then print('[frontier_medical] Equipment recovery: '..tostring(recoveryErr)) end
  local dispatchOk,dispatchErr=pcall(dispatchTick)
  if not dispatchOk then print('[frontier_medical] Dispatch refresh failed: '..tostring(dispatchErr)) end
  for src,v in pairs(views) do
   if not validView(src,v) then
    if operations[src] then finishOperation(src,operations[src],'failed') end
    views[src]=nil;working[src]=nil;TriggerClientEvent(E..'closeView',src,v.ticket)
   else
    local ok,err=pcall(snapshot,src,v)
    if not ok then print('[frontier_medical] View refresh failed: '..tostring(err)) end
   end
  end
  Wait(C.tickMs)
 end
end)

exports('AdminMedicalAction',function(src,target,expected,action,region,kind,raw)
 if GetInvokingResource()~='frontier_admin' or not IsPlayerAceAllowed(src,'frontier.admin.testing') or not ready or cid(target)~=expected then return false,'Permission or patient unavailable' end
 if action=='membership' then
  if not IsPlayerAceAllowed(src,C.adminAce)then return false,'Medical admin ACE required' end
  return setMembership(src,target,kind,false)
 end
 if patientLocks[expected] then return false,'Patient undergoing treatment' end
 for _,w in pairs(working)do if w.view and w.view.patient==expected then return false,'Patient undergoing treatment' end end
 local s,rev=read(expected);if not s or s.dead then return false,'Living patient required' end
 if action=='remove' then if not validRegion(region)then return false,'Invalid region' end;s.wounds[region]=nil
 elseif action=='reset' then s.wounds={};s.blood=1000;s.pain=0;s.trauma=0;s.shock=0;s.oxygen=1000
 elseif action=='add' then
  raw=tonumber(raw);if not validRegion(region) or not raw or raw%1~=0 or raw<1 or raw>100 then return false,'Invalid wound amount or region' end
  local basic=({penetrating=true,cut=true,blunt=true,burn=true,bite=true,fall=true})[kind]
  if not (basic and M.injure(s,region,kind,raw,os.time()) or not basic and M.testInjury(s,region,kind,raw,os.time()))then return false,'Invalid wound preset' end
 else return false,'Invalid action' end
 M.updateDown(s,os.time())
 if not write(expected,s,rev)then return false,'Patient changed; retry' end
 publish(target,expected,s,rev+1);return true,'Patient updated'
end)
