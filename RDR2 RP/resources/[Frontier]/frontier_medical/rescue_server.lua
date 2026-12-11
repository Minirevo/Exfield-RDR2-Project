-- Server-owned dispatch leases and lifecycle. Client only creates and drives
-- the network ped; no client event may declare treatment or invoice complete.
FrontierMedicalRescue={}
local N,R,C=FrontierMedicalRescue,FrontierMedicalRescueRules,FrontierMedicalConfig.rescue
local E='frontier_medical:rescue:'
local A,jobs,bills={}, {}, {}
local function exists(p)return p and p~=0 and DoesEntityExist(p)end
local function coords(p)if exists(p)then local q=GetEntityCoords(p);return {x=q.x,y=q.y,z=q.z}end end
local function native(fn,...)
 if type(fn)~='function' then return nil end
 local ok,v=pcall(fn,...);if ok then return v end
end
local function tell(j,msg)
 if A.cid(j.src)==j.patient then A.notify(j.src,msg);TriggerClientEvent('frontier_medical:dispatchPatient',j.src,true,msg)end
end
local function remove(j,reason,retry)
 if jobs[j.src]~=j then return end
 jobs[j.src]=nil
 if retry and A.board.calls[j.src]==j.call then j.call.npcRetry=GetGameTimer()+C.retryMs end
 local owner=exists(j.ped) and native(NetworkGetEntityOwner,j.ped)
 if exists(j.ped) then pcall(DeleteEntity,j.ped)end
 TriggerClientEvent(E..'cleanup',j.src,j.id,j.net or 0)
 if owner and owner>0 and owner~=j.src then TriggerClientEvent(E..'cleanup',owner,j.id,j.net or 0)end
 if reason and retry and A.cid(j.src)==j.patient then tell(j,reason..' Emergency call remains open.')end
end
function N.cancel(src,reason)local j=jobs[src];if j then remove(j,reason,false)end end
function N.close(src,call)local j=jobs[src];if j and j.call==call and j.phase~='depart' then remove(j,nil,false)end end
function N.status(src)
 local j=jobs[src];if not j or j.phase=='depart' then return end
 return j.phase,R.distance(coords(j.ped),A.position(src))
end
function N.treating(src)local j=jobs[src];return j and j.phase=='treat' or false end
local function valid(j)
 local call=A.board.calls[j.src];local v=A.down(j.src)
 return A.ready() and call==j.call and not call.responder and v and v.id==j.patient and v.state.life==j.life and GetPlayerRoutingBucket(j.src)==j.bucket
end
local function sendTask(j,phase,force)
 if not exists(j.ped)then return false end
 local owner=native(NetworkGetEntityOwner,j.ped)
 if type(owner)~='number' or owner<=0 then return false end
 local now=GetGameTimer()
 if force or owner~=j.owner or now-(j.lastTask or 0)>=4000 then
  j.owner=owner;j.lastTask=now
  TriggerClientEvent(E..'task',owner,{id=j.id,net=j.net,phase=phase,patient=j.src,point=phase=='depart' and j.depart or A.position(j.src)})
 end
 return true
end
local function begin(call)
 local id=A.uid()
 if not id then call.npcRetry=GetGameTimer()+C.retryMs;return end
 if jobs[call.source] or A.board.calls[call.source]~=call or call.responder or not A.down(call.source) then return end
 local p=A.position(call.source);if not p then return end
 local j={id=id,src=call.source,patient=call.patient,life=call.life,bucket=call.bucket,call=call,origin=p,phase='spawn',deadline=GetGameTimer()+C.spawnTimeout}
 j.old={};if type(GetAllPeds)=='function' then for _,ped in ipairs(GetAllPeds())do j.old[ped]=true end end
 jobs[j.src]=j
 tell(j,'An emergency medic is on the way.')
 TriggerClientEvent(E..'spawn',j.src,{id=j.id,point=p,model=C.model,min=C.spawnMin,max=C.spawnMax})
end
local function register(src,id,net)
 local j=jobs[src]
 if not j or j.id~=id or j.phase~='spawn' or GetGameTimer()>j.deadline or not valid(j) or type(net)~='number' or net%1~=0 or net<1 or net>65535 then return end
 local p=NetworkGetEntityFromNetworkId(net)
 if not exists(p) or j.old[p] or p==GetPlayerPed(src) or native(GetEntityType,p)~=1 or native(NetworkGetEntityOwner,p)~=src or native(GetEntityRoutingBucket,p)~=j.bucket or native(GetEntityModel,p)==nil then return end
 if (GetEntityModel(p)&0xffffffff)~=(joaat(C.model)&0xffffffff) or not R.spawnDistance(R.distance(coords(p),j.origin))then return end
 for _,pl in pairs(exports.frontier_core:GetPlayers())do if GetPlayerPed(pl.source)==p then return end end
 for _,other in pairs(jobs)do if other~=j and other.ped==p then return end end
 j.ped=p;j.net=net;j.old=nil;j.phase='travel';j.deadline=GetGameTimer()+C.travelTimeout;j.hardDeadline=j.deadline+C.treatMs+6000;j.depart=coords(p)
 if type(SetEntityOrphanMode)=='function' then pcall(SetEntityOrphanMode,p,2)end
 pcall(function()Entity(p).state:set('frontierRescue',j.id,true)end)
 TriggerClientEvent(E..'accepted',src,id,net)
 sendTask(j,'travel',true)
end
local function step(j,now)
 if j.phase=='depart' then
  if not exists(j.ped) or now>=j.deadline or R.distance(coords(j.ped),A.position(j.src))>=C.departDistance then remove(j,nil,false)else sendTask(j,'depart')end
  return
 end
 if not valid(j) then return remove(j,nil,false)end
 if now>=j.deadline or (j.hardDeadline and now>=j.hardDeadline) then return remove(j,'The NPC medic could not reach you.',true)end
 if j.phase=='spawn' then return end
 if not exists(j.ped) or NetworkGetEntityFromNetworkId(j.net)~=j.ped then return remove(j,'The NPC medic was lost.',true)end
 local owner=native(NetworkGetEntityOwner,j.ped)
 if not j.aliveAt or j.aliveOwner~=owner or now-j.aliveAt>6500 then
  sendTask(j,j.phase);return
 end
 local patient=A.position(j.src);local d=R.distance(coords(j.ped),patient)
 if j.phase=='travel' then
  if d<=C.reach and not A.busy(j.patient) then
   j.phase='treat';j.treatUntil=now+C.treatMs;j.deadline=j.treatUntil+6000
   tell(j,'The medic has arrived and is stabilizing you.')
   sendTask(j,'treat',true)
  else sendTask(j,'travel')end
 elseif j.phase=='treat' then
  if d>C.reach+1 or A.busy(j.patient)then j.phase='travel';j.deadline=math.min(now+C.travelTimeout,j.hardDeadline);sendTask(j,'travel',true);return end
  sendTask(j,'treat')
  if now>=j.treatUntil then
   -- Mark departing before publication closes the dispatch call.
   j.phase='depart';j.deadline=now+C.departMs
   if not A.treat(j) then return remove(j,nil,false)end
   bills[j.id]={job=j,next=0,tries=0}
   A.notify(j.src,'Emergency treatment complete. You have regained consciousness.')
   sendTask(j,'depart',true)
  end
 end
end
function N.init(adapter)
 A=adapter
 RegisterNetEvent(E..'register',function(id,net)register(source,id,net)end)
 RegisterNetEvent(E..'presence',function(id,net,alive)
  local src=source;if type(id)~='string' or type(alive)~='boolean' then return end
  for _,j in pairs(jobs)do if j.id==id and j.net==net and exists(j.ped) and native(NetworkGetEntityOwner,j.ped)==src then
   if not alive then remove(j,'The NPC medic is incapacitated.',true)else j.aliveAt=GetGameTimer();j.aliveOwner=src end
   return
  end end
 end)
 RegisterNetEvent(E..'failed',function(id)local j=jobs[source];if j and j.id==id and j.phase=='spawn'then remove(j,'The NPC medic could not be spawned.',true)end end)
 CreateThread(function()
  while true do
   local now=GetGameTimer()
   if C.enabled and A.ready() then
    for _,j in pairs(jobs)do local ok,why=pcall(step,j,now);if not ok then print('[frontier_medical] Rescue step: '..tostring(why));remove(j,'NPC rescue interrupted.',true)end end
    local count=0;for _ in pairs(jobs)do count=count+1 end
    for _,call in pairs(A.board.calls)do
     call.npcOpened=call.npcOpened or now
     if count<C.maxActive and not jobs[call.source] and not call.responder and now>=(call.npcRetry or 0) and call.bucket==0 and A.down(call.source) and not A.busy(call.patient)then
      local available=false
      for src in pairs(A.board.duty)do if src~=call.source and A.responderReady(src) and GetPlayerRoutingBucket(src)==call.bucket then available=true;break end end
      if R.due(now,call.npcOpened,available,false)then
       local ok,why=pcall(begin,call);if not ok then print('[frontier_medical] Rescue spawn: '..tostring(why));call.npcRetry=now+C.retryMs end
       if jobs[call.source]then count=count+1 end
      end
     end
    end
   else
    for _,j in pairs(jobs)do remove(j,nil,false)end
   end
   Wait(1000)
  end
 end)
 CreateThread(function()
  while true do
   local now=GetGameTimer()
   for id,b in pairs(bills)do if now>=b.next then
    b.next=now+10000;b.tries=b.tries+1
    local ok,done=pcall(A.bill,b.job)
    if ok and done then bills[id]=nil
    elseif b.tries>=12 then print('[frontier_medical] Rescue invoice pending: '..id);bills[id]=nil end
   end end
   Wait(1000)
  end
 end)
 AddEventHandler('onResourceStop',function(r)if r==GetCurrentResourceName()then for _,j in pairs(jobs)do remove(j,nil,false)end end end)
end
