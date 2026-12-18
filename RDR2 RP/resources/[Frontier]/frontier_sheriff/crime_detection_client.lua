-- Bounded, attack-triggered observation. No constant world-ped scan.
local C,R=SheriffCrimeConfig,SheriffCrimeRules
local E='frontier_sheriff:crime:'
local models,law={},{}
for _,name in ipairs(C.humanModels)do models[R.hash(joaat(name))]=true end
for _,name in ipairs(C.lawModels)do law[R.hash(joaat(name))]=true end
local seen,pending,witnessHandles={}, {}, {}
local activeUntil,nextFlush,nextScan,intentUntil=0,0,0,0
local healthSeen={}
local sequence=0
local function truth(v)return v==true or v==1 end
local function native(fn,...)
 if type(fn)~='function' then return nil end
 local ok,v=pcall(fn,...);if ok then return v end
end
local function point(p)local q=GetEntityCoords(p);return {x=q.x,y=q.y,z=q.z}end
local function net(p)return NetworkGetEntityIsNetworked(p) and NetworkGetNetworkIdFromEntity(p) or 0 end
local function civilian(p)
 if not p or p==0 or not DoesEntityExist(p) or IsPedAPlayer(p) or IsPedDeadOrDying(p,true) then return false end
 local m=R.hash(GetEntityModel(p));local pop=native(GetEntityPopulationType,p)
 return models[m] and R.ambientPopulation(pop)
end
local function sight(p,t)
 local v=native(HasEntityClearLosToEntity,p,t,17)
 if v~=nil then return truth(v)end
 return truth(native(Citizen.InvokeNative,0xFCDFF7B72D23A1AC,p,t,17,Citizen.ResultAsInteger()))
end
local function chooseWitness(pool,victim,me,q)
 local best,d=nil,C.violenceWitnessRange+.01
 for _,p in ipairs(pool)do
  if p~=victim and p~=me and civilian(p)then
   local pp=GetEntityCoords(p);local dist=#(pp-q)
   if dist<d and (R.facing(GetEntityHeading(p),pp,q) or dist<=12) and sight(p,victim)then best,d=p,dist end
  end
 end
 if best then return {model=R.hash(GetEntityModel(best)),population=native(GetEntityPopulationType,best),p=point(best),net=net(best),visible=true},best end
end
local function observe(p,me,pool,eventHit)
 if not p or p==0 or p==me or not DoesEntityExist(p) or GetEntityType(p)~=1 then return end
 local model=R.hash(GetEntityModel(p));local player=truth(IsPedAPlayer(p))
 if not player and not models[model] and not law[model] then return end
 local q=GetEntityCoords(p);if #(q-GetEntityCoords(me))>C.violenceRange then return end
 local dead=truth(IsEntityDead(p)) or truth(IsPedDeadOrDying(p,true))
 local hp=native(GetEntityHealth,p);local maxhp=native(GetEntityMaxHealth,p);local prior=healthSeen[p]
 healthSeen[p]=hp
 local loss=type(prior)=='number' and type(hp)=='number' and math.max(0,prior-hp) or nil
 local intentional=GetGameTimer()<=intentUntil or truth(native(IsPedShooting,me)) or eventHit and truth(native(IsPedInMeleeCombat,me))
 if not R.reportableInjury(dead,intentional,false,hp,maxhp,loss)then return end
 local source=dead and native(GetPedSourceOfDeath,p) or native(GetPedSourceOfDamage,p)
 local damaged=truth(native(HasEntityBeenDamagedByEntity,p,me,true,true))
 if not eventHit and source~=me and not damaged then return end
 if dead and source and source~=0 and source~=me and not eventHit then return end
 local old=seen[p]
 if old and old.model~=model then old=nil end
 local progress=R.violenceProgress(old and old.state,dead)
 if not progress then return end
 if #pending>=C.violenceBatch*3 then return end
 local w,handle=chooseWitness(pool,p,me,q)
 -- Only queue new actual observations; retain a corpse until despawn.
 sequence=sequence%2147483646+1
 seen[p]={model=model,state=progress,at=GetGameTimer()}
 pending[#pending+1]={token=sequence,net=net(p),model=model,population=native(GetEntityPopulationType,p),p=point(p),dead=dead==true,player=player==true,intent=intentional,loss=loss,witness=w}
 witnessHandles[sequence]={ped=dead and handle or p,at=GetGameTimer()}
end
AddEventHandler('gameEventTriggered',function(name,args)
 if not LocalPlayer.state.IsInSession or IsPedDeadOrDying(PlayerPedId(),true) or type(name)~='string' or type(args)~='table' or name~='CEventNetworkEntityDamage' then return end
 local me=PlayerPedId()
 if args[2]==me and type(args[1])=='number' then activeUntil=GetGameTimer()+10000;observe(args[1],me,GetGamePool('CPed'),true)end
end)
CreateThread(function()
 while true do
  local now=GetGameTimer();local me=PlayerPedId()
  if not LocalPlayer.state.IsInSession or IsPedDeadOrDying(me,true) then seen={};pending={};witnessHandles={};healthSeen={};activeUntil=0;intentUntil=0;Wait(500)
  else
   if truth(native(IsPedShooting,me)) or IsControlPressed(0,0x07CE1E61) or IsDisabledControlPressed(0,0x07CE1E61) then intentUntil=now+1800;activeUntil=now+10000 end
   if truth(native(IsPedInMeleeCombat,me)) then activeUntil=now+10000 end
   if now<=activeUntil and now>=nextScan then
    nextScan=now+300;local pool=GetGamePool('CPed')
    for _,p in ipairs(pool)do observe(p,me,pool,false)end
    for p in pairs(healthSeen)do if not DoesEntityExist(p)then healthSeen[p]=nil end end
    for p,v in pairs(seen)do if not DoesEntityExist(p) or GetEntityModel(p)==0 or (v.state=='dead' and not IsEntityDead(p) and not IsPedDeadOrDying(p,true)) then seen[p]=nil end end
   end
   if #pending>0 and now>=nextFlush then
    nextFlush=now+600;local rows={};for i=1,math.min(C.violenceBatch,#pending)do rows[i]=table.remove(pending,1)end
    TriggerServerEvent(E..'violence',rows)
   end
   for id,v in pairs(witnessHandles)do if now-v.at>15000 then witnessHandles[id]=nil end end
   Wait(now<=activeUntil and 75 or 200)
  end
 end
end)
local function mountOf(p)
 return native(GetMount,p) or native(Citizen.InvokeNative,0xE7E11B8DCBED1058,p,Citizen.ResultAsInteger()) or 0
end
CreateThread(function()
 while true do
  Wait(2500)
  local me=PlayerPedId()
  if LocalPlayer.state.IsInSession and not IsPedDeadOrDying(me,true) then
   local mount=mountOf(me);local current=mount~=0 and DoesEntityExist(mount) and net(mount) or 0
   local rows={}
   if current==0 then
    local here=GetEntityCoords(me)
    for _,p in ipairs(GetGamePool('CPed'))do
     if #rows>=6 then break end
     if civilian(p) and #(GetEntityCoords(p)-here)<=40 then
      local e=mountOf(p)
      if e~=0 and DoesEntityExist(e) and net(p)>0 and net(e)>0 then rows[#rows+1]={rider=net(p),mount=net(e),model=R.hash(GetEntityModel(p)),population=native(GetEntityPopulationType,p)}end
     end
    end
   end
   if current>0 or #rows>0 then TriggerServerEvent(E..'mountObservation',current,rows)end
  end
 end
end)
RegisterNetEvent(E..'violentReaction',function(token)
 if source~=65535 then return end
 local v=witnessHandles[token];witnessHandles[token]=nil
 local p=v and v.ped
 if not p or not DoesEntityExist(p) or IsPedAPlayer(p) or IsPedDeadOrDying(p,true) then return end
 if NetworkGetEntityIsNetworked(p) and not truth(NetworkHasControlOfEntity(p))then return end
 pcall(ClearPedTasks,p);pcall(Citizen.InvokeNative,0x22B0D0E37CCB840D,p,PlayerPedId(),100.0,15000,0,3.0,0)
end)
