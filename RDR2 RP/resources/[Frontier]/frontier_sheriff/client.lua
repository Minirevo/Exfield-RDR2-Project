local C,R=SheriffConfig,SheriffRules
local E='frontier_sheriff:'
local opened,ticket,view=false,nil,nil
local custody,escorted,dispatchBlip=nil,false,nil
local function notice(msg)
 if GetResourceState('frontier_hud')=='started' then TriggerEvent('frontier_hud:notify','Sheriff',tostring(msg)) else TriggerEvent('chat:addMessage',{args={'Sheriff',tostring(msg)}})end
end
local function close()
 if ticket then TriggerServerEvent(E..'close',ticket)end
 opened=false;ticket=nil;view=nil;SetNuiFocus(false,false);SetNuiFocusKeepInput(false);SendNUIMessage({type='close'})
end
local function nearest()
 local p=GetEntityCoords(PlayerPedId())
 for k,s in pairs(C.stations)do if R.distance(p,s)<=C.reach then return k end end
end
local function open(mode)
 if not opened and not IsNuiFocused() and LocalPlayer.state.IsInSession then TriggerServerEvent(E..'open',mode)end
end
RegisterCommand('sheriff',function()open(nearest() and 'office' or 'field')end,false)
RegisterCommand('lawbills',function()open('bills')end,false)
RegisterCommand('callpolice',function(_,args)TriggerServerEvent(E..'report',#args>0 and table.concat(args,' ') or 'Civilian requests sheriff assistance')end,false)
AddEventHandler('frontier_interaction:sheriffOffice',function()open('office')end)
RegisterNetEvent(E..'view',function(data)
 if source~=65535 then return end
 if not opened and IsNuiFocused() then TriggerServerEvent(E..'close',data.ticket);return end
 opened=true;ticket=data.ticket;view=data;SetNuiFocus(true,true);SendNUIMessage({type='view',data=data})
end)
RegisterNetEvent(E..'notice',function(msg)if source~=65535 then return end;if opened then SendNUIMessage({type='notice',message=msg})else notice(msg)end end)
RegisterNetEvent(E..'registry',function(row)if source==65535 and opened then SendNUIMessage({type='registry',row=row})end end)
RegisterNetEvent(E..'search',function(rows,target,caseId)
 if source~=65535 or not opened then return end
 SendNUIMessage({type='search',rows=rows,target=target,caseId=caseId})
end)
RegisterNUICallback('close',function(_,cb)close();cb({ok=true})end)
RegisterNUICallback('action',function(d,cb)
 if not opened or not ticket or type(d)~='table' then cb({ok=false});return end
 TriggerServerEvent(E..'action',ticket,d);cb({ok=true})
end)
RegisterNUICallback('report',function(d,cb)
 if opened and type(d.description)=='string' then TriggerServerEvent(E..'report',d.description);cb({ok=true})else cb({ok=false})end
end)
RegisterNetEvent(E..'dispatch',function(d)
 if source~=65535 or type(d)~='table' then return end
 if dispatchBlip then RemoveBlip(dispatchBlip);dispatchBlip=nil end
 local ok,b=pcall(BlipAddForCoords,1664425300,d.x+0.0,d.y+0.0,d.z+0.0)
 if ok and b and b~=0 then dispatchBlip=b;pcall(SetBlipSprite,b,joaat('blip_mp_bounty_hunter_introduction'),false);pcall(SetBlipName,b,'Sheriff dispatch')end
 notice(d.description or 'Dispatch received')
end)
local function detach()
 if escorted then DetachEntity(PlayerPedId(),true,true);escorted=false end
end
RegisterNetEvent(E..'custody',function(data,relocate)
 if source~=65535 then return end
 local prior=custody
 custody=type(data)=='table' and data or nil
 if not custody or not custody.escort then detach()end
 if relocate and type(relocate)=='table' then
  detach();local p=PlayerPedId();RequestCollisionAtCoord(relocate.x,relocate.y,relocate.z);SetEntityCoords(p,relocate.x,relocate.y,relocate.z,false,false,false,false);SetEntityHeading(p,relocate.heading or 0)
 end
 if custody and not prior then if opened then close()end;notice(custody.status=='jailed' and 'You are imprisoned' or 'You have been detained')end
 if prior and not custody then notice('Custody released')end
end)
-- No client-originated custody, teleport or escort requests are accepted.
CreateThread(function()
 while true do
  if custody and not LocalPlayer.state.IsInSession then custody=nil;detach()end
  if custody then
   local p=PlayerPedId()
   if custody.escort then
    local player=GetPlayerFromServerId(custody.escort)
    local officer=player~=-1 and GetPlayerPed(player) or 0
    if officer~=0 and DoesEntityExist(officer) and R.distance(GetEntityCoords(p),GetEntityCoords(officer))<=10 then
     if not escorted then
      local ok=pcall(AttachEntityToEntity,p,officer,0,0.0,-0.75,0.0,0.0,0.0,0.0,false,false,false,false,2,true,false,false)
      escorted=ok
     end
    else detach()end
   end
   -- Keep movement, chat, voice and medical interaction available; block combat and weapon selection.
   DisablePlayerFiring(PlayerId(),true)
   for _,control in ipairs({0x07CE1E61,0xF84FA74F,0xB2F377E8,0xCEE12B50,0xD51B784F,0x8FFC75D6,0xE30CD707,0x4CC0E2FE})do DisableControlAction(0,control,true)end
   Wait(0)
  else Wait(250)end
 end
end)
local blips={}
CreateThread(function()
 for id,s in pairs(C.stations)do
  local ok,b=pcall(BlipAddForCoords,1664425300,s.x,s.y,s.z)
  if ok and b and b~=0 then blips[id]=b;pcall(SetBlipSprite,b,joaat('blip_mp_bounty_hunter_introduction'),false);pcall(SetBlipName,b,s.name)end
 end
 while true do
  if opened and (not LocalPlayer.state.IsInSession or view.mode=='office' and nearest()~=view.site) then close()end
  local list={};local site=nearest()
  if site and not opened and not custody and not IsNuiFocused() and LocalPlayer.state.IsInSession then local s=C.stations[site];list[1]={id=site,x=s.x,y=s.y,z=s.z,range=C.reach,label=s.name,detail='Department desk · public records',icon='person',event='frontier_interaction:sheriffOffice'}end
  exports.frontier_interaction:Publish(list);Wait(200)
 end
end)
AddEventHandler('onClientResourceStop',function(n)if n==GetCurrentResourceName()then close();detach();if dispatchBlip then RemoveBlip(dispatchBlip)end;for _,b in pairs(blips)do RemoveBlip(b)end end end)
