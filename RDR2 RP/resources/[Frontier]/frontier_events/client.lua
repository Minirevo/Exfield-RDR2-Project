local C,F=FrontierEvents,FrontierFugitiveClient
local E='frontier_events:'
local events={}
local routeId,routePoint,routeBlip
local pending,seq=nil,0
local function playAnim(ped,dict,clip,ms,flag)
 RequestAnimDict(dict);local untilAt=GetGameTimer()+2000
 while not HasAnimDictLoaded(dict) and GetGameTimer()<untilAt do Wait(20)end
 if not HasAnimDictLoaded(dict) then return end
 pcall(TaskPlayAnim,ped,dict,clip,4.0,4.0,ms,flag,0.0,false,false,false,'',false)
 RemoveAnimDict(dict)
end
local function notice(msg)if GetResourceState('frontier_hud')=='started' then TriggerEvent('frontier_hud:notify','World events',msg)else TriggerEvent('chat:addMessage',{args={'World events',msg}})end end
local function horizontal(a,b)return (a.x-b.x)^2+(a.y-b.y)^2 end
local function ground(p)
 pcall(RequestCollisionAtCoord,p.x+0.0,p.y+0.0,p.z+0.0)
 local untilAt=GetGameTimer()+4000
 repeat
  local ok,found,z
  if type(GetGroundZFor_3dCoord)=='function' then ok,found,z=pcall(GetGroundZFor_3dCoord,p.x+0.0,p.y+0.0,p.z+35.0,false)end
  if not ok or not (found==true or found==1) then
   ok,found,z=pcall(function()return Citizen.InvokeNative(0x24FA4267BB8D2431,p.x+0.0,p.y+0.0,p.z+35.0,Citizen.PointerValueFloat(),false,Citizen.ReturnResultAnyway())end)
  end
  if ok and (found==true or found==1) and type(z)=='number' and math.abs(z-p.z)<=25.0 then return z end
  Wait(100)
 until GetGameTimer()>=untilAt
 local v=GetEntityCoords(PlayerPedId())
 -- Avoid floating actors: no guessed height when the terrain query fails.
 if horizontal(v,p)<=4 and math.abs(v.z-p.z)<=25 then return v.z end
end
RegisterNetEvent(E..'notice',function(msg)if source==65535 then notice(msg)end end)
local function clearRoute()
 if routeBlip then pcall(RemoveBlip,routeBlip)end
 if routeId then
  pcall(Citizen.InvokeNative,0x4426D65E029A4DC0,false)
  pcall(Citizen.InvokeNative,0x9E0AB9AAEE87CE28)
 end
 routeId,routePoint,routeBlip=nil,nil,nil;F.track(nil)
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
 routeId=e.id;routePoint=p;F.track(e.id)
 local added,b=pcall(Citizen.InvokeNative,0x554D9D53F696D002,joaat('BLIP_STYLE_CHALLENGE_OBJECTIVE'),p.x+0.0,p.y+0.0,p.z+0.0,Citizen.ResultAsInteger())
 if added and b and b~=0 then routeBlip=b;pcall(Citizen.InvokeNative,0x9CB1A1623062F402,b,e.title)end
 if not ok then print('[frontier_events] GPS: '..tostring(err))end
 if ok or routeBlip then notice('Marked '..e.title..' · '..p.name)else clearRoute();notice('Could not create event route.')end
end
local function choose(wanted)
 local p=GetEntityCoords(PlayerPedId());local best,score
 for _,e in pairs(events)do
  if wanted=='' or e.id==wanted or e.title:lower():find(wanted,1,true) or e.template:lower():find(wanted,1,true) or e.point.name:lower():find(wanted,1,true) then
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
 events=nextEvents;F.update(events)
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
RegisterNetEvent(E..'track',function(id)
 if source~=65535 or type(id)~='string' then return end
 local e=events[id]
 if e then mark(e)else refresh('mark',id)end
end)
F.init({ground=ground,notice=notice,anim=playAnim})
RegisterCommand('events',function()refresh('list')end,false)
RegisterCommand('eventwaypoint',function(_,args)refresh('mark',table.concat(args,' '):lower())end,false)
RegisterCommand('cleareventroute',function()clearRoute();notice('Event route cleared.')end,false)
AddEventHandler('frontier_interaction:worldEvent',function(d)
 if type(d)=='table' and events[d.id] and type(d.index)=='number' then TriggerServerEvent(E..'begin',d.id,d.index,d.action)end
end)
CreateThread(function()
 while true do
  local list={}
  if LocalPlayer.state.IsInSession and not IsNuiFocused() then F.targets(list)
  elseif not LocalPlayer.state.IsInSession then clearRoute();events={};F.update(events)end
  exports.frontier_interaction:Publish(list);Wait(200)
 end
end)
AddEventHandler('onClientResourceStop',function(r)if r==GetCurrentResourceName()then clearRoute()end end)
