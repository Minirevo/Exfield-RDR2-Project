SheriffCrimeClient={}
local M,E=SheriffCrimeClient,'frontier_sheriff:crime:'
local active,candidate,nextScan,status,requested=nil,nil,0,nil,false
local function truth(v)return v==true or v==1 end
local function notice(msg)
 if GetResourceState('frontier_hud')=='started'then TriggerEvent('frontier_hud:notify','Wanted',msg,'warning')else TriggerEvent('chat:addMessage',{args={'Wanted',msg}})end
end
local humanModels={};for _,name in ipairs(SheriffCrimeConfig.humanModels)do humanModels[SheriffCrimeRules.hash(joaat(name))]=true end
local function human(p)
 if type(IsPedHuman)=='function' then local ok,v=pcall(IsPedHuman,p);if ok then return truth(v)end end
 return humanModels[SheriffCrimeRules.hash(GetEntityModel(p))]==true
end
local function population(p)
 if type(GetEntityPopulationType)=='function' then local ok,v=pcall(GetEntityPopulationType,p);if ok then return v end end
end
local function valid(p)
 if not p or p==0 or not DoesEntityExist(p) or IsPedAPlayer(p) or not human(p) or IsPedDeadOrDying(p,true)then return false end
 local n=population(p);if n~=nil and n~=0 and not SheriffCrimeRules.ambientPopulation(n) then return false end
 return not NetworkGetEntityIsNetworked(p) or not Entity(p).state.frontierPocketSpent
end
function M.append(list)
 if active then return end
 local now=GetGameTimer();local q=GetEntityCoords(PlayerPedId())
 if now>=nextScan then nextScan=now+850;candidate=nil;local best=SheriffCrimeConfig.reach
  for _,p in ipairs(GetGamePool('CPed'))do if valid(p)then local d=#(GetEntityCoords(p)-q);if d<best then candidate,best=p,d end end end
 end
 if valid(candidate)then local p=GetEntityCoords(candidate)
  if #(p-q)<=SheriffCrimeConfig.reach then list[#list+1]={id='pickpocket:'..candidate,x=p.x,y=p.y,z=p.z,range=SheriffCrimeConfig.reach,label='Pickpocket',detail='Civilian · random item',icon='person',event=E..'interact',data=candidate,priority=-2}end
 end
end
local function begin(p)
 if active or IsNuiFocused() or not valid(p) or #(GetEntityCoords(p)-GetEntityCoords(PlayerPedId()))>SheriffCrimeConfig.reach then return end
 local model=SheriffCrimeRules.hash(GetEntityModel(p));local pop=population(p)
 if not NetworkGetEntityIsNetworked(p) then
  if not truth(NetworkHasControlOfEntity(p)) or type(NetworkRegisterEntityAsNetworked)~='function' then return notice('Civilian is not networked.')end
  pcall(NetworkRegisterEntityAsNetworked,p);local untilAt=GetGameTimer()+1000
  while DoesEntityExist(p) and not NetworkGetEntityIsNetworked(p) and GetGameTimer()<untilAt do Wait(50)end
 end
 if not DoesEntityExist(p) or not NetworkGetEntityIsNetworked(p)then return notice('Civilian could not be networked.')end
 local net=NetworkGetNetworkIdFromEntity(p);if net and net>0 then TriggerServerEvent(E..'begin',net,model,pop)else notice('Civilian network ID is not ready.')end
end
AddEventHandler(E..'interact',begin)
RegisterCommand('pickpocket',function()if active or IsNuiFocused() or not LocalPlayer.state.IsInSession then return end;local list={};nextScan=0;M.append(list);if list[1]then begin(list[1].data)else notice('No eligible civilian nearby.')end end,false)
local function stop(cancel)
 local a=active;active=nil;if a and cancel then TriggerServerEvent(E..'cancel',a.id)end
 exports.frontier_interaction:Work(false);exports.frontier_interaction:Block(false)
end
RegisterNetEvent(E..'cancel',function()if source==65535 then stop(false)end end)
RegisterNetEvent(E..'start',function(d)
 if source~=65535 or active or type(d)~='table'then return end
 d.start=GetGameTimer()+d.lead;active=d
 CreateThread(function()
  local used={}
  while active==d do
   local ped=NetworkGetEntityFromNetworkId(d.net);local me=PlayerPedId()
   if not LocalPlayer.state.IsInSession or IsNuiFocused() or IsPedDeadOrDying(me,true) or IsPedOnMount(me) or IsPedInAnyVehicle(me,false) or ped==0 or not DoesEntityExist(ped) or #(GetEntityCoords(me)-GetEntityCoords(ped))>SheriffCrimeConfig.reach+.4 or IsControlJustPressed(0,0x156F7119) then stop(true);return end
   exports.frontier_interaction:Block(true)
   local elapsed=GetGameTimer()-d.start;local round=math.floor(math.max(0,elapsed)/d.roundMs)+1
   local marker=(math.max(0,elapsed)%d.roundMs)/d.roundMs
   if round>#d.targets then TriggerServerEvent(E..'finish',d.id);stop(false);return end
   exports.frontier_interaction:Work({label='Pickpocket · '..round..'/'..#d.targets,progress=round-1,total=#d.targets,marker=marker,target=d.targets[round]/d.roundMs,width=d.width/d.roundMs,result=elapsed<0 and 'Ready...' or nil})
   DisableControlAction(0,0xD9D0E1C0,true)
   if elapsed>=0 and not used[round] and IsDisabledControlJustPressed(0,0xD9D0E1C0)then used[round]=true;TriggerServerEvent(E..'hit',d.id,round)end
   Wait(0)
  end
 end)
end)
local function entities(net,src)local p=NetworkGetEntityFromNetworkId(net);local id=GetPlayerFromServerId(src);return p,id~=-1 and GetPlayerPed(id) or 0 end
RegisterNetEvent(E..'observe',function(id,net,src)
 if source~=65535 then return end
 local p,t=entities(net,src);local visible=false
 if p~=0 and t~=0 and DoesEntityExist(p) and DoesEntityExist(t) and not IsPedAPlayer(p) and truth(NetworkHasControlOfEntity(p)) and type(HasEntityClearLosToEntity)=='function' then local ok,v=pcall(HasEntityClearLosToEntity,p,t,17);visible=ok and truth(v)end
 TriggerServerEvent(E..'observed',id,visible)
end)
RegisterNetEvent(E..'react',function(net,src)
 if source~=65535 then return end
 local p,t=entities(net,src)
 if p~=0 and t~=0 and DoesEntityExist(p) and not IsPedAPlayer(p) and truth(NetworkHasControlOfEntity(p))then pcall(Citizen.InvokeNative,0x22B0D0E37CCB840D,p,t,40.0,10000,0,2.0,0)end
end)
RegisterNetEvent(E..'status',function(d)
 if source~=65535 then return end
 status=d or nil;TriggerEvent('frontier_hud:wanted',status or false)
 if requested then requested=false;notice(status and ('Wanted: %s%s · $%.2f · %s'):format(string.rep('★',status.stars),string.rep('☆',5-status.stars),status.bounty/100,status.department) or 'No active wanted record.')end
end)
RegisterCommand('wanted',function()requested=true;TriggerServerEvent(E..'statusRequest')end,false)
CreateThread(function()
 local was=false
 while true do local now=LocalPlayer.state.IsInSession==true
  if now and not was then TriggerServerEvent(E..'statusRequest')elseif not now and was then status=nil;TriggerEvent('frontier_hud:wanted',false);if active then stop(true)end end
  was=now;Wait(1500)
 end
end)
AddEventHandler('onClientResourceStop',function(r)if r==GetCurrentResourceName()then stop(false);TriggerEvent('frontier_hud:wanted',false)end end)
