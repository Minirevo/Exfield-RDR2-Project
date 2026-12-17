local function yes(v)return v==true or v==1 end
local function call(name,...)
 local fn=_G[name];if type(fn)~='function' then return false end
 return pcall(fn,...)
end
local function floorAt(p,x,y,z)
 local ok,handle=call('StartShapeTestLosProbe',x,y,z+.35,x,y,z-1.6,17,p,7)
 if not ok then ok,handle=call('StartShapeTestRay',x,y,z+.35,x,y,z-1.6,17,p,7)end
 if ok and handle and handle~=0 then
  for i=1,20 do
   local ran,state,hit,point,normal=call('GetShapeTestResult',handle)
   if not ran or state==0 then break end
   if state==2 then
    if yes(hit) and point and normal and normal.z>.65 and point.z<=z+.28 and z-point.z<=1.4 then return point.z end
    break
   end
   Wait(25)
  end
 end
 local got,found,h=call('GetGroundZFor_3dCoord',x,y,z+.35,false)
 if got and yes(found) and type(h)=='number' and h<=z+.28 and z-h<=1.15 then return h end
end
local managed={}
local minimum=1.65
local function prune()
 for ped,entry in pairs(managed)do if not DoesEntityExist(ped) or GetResourceState(entry.owner)=='stopped'then managed[ped]=nil end end
end
local function clear(p,x,y,z)
 for other,e in pairs(managed)do if other~=p and FrontierNpcLayout.conflict(x,y,z,e,minimum)then return false end end
 return true
end
local function rayClear(p,a,b,z)
 local ok,h=call('StartShapeTestLosProbe',a.x,a.y,z,b.x,b.y,z,17,p,7)
 if not ok then ok,h=call('StartShapeTestRay',a.x,a.y,z,b.x,b.y,z,17,p,7)end
 if not ok or not h or h==0 then return false end
 for i=1,12 do
  local ran,status,hit=call('GetShapeTestResult',h)
  if not ran or status==0 then return false end
  if status==2 then return not yes(hit)end
  Wait(25)
 end
 return false
end
local function selectPoint(p,x,y,z,heading,owner)
 prune()
 local origin={x=x,y=y,z=z,owner=owner}
 -- Reserve the normal point before any native can yield.
 if clear(p,x,y,z)then managed[p]=origin;return x,y,z end
 local originalFloor=floorAt(p,x,y,z)
 if originalFloor then
  for _,c in ipairs(FrontierNpcLayout.candidates(x,y,z,heading))do
   if clear(p,c.x,c.y,z)then
    local floor=floorAt(p,c.x,c.y,z)
    if floor and math.abs(floor-originalFloor)<=.30 and rayClear(p,origin,c,originalFloor+.65)and rayClear(p,origin,c,originalFloor+1.4)then
     -- Recheck after raycasts to avoid concurrent spawn reservations.
     if clear(p,c.x,c.y,floor)then managed[p]={x=c.x,y=c.y,z=floor,owner=owner,shifted=true};return c.x,c.y,floor end
    end
   end
  end
 end
 managed[p]=origin;origin.conflict=true
 print(('[frontier_npcs] No verified clear position for %s near %.1f %.1f %.1f; retaining configured point'):format(owner,x,y,z))
 return x,y,z
end
AddEventHandler('onClientResourceStop',function(r)for ped,e in pairs(managed)do if e.owner==r then managed[ped]=nil end end end)
RegisterCommand('frontiernpcs',function()
 prune();local n=0
 for ped,e in pairs(managed)do n=n+1;print(('[frontier_npcs] %s ped=%s at %.2f %.2f %.2f shifted=%s conflict=%s'):format(e.owner,ped,e.x,e.y,e.z,tostring(e.shifted==true),tostring(e.conflict==true)))end
 print('[frontier_npcs] managed static NPCs: '..n)
end,false)
exports('GroundStaticPed',function(p,x,y,z)
 if not p or p==0 or not DoesEntityExist(p) then return false end
 x,y,z=x+0.0,y+0.0,z+0.0
 local owner=GetInvokingResource() or GetCurrentResourceName()
 local heading=GetEntityHeading(p)
 x,y,z=selectPoint(p,x,y,z,heading,owner)
 local deadline=GetGameTimer()+2500
 repeat
  call('RequestCollisionAtCoord',x,y,z)
  local ok,loaded=call('HasCollisionLoadedAroundEntity',p)
  if ok and yes(loaded)then break end
  Wait(50)
 until GetGameTimer()>=deadline or not DoesEntityExist(p)
 if not DoesEntityExist(p)then return false end
 local floor=floorAt(p,x,y,z)
 call('FreezeEntityPosition',p,false)
 call('ClearPedTasksImmediately',p)
 call('SetEntityCollision',p,true,true)
 -- SetEntityCoords applies the ped origin offset; do not add another fixed offset.
 if floor then call('SetEntityCoords',p,x,y,floor+.015,false,false,false,false) end
 call('SetEntityHasGravity',p,true)
 call('SetEntityHeading',p,heading)
 call('TaskStandStill',p,-1)
 local settled=0
 for i=1,18 do
  Wait(50)
  if not DoesEntityExist(p)then return false end
  local ok,speed=call('GetEntitySpeed',p)
  if ok and speed<.08 then settled=settled+1 else settled=0 end
  if i>=6 and settled>=4 then break end
 end
 local q=GetEntityCoords(p)
 if math.abs(q.z-z)>2.0 then
  call('SetEntityCoords',p,x,y,floor or z,false,false,false,false)
  call('SetEntityHeading',p,heading);call('TaskStandStill',p,-1);Wait(200)
 end
 if not DoesEntityExist(p) then return false end
 call('FreezeEntityPosition',p,true)
 return true
end)
