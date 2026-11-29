
local E='frontier_admin:test:'
local enabled,lease,prior=false,0,nil
local teleporting=false
local function truth(v)return v==true or v==1 end
local function notice(s)TriggerEvent('frontier_admin:client:notify',s) end
local function restore()
 enabled=false
 if prior~=nil then pcall(SetPlayerInvincible,PlayerId(),prior);prior=nil end
end
RegisterNetEvent(E..'god',function(want)
 if source~=65535 or type(want)~='boolean' then return end
 if not want then restore();return end
 if not enabled then
  local ok,v=pcall(GetPlayerInvincible,PlayerId())
  if not ok or v==nil then notice('Native invincibility could not be read');return end
  prior=truth(v)
 end
 enabled=true;lease=GetGameTimer()+8500
end)
CreateThread(function()
 while true do
  if enabled then
   if GetGameTimer()>lease or not LocalPlayer.state.IsInSession then restore()
   else pcall(SetPlayerInvincible,PlayerId(),true) end
  end
  Wait(enabled and 100 or 500)
 end
end)
function FrontierAdminReadMarker()
 local ok,active=pcall(Citizen.InvokeNative,0x202B1BBFC6AB5EE4,Citizen.ResultAsInteger())
 if not ok or not truth(active) then notice('Place a map waypoint first.');return false end
 local got,p=pcall(Citizen.InvokeNative,0x29B30D07C3F7873B,Citizen.ResultAsVector())
 if not got or not p then notice('Unable to read map waypoint.');return false end
 TriggerServerEvent(E..'action','marker',{x=p.x,y=p.y})
 return true
end
RegisterNetEvent(E..'readMarker',function()if source==65535 then FrontierAdminReadMarker() end end)
RegisterNetEvent(E..'teleportMarker',function(x,y)
 if source~=65535 or teleporting or type(x)~='number' or type(y)~='number' then return end
 local ped=PlayerPedId()
 if not DoesEntityExist(ped) then return end
 teleporting=true
 local original=GetEntityCoords(ped)
 local frozen=false
 if type(IsEntityPositionFrozen)=='function' then local ok,v=pcall(IsEntityPositionFrozen,ped);frozen=ok and truth(v) end
 DoScreenFadeOut(250);Wait(300);FreezeEntityPosition(ped,true)
 local ran,found=pcall(function()
  -- Stream the target while frozen and faded; never use the waypoint Z blindly.
  for _,height in ipairs({900.0,700.0,500.0,350.0,250.0,150.0,100.0,50.0}) do
   SetEntityCoordsNoOffset(ped,x+0.0,y+0.0,height,false,false,false)
   for i=1,5 do
    RequestCollisionAtCoord(x+0.0,y+0.0,height);Wait(100)
    local ok,z=GetGroundZFor_3dCoord(x+0.0,y+0.0,height,false)
    if truth(ok) and type(z)=='number' and z==z and z>=-1000 and z<3000 then
     SetEntityCoordsNoOffset(ped,x+0.0,y+0.0,z+1.0,false,false,false)
     for j=1,15 do RequestCollisionAtCoord(x+0.0,y+0.0,z+1.0);if HasCollisionLoadedAroundEntity(ped) then return true end;Wait(100) end
     return false
    end
   end
  end
  return false
 end)
 if not ran or not found then
  SetEntityCoordsNoOffset(ped,original.x+0.0,original.y+0.0,original.z+0.0,false,false,false)
  for i=1,15 do RequestCollisionAtCoord(original.x,original.y,original.z);if HasCollisionLoadedAroundEntity(ped) then break end;Wait(100) end
 end
 FreezeEntityPosition(ped,frozen);DoScreenFadeIn(250);teleporting=false
 notice(ran and found and 'Teleported to map waypoint.' or 'Ground/collision not confirmed; returned to original position.')
end)
AddEventHandler('onClientResourceStop',function(r)if r==GetCurrentResourceName() then restore() end end)
