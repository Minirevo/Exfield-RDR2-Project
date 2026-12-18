-- Owner-driven physical NPCs; server leases, wanted levels and custody are authoritative.
local E='frontier_sheriff:npcLaw:'
local C,R=SheriffCrimeConfig.npcLaw,SheriffCrimeRules
local pending,controlled,blips={}, {}, {}
local status,disabled=nil,false
local civilians={};for _,name in ipairs(SheriffCrimeConfig.humanModels)do civilians[R.hash(joaat(name))]=true end
local function truth(v)return v==true or v==1 end
local function native(fn,...)
 if type(fn)~='function' then return nil end
 local ok,a,b=pcall(fn,...);if ok then return a,b end
end
local function exists(p)return p and p~=0 and DoesEntityExist(p)end
local function entity(net)local p=native(NetworkGetEntityFromNetworkId,net);return exists(p) and p or nil end
local function delete(p)if exists(p)then pcall(DeleteEntity,p)end end
local function ground(q)
 native(RequestCollisionAtCoord,q.x,q.y,q.z)
 local untilAt=GetGameTimer()+1000
 repeat
  local ok,z=native(GetGroundZFor_3dCoord,q.x+0.0,q.y+0.0,q.z+35.0,false)
  if not truth(ok)then ok,z=native(function()return Citizen.InvokeNative(0x24FA4267BB8D2431,q.x+0.0,q.y+0.0,q.z+35.0,Citizen.PointerValueFloat(),false,Citizen.ReturnResultAnyway())end)end
  if truth(ok) and type(z)=='number' and math.abs(z-q.z)<15 then return z end
  Wait(100)
 until GetGameTimer()>=untilAt
end
local function clearSpawnPoint(q)
 for _,a in pairs(pending)do if a.point and SheriffRules.distance(a.point,q)<4 then return false end end
 for _,p in ipairs(GetGamePool('CPed'))do
  if exists(p) and SheriffRules.distance(GetEntityCoords(p),q)<3.5 then return false end
 end
 return true
end
local function spawnPoint(d)
 local forward=GetEntityForwardVector(PlayerPedId());local base=math.atan(-forward.x,-forward.y)+math.random()*1.5
 for i=0,7 do
  local angle=base+i*math.pi/4;local distance=d.min+5+(i%3)*5
  local q={x=d.point.x+math.sin(angle)*distance,y=d.point.y+math.cos(angle)*distance,z=d.point.z}
  local z=ground(q);if z then q.z=z;if clearSpawnPoint(q)then return q end end
 end
end
RegisterNetEvent(E..'spawn',function(d)
 if source~=65535 or not C.enabled or type(d)~='table' or pending[d.id]then return end
 local a={};pending[d.id]=a
 CreateThread(function()
  local ok,why=pcall(function()
   local q=spawnPoint(d);assert(q,'No clear loaded ground');a.point=q
   assert(pending[d.id]==a,'Cancelled')
   local hash=joaat(d.model);RequestModel(hash,false);local deadline=GetGameTimer()+5000
   while not HasModelLoaded(hash) and GetGameTimer()<deadline and pending[d.id]==a do Wait(50)end
   assert(HasModelLoaded(hash) and pending[d.id]==a,'Law model unavailable')
   local p=CreatePed(hash,q.x+0.0,q.y+0.0,q.z+0.0,0.0,true,true,false,false)
   if not exists(p)then p=CreatePed(hash,q.x+0.0,q.y+0.0,q.z+0.0,0.0,false,false,false,false)end
   SetModelAsNoLongerNeeded(hash);assert(exists(p),'Law NPC spawn failed');a.ped=p
   native(SetEntityAsMissionEntity,p,true,true);native(Citizen.InvokeNative,0x283978A15512B2FE,p,true)
   native(SetEntityVisible,p,true);native(SetBlockingOfNonTemporaryEvents,p,true);native(SetPedDropsWeaponsWhenDead,p,false);native(PlaceEntityOnGroundProperly,p,true)
   Wait(350)
   local hp=native(GetEntityHealth,p)
   if truth(native(IsEntityDead,p)) or not hp or hp<=0 then native(Citizen.InvokeNative,0xAC2767ED8BDFAB15,p,math.max(100,tonumber(native(GetPedMaxHealth,p)) or 100),0);Wait(350)end
   assert(not truth(native(IsEntityDead,p)),'Law NPC failed health initialization')
   if not truth(NetworkGetEntityIsNetworked(p))then native(Citizen.InvokeNative,0x06FAACD625D80CAA,p)end
   local untilAt=GetGameTimer()+12000
   repeat
    assert(pending[d.id]==a and exists(p),'Cancelled')
    if truth(NetworkGetEntityIsNetworked(p))then local net=NetworkGetNetworkIdFromEntity(p);if net and net>0 then a.net=net;native(SetNetworkIdCanMigrate,net,true);TriggerServerEvent(E..'register',d.id,net)end end
    Wait(500)
   until a.accepted or GetGameTimer()>=untilAt
   assert(a.accepted,'Law NPC network registration failed')
  end)
  if not ok and pending[d.id]==a then pending[d.id]=nil;delete(a.ped);TriggerServerEvent(E..'failed',d.id);print('[frontier_sheriff] NPC law spawn: '..tostring(why))end
 end)
end)
RegisterNetEvent(E..'accepted',function(id,net)if source==65535 then local a=pending[id];if a and a.net==net then a.accepted=true end end end)
local function walk(p,q)
 if not q then return end
 if type(TaskFollowNavMeshToCoord)=='function' then local ok=pcall(TaskFollowNavMeshToCoord,p,q.x+0.0,q.y+0.0,q.z+0.0,3.0,-1,1.2,0,0.0);if ok then return end end
 native(Citizen.InvokeNative,0x15D3A79D4E44B913,p,q.x+0.0,q.y+0.0,q.z+0.0,3.0,-1,1.2,0,0.0)
end
RegisterNetEvent(E..'task',function(d)
 if source~=65535 or type(d)~='table'then return end
 local p=entity(d.net);if not p or not truth(NetworkHasControlOfEntity(p))then return end
 local alive=not truth(native(IsEntityDead,p)) and not truth(native(IsPedDeadOrDying,p,true));TriggerServerEvent(E..'presence',d.id,d.net,alive)
 if not alive then return end
 local a=controlled[d.id]
 if not a or a.ped~=p then a={ped=p,net=d.net};controlled[d.id]=a end
 local changed=a.mode~=d.mode or a.target~=d.target;a.mode=d.mode;a.target=d.target
 if changed then native(ClearPedTasks,p)end
 native(SetPedKeepTask,p,true);native(SetPedDropsWeaponsWhenDead,p,false)
 if d.mode=='patrol' then
  if changed or a.armed then native(RemoveWeaponFromPed,p,joaat('WEAPON_REVOLVER_CATTLEMAN'),false,false);a.armed=false end
  native(SetPedAsEnemy,p,false);native(SetBlockingOfNonTemporaryEvents,p,true)
  if changed or GetGameTimer()-(a.patrolAt or 0)>=24000 then
   a.patrolAt=GetGameTimer();local q=d.point
   if q then native(Citizen.InvokeNative,0xE054346CA3A0F315,p,q.x+0.0,q.y+0.0,q.z+0.0,35.0,2.0,2.0,0)end
  end
 elseif d.mode=='capture' then
  native(SetPedAsEnemy,p,false);native(SetBlockingOfNonTemporaryEvents,p,true);if changed or a.armed then native(RemoveWeaponFromPed,p,joaat('WEAPON_REVOLVER_CATTLEMAN'),false,false);a.armed=false end
  walk(p,d.point)
 elseif d.mode=='lethal' then
  native(SetBlockingOfNonTemporaryEvents,p,false)
  if not a.armed then native(Citizen.InvokeNative,0x5E3BDDBCB83F3D84,p,joaat('WEAPON_REVOLVER_CATTLEMAN'),24,true,false,0,false,0.0,1.0,0,false,0.0,false);a.armed=true end
  native(SetPedFleeAttributes,p,0,false);native(SetPedCombatAttributes,p,5,true);native(SetPedCombatAttributes,p,46,true)
  local player=GetPlayerFromServerId(d.target or -1)
  local target=player~=-1 and GetPlayerPed(player) or 0
  if exists(target)then
   native(SetPedAsEnemy,p,true)
   if changed or GetGameTimer()-(a.combatAt or 0)>=10000 then
    a.combatAt=GetGameTimer()
    if type(TaskCombatPed)=='function'then native(TaskCombatPed,p,target,0,16)else native(Citizen.InvokeNative,0xF166E48407BAC484,p,target,0,16)end
   end
  else walk(p,d.point)end
 end
end)
local function clear(id)
 local a=pending[id];local c=controlled[id];pending[id]=nil;controlled[id]=nil
 if a and exists(a.ped) and (not a.accepted or truth(NetworkHasControlOfEntity(a.ped)))then delete(a.ped)end
 if c and exists(c.ped) and truth(NetworkHasControlOfEntity(c.ped))then delete(c.ped)end
 if blips[id]then native(RemoveBlip,blips[id]);blips[id]=nil end
end
RegisterNetEvent(E..'cleanup',function(id)if source==65535 then clear(id)end end)
RegisterNetEvent('frontier_sheriff:crime:status',function(d)if source==65535 then status=type(d)=='table' and d or nil end end)
RegisterNetEvent('frontier_sheriff:dutyHint',function(on)if source==65535 then disabled=on==true end end)
local function inTown(q)
 for id,c in pairs(C.towns)do local p=SheriffConfig.stations[id];if SheriffRules.distance(p,q)<=c.radius then return true end end
 return false
end
local function los(p,t)
 local v=native(HasEntityClearLosToEntity,p,t,17)
 if v~=nil then return truth(v)end
 return truth(native(Citizen.InvokeNative,0xFCDFF7B72D23A1AC,p,t,17,Citizen.ResultAsInteger()))
end
local function look()
 local me=PlayerPedId();local q=GetEntityCoords(me)
 if not inTown(q)then return end
 local best,range=nil,C.civilianRange+.01
 for _,p in ipairs(GetGamePool('CPed'))do
  if p~=me and exists(p) and not IsPedAPlayer(p) and not IsPedDeadOrDying(p,true) then
   local model=R.hash(GetEntityModel(p));local pop=native(GetEntityPopulationType,p)
   if civilians[model] and R.ambientPopulation(pop)then
    local pos=GetEntityCoords(p);local d=SheriffRules.distance(q,pos)
    if d<range and R.facing(GetEntityHeading(p),pos,q) and los(p,me)then best={model=model,population=pop,net=truth(NetworkGetEntityIsNetworked(p)) and NetworkGetNetworkIdFromEntity(p) or 0,p={x=pos.x,y=pos.y,z=pos.z},visible=true};range=d end
   end
  end
 end
 if best then TriggerServerEvent(E..'sighted',best)end
end
CreateThread(function()
 while true do
  if LocalPlayer.state.IsInSession and C.enabled then
   local live=GlobalState.frontierNpcLaw or {};local me=GetEntityCoords(PlayerPedId())
   for id,d in pairs(live)do
    if not blips[id]then local p=entity(d.net)
     if p and SheriffRules.distance(me,GetEntityCoords(p))<=100 then
      local blip=native(Citizen.InvokeNative,0x23F74C2FDA6E7C61,1664425300,p)
      if blip and blip~=0 then blips[id]=blip;native(SetBlipSprite,blip,joaat('blip_ambient_law'),true);native(FrontierBlipName,blip,'Law officer')end
     end
    end
   end
   for id,b in pairs(blips)do if not live[id] or not entity(live[id].net)then native(RemoveBlip,b);blips[id]=nil end end
   if not disabled and status and tonumber(status.stars)>=2 then look()end
  else status=nil;for id,b in pairs(blips)do native(RemoveBlip,b);blips[id]=nil end end
  Wait(4000)
 end
end)
AddEventHandler('onClientResourceStop',function(r)if r==GetCurrentResourceName()then for id in pairs(pending)do clear(id)end;for id in pairs(controlled)do clear(id)end;for id,b in pairs(blips)do native(RemoveBlip,b);blips[id]=nil end end end)
