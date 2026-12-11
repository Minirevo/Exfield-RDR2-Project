local function yes(v)return v==true or v==1 end
exports('GroundStaticPed',function(p,x,y,z)
 if not p or p==0 then return false end
 local deadline=GetGameTimer()+1800
 repeat
  if type(RequestCollisionAtCoord)=='function' then pcall(RequestCollisionAtCoord,x+0.0,y+0.0,z+0.0)end
  if DoesEntityExist(p) then
   local ok,loaded=pcall(HasCollisionLoadedAroundEntity,p)
   if ok and yes(loaded)then break end
  end
  Wait(50)
 until GetGameTimer()>=deadline
 if not DoesEntityExist(p)then return false end
 pcall(FreezeEntityPosition,p,false)
 local ok,found,h=pcall(GetGroundZFor_3dCoord,x+0.0,y+0.0,z+1.5,false)
 if not ok or not yes(found) then
  ok,found,h=pcall(function()return Citizen.InvokeNative(0x24FA4267BB8D2431,x+0.0,y+0.0,z+1.5,Citizen.PointerValueFloat(),false,Citizen.ReturnResultAnyway())end)
 end
 if ok and yes(found) and type(h)=='number' and math.abs(h-z)<=1.4 then
  pcall(SetEntityCoordsNoOffset,p,x+0.0,y+0.0,h+.025,false,false,false)
 else
  pcall(PlaceEntityOnGroundProperly,p,true)
  local q=GetEntityCoords(p)
  if math.abs(q.z-z)>1.4 then pcall(SetEntityCoordsNoOffset,p,x+0.0,y+0.0,z+0.0,false,false,false)end
 end
 Wait(80)
 if not DoesEntityExist(p)then return false end
 pcall(FreezeEntityPosition,p,true)
 return true
end)
