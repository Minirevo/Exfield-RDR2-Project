
local depots,peds,blips,attempts={},{},{},{}
local prompt,group
local function remove(id)local p=peds[id];if p and DoesEntityExist(p) then DeleteEntity(p) end;peds[id]=nil end
RegisterNetEvent('frontier_market:depotList',function(rows)
 if source~=65535 or type(rows)~='table' then return end
 depots={};local seen={}
 table.sort(rows,function(a,b)return a.id<b.id end)
 for _,d in ipairs(rows) do
  local key=('%0.1f:%0.1f:%0.1f'):format(d.x,d.y,d.z)
  if seen[key] then seen[key].name=seen[key].name..' / '..d.name else seen[key]=d;depots[#depots+1]=d end
 end
 for _,d in ipairs(depots) do
  if not blips[d.id] then
   local ok,b=pcall(BlipAddForCoords,1664425300,d.x+0.0,d.y+0.0,d.z+0.0)
   if ok and b and b~=0 then blips[d.id]=b;pcall(SetBlipSprite,b,1475879922,false);pcall(SetBlipName,b,d.name..' · Wholesale') end
  end
 end
end)
local function dist(p,d)return (p.x-d.x)^2+(p.y-d.y)^2+(p.z-d.z)^2 end
local function spawn(d)
 if peds[d.id] and DoesEntityExist(peds[d.id]) then return end
 if attempts[d.id] and GetGameTimer()-attempts[d.id]<15000 then return end
 attempts[d.id]=GetGameTimer()
 local h=joaat('S_M_M_UNIBUTCHERS_01');RequestModel(h,false);local deadline=GetGameTimer()+5000
 while not HasModelLoaded(h) and GetGameTimer()<deadline do Wait(50) end
 if HasModelLoaded(h) then
  RequestCollisionAtCoord(d.x+0.0,d.y+0.0,d.z+0.0)
  local p=CreatePed(h,d.x+0.0,d.y+0.0,d.z+0.0,0.0,false,false,false,false)
  if p and p~=0 then
   peds[d.id]=p;pcall(SetEntityAsMissionEntity,p,true,true);pcall(Citizen.InvokeNative,0x283978A15512B2FE,p,true)
   pcall(PlaceEntityOnGroundProperly,p,true);pcall(SetEntityCanBeDamaged,p,false);pcall(SetEntityInvincible,p,true);pcall(SetBlockingOfNonTemporaryEvents,p,true);pcall(FreezeEntityPosition,p,true)
  end
 end
 SetModelAsNoLongerNeeded(h)
end
CreateThread(function()
 group=GetRandomIntInRange(0,0xffffff);prompt=UiPromptRegisterBegin()
 UiPromptSetControlAction(prompt,0x760A9C6F);UiPromptSetText(prompt,VarString(10,'LITERAL_STRING','Open wholesale exchange'))
 UiPromptSetEnabled(prompt,true);UiPromptSetVisible(prompt,true);UiPromptSetStandardMode(prompt,true);UiPromptSetGroup(prompt,group,0);UiPromptRegisterEnd(prompt)
 local last=0
 while true do
  local sleep=400
  if LocalPlayer.state.IsInSession and not IsNuiFocused() then
   local p=GetEntityCoords(PlayerPedId());local nearest,best
   for _,d in ipairs(depots) do local n=dist(p,d);if n<=36 and (not best or n<best) then nearest,best=d,n end end
   if nearest then
    sleep=0;UiPromptSetActiveGroupThisFrame(group,VarString(10,'LITERAL_STRING',nearest.name),0,0,0,0)
    if UiPromptHasStandardModeCompleted(prompt,0) and GetGameTimer()-last>1500 then last=GetGameTimer();TriggerEvent('frontier_trade:openDepot',nearest.region,nearest.id) end
   end
  end
  Wait(sleep)
 end
end)
CreateThread(function()
 while true do
  if LocalPlayer.state.IsInSession then
   if #depots==0 then TriggerServerEvent('frontier_market:depotList') end
   local p=GetEntityCoords(PlayerPedId())
   for _,d in ipairs(depots) do if dist(p,d)<1600 then pcall(spawn,d) else remove(d.id);attempts[d.id]=nil end end
  else for id in pairs(peds) do remove(id) end end
  Wait(2000)
 end
end)
AddEventHandler('onClientResourceStop',function(r)
 if r~=GetCurrentResourceName() then return end
 if prompt then UiPromptDelete(prompt) end
 for id in pairs(peds) do remove(id) end
 for _,b in pairs(blips) do pcall(RemoveBlip,b) end
end)
