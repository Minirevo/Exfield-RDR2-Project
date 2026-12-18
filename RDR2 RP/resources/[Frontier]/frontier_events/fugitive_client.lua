-- Owner-driven AI and rendering for network-registered encounter actors.
FrontierFugitiveClient={}
local F,C=FrontierFugitiveClient,FrontierEvents
local E='frontier_events:'
local A,events,states,pending,requested,scenery={},{},{},{},{},{}
local tracked
local suspectBlips={}
local function clearSuspectBlip(id)
 local b=suspectBlips[id];if b then pcall(RemoveBlip,b.blip);suspectBlips[id]=nil end
end
local function truth(v)return v==true or v==1 end
local function dist(a,b)
 if not a or not b then return math.huge end
 return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2)
end
local function entity(net)
 if not net then return nil end
 local ok,p=pcall(NetworkGetEntityFromNetworkId,net)
 if not ok or not p or p==0 or not DoesEntityExist(p)then return nil end
 return p
end
local function deathState(p)
 local ok,d=pcall(IsEntityDead,p)
 if not ok or (type(d)~='boolean' and type(d)~='number')then return nil end
 return truth(d)
end
local function alive(p)return deathState(p)==false end
local function health(p)
 local ok,v=pcall(GetEntityHealth,p)
 if ok and type(v)=='number' then return v end
end
local function delete(p)if p and DoesEntityExist(p)then pcall(DeleteEntity,p)end end
local function clearScenery(id)
 local a=scenery[id];if a then for _,p in ipairs(a)do delete(p)end end;scenery[id]=nil
end
local function cleanPending(id)
 local a=pending[id]
 if a and not a.accepted then for _,p in ipairs(a.peds)do delete(p)end end
 pending[id]=nil
end
local function model(name)
 local hash=joaat(name);RequestModel(hash,false);local deadline=GetGameTimer()+5000
 while not HasModelLoaded(hash) and GetGameTimer()<deadline do Wait(50)end
 if not HasModelLoaded(hash) then SetModelAsNoLongerNeeded(hash);return nil end
 return hash
end
local function requestNetwork(ped)
 if not truth(NetworkGetEntityIsNetworked(ped))then Citizen.InvokeNative(0x06FAACD625D80CAA,ped)end
 local untilAt=GetGameTimer()+5000
 repeat
  if DoesEntityExist(ped) and truth(NetworkGetEntityIsNetworked(ped))then
   local net=NetworkGetNetworkIdFromEntity(ped)
   if net and net~=0 then if type(SetNetworkIdCanMigrate)=='function' then pcall(SetNetworkIdCanMigrate,net,true)end;return net end
  end
  Wait(100)
 until GetGameTimer()>untilAt
end
local function buildScenery(d)
 if scenery[d.id] or not d.props then return end
 local out={};scenery[d.id]=out
 for i,name in ipairs(d.props)do
  if scenery[d.id]~=out or not states[d.id] then return end
  local angle=i*2.399;local q={x=d.point.x+math.cos(angle)*5,y=d.point.y+math.sin(angle)*5,z=d.point.z}
  local z=A.ground(q)
  if z then
   local hash=model(name)
   if hash then
    local ok,p=pcall(CreateObject,hash,q.x+0.0,q.y+0.0,z+0.0,false,false,false,false,false)
    SetModelAsNoLongerNeeded(hash)
    if ok and p and p~=0 and DoesEntityExist(p)then
     if scenery[d.id]~=out then delete(p);return end
     out[#out+1]=p;pcall(SetEntityAsMissionEntity,p,true,true);pcall(SetEntityHeading,p,i*37.0);pcall(PlaceObjectOnGroundProperly,p);pcall(FreezeEntityPosition,p,true)
    end
   end
  end
 end
 if d.template=='riding_accident' and scenery[d.id]==out then
  local q={x=d.point.x+6,y=d.point.y+3,z=d.point.z};local z=A.ground(q);local hash=z and model('a_c_horse_shire_darkbay')
  if hash then
   local p=CreatePed(hash,q.x+0.0,q.y+0.0,z+0.0,90.0,false,false,false,false);SetModelAsNoLongerNeeded(hash)
   if p and p~=0 and DoesEntityExist(p)then
    if scenery[d.id]~=out then delete(p);return end
    out[#out+1]=p;pcall(SetEntityAsMissionEntity,p,true,true);pcall(Citizen.InvokeNative,0x283978A15512B2FE,p,true);pcall(PlaceEntityOnGroundProperly,p,true);pcall(SetBlockingOfNonTemporaryEvents,p,true);pcall(TaskStandStill,p,-1);pcall(SetEntityInvincible,p,true)
   end
  end
 elseif d.template=='stolen_cargo' and scenery[d.id]==out then
  local q={x=d.point.x+5,y=d.point.y+2,z=d.point.z};local z=A.ground(q);local hash=z and model('supplywagon')
  if hash then
   local p=CreateVehicle(hash,q.x+0.0,q.y+0.0,z+0.0,90.0,false,false,true,false);SetModelAsNoLongerNeeded(hash)
   if p and p~=0 and DoesEntityExist(p)then
    if scenery[d.id]~=out then delete(p);return end
    out[#out+1]=p;pcall(SetEntityAsMissionEntity,p,true,true);pcall(FreezeEntityPosition,p,true)
   end
  end
 end
end
local function arm(p,s)
 if s.armed and not s.given then
  -- Same native as the RedM weapon API; this is NPC-only equipment.
  Citizen.InvokeNative(0x5E3BDDBCB83F3D84,p,joaat('WEAPON_REVOLVER_CATTLEMAN'),24,true,false,0,false,0.0,1.0,0,false,0.0,false)
  s.given=true
 end
end
local function unarm(p)
 pcall(RemoveWeaponFromPed,p,joaat('WEAPON_REVOLVER_CATTLEMAN'),false,false)
end
local function apply(s,p,target)
 local mode=s.phase
 if mode~='escortHorse' then
  if s.attachedHorse or (type(IsEntityAttached)=='function' and truth(IsEntityAttached(p))) then pcall(DetachEntity,p,true,true)end
  s.attachedHorse=nil
 end
 if mode=='dead' then return end
 if s.kind=='law' and mode~='secured' and mode~='escort' and mode~='escortHorse' and mode~='escortHold' then pcall(Citizen.InvokeNative,0xFD6943B6DF77E449,p,true)end
 -- Do not clear the engine's active rope tasks while the suspect is lassoed.
 if mode=='lassoed' then pcall(FreezeEntityPosition,p,false);return end
 if mode=='initializing' then pcall(FreezeEntityPosition,p,true);pcall(SetEntityInvincible,p,true);return end
 pcall(ClearPedTasks,p);pcall(FreezeEntityPosition,p,false)
 pcall(SetEntityInvincible,p,s.patient==true);pcall(SetEntityCanBeDamaged,p,s.patient~=true)
 pcall(SetBlockingOfNonTemporaryEvents,p,true);pcall(SetPedDropsWeaponsWhenDead,p,false)
 if mode=='patrol' or mode=='guard' then
  local q=s.point
  Citizen.InvokeNative(0xE054346CA3A0F315,p,q.x+0.0,q.y+0.0,q.z+0.0,8.0,2.0,2.0,0)
  s.patrolAt=GetGameTimer();s.patrolPos=GetEntityCoords(p)
 elseif mode=='contact' then pcall(TaskStandStill,p,-1)
 elseif mode=='robbery' then
  arm(p,s)
  local clerk
  if s.shop and GetResourceState('frontier_shops')=='started' then
   local ok,v=pcall(function()return exports.frontier_shops:GetIntimidationTarget(s.shop)end);if ok then clerk=v end
  end
  if clerk and DoesEntityExist(clerk) then Citizen.InvokeNative(0x9B53BB6E8943AF53,p,clerk,-1,false,0)
  else pcall(TaskStandStill,p,-1);if target~=0 and dist(GetEntityCoords(p),GetEntityCoords(target))<=12 then pcall(Citizen.InvokeNative,0x9B53BB6E8943AF53,p,target,-1,false,0)end end
 elseif mode=='brawl' then
  local other=entity(s.targetNet)
  if not other then error('Brawl opponent not streamed')end
  Citizen.InvokeNative(0xF166E48407BAC484,p,other,0,16)
 elseif mode=='flee' or mode=='escaped' then
  Citizen.InvokeNative(0x22B0D0E37CCB840D,p,target,150.0,-1,0,3.0,0)
 elseif mode=='fight' then
  arm(p,s);pcall(SetBlockingOfNonTemporaryEvents,p,false)
  pcall(SetPedFleeAttributes,p,0,false);pcall(SetPedCombatAttributes,p,5,true);pcall(SetPedCombatAttributes,p,46,true)
  Citizen.InvokeNative(0xF166E48407BAC484,p,target,0,16)
 elseif mode=='threaten' then
  arm(p,s)
  if s.armed then Citizen.InvokeNative(0x9B53BB6E8943AF53,p,target,-1,false,0)
  else pcall(TaskTurnPedToFaceEntity,p,target,-1)end
 elseif mode=='surrender' then
  unarm(p);pcall(TaskStandStill,p,-1)
  A.anim(p,'script_proc@robberies@homestead@lonnies_shack@deception','hands_up_loop',-1,25)
 elseif mode=='escortHorse' then
  local horse=entity(s.mountNet);if not horse then error('Horse not streamed')end
  unarm(p);pcall(SetEnableHandcuffs,p,true)
  AttachEntityToEntity(p,horse,0,0.0,-0.7,0.95,0.0,0.0,90.0,false,false,false,false,2,true,false,false);s.attachedHorse=horse
 elseif mode=='secured' or mode=='escort' or mode=='escortHold' then
  local ok,tied=pcall(Citizen.InvokeNative,0x3AA24CCC0D451379,p,Citizen.ResultAsInteger());if ok and truth(tied)then pcall(Citizen.InvokeNative,0x79559BAD83CCD038,p,0,0,'','',0.0)end
  unarm(p);pcall(SetEnableHandcuffs,p,true)
  if mode=='escort' then
   -- Keep the suspect as a networked pedestrian; avoid attachment/teleport.
   Citizen.InvokeNative(0x304AE42E357B8C7E,p,target,.55,-1.2,0.0,1.0,-1,1.0,true,false,true,false,false,false)
  else pcall(TaskStandStill,p,-1)end
 elseif mode=='patientDown' or mode=='patientInjured' or mode=='patientDead' then
  pcall(SetPedToRagdoll,p,2500,2500,0,false,false,false)
 elseif mode=='patientRest' then
  -- Resting NPC; use the same persistent injury chart regardless of native animation.
  pcall(TaskStartScenarioInPlace,p,joaat('WORLD_HUMAN_SIT_GROUND'),-1,true,false,false,false)
 elseif mode=='patientStable' then pcall(TaskStandStill,p,-1)
 end
end
local function aimsAt(p)
 if type(IsPlayerFreeAimingAtEntity)=='function' then
  local ok,v=pcall(IsPlayerFreeAimingAtEntity,PlayerId(),p)
  if ok then return truth(v)end
 end
 local ok,v=pcall(Citizen.InvokeNative,0x8C67C11C68713D25,PlayerId(),p,Citizen.ResultAsInteger())
 return ok and truth(v)
end
function F.update(list)events=list or {}end
function F.track(id)tracked=id end
local function safe(group)
 for _,s in pairs(group)do if not ({surrender=true,secured=true,escaped=true,dead=true,contact=true})[s.phase]then return false end end
 return true
end
local function medicalResolved(group)
 for _,s in pairs(group)do if not s.stable and s.phase~='patientDead' then return false end end
 return next(group)~=nil
end
local function add(list,id,s,q,range,label,detail,ev,action)
 list[#list+1]={id='scene_'..id..'_'..s.index..'_'..label,x=q.x,y=q.y,z=q.z,range=range,label=label,detail=detail,icon='person',priority=1,event=ev or 'frontier_interaction:worldEvent',data={id=id,index=s.index,net=s.net,action=action}}
end
function F.targets(list)
 local me=GetEntityCoords(PlayerPedId())
 for id,group in pairs(states)do
  local e=events[id]
  if e then for _,s in pairs(group)do
   local p=entity(s.net)
   if p and s.actor==GetPlayerServerId(PlayerId())then
    local q=GetEntityCoords(p);local d=dist(q,me)
    if s.patient and s.phase~='initializing' and d<=3.5 then
     add(list,id,s,q,3.5,'Examine patient','Medical chart','frontier_events:examinePatient')
     if medicalResolved(group) then add(list,id,s,q,3.5,'Complete medical incident','Confirm patient outcomes')end
    elseif s.kind=='law' then
     if s.primary and s.phase=='dead' and d<=4 then add(list,id,s,q,4,'Identify deceased suspect','Reduced bounty')
     elseif (s.phase=='surrender' or s.phase=='lassoed') and alive(p) and d<=C.fugitive.cuffReach then
      add(list,id,s,q,C.fugitive.cuffReach,'Apply handcuffs',s.primary and 'Primary suspect' or 'Accomplice')
      if s.primary and s.template=='disturbance' and not s.armed and safe(group) then add(list,id,s,q,C.fugitive.cuffReach,'Issue warning and disperse','Peaceful resolution',nil,'resolve')end
     elseif s.primary and d<=5 and (s.phase=='escort' or s.phase=='escortHold' or s.phase=='escortHorse') then
      if s.phase=='escortHorse' then add(list,id,s,q,5,'Unload prisoner','Stop the horse first',nil,'unloadHorse')
      else
       add(list,id,s,q,5,s.phase=='escort' and 'Hold position' or 'Follow officer','Restrained prisoner',nil,s.phase=='escort' and 'hold' or 'follow')
       add(list,id,s,q,5,'Load prisoner on horse','Registered horse nearby',nil,'loadHorse')
       if s.phase=='escort' and s.office and dist(me,s.office)<=C.fugitive.officeReach and dist(q,s.office)<=C.fugitive.officeReach then add(list,id,s,q,5,'Hand over prisoner',s.office.name)end
      end
     end
    elseif s.kind=='criminal' and s.primary then
     if s.phase=='contact' and d<=5 then add(list,id,s,q,5,e.stage==2 and 'Deliver goods' or 'Collect contraband',e.title)
     elseif e.stage==1 and safe(group) and (me.x-e.point.x)^2+(me.y-e.point.y)^2<=36 and math.abs(me.z-e.point.z)<=30 then add(list,id,s,{x=e.point.x,y=e.point.y,z=me.z},6,'Recover goods',e.title)end
    end
   end
  end end
 end
end
function F.init(context)
 A=context
 AddEventHandler('frontier_events:examinePatient',function(d)
  if type(d)=='table' and states[d.id] and states[d.id][d.index] and GetResourceState('frontier_medical')=='started' then TriggerEvent('frontier_medical:eventPatient',d)end
 end)
 RegisterNetEvent(E..'sceneSpawn',function(d)
  if source~=65535 or type(d)~='table' or pending[d.id] then return end
  local a={id=d.id,lease=d.lease,peds={},nets={}};pending[d.id]=a
  CreateThread(function()
   local ok,why=pcall(function()
    for i,desc in ipairs(d.actors)do
     assert(pending[d.id]==a,'Scene cancelled')
     local p=desc.point;local z=d.template=='robbery_report' and p.z or A.ground(p)
     if d.template=='robbery_report' then pcall(RequestCollisionAtCoord,p.x+0.0,p.y+0.0,p.z+0.0)end
     assert(z,('Scene terrain not loaded at %.1f %.1f %.1f (actor %d)'):format(p.x,p.y,p.z,i))
     local hash=model(desc.model);assert(hash,'NPC model unavailable')
     local ped=CreatePed(hash,p.x+0.0,p.y+0.0,z+0.0,(p.heading or 0)+0.0,true,true,false,false)
     if not ped or ped==0 or not DoesEntityExist(ped) then ped=CreatePed(hash,p.x+0.0,p.y+0.0,z+0.0,(p.heading or 0)+0.0,false,false,false,false) end
     SetModelAsNoLongerNeeded(hash)
     assert(ped and ped~=0 and DoesEntityExist(ped),'NPC creation failed')
     a.peds[i]=ped
     SetEntityAsMissionEntity(ped,true,true);pcall(Citizen.InvokeNative,0x283978A15512B2FE,ped,true)
     pcall(SetEntityVisible,ped,true);pcall(SetEntityInvincible,ped,true);pcall(SetBlockingOfNonTemporaryEvents,ped,true)
     if d.template=='robbery_report' then
      local deadline=GetGameTimer()+4000
      while GetGameTimer()<deadline do
       local ok,loaded=pcall(Citizen.InvokeNative,0xBEB1600952B9CF5C,ped,Citizen.ResultAsInteger())
       if ok and truth(loaded)then break end
       Wait(100)
      end
     end
     pcall(PlaceEntityOnGroundProperly,ped,true)
     if d.template=='robbery_report' then
      local q=GetEntityCoords(ped)
      if math.abs(q.z-p.z)>1.8 then pcall(SetEntityCoordsNoOffset,ped,p.x+0.0,p.y+0.0,p.z+0.0,false,false,false)end
     end
     Wait(350)
     local untilHealth=GetGameTimer()+2000
     while (not alive(ped) or (health(ped) or 0)<=0) and GetGameTimer()<untilHealth do Wait(100)end
     local h=health(ped)
     if not h or h<=0 or not alive(ped)then
      local max=type(GetPedMaxHealth)=='function' and GetPedMaxHealth(ped) or 100
      pcall(Citizen.InvokeNative,0xAC2767ED8BDFAB15,ped,math.max(100,tonumber(max) or 100),0)
      Wait(500)
     end
     assert(alive(ped) and (health(ped) or 0)>0,'NPC failed native health initialization')
     pcall(FreezeEntityPosition,ped,true)
     a.nets[i]=requestNetwork(ped);assert(a.nets[i],'NPC network registration failed')
    end
    local deadline=GetGameTimer()+25000
    repeat
     TriggerServerEvent(E..'sceneRegister',d.id,d.lease,a.nets);Wait(1000)
    until a.accepted or pending[d.id]~=a or GetGameTimer()>=deadline
    assert(a.accepted,'Scene registration not confirmed')
    if pending[d.id]==a then CreateThread(function()if not states[d.id] then return end;local built,err=pcall(buildScenery,d);if not built then print('[frontier_events] Scene props: '..tostring(err))end end)end
   end)
   if not ok then
    print('[frontier_events] Scene spawn: '..tostring(why));A.notice('Scene creation could not be confirmed; retrying nearby.')
    TriggerServerEvent(E..'sceneCancel',d.id,d.lease)
   end
   if pending[d.id]==a then cleanPending(d.id)end
  end)
 end)
 RegisterNetEvent(E..'sceneAccepted',function(id,nets)
  if source~=65535 then return end
  local a=pending[id];if a and #a.nets==#nets then a.accepted=true end
 end)
 RegisterNetEvent(E..'sceneActor',function(s)
  if source~=65535 or type(s)~='table' then return end
  states[s.id]=states[s.id] or {}
  local old=states[s.id][s.index]
  if old and old.net==s.net and old.revision==s.revision and old.stable==s.stable then return end
  if old and old.net==s.net then s.given=old.given;s.attachedHorse=old.attachedHorse end
  states[s.id][s.index]=s
 end)
 RegisterNetEvent(E..'sceneActorClear',function(id,index)
  if source==65535 and states[id]then states[id][index]=nil;if index==1 then clearSuspectBlip(id)end;if not next(states[id])then states[id]=nil end end
 end)
 RegisterNetEvent(E..'sceneClear',function(id)
  if source~=65535 then return end
  states[id]=nil;requested[id]=nil;clearSuspectBlip(id);clearScenery(id);cleanPending(id)
 end)
 RegisterNetEvent(E..'sceneCuff',function(id,index)
  if source~=65535 then return end
  local group=states[id];local s=group and group[index];local p=s and entity(s.net);if not p then return end
  if s.phase=='lassoed' then TriggerEvent('frontier_wheel:releaseDutyLasso')end
  CreateThread(function()
   pcall(TaskTurnPedToFaceEntity,PlayerPedId(),p,500);Wait(350)
   A.anim(PlayerPedId(),'script_re@mech_patdown','loot_success_attacker',1800,48)
  end)
  A.notice('Applying handcuffs — stay beside the suspect.')
 end)
 local fearAt=0
 RegisterNetEvent(E..'sceneFear',function(id,index,label,fear,low,high)
  if source~=65535 or type(fear)~='number' then return end
  fearAt=GetGameTimer()
  SendNUIMessage({type='fear',label=label,value=fear,low=low,high=high})
 end)
 CreateThread(function()
  while true do
   if fearAt>0 and (GetGameTimer()-fearAt>1800 or IsNuiFocused() or not LocalPlayer.state.IsInSession) then
    SendNUIMessage({type='fearHide'});fearAt=0
   end
   Wait(250)
  end
 end)
 CreateThread(function()
  local wasShooting=false;local lastShot=0
  while true do
   local me=GetEntityCoords(PlayerPedId());local now=GetGameTimer()
   if LocalPlayer.state.IsInSession then
    local shooting=type(IsPedShooting)=='function' and truth(IsPedShooting(PlayerPedId()))
    if shooting and not wasShooting then lastShot=now end;wasShooting=shooting
    local assigned=false;for _,event in pairs(events)do if event.claimed then assigned=true;break end end
    local nearRobbery,best=nil,18
    if not assigned and not tracked then for id,event in pairs(events)do if event.template=='robbery_report' and not event.claimed then local d=dist(me,event.point);if d<best then best=d;nearRobbery=id end end end end
    for id,e in pairs(events)do
     if (e.claimed or tracked==id or nearRobbery==id) and e.stage~=3 and not states[id] and not pending[id] and dist(me,e.point)<=C.fugitive.activationRadius and (not requested[id] or now-requested[id]>=5000) then
      requested[id]=now;TriggerServerEvent(E..'sceneRequest',id)
     end
    end
    for id,group in pairs(states)do
     for _,s in pairs(group)do
      local p=entity(s.net)
      if p then
       if s.template=='robbery_report' and s.primary and s.actor==GetPlayerServerId(PlayerId()) then
        local b=suspectBlips[id]
        if b and b.ped~=p then clearSuspectBlip(id);b=nil end
        if not b and now-(s.blipAt or -10000)>3000 then
         s.blipAt=now;local ok,blip=pcall(Citizen.InvokeNative,0x23F74C2FDA6E7C61,joaat('BLIP_STYLE_CHALLENGE_OBJECTIVE'),p,Citizen.ResultAsInteger())
         if ok and type(blip)=='number' and blip~=0 then suspectBlips[id]={blip=blip,ped=p};pcall(Citizen.InvokeNative,0x9CB1A1623062F402,blip,'Robbery suspect')end
        end
       end
       local responder=GetPlayerFromServerId(s.actor);local target=responder~=-1 and GetPlayerPed(responder) or 0
       local controlled=truth(NetworkHasControlOfEntity(p))
       if controlled then
        if not s.healthAt or now-s.healthAt>=1000 then
         s.healthAt=now;local h,dead=health(p),deathState(p)
         if h and dead~=nil then TriggerServerEvent(E..'sceneHealth',id,s.index,h,dead)end
        end
        if target~=0 and alive(p) then
         if s.kind=='law' and now-(s.ropeAt or -10000)>=600 then
          s.ropeAt=now
           if ({robbery=true,patrol=true,brawl=true,fight=true,flee=true,threaten=true,lassoed=true})[s.phase] then
            local got,tied=pcall(Citizen.InvokeNative,0x3AA24CCC0D451379,p,Citizen.ResultAsInteger())
            if got and truth(tied) then
             local net=NetworkGetNetworkIdFromEntity(target);if net and net>0 then TriggerServerEvent(E..'sceneLasso',id,s.index,net,true)end
            else
             local ok,lassoed=pcall(Citizen.InvokeNative,0x9682F850056C9ADE,p,Citizen.ResultAsInteger())
             if ok and truth(lassoed)then
              local who,lassoer=pcall(Citizen.InvokeNative,0x0C31C51168E80365,p,Citizen.ResultAsInteger())
              if who and lassoer==target then local net=NetworkGetNetworkIdFromEntity(target);if net and net>0 then TriggerServerEvent(E..'sceneLasso',id,s.index,net,false)end end
             end
            end
           end
         end
         local retry=(s.phase=='escort' and now-(s.appliedAt or 0)>5000 and dist(GetEntityCoords(p),GetEntityCoords(target))>4) or (s.phase=='robbery' and now-(s.appliedAt or 0)>3500) or (s.phase=='escortHorse' and now-(s.appliedAt or 0)>1500 and (not s.attachedHorse or not truth(IsEntityAttachedToEntity(p,s.attachedHorse))))
         if not s.applied or retry then
          local ok,err=pcall(apply,s,p,target)
          if ok then s.applied=true;s.appliedAt=now
          elseif now-(s.warnedAt or -10000)>5000 then s.warnedAt=now;print('[frontier_events] NPC AI '..s.phase..': '..tostring(err))end
         elseif s.phase=='patientDown' or s.phase=='patientInjured' or s.phase=='patientDead' then
          if not truth(IsPedRagdoll(p))then pcall(SetPedToRagdoll,p,2500,2500,0,false,false,false)end
          pcall(ResetPedRagdollTimer,p)
         end
        end
       else s.applied=false end
       if s.actor==GetPlayerServerId(PlayerId()) and (s.phase=='fight' or s.phase=='flee' or s.phase=='threaten') and dist(me,GetEntityCoords(p))<=20 then
        if now-(s.lastFear or -10000)>=C.fear.sampleMs then
         local aim=aimsAt(p);local shot=lastShot>0 and now-lastShot<650 and s.shotAt~=lastShot
         if shot then s.shotAt=lastShot end
         s.lastFear=now;if aim or shot then s.pressureAt=now end
         if aim or shot or (s.pressureAt and now-s.pressureAt<4000)then TriggerServerEvent(E..'scenePressure',id,s.index,aim,shot)end
        end
       end
      end
     end
    end
   end
   for id,b in pairs(suspectBlips)do if not LocalPlayer.state.IsInSession or not states[id] or not DoesEntityExist(b.ped)then clearSuspectBlip(id)end end
   Wait(150)
  end
 end)
 AddEventHandler('onClientResourceStop',function(r)if r==GetCurrentResourceName()then for id in pairs(pending)do cleanPending(id)end;for id in pairs(scenery)do clearScenery(id)end;for id in pairs(suspectBlips)do clearSuspectBlip(id)end end end)
end
