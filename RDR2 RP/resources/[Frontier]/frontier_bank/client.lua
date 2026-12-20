local C=FrontierBankConfig
local E='frontier_bank:'
local opened,ticket,view=false,nil,nil
local requestedTab,requestedScope,requestAt
local npcs,blips={},{}
local serviceMarkers=GetResourceKvpInt('frontierServiceMarkersHidden')~=1
AddEventHandler('frontier_character:markerPreference',function(key,on)
 if key~='bank' or type(on)~='boolean' then return end
 serviceMarkers=on;SetResourceKvpInt('frontierServiceMarkersHidden',on and 0 or 1)
end)

local reacting={}
local function threatened(id)local a=GlobalState.frontierOutlawThreats or {};return a['bank_'..id]==true or (GlobalState.frontierOutlawRaids or {})['bank_'..id]==true end
exports('GetIntimidationTarget',function(site)
 if GetInvokingResource()~='frontier_outlaw' or type(site)~='string' then return nil end
 local id=site:match('^bank_(.+)$');local ped=id and npcs[id]
 if ped and DoesEntityExist(ped) then return ped end
end)
local function nearest()
 local p=GetEntityCoords(PlayerPedId())
 local best,score
 for k,b in pairs(C.branches)do local d=(p.x-b.x)^2+(p.y-b.y)^2+(p.z-b.z)^2;if d<=C.reach^2 and (not score or d<score) then best,score=k,d end end
 return best
end
local function close()
 if ticket then TriggerServerEvent(E..'close',ticket)end
 opened=false;ticket=nil;view=nil;SetNuiFocus(false,false);SetNuiFocusKeepInput(false);SendNUIMessage({type='close'})
end
local function open(tab,scope)local id=nearest();if id and threatened(id) then return end;if not opened and not IsNuiFocused() and LocalPlayer.state.IsInSession then requestedTab=tab;requestedScope=scope;requestAt=GetGameTimer();TriggerServerEvent(E..'open')end end
RegisterCommand('bank',function()open()end,false)
RegisterCommand('licenses',function()open('licenses')end,false)
AddEventHandler('frontier_bank:openLicenses',function(scope)open('licenses',type(scope)=='string' and scope or nil)end)
AddEventHandler('frontier_interaction:bankDesk',function()open()end)
RegisterNetEvent(E..'view',function(data)
 if source~=65535 then return end
 if not opened and (not requestAt or GetGameTimer()-requestAt>15000 or IsNuiFocused()) then TriggerServerEvent(E..'close',data.ticket);return end
 opened=true;ticket=data.ticket;view=data;SetNuiFocus(true,true);SendNUIMessage({type='view',data=data,initialTab=requestedTab,initialScope=requestedScope});requestedTab=nil;requestedScope=nil;requestAt=nil
end)
RegisterNetEvent(E..'notice',function(msg)
 if source~=65535 then return end
 if opened then SendNUIMessage({type='notice',message=msg})elseif GetResourceState('frontier_hud')=='started' then TriggerEvent('frontier_hud:notify','Bank',tostring(msg)) else FrontierChat({args={'Frontier Bank',tostring(msg)}})end
end)
RegisterNetEvent(E..'recipient',function(data)if source==65535 and opened then SendNUIMessage({type='recipient',data=data})end end)
RegisterNetEvent(E..'close',function()if source==65535 then close()end end)
RegisterNUICallback('close',function(_,cb)close();cb({ok=true})end)
RegisterNUICallback('action',function(d,cb)
 if not opened or not ticket or type(d)~='table' then cb({ok=false});return end
 TriggerServerEvent(E..'action',ticket,d);cb({ok=true})
end)
CreateThread(function()
 while true do
  if serviceMarkers and LocalPlayer.state.IsInSession then
   for id,b in pairs(C.branches)do
    if not blips[id] or not DoesBlipExist(blips[id]) then
     local ok,blip=pcall(BlipAddForCoords,1664425300,b.x,b.y,b.z)
     if ok and blip and blip~=0 then blips[id]=blip;pcall(SetBlipSprite,blip,-2128054417,false);pcall(FrontierBlipName,blip,b.name..' Bank')end
    end
   end
  else for id,b in pairs(blips)do pcall(RemoveBlip,b);blips[id]=nil end end
  local p=GetEntityCoords(PlayerPedId())
  for id,b in pairs(C.branches)do
   local dist=(p.x-b.x)^2+(p.y-b.y)^2+(p.z-b.z)^2
   if npcs[id] and not DoesEntityExist(npcs[id]) then npcs[id]=nil;reacting[id]=nil end
   if LocalPlayer.state.IsInSession and dist<3600 and not npcs[id] then
    local h=joaat('S_M_M_BankClerk_01');RequestModel(h,false)
    local deadline=GetGameTimer()+3000
    while not HasModelLoaded(h) and GetGameTimer()<deadline do Wait(50)end
    if HasModelLoaded(h) then
     local n=b.npc;local ok,ped=pcall(CreatePed,h,n[1],n[2],n[3],n[4],false,false,false,false)
     if ok and ped and DoesEntityExist(ped) then npcs[id]=ped;pcall(SetEntityAsMissionEntity,ped,true,true);pcall(Citizen.InvokeNative,0x283978A15512B2FE,ped,true);SetEntityInvincible(ped,true);SetBlockingOfNonTemporaryEvents(ped,true);exports.frontier_lib:GroundStaticPed(ped,n[1],n[2],n[3]);FreezeEntityPosition(ped,true)end
     SetModelAsNoLongerNeeded(h)
    end
   elseif (dist>6400 or not LocalPlayer.state.IsInSession) and npcs[id] then DeleteEntity(npcs[id]);npcs[id]=nil;reacting[id]=nil end
  end
  Wait(1500)
 end
end)
CreateThread(function()
 while true do
  local id=nearest();if opened and (not LocalPlayer.state.IsInSession or view.branch and (id~=view.branch or threatened(id)))then close()end
  for branch,ped in pairs(npcs)do if DoesEntityExist(ped) then
   local active=threatened(branch)
   if active and not reacting[branch] then
    reacting[branch]=true;pcall(ClearPedTasks,ped)
    local ok=false;if type(TaskHandsUp)=='function' then ok=pcall(TaskHandsUp,ped,-1,0,-1,true)end
    if not ok then pcall(Citizen.InvokeNative,0xF2EAB31979A7F910,ped,-1,0,-1,true)end
   elseif not active and reacting[branch] then reacting[branch]=nil;pcall(ClearPedTasks,ped);pcall(TaskStandStill,ped,-1)end
  end end
  local list={}
  if id and not threatened(id) and not opened and not IsNuiFocused() and LocalPlayer.state.IsInSession then local b=C.branches[id];list[1]={id=id,x=b.x,y=b.y,z=b.z,range=C.reach,label=b.name..' National Bank',detail='Accounts · licenses · loans · safe deposit',icon='bank',priority=1,event='frontier_interaction:bankDesk'}end
  exports.frontier_interaction:Publish(list);Wait(200)
 end
end)
AddEventHandler('onClientResourceStop',function(n)if n==GetCurrentResourceName()then close();for _,p in pairs(npcs)do DeleteEntity(p)end;for _,b in pairs(blips)do RemoveBlip(b)end end end)
