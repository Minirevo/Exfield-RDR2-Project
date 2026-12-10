SheriffCrimeClient={}
local M,E=SheriffCrimeClient,'frontier_sheriff:crime:'
local active,candidate,nextScan,status,requested=nil,nil,0,nil,false
local pending,localSpent,lastFinished=nil,{},nil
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
local function valid(p,ignoreSpent,claim)
 if not p or p==0 or not DoesEntityExist(p) or IsPedAPlayer(p) or not human(p) or IsPedDeadOrDying(p,true)then return false end
 local n=population(p);if not SheriffCrimeRules.clientPopulation(n,GetEntityModel(p),claim,humanModels) then return false end
 if ignoreSpent then return true end
 if localSpent[p] and localSpent[p]==GetEntityModel(p) then return false end
 if not NetworkGetEntityIsNetworked(p) then return true end
 local ok,spent=pcall(function()return Entity(p).state.frontierPocketSpent end);return not (ok and spent)
end
function M.append(list)
 if active or (pending and GetGameTimer()<pending.untilAt) then return end
 local now=GetGameTimer();local q=GetEntityCoords(PlayerPedId())
 if now>=nextScan then nextScan=now+850;candidate=nil;local best=SheriffCrimeConfig.reach
  for p,model in pairs(localSpent)do if not DoesEntityExist(p) or GetEntityModel(p)~=model then localSpent[p]=nil end end
  for _,p in ipairs(GetGamePool('CPed'))do if valid(p)then local d=#(GetEntityCoords(p)-q);if d<best then candidate,best=p,d end end end
 end
 if valid(candidate)then local p=GetEntityCoords(candidate)
  if #(p-q)<=SheriffCrimeConfig.reach then list[#list+1]={id='pickpocket:'..candidate,x=p.x,y=p.y,z=p.z,range=SheriffCrimeConfig.reach,label='Pickpocket',detail='Civilian · random item',icon='person',event=E..'interact',data=candidate,priority=-2}end
 end
end
local function begin(p)
 if active or IsNuiFocused() or not valid(p) or #(GetEntityCoords(p)-GetEntityCoords(PlayerPedId()))>SheriffCrimeConfig.reach then return end
 local model=SheriffCrimeRules.hash(GetEntityModel(p));local pop=population(p)
 if pending and GetGameTimer()<pending.untilAt then return end
 pending={ped=p,model=model,population=pop,untilAt=GetGameTimer()+6000}
 if not NetworkGetEntityIsNetworked(p) and truth(NetworkHasControlOfEntity(p)) and type(NetworkRegisterEntityAsNetworked)=='function' then
  pcall(NetworkRegisterEntityAsNetworked,p);local untilAt=GetGameTimer()+750
  while DoesEntityExist(p) and not NetworkGetEntityIsNetworked(p) and GetGameTimer()<untilAt do Wait(50)end
 end
 if not valid(p,false,pending) or #(GetEntityCoords(p)-GetEntityCoords(PlayerPedId()))>SheriffCrimeConfig.reach+.4 then pending=nil;return notice('Civilian moved away.')end
 local net=NetworkGetEntityIsNetworked(p) and NetworkGetNetworkIdFromEntity(p) or 0
 if type(net)~='number' or net<0 then net=0 end
 local q=GetEntityCoords(p);pending.net=net
 TriggerServerEvent(E..'begin',net,model,pop,{x=q.x,y=q.y,z=q.z},true)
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
 local claim=pending and pending.net==d.net and pending;pending=nil
 if not claim or not valid(claim.ped,true,claim) then TriggerServerEvent(E..'cancel',d.id);return end
 d.claim=claim;d.ped=d.localOnly and claim.ped or NetworkGetEntityFromNetworkId(d.net)
 if not d.localOnly and d.ped~=claim.ped then TriggerServerEvent(E..'cancel',d.id);return end
 if d.ped and d.ped~=0 and DoesEntityExist(d.ped)then localSpent[d.ped]=GetEntityModel(d.ped)end
 d.start=GetGameTimer()+d.lead;active=d
 CreateThread(function()
  local used={}
  while active==d do
   local ped=d.localOnly and d.ped or NetworkGetEntityFromNetworkId(d.net);local me=PlayerPedId()
   if not LocalPlayer.state.IsInSession or IsNuiFocused() or IsPedDeadOrDying(me,true) or IsPedOnMount(me) or IsPedInAnyVehicle(me,false) or ped~=d.ped or not valid(ped,true,d.claim) or #(GetEntityCoords(me)-GetEntityCoords(ped))>SheriffCrimeConfig.reach+.4 or IsControlJustPressed(0,0x156F7119) then stop(true);return end
   exports.frontier_interaction:Block(true)
   local elapsed=GetGameTimer()-d.start;local round=math.floor(math.max(0,elapsed)/d.roundMs)+1
   local marker=(math.max(0,elapsed)%d.roundMs)/d.roundMs
   if round>#d.targets then local q=GetEntityCoords(ped);lastFinished={id=d.id,ped=ped,claim=d.claim,untilAt=GetGameTimer()+10000};TriggerServerEvent(E..'finish',d.id,{p={x=q.x,y=q.y,z=q.z},model=SheriffCrimeRules.hash(GetEntityModel(ped)),alive=true});stop(false);return end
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
RegisterNetEvent(E..'localReact',function(id)
 if source~=65535 or not lastFinished or lastFinished.id~=id or GetGameTimer()>lastFinished.untilAt then return end
 local p,claim=lastFinished.ped,lastFinished.claim;lastFinished=nil
 if valid(p,true,claim) then pcall(Citizen.InvokeNative,0x22B0D0E37CCB840D,p,PlayerPedId(),40.0,10000,0,2.0,0)end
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
