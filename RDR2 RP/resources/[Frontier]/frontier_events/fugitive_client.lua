-- Owner-driven native AI for a single server-registered network suspect.
FrontierFugitiveClient={}
local F,C=FrontierFugitiveClient,FrontierEvents.fugitive
local E='frontier_events:'
local A,events,states,pending,requested,reported={},{},{},{},{},{}
local tracked
local function dist(a,b)
 if not a or not b then return math.huge end
 return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2)
end
local function entity(s)
 if not s or not s.net then return nil end
 local ok,p=pcall(NetworkGetEntityFromNetworkId,s.net)
 if not ok or not p or p==0 or not DoesEntityExist(p) then return nil end
 return p
end
local function cleanPending(id)
 local a=pending[id]
 if a and a.ped and DoesEntityExist(a.ped) and not a.accepted then pcall(DeleteEntity,a.ped)end
 pending[id]=nil
end
local function requestNetwork(ped)
 if not NetworkGetEntityIsNetworked(ped)then Citizen.InvokeNative(0x06FAACD625D80CAA,ped)end
 local untilAt=GetGameTimer()+5000
 repeat
  if DoesEntityExist(ped) and NetworkGetEntityIsNetworked(ped)then
   local net=NetworkGetNetworkIdFromEntity(ped)
   if net and net~=0 then if type(SetNetworkIdCanMigrate)=='function' then pcall(SetNetworkIdCanMigrate,net,true)end;return net end
  end
  Wait(100)
 until GetGameTimer()>untilAt
end
local function clearTasks(p)
 Citizen.InvokeNative(0xE1EF3C1216AFF2CD,p,false,false)
end
local function apply(s,p,target)
 clearTasks(p);FreezeEntityPosition(p,false)
 pcall(SetEntityInvincible,p,false);pcall(SetEntityCanBeDamaged,p,true)
 pcall(SetBlockingOfNonTemporaryEvents,p,true)
 if s.phase=='patrol' then
  local q=s.point
  Citizen.InvokeNative(0xE054346CA3A0F315,p,q.x+0.0,q.y+0.0,q.z+0.0,12.0,2.0,2.0,0)
  s.patrolPos=GetEntityCoords(p);s.patrolAt=GetGameTimer()
 elseif s.phase=='flee' then
  Citizen.InvokeNative(0x22B0D0E37CCB840D,p,target,120.0,-1,0,3.0,0)
 elseif s.phase=='fight' then
  pcall(SetBlockingOfNonTemporaryEvents,p,false)
  pcall(SetPedFleeAttributes,p,0,false);pcall(SetPedCombatAttributes,p,5,true);pcall(SetPedCombatAttributes,p,46,true)
  Citizen.InvokeNative(0xF166E48407BAC484,p,target,0,16)
 elseif s.phase=='surrender' then
  pcall(TaskStandStill,p,-1)
  A.anim(p,'script_proc@robberies@homestead@lonnies_shack@deception','hands_up_loop',-1,25)
 elseif s.phase=='escort' then
  pcall(SetEnableHandcuffs,p,true)
  -- Same native and parameter order as the existing sheriff player escort.
  Citizen.InvokeNative(0x304AE42E357B8C7E,p,target,.55,-.85,0.0,1.0,-1,1.0,true,false,true,false,false,false)
 end
end
local function aimsAt(p)
 if type(IsPlayerFreeAimingAtEntity)=='function' then
  local ok,v=pcall(IsPlayerFreeAimingAtEntity,PlayerId(),p)
  if ok then return v==true or v==1 end
 end
 local ok,v=pcall(Citizen.InvokeNative,0x8C67C11C68713D25,PlayerId(),p,Citizen.ResultAsInteger())
 return ok and (v==true or v==1)
end
function F.update(list)events=list or {}end
function F.track(id)tracked=id end
function F.targets(list)
 for id,s in pairs(states)do
  local e=events[id];local p=e and entity(s)
  if p and s.officer==GetPlayerServerId(PlayerId()) and not IsEntityDead(p) then
   local q=GetEntityCoords(p);local me=GetEntityCoords(PlayerPedId())
   if s.phase=='surrender' and dist(q,me)<=C.cuffReach then
    list[#list+1]={id='fugitive_'..id,x=q.x,y=q.y,z=q.z,range=C.cuffReach,label='Apply handcuffs',detail='Surrendered suspect',icon='person',priority=1,event='frontier_interaction:worldEvent',data={id=id}}
   elseif s.phase=='escort' and s.office and dist(me,s.office)<=C.officeReach and dist(q,s.office)<=C.officeReach and dist(q,me)<=5 then
    list[#list+1]={id='fugitive_'..id,x=q.x,y=q.y,z=q.z,range=5,label='Hand over prisoner',detail=s.office.name,icon='person',priority=1,event='frontier_interaction:worldEvent',data={id=id}}
   end
  end
 end
end
function F.init(context)
 A=context
 RegisterNetEvent(E..'fugitiveSpawn',function(d)
  if source~=65535 or type(d)~='table' or pending[d.id] then return end
  local a={id=d.id,lease=d.lease};pending[d.id]=a
  CreateThread(function()
   local ok,why=pcall(function()
    local p=d.point;local z=A.ground(p)
    assert(z,'Scene terrain is not loaded')
    local hash=joaat(d.model);RequestModel(hash,false);local untilAt=GetGameTimer()+5000
    while not HasModelLoaded(hash) and GetGameTimer()<untilAt do Wait(50)end
    assert(HasModelLoaded(hash),'Suspect model unavailable')
    a.ped=CreatePed(hash,p.x+0.0,p.y+0.0,z+0.0,0.0,false,false,false,false);SetModelAsNoLongerNeeded(hash)
    assert(a.ped and a.ped~=0 and DoesEntityExist(a.ped),'Suspect creation failed')
    SetEntityAsMissionEntity(a.ped,true,true);pcall(Citizen.InvokeNative,0x283978A15512B2FE,a.ped,true)
    pcall(SetEntityVisible,a.ped,true);pcall(PlaceEntityOnGroundProperly,a.ped,true);Wait(350)
    a.net=requestNetwork(a.ped);assert(a.net,'Suspect network registration failed')
    local deadline=GetGameTimer()+10000
    repeat
     TriggerServerEvent(E..'fugitiveRegister',d.id,d.lease,a.net);Wait(1000)
    until a.accepted or pending[d.id]~=a or GetGameTimer()>=deadline
    assert(a.accepted,'Suspect registration not confirmed')
   end)
   if not ok then
    print('[frontier_events] Fugitive spawn: '..tostring(why));A.notice('Suspect could not be created; retrying when nearby.')
    TriggerServerEvent(E..'fugitiveCancel',d.id,d.lease)
   end
   if pending[d.id]==a then cleanPending(d.id)end
  end)
 end)
 RegisterNetEvent(E..'fugitiveAccepted',function(id,net)
  if source~=65535 then return end
  local a=pending[id];if a and a.net==net then a.accepted=true end
 end)
 RegisterNetEvent(E..'fugitiveState',function(s)
  if source~=65535 or type(s)~='table' then return end
  local old=states[s.id]
  if old and old.net==s.net and old.revision==s.revision then return end
  states[s.id]=s;reported[s.id]=nil
 end)
 RegisterNetEvent(E..'fugitiveClear',function(id)
  if source~=65535 then return end
  states[id]=nil;reported[id]=nil;requested[id]=nil
  if pending[id] then cleanPending(id)end
 end)
 RegisterNetEvent(E..'fugitiveCuff',function(id,seconds)
  if source~=65535 then return end
  local p=entity(states[id]);if not p then return end
  CreateThread(function()
   pcall(TaskTurnPedToFaceEntity,PlayerPedId(),p,500);Wait(350)
   A.anim(PlayerPedId(),'script_re@mech_patdown','loot_success_attacker',1800,48)
  end)
  A.notice('Applying handcuffs — remain beside the suspect.')
 end)
 CreateThread(function()
  while true do
   local me=GetEntityCoords(PlayerPedId());local now=GetGameTimer()
   if LocalPlayer.state.IsInSession then
    for id,e in pairs(events)do
     if e.template=='fugitive' and (e.claimed or tracked==id) and e.stage~=3 and not states[id] and not pending[id] and dist(me,e.point)<=C.activationRadius and (not requested[id] or now-requested[id]>=5000) then
      requested[id]=now;TriggerServerEvent(E..'fugitiveRequest',id)
     end
    end
    for id,s in pairs(states)do
     local p=entity(s)
     if p then
      local officer=GetPlayerFromServerId(s.officer);local target=officer~=-1 and GetPlayerPed(officer) or 0
      if NetworkHasControlOfEntity(p) and target~=0 and not IsEntityDead(p) then
       local retry=s.phase=='escort' and now-(s.appliedAt or 0)>5000 and dist(GetEntityCoords(p),GetEntityCoords(target))>4
       if s.applied and s.phase=='patrol' and now-(s.patrolAt or 0)>6000 then
        local v=GetEntityCoords(p)
        if dist(v,s.patrolPos)<1.0 then
         local q=s.point;local theta=math.random()*math.pi*2
         local dest={x=q.x+math.cos(theta)*9,y=q.y+math.sin(theta)*9,z=q.z}
         local z=A.ground(dest)
         if z and states[id]==s then
          pcall(Citizen.InvokeNative,0xD76B57B44F1E6F8B,p,dest.x+0.0,dest.y+0.0,z+0.0,1.0,-1,0.0,1.0,0)
         end
        end
        s.patrolPos=v;s.patrolAt=now
       end
       if not s.applied or retry then
        local ok,err=pcall(apply,s,p,target)
        if ok then s.applied=true;s.appliedAt=now
        elseif now-(s.warnedAt or -10000)>5000 then s.warnedAt=now;print('[frontier_events] Fugitive AI '..s.phase..': '..tostring(err))end
       end
      else s.applied=false end
      if s.officer==GetPlayerServerId(PlayerId()) then
       if IsEntityDead(p) and not reported[id] then reported[id]=true;TriggerServerEvent(E..'fugitiveDeath',id)
       elseif (s.phase=='flee' or s.phase=='fight') and dist(me,GetEntityCoords(p))<=C.surrenderReach and aimsAt(p) and now-(s.lastAim or -10000)>=750 then
        s.lastAim=now;TriggerServerEvent(E..'fugitiveAim',id)
       end
      end
     end
    end
   end
   Wait(250)
  end
 end)
 AddEventHandler('onClientResourceStop',function(r)if r==GetCurrentResourceName()then for id in pairs(pending)do cleanPending(id)end end end)
end
