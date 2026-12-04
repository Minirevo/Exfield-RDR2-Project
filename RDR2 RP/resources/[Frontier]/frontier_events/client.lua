local C=FrontierEvents
local E='frontier_events:'
local events,peds={},{}
local progressUntil=0
local routeId,routePoint,routeBlip
local pending,seq=nil,0
local function react(ped,e)
 if e.template=='fugitive' and e.stage==2 then
  local dict='script_proc@robberies@homestead@lonnies_shack@deception'
  RequestAnimDict(dict);local untilAt=GetGameTimer()+1500
  while not HasAnimDictLoaded(dict) and GetGameTimer()<untilAt do Wait(20)end
  if HasAnimDictLoaded(dict) then pcall(TaskPlayAnim,ped,dict,'hands_up_loop',4.0,4.0,-1,25,0.0,false,false,false,'',false);RemoveAnimDict(dict)end
 end
end
local function notice(msg)if GetResourceState('frontier_hud')=='started' then TriggerEvent('frontier_hud:notify','World events',msg)else TriggerEvent('chat:addMessage',{args={'World events',msg}})end end
local function remove(id)local p=peds[id];if p and DoesEntityExist(p) then DeleteEntity(p)end;peds[id]=nil end
RegisterNetEvent(E..'notice',function(msg)if source==65535 then notice(msg)end end)
local function clearRoute()
 if routeBlip then pcall(RemoveBlip,routeBlip)end
 if routeId then
  pcall(Citizen.InvokeNative,0x4426D65E029A4DC0,false)
  pcall(Citizen.InvokeNative,0x9E0AB9AAEE87CE28)
 end
 routeId,routePoint,routeBlip=nil,nil,nil
end
local function mark(e)
 clearRoute()
 local p=e.point
 local ok,err=pcall(function()
  Citizen.InvokeNative(0x9E0AB9AAEE87CE28)
  Citizen.InvokeNative(0x3D3D15AF7BCAAF83,joaat('COLOR_RED'),true,true)
  Citizen.InvokeNative(0x64C59DD6834FA942,p.x+0.0,p.y+0.0,p.z+0.0,false)
  Citizen.InvokeNative(0x4426D65E029A4DC0,true)
 end)
 routeId=e.id;routePoint=p
 local added,b=pcall(Citizen.InvokeNative,0x554D9D53F696D002,joaat('BLIP_STYLE_CHALLENGE_OBJECTIVE'),p.x+0.0,p.y+0.0,p.z+0.0,Citizen.ResultAsInteger())
 if added and b and b~=0 then routeBlip=b;pcall(Citizen.InvokeNative,0x9CB1A1623062F402,b,e.title)end
 if not ok then print('[frontier_events] GPS: '..tostring(err))end
 if ok or routeBlip then notice('Marked '..e.title..' · '..p.name)else clearRoute();notice('Could not create event route.')end
end
local function choose(wanted)
 local p=GetEntityCoords(PlayerPedId());local best,score
 for _,e in pairs(events)do
  if wanted=='' or e.title:lower():find(wanted,1,true) or e.template:lower():find(wanted,1,true) or e.point.name:lower():find(wanted,1,true) then
   local v=e.point;local d=(p.x-v.x)^2+(p.y-v.y)^2+(p.z-v.z)^2
   if e.claimed then d=d-1e12 end
   if not score or d<score then best,score=e,d end
  end
 end
 if best then mark(best)else notice(next(events) and 'No matching event.' or 'No eligible events. Enter duty or join a gang, then check /events.')end
end
local function refresh(action,wanted)
 seq=seq%2147483646+1;local id=seq;pending={id=id,action=action,wanted=wanted}
 TriggerServerEvent(E..'refresh',id)
 SetTimeout(8000,function()if pending and pending.id==id then pending=nil;notice('Event registry did not respond. Try again.')end end)
end
RegisterNetEvent(E..'refreshError',function(id,msg)
 if source~=65535 or not pending or pending.id~=id then return end
 pending=nil;notice(msg)
end)
RegisterNetEvent(E..'list',function(list,request)
 if source~=65535 then return end
 local nextEvents={};for _,e in ipairs(list)do nextEvents[e.id]=e end
 for id,p in pairs(peds)do local old,new=events[id],nextEvents[id];if not new or not old or old.step~=new.step then remove(id)end end
 events=nextEvents
 if routeId then
  local e=events[routeId]
  if not e then clearRoute()
  elseif routePoint and (e.point.x~=routePoint.x or e.point.y~=routePoint.y or e.point.z~=routePoint.z) then mark(e)end
 end
 if request and pending and pending.id==request then
  local p=pending;pending=nil
  if p.action=='mark' then choose(p.wanted)
  elseif not next(events) then notice('No eligible events currently available.')
  else for _,e in pairs(events)do notice(e.title..' · '..e.point.name..' · '..e.step)end end
 end
end)
RegisterNetEvent(E..'progress',function(label,seconds)if source==65535 then progressUntil=GetGameTimer()+seconds*1000;notice(label..' — remain nearby for '..seconds..' seconds')end end)
RegisterCommand('events',function()refresh('list')end,false)
RegisterCommand('eventwaypoint',function(_,args)refresh('mark',table.concat(args,' '):lower())end,false)
RegisterCommand('cleareventroute',function()clearRoute();notice('Event route cleared.')end,false)
AddEventHandler('frontier_interaction:worldEvent',function(d)if type(d)=='table' and events[d.id] and GetGameTimer()>=progressUntil then TriggerServerEvent(E..'begin',d.id)end end)
CreateThread(function()
 while true do
  local list={};local pos=GetEntityCoords(PlayerPedId())
  if LocalPlayer.state.IsInSession and not IsNuiFocused() then
   for id,e in pairs(events)do
    local p=e.point;local d=(pos.x-p.x)^2+(pos.y-p.y)^2+(pos.z-p.z)^2
    if d<C.stream^2 then
     if not peds[id] then
      local hash=joaat('S_M_M_UNIBUTCHERS_01');RequestModel(hash,false);local deadline=GetGameTimer()+1500
      while not HasModelLoaded(hash) and GetGameTimer()<deadline do Wait(25)end
      if HasModelLoaded(hash) then
       local ped=CreatePed(hash,p.x,p.y,p.z,0.0,false,false,false,false)
       if ped and ped~=0 and DoesEntityExist(ped) then peds[id]=ped;pcall(PlaceEntityOnGroundProperly,ped,true);pcall(SetEntityInvincible,ped,true);pcall(SetBlockingOfNonTemporaryEvents,ped,true);pcall(TaskStandStill,ped,-1);pcall(FreezeEntityPosition,ped,true);react(ped,e)end
       SetModelAsNoLongerNeeded(hash)
      end
     end
     if peds[id] and DoesEntityExist(peds[id]) and d<C.reach^2 and GetGameTimer()>=progressUntil then list[#list+1]={id='event_'..id,x=p.x,y=p.y,z=p.z,range=C.reach,label=e.step,detail=e.title,icon='person',event='frontier_interaction:worldEvent',data={id=id}}end
    else remove(id)end
   end
  else for id in pairs(peds)do remove(id)end end
  exports.frontier_interaction:Publish(list);Wait(500)
 end
end)
AddEventHandler('onClientResourceStop',function(r)if r==GetCurrentResourceName() then clearRoute();for id in pairs(peds)do remove(id)end end end)
