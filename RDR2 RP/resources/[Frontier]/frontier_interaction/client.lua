local C,R=FrontierInteractionConfig,FrontierInteractionRules
local providers,blocks={},{}
local exclusive
local ranked,selected,pinned={},nil,nil
local lastInput,signature= -10000,''
local function finite(n)return type(n)=='number' and n==n and math.abs(n)<100000 end
exports('Publish',function(list)
 local resource=GetInvokingResource()
 if not resource or type(list)~='table' then return end
 local clean={}
 for _,t in ipairs(list)do
  if #clean>=80 then break end
  if type(t)=='table' and type(t.id)=='string' and #t.id<=100 and type(t.label)=='string' and type(t.event)=='string'
   and finite(t.x) and finite(t.y) and finite(t.z) and finite(t.range) and t.range>0 and t.range<=30 then
   clean[#clean+1]={key=resource..':'..t.id,id=t.id,label=t.label:sub(1,100),detail=tostring(t.detail or ''):sub(1,140),
    x=t.x,y=t.y,z=t.z,range=t.range,event=t.event,data=t.data,icon=t.icon or 'object',priority=resource=='frontier_outlaw' and t.priority==2 and 2 or t.priority==1 and 1 or t.priority==-1 and -1 or t.priority==-2 and -2 or 0}
  end
 end
 providers[resource]={targets=clean,expires=GetGameTimer()+C.ttlMs}
end)
exports('Block',function(on)
 local resource=GetInvokingResource();if resource then blocks[resource]=on and GetGameTimer()+C.ttlMs or nil end
end)
-- Property link mode must not accidentally open a nearby stove, shop or game.
-- A short TTL prevents a stopped resource from permanently suppressing prompts.
exports('Exclusive',function(on)
 local r=GetInvokingResource();if r~='frontier_property'then return end
 if on then
  if not exclusive or exclusive.resource~=r then pinned=nil;selected=nil end
  exclusive={resource=r,expires=GetGameTimer()+C.ttlMs}
 elseif exclusive and exclusive.resource==r then exclusive=nil;pinned=nil;selected=nil end
end)
AddEventHandler('onClientResourceStop',function(r)providers[r]=nil;blocks[r]=nil;if exclusive and exclusive.resource==r then exclusive=nil end end)
local function hidden()
 if IsNuiFocused() or IsPauseMenuActive() or IsPedDeadOrDying(PlayerPedId(),true) then return true end
 -- G must not open unrelated prompts while driving or riding in a wagon.
 local inVehicle=IsPedInAnyVehicle(PlayerPedId(),false);if inVehicle==true or inVehicle==1 then return true end
 local now=GetGameTimer()
 for r,t in pairs(blocks)do if now<t then return true else blocks[r]=nil end end
 return false
end
local function display()
 local t=selected and selected.target
 local sig=t and table.concat({t.key,t.label,t.detail,#ranked,t.icon},'|') or ''
 if sig==signature then return end
 signature=sig
 SendNUIMessage({type='prompt',target=t and {label=t.label,detail=t.detail,icon=t.icon,count=#ranked,key=C.keyLabel} or false})
end
local function choose()
 if hidden() then ranked={};selected=nil;pinned=nil;display();return end
 local now=GetGameTimer();local all={}
 if exclusive and now>=exclusive.expires then exclusive=nil end
 for resource,p in pairs(providers)do
  if now<p.expires then if not exclusive or resource==exclusive.resource then for _,t in ipairs(p.targets)do all[#all+1]=t end end else providers[resource]=nil end
 end
 if #all==0 then ranked={};selected=nil;pinned=nil;display();return end
 local pos=GetEntityCoords(PlayerPedId());local nearby={}
 for _,t in ipairs(all)do
  local dx,dy,dz=t.x-pos.x,t.y-pos.y,t.z-pos.z
  if dx*dx+dy*dy+dz*dz<=t.range*t.range then nearby[#nearby+1]=t end
 end
 if #nearby==0 then ranked={};selected=nil;pinned=nil;display();return end
 local cam=GetGameplayCamCoord();local rot=GetGameplayCamRot(2)
 local yaw,pitch=math.rad(rot.z),math.rad(rot.x)
 ranked=R.rank(nearby,pos,cam,{x=-math.sin(yaw)*math.cos(pitch),y=math.cos(yaw)*math.cos(pitch),z=math.sin(pitch)})
 selected=ranked[1]
 if pinned and selected and selected.target.priority==2 then pinned=nil end
 if pinned then
  local found=false;for _,a in ipairs(ranked)do if a.target.key==pinned then selected=a;found=true;break end end
  if not found then pinned=nil end
 end
 display()
end
local function cycle(step)
 if hidden() or #ranked<2 then return end
 local index=1
 for i,a in ipairs(ranked)do if selected and a.target.key==selected.target.key then index=i;break end end
 selected=ranked[(index-1+step)%#ranked+1];pinned=selected.target.key;display()
end
local function interact()
 if hidden() or GetGameTimer()-lastInput<C.cooldownMs then return end
 choose();if not selected then return end
 local t
 for _,provider in pairs(providers)do
  if GetGameTimer()<provider.expires then
   for _,candidate in ipairs(provider.targets)do if candidate.key==selected.target.key then t=candidate;break end end
   if t then break end
  end
 end
 if not t then choose();return end
 if exclusive and GetGameTimer()<exclusive.expires and t.key:sub(1,#exclusive.resource+1)~=exclusive.resource..':'then choose();return end
 local p=GetEntityCoords(PlayerPedId())
 if (p.x-t.x)^2+(p.y-t.y)^2+(p.z-t.z)^2>t.range*t.range then return end
 lastInput=GetGameTimer();TriggerEvent(t.event,t.data)
end
RegisterCommand('frontierinteract',interact,false)
RegisterCommand('frontiercycle',function()cycle(1)end,false)
CreateThread(function()
 while true do choose();Wait(C.updateMs) end
end)
CreateThread(function()
 while true do
  if selected and not hidden() then
   DisableControlAction(0,C.key,true)
   if IsDisabledControlJustPressed(0,C.key) or IsControlJustPressed(0,C.key) then interact() end
   if C.mouseCycle and #ranked>1 and (type(IsPlayerFreeAiming)~='function' or not IsPlayerFreeAiming(PlayerId())) then
    DisableControlAction(0,C.cycleNext,true);DisableControlAction(0,C.cyclePrevious,true)
    if IsDisabledControlJustPressed(0,C.cycleNext) then cycle(1)
    elseif IsDisabledControlJustPressed(0,C.cyclePrevious) then cycle(-1) end
   end
   Wait(0)
  else Wait(100) end
 end
end)

local workOwner,workLast,workSend
exports('Work',function(data)
 local r=GetInvokingResource();if not r then return end
 if not data then if workOwner==r then workOwner=nil;SendNUIMessage({type='work',data=false}) end;return end
 if type(data)~='table' then return end
 workOwner=r;workLast=GetGameTimer();if not workSend or workLast-workSend>=35 then workSend=workLast;SendNUIMessage({type='work',data=data}) end
end)
CreateThread(function()while true do if workOwner and GetGameTimer()-workLast>900 then workOwner=nil;SendNUIMessage({type='work',data=false}) end;Wait(250)end end)
