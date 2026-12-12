local function yes(v)return v==true or v==1 end
-- Static human service peds only. Legacy coordinates may sit below the floor.
exports('GroundStaticPed',function(p,x,y,z)
 if not p or p==0 or not DoesEntityExist(p) then return false end
 local deadline=GetGameTimer()+1800
 repeat
  if type(RequestCollisionAtCoord)=='function' then pcall(RequestCollisionAtCoord,x+0.0,y+0.0,z+0.0)end
  local ok,loaded=pcall(HasCollisionLoadedAroundEntity,p)
  if ok and yes(loaded)then break end
  Wait(50)
 until GetGameTimer()>=deadline or not DoesEntityExist(p)
 if not DoesEntityExist(p)then return false end
 pcall(FreezeEntityPosition,p,false)
 local ok,found,h=pcall(GetGroundZFor_3dCoord,x+0.0,y+0.0,z+1.6,false)
 if not ok or not yes(found) then
  ok,found,h=pcall(function()return Citizen.InvokeNative(0x24FA4267BB8D2431,x+0.0,y+0.0,z+1.6,Citizen.PointerValueFloat(),false,Citizen.ReturnResultAnyway())end)
 end
 -- Reject terrain underneath an interior or the roof above a clerk.
 local floor=z
 if ok and yes(found) and type(h)=='number' and h>=z-.30 and h<=z+1.4 then floor=h end
 pcall(SetEntityCoordsNoOffset,p,x+0.0,y+0.0,floor+.85,false,false,false)
 pcall(ClearPedTasksImmediately,p)
 pcall(TaskStandStill,p,-1)
 Wait(150)
 if not DoesEntityExist(p)then return false end
 local q=GetEntityCoords(p)
 if q.z<floor+.55 or q.z>floor+1.15 then pcall(SetEntityCoordsNoOffset,p,x+0.0,y+0.0,floor+.85,false,false,false)end
 pcall(FreezeEntityPosition,p,true)
 return true
end)
