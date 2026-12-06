-- Observe only the exact network IDs published by the server.
-- No observer creates a wagon or draft horse. Never remove an unrelated
-- networked entity, or guess from model/proximity alone.
local function truth(v)return v==true or v==1 end
local function harness(v,slot)
 local ok,p=pcall(Citizen.InvokeNative,0xA8BA0BAE0173457B,v,slot,Citizen.ResultAsInteger())
 return ok and p or 0
end
local function reconcile(v,team,debug)
 if type(team)~='table' or #team<1 or #team>4 then return end
 for _,d in ipairs(team)do
  local slot,net=tonumber(d.slot),tonumber(d.net)
  if slot and slot>=0 and slot<=3 and net and net>0 then
   local ok,p=pcall(NetworkGetEntityFromNetworkId,net)
   if ok and p and p~=0 and DoesEntityExist(p) then
    local actual=harness(v,slot)
    if debug then print(('[frontier_draft] wagon=%d slot=%d expected=%d actual=%s'):format(v,slot,p,tostring(actual)))end
    if actual~=p then
     -- Do not delete any networked horse. A local-only phantom may only
     -- be removed when it is actually in this exact registered slot.
     if actual and actual~=0 and DoesEntityExist(actual) and IsEntityAPed(actual) and not truth(IsPedAPlayer(actual)) and not truth(NetworkGetEntityIsNetworked(actual)) and GetEntityModel(actual)==GetEntityModel(p) then
      local rider=type(GetRiderOfMount)=='function' and GetRiderOfMount(actual,false) or nil
      if rider==0 then pcall(DeleteEntity,actual)end
     end
     if truth(NetworkHasControlOfEntity(v)) and truth(NetworkHasControlOfEntity(p)) and (harness(v,slot)==0 or not DoesEntityExist(harness(v,slot))) then
      pcall(Citizen.InvokeNative,0x316CDB5B6E8F4110,p,v,slot,Citizen.ResultAsInteger())
     end
    end
   end
  end
 end
end
local function scan(debug)
 if not LocalPlayer.state.IsInSession then return end
 for _,v in ipairs(GetGamePool('CVehicle'))do
  local team=Entity(v).state.frontierDraftTeam
  if type(team)=='table' then
   local ok,err=pcall(reconcile,v,team,debug)
   if not ok and debug then print('[frontier_draft] '..tostring(err))end
  end
 end
end
RegisterCommand('frontierdraftcheck',function()scan(true)end,false)
CreateThread(function()while true do scan(false);Wait(2000)end end)
