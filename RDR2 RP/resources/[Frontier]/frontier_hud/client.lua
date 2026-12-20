local ready,enabled=false,GetResourceKvpInt('frontierHudHidden')~=1
local notifications=GetResourceKvpInt('frontierNotificationsHidden')~=1
exports('Preferences',function()return {hud=enabled,notifications=notifications}end)
AddEventHandler('frontier_hud:preference',function(key,value)
 if type(value)~='boolean' then return end
 if key=='hud' then enabled=value;SetResourceKvpInt('frontierHudHidden',value and 0 or 1);if not value then SendNUIMessage({type='hide'})end
 elseif key=='notifications' then notifications=value;SetResourceKvpInt('frontierNotificationsHidden',value and 0 or 1)end
end)
local balances,task,wanted=nil,nil,nil
local seq,requested=0,0
local showVorp=true
local menuHidden=false
local restoreRadar,restoreHud=false,false
local lastMenu=0
local function truth(v) return v==true or v==1 end
local function menuOpen()
 if truth(IsNuiFocused()) then return true end
 if GetResourceState('frontier_wheel')=='started' then
  local ok,v=pcall(function()return exports.frontier_wheel:IsWheelOpen()end)
  if ok and v then return true end
 end
 return false
end
local function restore()
 if restoreRadar and type(DisplayRadar)=='function' then DisplayRadar(true) end
 if restoreHud and type(DisplayHud)=='function' then DisplayHud(true) end
 restoreRadar,restoreHud=false,false;menuHidden=false
end

local function playing() return LocalPlayer.state.IsInSession==true end
local function active() return ready and enabled and playing() end
-- Native player stamina/core and health/core only; radar and horse icons are untouched.
local coreIcons={0,1,4,5}
local coresHidden=false
local function setNativeCores(hidden)
 for _,id in ipairs(coreIcons)do
  Citizen.InvokeNative(0xC116E6DF68DCE667,id,hidden and 2 or 0)
 end
 coresHidden=hidden
end
local function updateNativeCores()
 if active() then
  -- Refresh periodically because gameplay and other resources may restore native icons.
  setNativeCores(true)
 elseif coresHidden then setNativeCores(false) end
end
exports('IsReplacingHud',active)
local function native(name,...)
 local fn=_G[name]
 if type(fn)~='function' then return nil end
 local ok,v=pcall(fn,...)
 if ok and type(v)=='number' then return v end
end
local function pct(v,max)
 if type(v)~='number' or v~=v or not max or max<=0 then return nil end
 return math.max(0,math.min(100,math.floor(v/max*100+.5)))
end
local function weapon()
 if GetResourceState('frontier_wheel')~='started' then return nil end
 local ok,w=pcall(function()return exports.frontier_wheel:GetHudWeapon()end)
 if not ok or type(w)~='table' then return nil end
 local r=balances and balances.weapon
 if type(r)=='table' and r.serial==w.serial then
  w.quick=r.quick;w.bag=r.bag;w.name=r.name or w.name
 end
 w.serial=nil
 return w
end
local warnedRental
local function transport()
 local p=PlayerPedId();local mount,vehicle
 if type(GetMount)=='function' then mount=native('GetMount',p) end
 if type(GetVehiclePedIsIn)=='function' then vehicle=native('GetVehiclePedIsIn',p,false) end
 if vehicle and vehicle~=0 and DoesEntityExist(vehicle) then
  local w=Entity(vehicle).state.frontierWagon
  if type(w)=='table' then
   if w.rental and type(GetCloudTimeAsInt)=='function' then local now=native('GetCloudTimeAsInt');if now and now>=w.rental and warnedRental~=w.id then warnedRental=w.id;TriggerEvent('frontier_hud:notify','Rental overdue','Finish your freight and return the wagon.','warning') end end
   return {kind='wagon',name=w.name,weight=w.weight,limit=w.limit,condition=w.condition,team=w.team,rental=w.rental} end
 end
 if mount and mount~=0 and DoesEntityExist(mount) then
  local d=Entity(mount).state.frontierHorseHud
  if type(d)=='table' then return {kind='horse',name=d.name,health=d.health,care=d.care,training=d.training} end
 end
end
local function quest()
 if GetResourceState('frontier_character')~='started' or truth(IsEntityDead(PlayerPedId())) then return nil end
 local ok,q=pcall(function()return exports.frontier_character:QuestHud()end)
 return ok and q or nil
end
AddEventHandler('frontier_hud:questCompleted',function(title,tip)
 if ready and notifications and playing() and type(title)=='table' then SendNUIMessage({type='questCompleted',title=title,tip=tip==true})end
end)
local function needs()
 if GetResourceState('frontier_needs')~='started' then return {} end
 local ok,data=pcall(function() return exports.frontier_needs:GetState() end)
 return ok and type(data)=='table' and data or {}
end
-- Focus is shared across all NUI resources. The wheel is intentionally unfocused.
-- Do not toggle the player's HUD preference or medical feedback.
CreateThread(function()
 while true do
  local now=GetGameTimer()
  if playing() and menuOpen() then
   lastMenu=now
   if not menuHidden then
    menuHidden=true
    restoreRadar=not truth(IsRadarHidden()) and type(DisplayRadar)=='function'
    if restoreRadar then DisplayRadar(false) end
    restoreHud=not truth(IsHudHidden()) and type(DisplayHud)=='function'
    if restoreHud then DisplayHud(false) end
    SendNUIMessage({type='hide'})
   end
  elseif menuHidden and (not playing() or now-lastMenu>=200) then
   restore()
  end
  Wait(50)
 end
end)
CreateThread(function()
 while true do
  updateNativeCores()
  Wait(250)
 end
end)
RegisterNUICallback('ready',function(_,cb) ready=true;cb({ok=true});if playing() and GetResourceState('frontier_sheriff')=='started' then TriggerServerEvent('frontier_sheriff:crime:statusRequest')end end)
-- Explicit opt-in local notifications; never intercept player chat.
local function notify(title,message,kind)
 if not ready or not notifications or not playing() or type(message)~='string' or message=='' then return end
 SendNUIMessage({type='notice',title=tostring(title or 'Frontier'):sub(1,64),message=message:sub(1,280),kind=kind})
end
AddEventHandler('frontier_hud:notify',notify)
RegisterNetEvent('frontier_hud:serverNotice',function(title,message,kind)
 if source==65535 then notify(title,message,kind) end
end)
AddEventHandler('frontier_hud:wanted',function(v) wanted=type(v)=='table' and v or nil end)
RegisterNetEvent('frontier_hud:task',function(value)
 if source==65535 and playing() then task=type(value)=='table' and value or nil end
end)
RegisterNetEvent('frontier_hud:balance',function(sequence,value)
 if source==65535 and sequence==requested and playing() and type(value)=='table' then balances=value end
end)
RegisterNetEvent('vorp:SelectedCharacter',function() balances=nil;task=nil;wanted=nil;requested=0;SendNUIMessage({type='reset'}) end)
RegisterCommand('frontierhud',function()
 enabled=not enabled;SetResourceKvpInt('frontierHudHidden',enabled and 0 or 1)
 if not enabled then SendNUIMessage({type='hide'}) end
end,false)
AddEventHandler('vorp:showUi',function(v) showVorp=v~=false end)
CreateThread(function()
 local nextBalance=0
 while true do
  Wait(250)
  if not playing() then balances=nil;task=nil;wanted=nil;requested=0;nextBalance=0 end
  if GetResourceState('frontier_sheriff')~='started' then wanted=nil end
  if GetResourceState('frontier_jobs')~='started' then task=nil end
  if active() and not menuHidden and not menuOpen() then
   local now=GetGameTimer()
   if now>=nextBalance then seq=seq%2147483646+1;requested=seq;TriggerServerEvent('frontier_hud:balance',seq);nextBalance=now+5000 end
   local p=PlayerPedId()
   if p~=0 and not truth(IsPauseMenuActive()) and not truth(IsHudHidden()) and not truth(IsRadarHidden()) and not truth(NetworkIsInSpectatorMode()) and showVorp then
    local n=needs()
    SendNUIMessage({type='status',cash=balances and balances.cash,bank=balances and balances.bank,
     medical=GetResourceState('frontier_medical')=='started',health=GetResourceState('frontier_medical')~='started' and pct(native('GetEntityHealth',p),native('GetEntityMaxHealth',p)) or nil,
     weapon=weapon(),task=task,quest=quest(),wanted=wanted,transport=transport(),endurance=pct(n.stamina,1000),hunger=pct(n.hunger,1000),thirst=pct(n.thirst,1000),energy=pct(n.energy,1000),
     dead=truth(IsEntityDead(p))})
   else SendNUIMessage({type='hide'}) end
  else SendNUIMessage({type='hide'}) end
 end
end)
AddEventHandler('onClientResourceStop',function(r)
 if r==GetCurrentResourceName() then if coresHidden then setNativeCores(false) end;restore();TriggerEvent('vorp:showUi',true) end
end)

AddEventHandler('frontier_hud:hospitalityFeed',function(v)
 if ready then SendNUIMessage({type='hospitalityFeed',feed=v or false})end
end)
AddEventHandler('frontier_hud:hospitalityLabels',function(v)
 if ready and enabled then SendNUIMessage({type='hospitalityLabels',labels=v or {}})end
end)
