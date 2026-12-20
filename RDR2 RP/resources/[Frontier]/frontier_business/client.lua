local opened=false
local function close() opened=false;SetNuiFocus(false,false);SendNUIMessage({type='close'}) end
RegisterCommand('business',function() TriggerServerEvent('frontier_business:open') end,false)
local openLicenses=false
AddEventHandler('frontier_business:openLicenses',function()TriggerEvent('frontier_bank:openLicenses')end)
RegisterNUICallback('bankLicenses',function(d,cb)
 if not opened or GetResourceState('frontier_bank')~='started' then cb({ok=false});return end
 close();SetTimeout(100,function()TriggerEvent('frontier_bank:openLicenses',type(d)=='table' and d.company or '')end);cb({ok=true})
end)
RegisterNetEvent('frontier_business:view',function(d) if source~=65535 then return end;opened=true;SetNuiFocus(true,true);SendNUIMessage({type='view',data=d,openLicenses=openLicenses});openLicenses=false end)
RegisterNetEvent('frontier_business:close',function() if source==65535 then close() end end)
RegisterNetEvent('frontier_business:notice',function(m) if source~=65535 then return end;if not opened then if GetResourceState('frontier_hud')=='started' then TriggerEvent('frontier_hud:notify','Business',tostring(m)) else FrontierChat({args={'Business',m}}) end end;SendNUIMessage({type='notice',message=m}) end)
RegisterNUICallback('close',function(_,cb) close();cb({ok=true}) end)
RegisterNetEvent('frontier_business:result',function(d) if source==65535 then SendNUIMessage({type='result',data=d}) end end)
RegisterNUICallback('action',function(d,cb) if not opened then cb({ok=false});return end;TriggerServerEvent('frontier_business:action',d.action,d.data,d.request);cb({ok=true}) end)
RegisterNUICallback('refresh',function(_,cb) if opened then TriggerServerEvent('frontier_business:refresh') end;cb({ok=opened}) end)
RegisterNUICallback('management',function(_,cb) if opened then TriggerServerEvent('frontier_business:open') end;cb({ok=opened}) end)
AddEventHandler('onClientResourceStop',function(r) if r==GetCurrentResourceName() then close() end end)

RegisterNUICallback('jobs',function(d,cb)
 if not opened or type(d)~='table' or type(d.company)~='string' then cb({ok=false,message='Select a company first.'});return end
 if GetResourceState('frontier_jobs')~='started' then cb({ok=false,message='frontier_jobs is not started on the client.'});return end
 close();TriggerEvent('frontier_jobs:manage',d.company);cb({ok=true})
end)

RegisterNUICallback('hospitalityStation',function(d,cb)
 if not opened or type(d)~='table' or type(d.sid)~='string' or type(d.fid)~='string' or GetResourceState('frontier_production')~='started' then cb({ok=false});return end
 close();SetTimeout(100,function()TriggerEvent('frontier_production:stationOpen',d.sid,d.fid)end);cb({ok=true})
end)

-- Client-only route using the authorized directory snapshot; this neither opens nor grants access to a counter.
RegisterNUICallback('markVenue',function(d,cb)
 local p=type(d)=='table' and d.point
 if not opened or type(p)~='table' then cb({ok=false});return end
 for _,axis in ipairs({'x','y','z'})do local n=p[axis];if type(n)~='number' or n~=n or math.abs(n)>20000 then cb({ok=false});return end end
 local ok=pcall(function()
  Citizen.InvokeNative(0x9E0AB9AAEE87CE28)
  Citizen.InvokeNative(0x3D3D15AF7BCAAF83,joaat('COLOR_RED'),true,true)
  Citizen.InvokeNative(0x64C59DD6834FA942,p.x+0.0,p.y+0.0,p.z+0.0,false)
  Citizen.InvokeNative(0x4426D65E029A4DC0,true)
 end);cb({ok=ok})
end)

RegisterNetEvent('frontier_business:hospitalityReady',function(item,n)
 if source~=65535 or type(item)~='string' or type(n)~='number'then return end
 if GetResourceState('frontier_hud')=='started'then TriggerEvent('frontier_hud:notify','Kitchen',FrontierText('Order ready for pickup')..': '..n..' × '..FrontierText(item))end
end)
