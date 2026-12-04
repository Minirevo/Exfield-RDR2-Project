local C=FrontierEvents
local E='frontier_events:'
local events,peds={},{}
local progressUntil=0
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
RegisterNetEvent(E..'list',function(list)
 if source~=65535 then return end
 local nextEvents={};for _,e in ipairs(list)do nextEvents[e.id]=e end
 for id,p in pairs(peds)do local old,new=events[id],nextEvents[id];if not new or not old or old.step~=new.step then remove(id)end end
 events=nextEvents
end)
RegisterNetEvent(E..'progress',function(label,seconds)if source==65535 then progressUntil=GetGameTimer()+seconds*1000;notice(label..' — remain nearby for '..seconds..' seconds')end end)
RegisterCommand('events',function()
 TriggerServerEvent(E..'refresh')
 if not next(events) then notice('No eligible events currently available.')end
 for _,e in pairs(events)do notice(e.title..' · '..e.point.name..' · '..e.step)end
end,false)
RegisterCommand('eventwaypoint',function(_,args)
 local wanted=table.concat(args,' '):lower()
 for _,e in pairs(events)do if wanted=='' or e.title:lower():find(wanted,1,true) then SetNewWaypoint(e.point.x,e.point.y);notice('Marked '..e.title);return end end
 notice('No matching event.')
end,false)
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
AddEventHandler('onClientResourceStop',function(r)if r==GetCurrentResourceName() then for id in pairs(peds)do remove(id)end end end)
