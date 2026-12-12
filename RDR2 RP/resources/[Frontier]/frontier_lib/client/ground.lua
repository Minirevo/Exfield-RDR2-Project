local function yes(v)return v==true or v==1 end
local function call(name,...)
 local fn=_G[name];if type(fn)~='function' then return false end
 return pcall(fn,...)
end
local function floorAt(p,x,y,z)
 local ok,handle=call('StartShapeTestLosProbe',x,y,z+1.45,x,y,z-1.6,17,p,7)
 if not ok then ok,handle=call('StartShapeTestRay',x,y,z+1.45,x,y,z-1.6,17,p,7)end
 if ok and handle and handle~=0 then
  for i=1,20 do
   local ran,state,hit,point,normal=call('GetShapeTestResult',handle)
   if not ran or state==0 then break end
   if state==2 then
    if yes(hit) and point and normal and normal.z>.65 and math.abs(point.z-z)<=1.4 then return point.z end
    break
   end
   Wait(25)
  end
 end
 local got,found,h=call('GetGroundZFor_3dCoord',x,y,z+1.5,false)
 if got and yes(found) and type(h)=='number' and math.abs(h-z)<=1.15 then return h end
end
exports('GroundStaticPed',function(p,x,y,z)
 if not p or p==0 or not DoesEntityExist(p) then return false end
 x,y,z=x+0.0,y+0.0,z+0.0
 local deadline=GetGameTimer()+2500
 repeat
  call('RequestCollisionAtCoord',x,y,z)
  local ok,loaded=call('HasCollisionLoadedAroundEntity',p)
  if ok and yes(loaded)then break end
  Wait(50)
 until GetGameTimer()>=deadline or not DoesEntityExist(p)
 if not DoesEntityExist(p)then return false end
 local heading=GetEntityHeading(p)
 local floor=floorAt(p,x,y,z)
 call('FreezeEntityPosition',p,false)
 call('ClearPedTasksImmediately',p)
 call('SetEntityCollision',p,true,true)
 -- SetEntityCoords applies the ped origin offset; do not add another fixed offset.
 if floor then call('SetEntityCoords',p,x,y,floor+.015,false,false,false,false) end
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
