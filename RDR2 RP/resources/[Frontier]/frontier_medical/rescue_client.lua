-- Networked emergency responder, with server-owned phase changes.
local E='frontier_medical:rescue:'
local pending,controlled={},{}
local function truth(v)return v==true or v==1 end
local function native(fn,...)
 if type(fn)~='function' then return nil end
 local ok,a,b=pcall(fn,...);if ok then return a,b end
end
local function exists(p)return p and p~=0 and DoesEntityExist(p)end
local function delete(p)if exists(p)then pcall(DeleteEntity,p)end end
local function entity(net)local p=native(NetworkGetEntityFromNetworkId,net);return exists(p) and p or nil end
local function ground(q)
 native(RequestCollisionAtCoord,q.x,q.y,q.z)
 local deadline=GetGameTimer()+900
 repeat
  local ok,z=native(GetGroundZFor_3dCoord,q.x+0.0,q.y+0.0,q.z+35.0,false)
  if not truth(ok) then ok,z=native(function()return Citizen.InvokeNative(0x24FA4267BB8D2431,q.x+0.0,q.y+0.0,q.z+35.0,Citizen.PointerValueFloat(),false,Citizen.ReturnResultAnyway())end)end
  if truth(ok) and type(z)=='number' and math.abs(z-q.z)<15 then return z end
  Wait(100)
 until GetGameTimer()>=deadline
end
local function spawnPoint(d)
 local me=PlayerPedId();local forward=GetEntityForwardVector(me)
 local base=math.atan(-forward.x,-forward.y)
 -- Try behind the patient, then neighboring angles; reject water and steep elevation.
 for i=0,7 do
  local angle=base+i*math.pi/4;local distance=d.min+5+(i%3)*5
  local q={x=d.point.x+math.sin(angle)*distance,y=d.point.y+math.cos(angle)*distance,z=d.point.z}
  local z=ground(q)
  if z then q.z=z;return q end
 end
end
RegisterNetEvent(E..'spawn',function(d)
 if source~=65535 or type(d)~='table' or pending[d.id]then return end
 local a={id=d.id};pending[d.id]=a
 CreateThread(function()
  local ok,why=pcall(function()
   local q=spawnPoint(d);assert(q,'No loaded ground')
   assert(pending[d.id]==a,'Cancelled')
   local hash=joaat(d.model);RequestModel(hash,false);local deadline=GetGameTimer()+5000
   while not HasModelLoaded(hash) and GetGameTimer()<deadline and pending[d.id]==a do Wait(50)end
   assert(HasModelLoaded(hash) and pending[d.id]==a,'Model not loaded')
   local ped=CreatePed(hash,q.x+0.0,q.y+0.0,q.z+0.0,0.0,true,true,false,false)
   if not exists(ped)then ped=CreatePed(hash,q.x+0.0,q.y+0.0,q.z+0.0,0.0,false,false,false,false)end
   SetModelAsNoLongerNeeded(hash);assert(exists(ped),'CreatePed failed')
   a.ped=ped
   SetEntityAsMissionEntity(ped,true,true);native(Citizen.InvokeNative,0x283978A15512B2FE,ped,true)
   native(SetEntityVisible,ped,true);native(SetBlockingOfNonTemporaryEvents,ped,true);native(PlaceEntityOnGroundProperly,ped,true)
   Wait(350)
   local hp=native(GetEntityHealth,ped)
   if truth(native(IsEntityDead,ped)) or not hp or hp<=0 then
    local max=native(GetPedMaxHealth,ped) or 100;native(Citizen.InvokeNative,0xAC2767ED8BDFAB15,ped,math.max(100,tonumber(max) or 100),0);Wait(350)
   end
   assert(not truth(native(IsEntityDead,ped)),'NPC failed health initialization')
   if not truth(NetworkGetEntityIsNetworked(ped))then native(Citizen.InvokeNative,0x06FAACD625D80CAA,ped)end
   local untilAt=GetGameTimer()+14000
   repeat
    assert(pending[d.id]==a and exists(ped),'Cancelled')
    if truth(NetworkGetEntityIsNetworked(ped))then
     local net=NetworkGetNetworkIdFromEntity(ped)
     if net and net>0 then a.net=net;native(SetNetworkIdCanMigrate,net,true);TriggerServerEvent(E..'register',d.id,net)end
    end
    Wait(500)
   until a.accepted or GetGameTimer()>=untilAt
   assert(a.accepted,'Network registration failed')
  end)
  if not ok then
   if pending[d.id]==a then pending[d.id]=nil;delete(a.ped);TriggerServerEvent(E..'failed',d.id);print('[frontier_medical] NPC rescue: '..tostring(why))end
  end
 end)
end)
RegisterNetEvent(E..'accepted',function(id,net)
 if source~=65535 then return end
 local a=pending[id];if a and a.net==net then a.accepted=true end
end)
local function walk(p,q)
 if not q then return end
 if type(TaskFollowNavMeshToCoord)=='function' then
  local ok=pcall(TaskFollowNavMeshToCoord,p,q.x+0.0,q.y+0.0,q.z+0.0,1.8,-1,1.2,0,0.0);if ok then return end
 end
 native(Citizen.InvokeNative,0x15D3A79D4E44B913,p,q.x+0.0,q.y+0.0,q.z+0.0,1.8,-1,1.2,0,0.0)
end
RegisterNetEvent(E..'task',function(d)
 if source~=65535 or type(d)~='table' then return end
 local p=entity(d.net);if not p or not truth(NetworkHasControlOfEntity(p))then return end
 local alive=not truth(native(IsEntityDead,p)) and not truth(native(IsPedDeadOrDying,p,true))
 TriggerServerEvent(E..'presence',d.id,d.net,alive)
 if not alive then return end
 local old=controlled[d.id]
 if old and old.ped==p and old.phase==d.phase and d.phase=='treat'then return end
 controlled[d.id]={ped=p,phase=d.phase,net=d.net}
 native(SetBlockingOfNonTemporaryEvents,p,true);native(SetPedKeepTask,p,true)
 if d.phase=='treat' then
  native(ClearPedTasks,p)
  local target=GetPlayerFromServerId(d.patient)
  if target~=-1 then native(TaskTurnPedToFaceEntity,p,GetPlayerPed(target),600)end
  native(TaskStandStill,p,16000)
  -- A stock scenario is cosmetic; the authoritative treatment timer is server-side.
  native(Citizen.InvokeNative,0x524B54361229154F,p,joaat('WORLD_HUMAN_CROUCH_INSPECT'),16000,true,0,-1.0,false)
 else
  if not old or old.phase~=d.phase then native(ClearPedTasks,p)end
  walk(p,d.point)
 end
end)
RegisterNetEvent(E..'cleanup',function(id,net)
 if source~=65535 then return end
 local a=pending[id];local c=controlled[id];pending[id]=nil;controlled[id]=nil
 if a then delete(a.ped)end
 if c and truth(NetworkHasControlOfEntity(c.ped))then delete(c.ped)end
end)
AddEventHandler('onClientResourceStop',function(r)
 if r==GetCurrentResourceName()then for _,a in pairs(pending)do delete(a.ped)end;for _,a in pairs(controlled)do if truth(NetworkHasControlOfEntity(a.ped))then delete(a.ped)end end end
end)
