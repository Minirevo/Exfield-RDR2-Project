local C=FrontierBankConfig
local E='frontier_bank:'
local opened,ticket,view=false,nil,nil
local npcs,blips={},{}
local function nearest()
 local p=GetEntityCoords(PlayerPedId())
 for k,b in pairs(C.branches)do if (p.x-b.x)^2+(p.y-b.y)^2+(p.z-b.z)^2<=C.reach^2 then return k end end
end
local function close()
 if ticket then TriggerServerEvent(E..'close',ticket)end
 opened=false;ticket=nil;view=nil;SetNuiFocus(false,false);SetNuiFocusKeepInput(false);SendNUIMessage({type='close'})
end
local function open()if not opened and not IsNuiFocused() and LocalPlayer.state.IsInSession then TriggerServerEvent(E..'open')end end
RegisterCommand('bank',open,false)
AddEventHandler('frontier_interaction:bankDesk',open)
RegisterNetEvent(E..'view',function(data)
 if source~=65535 then return end
 if not opened and IsNuiFocused() then TriggerServerEvent(E..'close',data.ticket);return end
 opened=true;ticket=data.ticket;view=data;SetNuiFocus(true,true);SendNUIMessage({type='view',data=data})
end)
RegisterNetEvent(E..'notice',function(msg)
 if source~=65535 then return end
 if opened then SendNUIMessage({type='notice',message=msg})else TriggerEvent('chat:addMessage',{args={'Frontier Bank',tostring(msg)}})end
end)
RegisterNetEvent(E..'recipient',function(data)if source==65535 and opened then SendNUIMessage({type='recipient',data=data})end end)
RegisterNetEvent(E..'close',function()if source==65535 then close()end end)
RegisterNUICallback('close',function(_,cb)close();cb({ok=true})end)
RegisterNUICallback('action',function(d,cb)
 if not opened or not ticket or type(d)~='table' then cb({ok=false});return end
 TriggerServerEvent(E..'action',ticket,d);cb({ok=true})
end)
CreateThread(function()
 for id,b in pairs(C.branches)do
  local ok,blip=pcall(BlipAddForCoords,1664425300,b.x,b.y,b.z)
  if ok and blip and blip~=0 then blips[id]=blip;pcall(SetBlipSprite,blip,-2128054417,false);pcall(SetBlipName,blip,b.name..' Bank')end
 end
 while true do
  local p=GetEntityCoords(PlayerPedId())
  for id,b in pairs(C.branches)do
   local dist=(p.x-b.x)^2+(p.y-b.y)^2+(p.z-b.z)^2
   if dist<3600 and not npcs[id] then
    local h=joaat('S_M_M_BankClerk_01');RequestModel(h,false)
    local deadline=GetGameTimer()+3000
    while not HasModelLoaded(h) and GetGameTimer()<deadline do Wait(50)end
    if HasModelLoaded(h) then
     local n=b.npc;local ok,ped=pcall(CreatePed,h,n[1],n[2],n[3],n[4],false,false,false,false)
     if ok and ped and DoesEntityExist(ped) then npcs[id]=ped;pcall(Citizen.InvokeNative,0x283978A15512B2FE,ped,true);SetEntityInvincible(ped,true);SetBlockingOfNonTemporaryEvents(ped,true);FreezeEntityPosition(ped,true)end
     SetModelAsNoLongerNeeded(h)
    end
   elseif dist>6400 and npcs[id] then DeleteEntity(npcs[id]);npcs[id]=nil end
  end
  Wait(1500)
 end
end)
CreateThread(function()
 while true do
  local id=nearest();if opened and (not LocalPlayer.state.IsInSession or view.branch and id~=view.branch)then close()end
  local list={}
  if id and not opened and not IsNuiFocused() and LocalPlayer.state.IsInSession then local b=C.branches[id];list[1]={id=id,x=b.x,y=b.y,z=b.z,range=C.reach,label=b.name..' National Bank',detail='Accounts · loans · safe deposit',icon='bank',event='frontier_interaction:bankDesk'}end
  exports.frontier_interaction:Publish(list);Wait(200)
 end
end)
AddEventHandler('onClientResourceStop',function(n)if n==GetCurrentResourceName()then close();for _,p in pairs(npcs)do DeleteEntity(p)end;for _,b in pairs(blips)do RemoveBlip(b)end end end)
