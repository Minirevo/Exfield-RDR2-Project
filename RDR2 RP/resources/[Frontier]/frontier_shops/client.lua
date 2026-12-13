local C=ShopConfig
local E='frontier_shops:'
local opened,ticket,requested=false,nil,nil
local peds,attempts,markers={},{},{}
local serviceMarkers=GetResourceKvpInt('frontierServiceMarkersHidden')~=1
AddEventHandler('frontier_character:markerPreference',function(key,on)
 if key~='shops' or type(on)~='boolean' then return end
 serviceMarkers=on;SetResourceKvpInt('frontierServiceMarkersHidden',on and 0 or 1)
end)

local reacting={}
local function townId(id)return id=='stdenis' and 'saintdenis' or id end
local function raided(id)local a=GlobalState.frontierOutlawRaids or {};local b=GlobalState.frontierEventShopRaids or {};return a[townId(id)]==true or b[townId(id)]==true end
local function intimidated(id)local a=GlobalState.frontierOutlawThreats or {};return a[townId(id)]==true end
-- Client-local ped handle; callers must never send this handle as authoritative network identity.
exports('GetIntimidationTarget',function(town)
 local caller=GetInvokingResource();if caller~='frontier_outlaw' and caller~='frontier_events' then return nil end
 local id=town=='saintdenis' and 'stdenis' or town
 local site=C.sites[id];local ped=peds[id]
 if site and ped and DoesEntityExist(ped) then return ped end
end)
local function close()
 if ticket then TriggerServerEvent(E..'close',ticket) end
 opened=false;ticket=nil;requested=nil;SetNuiFocus(false,false);SendNUIMessage({type='close'})
end
local function near()
 local p=GetEntityCoords(PlayerPedId());local id,best
 for k,s in pairs(C.sites) do local n=(p.x-s.x)^2+(p.y-s.y)^2+(p.z-s.z)^2;if n<=C.reach^2 and (not best or n<best) then id,best=k,n end end
 return id
end
local function open()
 if opened then return end
 local id=near();if id and (raided(id) or intimidated(id)) then return end;if not id then if GetResourceState('frontier_hud')=='started' then TriggerEvent('frontier_hud:notify','Shop',tostring('Visit a shop counter.')) else TriggerEvent('chat:addMessage',{args={'Shop','Visit a shop counter.'}}) end;return end
 requested=GetGameTimer();TriggerServerEvent(E..'open',id)
end
RegisterCommand('shop',open,false)
RegisterNetEvent(E..'view',function(d)
 if source~=65535 or (not opened and (not requested or GetGameTimer()-requested>15000)) then return end
 opened=true;requested=nil;ticket=d.ticket;SetNuiFocus(true,true);SendNUIMessage({type='view',data=d})
end)
RegisterNetEvent(E..'notice',function(m)
 if source~=65535 then return end
 if opened then SendNUIMessage({type='notice',message=m}) else if GetResourceState('frontier_hud')=='started' then TriggerEvent('frontier_hud:notify','Shop',tostring(m)) else TriggerEvent('chat:addMessage',{args={'Shop',m}}) end end
end)
RegisterNetEvent(E..'close',function() if source==65535 then close() end end)
RegisterNUICallback('close',function(_,cb)close();cb({ok=true})end)
RegisterNUICallback('refresh',function(_,cb)if opened then TriggerServerEvent(E..'refresh',ticket) end;cb({ok=opened})end)
RegisterNUICallback('checkout',function(d,cb)
 if opened and ticket and type(d)=='table' then TriggerServerEvent(E..'checkout',ticket,d.mode,d.lines);cb({ok=true}) else cb({ok=false}) end
end)
RegisterNUICallback('farmOrder',function(d,cb)
 if opened and ticket and type(d)=='table' then TriggerServerEvent(E..'farmOrder',ticket,d);cb({ok=true}) else cb({ok=false}) end
end)
local prompt,group
AddEventHandler('frontier_interaction:shop',function()if not opened and not IsNuiFocused() then open() end end)
CreateThread(function()
 while true do
  local list={}
  if not opened and LocalPlayer.state.IsInSession and not IsNuiFocused() and (not requested or GetGameTimer()-requested>1500) then
   local id=near();local p=id and C.sites[id]
   if p and not raided(id) and not intimidated(id) then list[1]={id=id,x=p.x,y=p.y,z=p.z,range=C.reach,label=p.name,detail='Browse shop',icon='shop',event='frontier_interaction:shop'} end
  end
  exports.frontier_interaction:Publish(list);Wait(200)
 end
end)
local function remove(id) reacting[id]=nil;local p=peds[id];if p and DoesEntityExist(p) then DeleteEntity(p) end;peds[id]=nil end
local function spawn(id,s)
 if peds[id] and DoesEntityExist(peds[id]) then return end
 if attempts[id] and GetGameTimer()-attempts[id]<12000 then return end
 attempts[id]=GetGameTimer()
 local n=s.npc
 for _,model in ipairs({n.model,'S_M_M_UNIBUTCHERS_01'}) do
  local hash=joaat(model);RequestModel(hash,false);local deadline=GetGameTimer()+5000
  while not HasModelLoaded(hash) and GetGameTimer()<deadline do Wait(50) end
  if HasModelLoaded(hash) then
   RequestCollisionAtCoord(n.x+0.0,n.y+0.0,n.z+0.0)
   local p=CreatePed(hash,n.x+0.0,n.y+0.0,n.z+0.0,n.h+0.0,false,false,false,false)
   local untilAt=GetGameTimer()+3000
   while p and p~=0 and not DoesEntityExist(p) and GetGameTimer()<untilAt do Wait(50) end
   if p and p~=0 and DoesEntityExist(p) then
    peds[id]=p
    pcall(SetEntityAsMissionEntity,p,true,true)
    pcall(Citizen.InvokeNative,0x283978A15512B2FE,p,true)
    -- VORP stores place the ped on the counter's streamed ground before freezing.
    exports.frontier_lib:GroundStaticPed(p,n.x,n.y,n.z)
    pcall(SetEntityCanBeDamaged,p,false);pcall(SetEntityInvincible,p,true);pcall(SetBlockingOfNonTemporaryEvents,p,true)
    pcall(TaskStandStill,p,-1);pcall(FreezeEntityPosition,p,true)
    SetModelAsNoLongerNeeded(hash);return
   end
  end
  SetModelAsNoLongerNeeded(hash)
 end
 print('[frontier_shops] NPC spawn failed: '..id)
end
CreateThread(function()
 while true do
  if LocalPlayer.state.IsInSession then
   local p=GetEntityCoords(PlayerPedId())
   for id,s in pairs(C.sites) do
    if (p.x-s.x)^2+(p.y-s.y)^2+(p.z-s.z)^2<=C.stream^2 then local ok,err=pcall(spawn,id,s);if not ok then print('[frontier_shops] '..id..': '..tostring(err)) end
    else remove(id);attempts[id]=nil end
   end
  else for id in pairs(peds) do remove(id) end end
  Wait(1500)
 end
end)
CreateThread(function()
 while true do
  for id,ped in pairs(peds)do
   if DoesEntityExist(ped) then
    local active=raided(id) or intimidated(id)
    if active and not reacting[id] then
     reacting[id]=true
     if opened and near()==id then close()end
     -- Local cosmetic reaction only; no native task is authoritative.
     pcall(ClearPedTasks,ped)
     local ok=false;if type(TaskHandsUp)=='function' then ok=pcall(TaskHandsUp,ped,-1,0,-1,true)end
     if not ok then pcall(Citizen.InvokeNative,0xF2EAB31979A7F910,ped,-1,0,-1,true)end
    elseif not active and reacting[id] then
     reacting[id]=nil;pcall(ClearPedTasks,ped);pcall(TaskStandStill,ped,-1)
    end
   end
  end
  Wait(500)
 end
end)
CreateThread(function()
 while true do
  if not serviceMarkers then for id,b in pairs(markers)do pcall(RemoveBlip,b);markers[id]=nil end
  elseif NetworkIsPlayerActive(PlayerId()) then
   for id,s in pairs(C.sites) do
    if not markers[id] or not DoesBlipExist(markers[id]) then
     local ok,err=pcall(function()
      local b=BlipAddForCoords(1664425300,s.x+0.0,s.y+0.0,s.z+0.0)
      if not b or b==0 then return end
      markers[id]=b;SetBlipSprite(b,s.sprite,false);BlipAddModifier(b,joaat('BLIP_MODIFIER_MP_COLOR_32'));SetBlipName(b,s.name)
     end)
     if not ok then print('[frontier_shops] Marker '..id..': '..tostring(err)) end
    end
   end
  end
  Wait(10000)
 end
end)
AddEventHandler('onClientResourceStop',function(r)
 if r~=GetCurrentResourceName() then return end
 close();if prompt then UiPromptDelete(prompt) end
 for id in pairs(peds) do remove(id) end
 for _,b in pairs(markers) do if DoesBlipExist(b) then RemoveBlip(b) end end
end)

-- Nearby wholesale counters may share this existing clerk, but keep their own interaction.
exports('SharesClerkAt',function(x,y,z)
 if GetInvokingResource()~='frontier_market' then return false end
 for _,site in pairs(C.sites)do local n=site.npc
  if n and (x-n.x)^2+(y-n.y)^2<1.65^2 and math.abs(z-n.z)<1.6 then return true end
 end
 return false
end)
