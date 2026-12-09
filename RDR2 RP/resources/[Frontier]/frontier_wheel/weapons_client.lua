-- Persistent inventory-backed firearm native adapter. One live weapon at a time.
FrontierWeapons={}
local W=FrontierWeapons
local R=FrontierWeaponRules
local E='frontier_inventory:'
local active,draw,release,reload=nil,nil,nil,nil
local residual={}
local sequence=0
local lastReport=0
local function nextRequest() sequence=sequence%2147483646+1;return sequence end
local function truth(v) return v==true or v==1 end
local function log(s) print('[frontier_weapons] '..s) end
local function notice(s) if GetResourceState('frontier_hud')=='started' then TriggerEvent('frontier_hud:notify','Weapons',tostring(s)) else TriggerEvent('chat:addMessage',{args={'Frontier Weapons',s}}) end;log(s) end
local function count(s)
 if not s or not DoesEntityExist(s.ped) then return 0 end
 return math.max(0,math.floor(tonumber(GetPedAmmoByType(s.ped,s.ammo)) or 0))
end
local function clip(s)
 local _,n=GetAmmoInClip(s.ped,s.hash)
 return math.max(0,math.floor(tonumber(n) or 0))
end
local function held(s) return s and GetPedCurrentHeldWeapon(s.ped)==s.hash end
local function deadPed(p)
 return p==0 or truth(IsEntityDead(p)) or truth(IsPlayerDead(PlayerId()))
end
local function validPed(s)
 return s and PlayerPedId()==s.ped and LocalPlayer.state.IsInSession and not deadPed(s.ped)
end
local function legacyRunning()
 for _,name in ipairs({'vorp_inventory','vorp_weaponsv2'}) do
  local state=GetResourceState(name)
  if state=='started' or state=='starting' then return true end
 end
 return false
end
-- SET_PED_AMMO_BY_TYPE can fail to decrease player ammo in RDR2.
-- Remove the observed excess with the explicit remove-by-type native and
-- verify the actual count; do not treat the native's return as success.
local function trimAmmo(p,ammo,target)
 local before=math.max(0,math.floor(tonumber(GetPedAmmoByType(p,ammo)) or 0))
 if before<=target then return before==target end
 local ok,err=pcall(Citizen.InvokeNative,0xB6CFEC32E3742779,p,ammo,before-target,0x2188E0A3)
 local after=math.max(0,math.floor(tonumber(GetPedAmmoByType(p,ammo)) or 0))
 log(('Native ammo removal %d -> %d (target %d; call %s)'):format(before,after,target,ok and 'ok' or tostring(err)))
 return after==target
end
-- Keep the saved cosmetics bound to this one inventory lease.
local function appearanceList(components)
 local list={}
 if type(components)=='table' then
  for k,h in pairs(components) do
   if type(k)=='string' and type(h)=='number' and h%1==0 and h>=-2147483648 and h<=4294967295 then
    list[#list+1]={key=k,hash=h}
   end
  end
 end
 local function priority(k)
  if k:sub(1,11)=='decalcolor:' then return 3 end
  if k:sub(1,6)=='decal:' or k=='grip' then return 2 end
  return 1
 end
 table.sort(list,function(a,b)local x,y=priority(a.key),priority(b.key);if x==y then return a.key<b.key end;return x<y end)
 return list
end
local function appearanceObject(s)
 if active~=s or not validPed(s) or not held(s) then return 0 end
 local ok,obj=pcall(GetCurrentPedWeaponEntityIndex,s.ped,0)
 if ok and obj and obj~=0 and DoesEntityExist(obj) then return obj end
 return 0
end
local function componentPresent(native,...)
 local args=table.pack(...);args.n=args.n+1;args[args.n]=Citizen.ResultAsInteger()
 local ok,value=pcall(Citizen.InvokeNative,native,table.unpack(args,1,args.n))
 if not ok then return nil end
 return truth(value)
end
local function applyPedAppearance(s)
 for _,v in ipairs(s.appearance or {}) do
  local ok,err=pcall(Citizen.InvokeNative,0x74C9090FDD1BB48E,s.ped,v.hash,s.hash,true)
  if not ok then log('Cosmetic ped '..v.key..': '..tostring(err)) end
 end
end
local function inspectAppearance(s,verbose)
 local obj=appearanceObject(s)
 if obj==0 then return false end
 local good,missing,unknown=0,0,0
 for _,v in ipairs(s.appearance or {}) do
  local pedHas=componentPresent(0xBBC67A6F965C688A,s.ped,v.hash,s.hash)
  local objHas=componentPresent(0x76A18844E743BF91,obj,v.hash)
  if objHas==true then good=good+1 elseif objHas==false then missing=missing+1 else unknown=unknown+1 end
  if verbose then log(('Appearance %s (%s): ped=%s object=%s'):format(v.key,tostring(v.hash),tostring(pedHas),tostring(objHas))) end
 end
 if verbose then log(('Appearance serial %s entity %s: %d retained / %d missing / %d unknown'):format(s.serial,obj,good,missing,unknown)) end
 return missing==0 and unknown==0
end
local function restoreAppearance(s)
 if not s.appearance or #s.appearance==0 then return end
 CreateThread(function()
  -- Match VORP's ped-only, one-shot restoration after equip settles.
  -- Reapplying to a held render object can rebuild it and trigger a draw loop.
  Wait(1000)
  local deadline=GetGameTimer()+4000
  while active==s and validPed(s) and appearanceObject(s)==0 and GetGameTimer()<deadline do Wait(100) end
  if appearanceObject(s)==0 then return end
  local def=R.models[s.item]
  local groups=def and FrontierAppearanceGroups[def.model:upper()] or {}
  local removed=0
  -- Clear only conflicting cosmetic variants within the selected regions.
  -- Never remove functional components or touch another equipped weapon.
  for _,v in ipairs(s.appearance) do
   for _,h in ipairs(groups[v.key] or {}) do
    if h~=v.hash and componentPresent(0xBBC67A6F965C688A,s.ped,h,s.hash)==true then
     local ok,err=pcall(Citizen.InvokeNative,0x19F70C4D80494FF8,s.ped,h,s.hash)
     if ok then removed=removed+1 else log('Cosmetic removal: '..tostring(err)) end
    end
   end
  end
  Wait(500)
  if active~=s or not validPed(s) then return end
  -- VORP writes the customization to the ped's weapon, not the held object.
  applyPedAppearance(s)
  log(('One-shot appearance restore: %d selections, %d conflicts cleared, serial %s'):format(#s.appearance,removed,s.serial))
  Wait(1500)
  if active==s and validPed(s) then inspectAppearance(s,true) end
 end)
end
RegisterCommand('frontierappearance',function()
 local s=active
 if not s or not held(s) then notice('Draw the crafted weapon first.');return end
 if not s.appearance or #s.appearance==0 then notice('No saved cosmetic selections for this weapon.');return end
 inspectAppearance(s,true)
 notice('Appearance diagnostics printed to F8.')
end,false)
local function removeNative(s)
 if not s or not s.created or not DoesEntityExist(s.ped) then return end
 -- Native projection belongs to Frontier; only remove a model we granted.
 -- Capture remaining ammunition before calling this function.
 local ok,err=pcall(function()
  if held(s) then SetCurrentPedWeapon(s.ped,joaat('WEAPON_UNARMED'),false,0,false,false) end
  RemoveWeaponFromPed(s.ped,s.hash,true,0)
 end)
 if not ok then log('Native removal error: '..tostring(err)) end
 -- Ammo survives weapon removal. Clear the pool independently even if
 -- the detach native failed. Only this Frontier-created model is touched.
 trimAmmo(s.ped,s.ammo,0)
 residual[s.hash]=s
end
local function cleanResidual(p)
 -- A native removal can complete asynchronously. Retry only our own known
 -- models, never clear arbitrary legacy equipment or grant extra ammunition.
 for hash,s in pairs(residual) do
  if s.ped~=p then residual[hash]=nil
  else
   local ok,has=pcall(HasPedGotWeapon,p,hash,0,false)
   local ammo=count(s)
   if not ok then return false end
   if truth(has) or ammo>0 or held(s) then
    removeNative(s)
    local checked,still=pcall(HasPedGotWeapon,p,hash,0,false)
    if not checked or truth(still) or count(s)>0 or held(s) then return false end
   end
   s.created=false;residual[hash]=nil
  end
 end
 return true
end
function W.active() return active~=nil or draw~=nil or release~=nil end
exports('IsPersistentWeaponActive',W.active)
-- Presentation only: live clip from the native, inventory reserve from the server.
exports('GetHudWeapon',function()
 local s=active
 if not validPed(s) or not held(s) then return nil end
 local d=R.models[s.item]
 return {serial=s.serial,name=d and d.name or 'Firearm',loaded=clip(s),capacity=s.capacity,nativeReserve=math.max(0,count(s)-clip(s)),reloading=reload~=nil}
end)
function W.busy() return draw~=nil or release~=nil end
function W.cancelReload()
 if reload and active and not reload.cancelled then
  reload.cancelled=true;TriggerServerEvent(E..'weaponCancelReload',active.lease,reload.request)
 end
end
local function reset(reason)
 local s=active
 active,draw,reload=nil,nil,nil
 if s then removeNative(s) end
 if release then local cb=release.callback;release=nil;if cb then cb(false) end end
 if reason then notice(reason) end
end
local function abandon(reason)
 local s=active or (release and release.state)
 -- Remove the native projection before releasing the durable lease. Do not
 -- use ammo read after death: the engine may already have cleared the pool.
 reset(reason)
 if s then TriggerServerEvent(E..'weaponAbandon',s.lease) end
end
local function sendRelease(q)
 TriggerServerEvent(E..'weaponRelease',q.state.lease,q.version,q.remaining)
end
local clearDutyLasso
function W.holster(callback)
 if clearDutyLasso then clearDutyLasso() end
 if release or draw then if callback then callback(false) end;return end
 if not active then if callback then callback(true) end;return end
 W.cancelReload()
 local s=active
 local remaining=s.created and math.min(s.upper,count(s)) or s.upper
 active=nil;reload=nil
 removeNative(s)
 release={state=s,version=s.version,remaining=remaining,callback=callback,started=GetGameTimer()}
 sendRelease(release)
end
RegisterNetEvent(E..'weaponReleaseResult',function(token,ok,reason)
 if source~=65535 or not release or release.state.lease~=token then return end
 local q=release
 if ok then release=nil;if q.callback then q.callback(true) end;return end
 if (reason=='busy' or reason=='conflict' or reason=='database_error') and GetGameTimer()-q.started<4500 then
  SetTimeout(350,function() if release==q then sendRelease(q) end end)
 else abandon('Could not save holstered ammunition: '..tostring(reason)) end
end)
local function startDraw(token,slot)
 if not LocalPlayer.state.IsInSession or not token or draw or release or active then return end
 if legacyRunning() then notice('Legacy inventory is still running. Frontier firearm cutover required.');return end
 local p=PlayerPedId()
 if deadPed(p) then return end
 if not cleanResidual(p) then notice('Native holster is still settling. Retry after the animation.');return end
 -- Reject unknown native weapons instead of deleting them.
 for _,d in pairs(R.models) do
  local ok,has=pcall(HasPedGotWeapon,p,joaat(d.model),0,false)
  local ammo=tonumber(GetPedAmmoByType(p,joaat(d.nativeAmmo))) or 0
  if not ok or truth(has) or ammo>0 then
   notice(('Unexpected native equipment: %s owned=%s, ammo=%d. Reconnect after the legacy inventory cutover.'):format(d.model,tostring(has),ammo));return
  end
 end
 local request=nextRequest()
 draw={request=request,ped=p,started=GetGameTimer()}
 TriggerServerEvent(E..'weaponDraw',token,slot,request)
end
function W.select(token,slot)
 if W.busy() then return end
 if active and active.slot==slot then W.holster();return end
 W.holster(function(ok) if ok then startDraw(token,slot) end end)
end
RegisterNetEvent(E..'weaponDrawResult',function(request,ok,data,msg)
 if source~=65535 then return end
 if not draw or request~=draw.request then
  if ok and type(data)=='table' then TriggerServerEvent(E..'weaponAbandon',data.lease) end
  return
 end
 local q=draw;draw=nil
 if not ok then notice(msg or 'Draw refused.');return end
 local d=type(data)=='table' and R.models[data.item]
 if legacyRunning() or not d or q.ped~=PlayerPedId() or not LocalPlayer.state.IsInSession or deadPed(q.ped) then
  if data and data.lease then TriggerServerEvent(E..'weaponAbandon',data.lease) end
  return
 end
 local s={ped=q.ped,slot=data.slot,item=data.item,lease=data.lease,serial=data.serial,version=data.version,
  upper=data.rounds,hash=joaat(d.model),ammo=joaat(d.nativeAmmo),capacity=d.capacity,created=false,appearance=appearanceList(data.components)}
 active=s
 local success,err=pcall(function()
  if truth(HasPedGotWeapon(s.ped,s.hash,0,false)) or GetPedAmmoByType(s.ped,s.ammo)>0 then error('Native equipment changed during draw') end
  GiveWeaponToPed(s.ped,s.hash,0,false,false,0,false,0.5,1.0,0,false,0.0,false)
  s.created=true
  if not truth(HasPedGotWeapon(s.ped,s.hash,0,false)) then error('Native grant failed') end
  SetAmmoTypeForPedWeapon(s.ped,s.hash,s.ammo)
  SetCurrentPedWeapon(s.ped,s.hash,true,0,false,false)
  -- The engine may initialize a new weapon with ammunition of its own.
  -- Strip that first, then grant only rounds checked out by the server.
  if not trimAmmo(s.ped,s.ammo,0) then error('Native starting ammunition did not clear') end
  if s.upper>0 then
   AddAmmoToPedByType(s.ped,s.ammo,s.upper,0)
   if type(SetAmmoInClip)=='function' then pcall(SetAmmoInClip,s.ped,s.hash,s.upper) end
   if clip(s)==0 and count(s)>0 then MakePedReload(s.ped) end
  end
  if count(s)>s.upper and not trimAmmo(s.ped,s.ammo,s.upper) then error('Native ammo exceeds server allowance') end
 end)
 if not success then
  log(tostring(err));W.holster();notice('Could not draw native weapon.');return
 end
 lastReport=GetGameTimer()+750
 restoreAppearance(s)
 if data.crafted and type(data.components)~='table' then log('Crafted weapon has no saved appearance: '..s.serial) end
 log(('Drew %s | serial %s | checked out %d'):format(d.model,s.serial,s.upper))
end)
RegisterNetEvent(E..'weaponReset',function(reason)
 if source==65535 then reset(W.active() and reason or nil) end
end)
RegisterNetEvent(E..'weaponReloadWait',function(token,request,from,delay)
 if source~=65535 or not active or active.lease~=token or not reload or reload.request~=request then return end
 if from=='satchel' and not reload.cancelled then notice('Retrieving satchel ammunition…') end
end)
local function animate(s)
 if not held(s) then return end
 MakePedReload(s.ped)
 SetTimeout(250,function() if active==s and held(s) and not truth(IsPedReloading(s.ped)) and clip(s)<count(s) then TaskReloadWeapon(s.ped,false) end end)
end
RegisterNetEvent(E..'weaponReloadResult',function(token,request,ok,version,amount,reason)
 if source~=65535 or not active or active.lease~=token or not reload or reload.request~=request then return end
 local s=active;local q=reload;reload=nil
 if not ok then if not q.cancelled then notice(reason or 'Reload refused.') end;return end
 if version~=s.version+1 or not R.integer(amount,1,s.capacity) then abandon('Invalid reload response.');return end
 s.version=version;s.upper=q.remaining+amount
 if not validPed(s) then abandon('Character changed during reload.');return end
 -- The server already debited these rounds. A cancelled animation can leave
 -- prepaid native reserve; it is loaded on the next R without a second debit.
 local before=count(s)
 SetAmmoTypeForPedWeapon(s.ped,s.hash,s.ammo)
 AddAmmoToPedByType(s.ped,s.ammo,amount,0)
 local actual=math.max(0,count(s)-before)
 if actual~=amount then log(('Native accepted %d of %d paid rounds'):format(actual,amount)) end
 lastReport=GetGameTimer()+750
 if not q.cancelled and held(s) and not W.wheelOpen and not IsNuiFocused() and not IsPauseMenuActive() then animate(s) end
end)
local function requestReload(s)
 if reload or truth(IsPedReloading(s.ped)) then return end
 local n=count(s);local c=clip(s)
 if n>s.upper then abandon('Unexpected native ammo pool; weapon isolated.');return end
 if c>=s.capacity then return end
 if n>c then animate(s);return end
 if n>=s.capacity then return end
 local request=nextRequest()
 reload={request=request,remaining=n,started=GetGameTimer(),cancelled=false}
 s.upper=n
 TriggerServerEvent(E..'weaponReload',s.lease,request,s.version,n)
end
function W.decorate(guns)
 if not guns or not active then return guns end
 for _,row in ipairs(guns) do if row.serial==active.serial then row.loaded=clip(active);row.equipped=held(active) end end
 return guns
end
RegisterCommand('frontierweaponstatus',function()
 if active then notice(('Serial %s | clip %d | native total %d | server allowance %d | reload pending %s'):format(active.serial,clip(active),count(active),active.upper,tostring(reload~=nil)))
 else notice('No persistent firearm drawn.') end
 local p=PlayerPedId()
 for _,d in pairs(R.models) do
  local ok,has=pcall(HasPedGotWeapon,p,joaat(d.model),0,false)
  notice(('%s | native owned=%s | ammo=%s'):format(d.model,ok and tostring(has) or 'native error',tostring(GetPedAmmoByType(p,joaat(d.nativeAmmo)))))
 end
end,false)
RegisterCommand('frontierweaponholster',function() W.holster() end,false)
-- Explicit recovery for residue left by previous builds after resource restart.
-- Never change persistent item/round balances, or remove an owned native gun.
RegisterCommand('frontierweaponclearresidue',function(_,args)
 if W.active() or legacyRunning() or not LocalPlayer.state.IsInSession then notice('Holster first; legacy inventory must be stopped.');return end
 local model=args[1]=='revolver' and R.models.weapon_cattleman or args[1]=='repeater' and R.models.weapon_lancaster
 if not model then notice('Usage: /frontierweaponclearresidue revolver|repeater');return end
 local p=PlayerPedId()
 if p==0 or truth(IsEntityDead(p)) or GetPedCurrentHeldWeapon(p)~=joaat('WEAPON_UNARMED') then notice('Stand unarmed before clearing residue.');return end
 for _,d in pairs(R.models) do
  local ok,has=pcall(HasPedGotWeapon,p,joaat(d.model),0,false)
  if not ok or truth(has) then notice('A supported native gun still exists; no ammo removed.');return end
 end
 local ammo=joaat(model.nativeAmmo)
 local clean=trimAmmo(p,ammo,0)
 notice(clean and 'Native ammo residue cleared; inventory ammunition unchanged.' or 'Native ammo residue remains. Check F8.')
end,false)
local reloadControl=joaat('INPUT_RELOAD')
CreateThread(function()
 while true do
  Wait(W.active() and 0 or 100)
  local now=GetGameTimer()
  if draw and (now-draw.started>5000 or draw.ped~=PlayerPedId() or not LocalPlayer.state.IsInSession or deadPed(draw.ped)) then local q=draw;draw=nil;TriggerServerEvent(E..'weaponAbortDraw',q.request);notice('Weapon draw interrupted.') end
  if release and now-release.started>6000 then abandon('Holster response timed out.') end
  local s=active
  if s then
   if legacyRunning() then abandon('Legacy inventory started; Frontier firearm disabled.')
   elseif not validPed(s) then abandon('Character or death state changed.')
   elseif not truth(HasPedGotWeapon(s.ped,s.hash,0,false)) then abandon('Native weapon was removed.')
   else
    local menu=W.wheelOpen or IsNuiFocused() or IsPauseMenuActive()
    if reload and (menu or not held(s)) then W.cancelReload() end
    if reload and now-reload.started>6500 then abandon('Reload response timed out.')
    elseif active==s then
     if held(s) then
      DisableControlAction(0,reloadControl,true)
      if reload then
       DisableControlAction(0,0x07CE1E61,true)
       if type(DisablePlayerFiring)=='function' then DisablePlayerFiring(PlayerId(),true) end
      elseif not menu and IsDisabledControlJustPressed(0,reloadControl) then requestReload(s) end
     end
     if not reload and now-lastReport>=250 then
      lastReport=now
      local n=count(s)
      if n>s.upper then abandon('Unexpected native ammunition; weapon isolated.')
      else s.upper=n;TriggerServerEvent(E..'weaponReport',s.lease,s.version,n) end
     end
    end
   end
  end
 end
end)
AddEventHandler('onClientResourceStop',function(r)
 if r==GetCurrentResourceName() or r=='frontier_inventory' then
  if active then
   local s=active;local n=math.min(s.upper,count(s))
   TriggerServerEvent(E..'weaponRelease',s.lease,s.version,n)
  end
  reset()
 end
end)
-- VORP's terminal death event supplements the frame-level death check.
-- Unconsciousness is not native death and must not refund a live weapon.
AddEventHandler('vorp_core:Client:OnPlayerDeath',function()
 if active or release then abandon('Character died; recovering ammunition.')
 elseif draw then local q=draw;draw=nil;TriggerServerEvent(E..'weaponAbortDraw',q.request) end
end)
AddEventHandler('vorp:SelectedCharacter',function() if W.active() then abandon('Character changed.') end;residual={} end)
-- The lasso is a temporary duty tool, never a firearm/ammunition checkout.
-- Use the same holster barrier before projecting it, and remove only our own grant.
local lawPed,lawSeq,lawPending,lawUntil,lawRenew=nil,0,false,0,0
local lawHash=joaat('WEAPON_LASSO')
local function truthLaw(v)return v==true or v==1 end
clearDutyLasso=function()
 if lawPed and DoesEntityExist(lawPed) then
  pcall(RemoveWeaponFromPed,lawPed,lawHash,false,false)
  if GetPedCurrentHeldWeapon(lawPed)==lawHash then pcall(SetCurrentPedWeapon,lawPed,joaat('WEAPON_UNARMED'),false,0,false,false) end
 end
 if lawPed or lawPending then TriggerServerEvent('frontier_sheriff:lassoRelease') end
 lawPed=nil;lawPending=false;lawUntil=0;lawRenew=0
end
AddEventHandler('frontier_wheel:releaseDutyLasso',function()clearDutyLasso()end)
local function requestLawLasso()
 lawSeq=lawSeq%2147483646+1;lawPending=true
 TriggerServerEvent('frontier_sheriff:lassoRequest',lawSeq)
end
RegisterCommand('lawlasso',function()
 if lawPed or lawPending then clearDutyLasso();return end
 if GetResourceState('frontier_sheriff')~='started' or not LocalPlayer.state.IsInSession or IsNuiFocused() then return end
 W.holster(function(ok)if ok then TriggerServerEvent(E..'holsterTool');requestLawLasso();lawUntil=GetGameTimer()+5000 end end)
end,false)
RegisterNetEvent('frontier_sheriff:lassoGrant',function(seq,ok)
 if source~=65535 or seq~=lawSeq or not lawPending then return end
 lawPending=false
 if not ok or not LocalPlayer.state.IsInSession or W.active() then clearDutyLasso();notice('Duty lasso not available.');return end
 local p=PlayerPedId()
 if lawPed and lawPed~=p then clearDutyLasso();return end
 if not lawPed then
  local known,has=pcall(HasPedGotWeapon,p,lawHash,0,false)
  if not known or truthLaw(has) then notice('Native lasso already present; holster legacy equipment first.');clearDutyLasso();return end
  lawPed=p
  local granted=pcall(Citizen.InvokeNative,0x5E3BDDBCB83F3D84,p,lawHash,0,true,false,0,false,0.0,1.0,0,false,0.0,false)
  local checked,owns=pcall(HasPedGotWeapon,p,lawHash,0,false)
  if not granted or not checked or not truthLaw(owns) then clearDutyLasso();notice('Native lasso grant failed.');return end
  pcall(SetCurrentPedWeapon,p,lawHash,true,0,false,false)
  notice('Duty lasso ready. Use /lawlasso or Unarmed to put it away.')
 end
 lawUntil=GetGameTimer()+14000;lawRenew=GetGameTimer()+8000
end)
RegisterNetEvent('frontier_sheriff:dutyHint',function(on)if source==65535 and on~=true then clearDutyLasso()end end)
CreateThread(function()
 while true do
  if lawPed or lawPending then
   local now=GetGameTimer()
   if not LocalPlayer.state.IsInSession or GetResourceState('frontier_sheriff')~='started' or now>=lawUntil or lawPed and (PlayerPedId()~=lawPed or deadPed(lawPed)) then clearDutyLasso()
   elseif lawPed and not lawPending and now>=lawRenew then requestLawLasso()end
  end
  Wait((lawPed or lawPending) and 500 or 1500)
 end
end)
AddEventHandler('onClientResourceStop',function(r)if r==GetCurrentResourceName() or r=='frontier_sheriff' or r=='frontier_inventory' then clearDutyLasso()end end)
