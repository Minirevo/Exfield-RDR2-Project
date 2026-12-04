local C,R=SheriffConfig,SheriffRules
local E='frontier_sheriff:'
local opened,ticket,view=false,nil,nil
local custody,escorted,dispatchBlip=nil,false,nil
local quickTicket,quickTarget,quickRequested=nil,nil,nil
local onDuty=false
local idRequest,idUntil=nil,0
local function closeQuick()
 if quickTicket then TriggerServerEvent(E..'quickClose',quickTicket)end
 local wasOpen=quickTicket~=nil
 quickTicket=nil;quickTarget=nil;quickRequested=nil
 if wasOpen then SetNuiFocus(false,false);SetNuiFocusKeepInput(false);SendNUIMessage({type='quickClose'})end
end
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
 if not opened and not quickTicket and not IsNuiFocused() and LocalPlayer.state.IsInSession then TriggerServerEvent(E..'open',mode)end
end
RegisterCommand('sheriff',function()open(nearest() and 'office' or 'field')end,false)
RegisterCommand('lawbills',function()open('bills')end,false)
RegisterCommand('callpolice',function(_,args)TriggerServerEvent(E..'report',#args>0 and table.concat(args,' ') or 'Civilian requests sheriff assistance')end,false)
AddEventHandler('frontier_interaction:sheriffOffice',function()open('office')end)
RegisterNetEvent(E..'view',function(data)
 if source~=65535 then return end
 if not opened and IsNuiFocused() then TriggerServerEvent(E..'close',data.ticket);return end
 onDuty=data.duty and true or false
 opened=true;ticket=data.ticket;view=data;SetNuiFocus(true,true);SendNUIMessage({type='view',data=data})
end)
RegisterNetEvent(E..'notice',function(msg)if source~=65535 then return end;if quickTicket then SendNUIMessage({type='quickNotice',message=msg})elseif opened then SendNUIMessage({type='notice',message=msg})else notice(msg)end end)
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
 if custody and not prior then closeQuick();if opened then close()end;notice(custody.status=='jailed' and 'You are imprisoned' or 'You have been detained')end
 if (not prior and custody) or (prior and not custody) then if type(SetEnableHandcuffs)=='function' then pcall(SetEnableHandcuffs,PlayerPedId(),custody~=nil)end end
 if prior and custody and prior.status~=custody.status and custody.status=='arrested' then notice('You are under arrest')end
 if prior and not custody then notice('Custody released')end
end)
-- No client-originated custody, teleport or escort requests are accepted.
CreateThread(function()
 while true do
  if custody and not LocalPlayer.state.IsInSession then custody=nil;detach();if type(SetEnableHandcuffs)=='function' then pcall(SetEnableHandcuffs,PlayerPedId(),false)end end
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

-- H is the ordinary whistle control: suppress it only while a valid nearby target is selected.
-- Camera selection is UI-only; the server binds actions to the stable character and distance.
local function lookedAt()
 local me=PlayerPedId();local p=GetEntityCoords(me);local cam=GetGameplayCamCoord();local rot=GetGameplayCamRot(2)
 local z,x=math.rad(rot.z),math.rad(rot.x);local dx,dy,dz=-math.sin(z)*math.abs(math.cos(x)),math.cos(z)*math.abs(math.cos(x)),math.sin(x)
 local best,score
 for _,player in ipairs(GetActivePlayers())do
  if player~=PlayerId() then
   local ped=GetPlayerPed(player)
   if ped~=0 and DoesEntityExist(ped) then
    local q=GetEntityCoords(ped);local range=R.distance(p,q)
    if range<=C.fieldReach then
     local a,b,c=q.x-cam.x,q.y-cam.y,q.z+.65-cam.z
     local length=math.sqrt(a*a+b*b+c*c)
     local dot=length>.001 and (a*dx+b*dy+c*dz)/length or 0
     local v=R.lookScore(dot,range,C.fieldReach)
     local visible=true
     if type(HasEntityClearLosToEntity)=='function' then local ok,result=pcall(HasEntityClearLosToEntity,me,ped,17);if ok then visible=result==true or result==1 end end
     if v and visible and (not score or v>score) then best=GetPlayerServerId(player);score=v end
    end
   end
  end
 end
 return best
end
local function requestQuick(id)
 if quickTicket then closeQuick();return end
 if not onDuty or custody or opened or IsNuiFocused() or not LocalPlayer.state.IsInSession then return end
 if quickRequested and GetGameTimer()-quickRequested<2000 then return end
 id=id or lookedAt();if not id then return notice('Look at a nearby person first.')end
 quickRequested=GetGameTimer();quickTarget=id;TriggerServerEvent(E..'quickOpen',id)
end
RegisterCommand('sherifffield',function()requestQuick()end,false)
RegisterNetEvent(E..'dutyHint',function(on)
 if source~=65535 then return end
 onDuty=on==true;if not onDuty then closeQuick()end
end)
RegisterNetEvent(E..'quickView',function(d)
 if source~=65535 or type(d)~='table' or type(d.ticket)~='string' or not onDuty or custody or opened or not LocalPlayer.state.IsInSession then return end
 if quickTicket and quickTicket~=d.ticket then return end
 if not quickTicket and (not quickRequested or GetGameTimer()-quickRequested>5000 or quickTarget~=d.target or IsNuiFocused()) then TriggerServerEvent(E..'quickClose',d.ticket);return end
 quickTicket=d.ticket;quickTarget=d.target;quickRequested=nil;SetNuiFocus(true,true);SendNUIMessage({type='quickView',data=d})
end)
RegisterNetEvent(E..'quickSearch',function(t,rows,caseId,revision)
 if source==65535 and quickTicket==t then SendNUIMessage({type='quickSearch',rows=rows,caseId=caseId,revision=revision})end
end)
RegisterNetEvent(E..'quickClose',function()if source==65535 then closeQuick()end end)
RegisterNUICallback('quickClose',function(_,cb)closeQuick();cb({ok=true})end)
RegisterNUICallback('quickAction',function(d,cb)
 if not quickTicket or type(d)~='table' then cb({ok=false});return end
 TriggerServerEvent(E..'quickAction',quickTicket,d);cb({ok=true})
end)
RegisterNetEvent(E..'idRequest',function(id)
 if source~=65535 or type(id)~='string' then return end
 idRequest=id;idUntil=GetGameTimer()+C.identificationSeconds*1000
 SendNUIMessage({type='idRequest',active=true})
end)
RegisterNetEvent(E..'idClear',function()
 if source~=65535 then return end
 idRequest=nil;SendNUIMessage({type='idRequest',active=false})
end)
local function answerID(yes)
 if not idRequest then return end
 TriggerServerEvent(E..'idResponse',idRequest,yes);idRequest=nil;SendNUIMessage({type='idRequest',active=false})
end
RegisterCommand('surrender',function()
 if custody or not LocalPlayer.state.IsInSession or IsNuiFocused() then return end
 local ped=PlayerPedId()
 if type(TaskHandsUp)=='function' then pcall(TaskHandsUp,ped,10000,0,-1,true)end
end,false)
CreateThread(function()
 local candidate,lastScan=nil,0
 while true do
  if not LocalPlayer.state.IsInSession then onDuty=false;closeQuick();if idRequest then idRequest=nil;SendNUIMessage({type='idRequest',active=false})end end
  if quickTicket then
   local player=GetPlayerFromServerId(quickTarget);local ped=player~=-1 and GetPlayerPed(player) or 0
   if custody or not onDuty or ped==0 or R.distance(GetEntityCoords(PlayerPedId()),GetEntityCoords(ped))>C.fieldReach+.15 then closeQuick()end
  end
  if idRequest then
   if GetGameTimer()>idUntil then idRequest=nil;SendNUIMessage({type='idRequest',active=false})
   elseif not IsNuiFocused() then
    if IsControlJustPressed(0,0xC7B5340A) then answerID(true)
    elseif IsControlJustPressed(0,0x156F7119) then answerID(false)end
   end
  end
  if onDuty and not custody and not opened and not quickTicket and not IsNuiFocused() and LocalPlayer.state.IsInSession then
   local now=GetGameTimer();if now-lastScan>=150 then candidate=lookedAt();lastScan=now end
   if candidate then
    DisableControlAction(0,C.fieldKey,true)
    if IsDisabledControlJustPressed(0,C.fieldKey) then requestQuick(candidate)end
   end
   Wait(0)
  elseif idRequest then Wait(0)else candidate=nil;Wait(150)end
 end
end)
AddEventHandler('onClientResourceStop',function(n)if n==GetCurrentResourceName()then closeQuick();if type(SetEnableHandcuffs)=='function' then pcall(SetEnableHandcuffs,PlayerPedId(),false)end end end)
