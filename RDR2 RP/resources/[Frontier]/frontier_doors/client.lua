local applied={}
CreateThread(function()
 while true do
  if LocalPlayer.state.IsInSession then
   local p=GetEntityCoords(PlayerPedId())
   for id,d in pairs(FrontierPublicDoors) do
    if #(p-d.pos)<100.0 then
     local ok,err=pcall(function()
      if not IsDoorRegisteredWithSystem(id) then AddDoorToSystemNew(id,true,true,false,0,0,false) end
      DoorSystemSetDoorState(id,0)
      SetDoorNetworked(id)
     end)
     if not ok and not applied[id] then print('[frontier_doors] '..d.label..': '..tostring(err)) end
     applied[id]=true
    end
   end
  end
  Wait(5000)
 end
end)
