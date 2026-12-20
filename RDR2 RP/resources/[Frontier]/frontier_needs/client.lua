local C=FrontierNeedsConfig
local value,last,seq,requested=nil,0,0,0
local sprintControl=joaat('INPUT_SPRINT')
local animating=false
local function playing() return LocalPlayer.state.IsInSession==true end
local function truth(v) return v==true or v==1 end
local function alive(p) return p~=0 and not truth(IsEntityDead(p)) end
exports('GetState',function()
 if not playing() or not value or GetGameTimer()-last>10000 then return nil end
 return {hunger=value.hunger,thirst=value.thirst,energy=value.energy,stamina=value.stamina,capacity=value.capacity,locked=value.locked,alcohol=value.alcohol or 0}
end)
RegisterNetEvent('frontier_needs:state',function(sequence,data)
 if source~=65535 or not playing() or sequence~=requested or type(data)~='table' then return end
 for _,k in ipairs({'hunger','thirst','energy','stamina','capacity'}) do if type(data[k])~='number' or data[k]<0 or data[k]>1000 then return end end
 if type(data.locked)~='boolean' then return end
 value=data;last=GetGameTimer()
end)
RegisterNetEvent('vorp:SelectedCharacter',function() value=nil;requested=0 end)
local function native(name,...)
 local fn=_G[name];if type(fn)~='function' then return nil end
 local ok,v=pcall(fn,...);if ok then return v end
end
local function mounted(p)
 return truth(native('IsPedOnMount',p)) or truth(native('IsPedInAnyVehicle',p,false))
end
local function activity()
 local p=PlayerPedId()
 if not alive(p) then return 'unknown' end
 if mounted(p) then return 'mounted' end
 if truth(native('IsPedSwimming',p)) or truth(native('IsPedSwimmingUnderWater',p)) then return 'swim' end
 local speed=tonumber(native('GetEntitySpeed',p)) or 0
 if speed<C.walkSpeed then return 'idle' end
 if truth(native('IsPedSprinting',p)) or speed>=C.sprintSpeed then return 'sprint' end
 if truth(native('IsPedRunning',p)) or speed>=C.jogSpeed then return 'jog' end
 if speed>=C.walkSpeed then return 'walk' end
 return 'idle'
end
CreateThread(function()
 while true do
  if playing() then
   seq=seq%2147483646+1;requested=seq
   TriggerServerEvent('frontier_needs:request',seq,activity())
  else value=nil;requested=0 end
  Wait(1000)
 end
end)
CreateThread(function()
 while true do
  local p=PlayerPedId()
  if playing() and value and GetGameTimer()-last<=10000 and value.locked and alive(p) and not mounted(p) then
   DisableControlAction(0,sprintControl,true)
   Wait(0)
  else Wait(100) end
 end
end)
RegisterNetEvent('frontier_needs:consequence',function(percent)
 if source~=65535 or not playing() or not alive(PlayerPedId()) or GetResourceState('frontier_medical')=='started' then return end
 if type(percent)~='number' or percent<=0 or percent>C.starvePct+C.dehydratePct then return end
 local p=PlayerPedId()
 local health,maximum=GetEntityHealth(p),GetEntityMaxHealth(p)
 if type(health)=='number' and type(maximum)=='number' and health>0 and maximum>0 then
  local damage=math.max(1,math.ceil(maximum*percent/100))
  SetEntityHealth(p,math.max(0,health-damage),0)
 end
end)
RegisterNetEvent('frontier_needs:diagnostic',function(msg)
 if source~=65535 or type(msg)~='string' then return end
 print('[frontier_needs] '..msg)
 FrontierChat({args={'Frontier Needs',msg}})
end)
-- Cosmetic props on each nearby client; authoritative item use has already committed.
local heldProp
local observers={}
local function removeHeld()
 if heldProp and DoesEntityExist(heldProp) then DeleteEntity(heldProp)end;heldProp=nil
end
local function propFor(item,drink)
 if item=='saloon_beer' then return {'p_mugcoffee01x','p_bottlebeer01x'}
 elseif item=='saloon_coffee' or item=='saloon_tea' or item=='saloon_milk' or item=='saloon_juice' then return {'p_mugcoffee01x','p_cup01x'}
 elseif item=='water' then return {'p_cs_canteen_hercule','p_canteen01x'}
 elseif drink then return {'p_bottlewhiskey01x','p_bottlebeer01x'}
 elseif item=='apple' then return {'p_apple01x'}
 elseif item=='bread' or item=='saloon_sandwich' then return {'p_bread06x','p_bread01x'}
 else return {'p_cs_meat01x','p_bread06x'}end
end
local function grip(item,drink)
 -- Distinct grips, in right-hand bone coordinates. Values are intentionally configurable.
 if item=='saloon_beer' or item=='saloon_coffee' or item=='saloon_tea' or item=='saloon_milk' or item=='saloon_juice' then return .075,.035,.025,-85.0,0.0,10.0 end
 if drink then return .085,.025,.025,-85.0,0.0,10.0 end
 return .055,.045,.02,-75.0,0.0,8.0
end
local function hold(p,item,drink)
 for _,model in ipairs(propFor(item,drink))do
  local h=joaat(model);native('RequestModel',h,false)
  local untilAt=GetGameTimer()+850
  while not truth(native('HasModelLoaded',h))and GetGameTimer()<untilAt do Wait(25)end
  if truth(native('HasModelLoaded',h)) then
   local q=GetEntityCoords(p);local o=native('CreateObject',h,q.x,q.y,q.z,false,false,false,false,false)
   native('SetModelAsNoLongerNeeded',h)
   if o and o~=0 and DoesEntityExist(o)then
    local bone=native('GetEntityBoneIndexByName',p,'skel_r_hand')
    if not bone or bone<=0 then bone=native('GetPedBoneIndex',p,22798)end
    if bone and bone>0 then
     native('SetEntityCollision',o,false,false)
     local x,y,z,rx,ry,rz=grip(item,drink)
     native('AttachEntityToEntity',o,p,bone,x,y,z,rx,ry,rz,false,false,false,false,2,true,false,false)
     return o
    end
    DeleteEntity(o)
   end
  end
 end
end
RegisterNetEvent('frontier_needs:consumed',function(item,token)
 if source~=65535 or not playing() or animating or not C.effects[item] or type(token)~='number' then return end
 local p=PlayerPedId()
 if not alive(p) or mounted(p) or GetPedCurrentHeldWeapon(p)~=joaat('WEAPON_UNARMED')then return end
 local drink=C.effects[item].kind=='drink'
 local dict=drink and 'amb_rest_drunk@world_human_drinking@male_a@idle_a' or 'mech_inventory@eating@multi_bite@wedge_sandwich'
 local anim=drink and 'idle_a' or 'eat_wedge_sandwich'
 if drink and not truth(IsPedMale(p))then dict='amb_rest_drunk@world_human_drinking@female_a@idle_a';anim='idle_a'end
 animating=true
 CreateThread(function()
  local ok,err=pcall(function()
   RequestAnimDict(dict)
   local deadline=GetGameTimer()+1800
   while not HasAnimDictLoaded(dict) and GetGameTimer()<deadline do Wait(25)end
   if not HasAnimDictLoaded(dict) and not drink then
    dict='mech_inventory@clothing@bandana';anim='NECK_2_FACE_RH';RequestAnimDict(dict)
    deadline=GetGameTimer()+1000
    while not HasAnimDictLoaded(dict)and GetGameTimer()<deadline do Wait(25)end
   end
   if not playing()or PlayerPedId()~=p or not alive(p)or mounted(p)then return end
   if HasAnimDictLoaded(dict)then
    heldProp=hold(p,item,drink)
    TaskPlayAnim(p,dict,anim,1.0,8.0,3200,49,0.0,false,false,false)
    TriggerServerEvent('frontier_needs:consumptionVisual','begin',token)
    local endAt=GetGameTimer()+3200
    while GetGameTimer()<endAt and playing()and PlayerPedId()==p and alive(p)and not mounted(p)and GetPedCurrentHeldWeapon(p)==joaat('WEAPON_UNARMED')do Wait(100)end
    native('StopAnimTask',p,dict,anim,1.0)
   end
  end)
  TriggerServerEvent('frontier_needs:consumptionVisual','end',token)
  removeHeld();native('RemoveAnimDict',dict);animating=false
  if not ok then print('[frontier_needs] Consumption animation: '..tostring(err))end
 end)
end)
RegisterNetEvent('frontier_needs:observedConsumption',function(serverId,item,token)
 if source~=65535 or not playing() or type(serverId)~='number' or not C.effects[item] or type(token)~='number' then return end
 local index=GetPlayerFromServerId(serverId)
 if index<0 or index==PlayerId() then return end
 local p=GetPlayerPed(index)
 if not alive(p) or mounted(p) or GetPedCurrentHeldWeapon(p)~=joaat('WEAPON_UNARMED') then return end
 local old=observers[serverId]
 if old and old.prop and DoesEntityExist(old.prop) then DeleteEntity(old.prop)end
 local record={ped=p,token=token};observers[serverId]=record
 CreateThread(function()
  local prop=hold(p,item,C.effects[item].kind=='drink')
  if observers[serverId]~=record then if prop and DoesEntityExist(prop)then DeleteEntity(prop)end;return end
  record.prop=prop
  local deadline=GetGameTimer()+3800
  while observers[serverId]==record and playing() and GetGameTimer()<deadline and DoesEntityExist(p) and alive(p) and not mounted(p) and GetPlayerFromServerId(serverId)==index and GetPlayerPed(index)==p do Wait(100)end
  if prop and DoesEntityExist(prop)then DeleteEntity(prop)end
  if observers[serverId]==record then observers[serverId]=nil end
 end)
end)
RegisterNetEvent('frontier_needs:observedConsumptionEnd',function(serverId,token)
 if source~=65535 then return end
 local current=observers[serverId]
 if current and current.token==token then
  observers[serverId]=nil
  if current.prop and DoesEntityExist(current.prop)then DeleteEntity(current.prop)end
 end
end)
local effect='PlayerDrunk01'
local drunk=false
local function sober()
 if not drunk then return end;drunk=false
 native('StopGameplayCamShaking',true)
 native('AnimpostfxStop',effect)
 native('SetPedMoveRateOverride',PlayerPedId(),1.0)
end
CreateThread(function()
 while true do
  local p=PlayerPedId()
  local a=playing() and value and GetGameTimer()-last<10000 and tonumber(value.alcohol) or 0
  if a>=60 and alive(p)then
   if not drunk then
    drunk=true;native('AnimpostfxPlay',effect);native('ShakeGameplayCam','DRUNK_SHAKE',0.15)
   end
   native('SetGameplayCamShakeAmplitude',math.min(.85,a/1150))
   if not mounted(p)then native('SetPedMoveRateOverride',p,math.max(.65,1-a/2500))end
   Wait(0)
  else sober();Wait(200)end
 end
end)
AddEventHandler('onClientResourceStop',function(r)if r==GetCurrentResourceName()then removeHeld();for _,v in pairs(observers)do if v.prop and DoesEntityExist(v.prop)then DeleteEntity(v.prop)end end;observers={};sober()end end)
