-- Shared city patrols and bounded player-specific responses. Entity creation is
-- leased to a nearby client; only server proximity and the wanted registry can arrest.
SheriffNpcLaw={}
local N,R,C=SheriffNpcLaw,SheriffCrimeRules,SheriffCrimeConfig.npcLaw
local E='frontier_sheriff:npcLaw:'
local A,actors,patrols,groups,profiles,spotRate,gunRate,cooldown={}, {}, {}, {}, {}, {}, {}, {}
local serial=0
local warrantResponses={}
local core=exports.frontier_core
local civilians={};for _,name in ipairs(SheriffCrimeConfig.humanModels)do civilians[R.hash(joaat(name))]=true end
local function exists(p)return p and p~=0 and DoesEntityExist(p)end
local function native(fn,...)
 if type(fn)~='function' then return nil end
 local ok,v=pcall(fn,...);if ok then return v end
end
local function pos(p)if exists(p)then local q=GetEntityCoords(p);return {x=q.x,y=q.y,z=q.z}end end
local function dist(p,q)return SheriffRules.distance(p,q)end
local function city(p)
 local best,range
 for id,c in pairs(C.towns)do local d=dist(p,SheriffConfig.stations[id]);if d<=c.radius and (not range or d<range)then best,range=id,d end end
 return best
end
local function count(kind)
 local n=0;for _,a in pairs(actors)do if not kind or a.kind==kind then n=n+1 end end;return n
end
local function publish()
 local out={}
 for id,a in pairs(actors)do if a.net and not a.deadAt then out[id]={net=a.net,town=a.town,kind=a.kind}end end
 GlobalState.frontierNpcLaw=out
end
function N.update(src,p)
 if not A.cid then return end
 if p then profiles[src]={who=A.cid(src),stars=tonumber(p.stars) or 0,expires=tonumber(p.expires) or 0}
 else profiles[src]=nil end
end
local function stars(src)
 local v=profiles[src]
 if not v or v.who~=A.cid(src) or v.expires>0 and v.expires<=os.time() then return 0 end
 return v.stars
end
function N.isOfficer(p)
 for _,a in pairs(actors)do if a.ped==p and exists(p)then return true end end
 return false
end
function N.near(q)
 if not C.enabled or not q then return false end
 local now=GetGameTimer()
 for _,a in pairs(actors)do
  if a.ped and not a.deadAt and a.aliveAt and now-a.aliveAt<=C.taskMs*3 and dist(pos(a.ped),q)<=C.witnessRange then return true end
 end
 return false
end
local function remove(a,retry,exhausted)
 if actors[a.id]~=a then return end
 actors[a.id]=nil
 local slot=a.slots[a.slot]
 if slot and slot.actor==a then slot.actor=nil;slot.retryAt=GetGameTimer()+(retry and C.retryMs or 0);if exhausted then slot.exhausted=true end end
 local owner=exists(a.ped) and native(NetworkGetEntityOwner,a.ped)
 if exists(a.ped)then pcall(DeleteEntity,a.ped)end
 TriggerClientEvent(E..'cleanup',a.spawner,a.id,a.net or 0)
 if owner and owner>0 and owner~=a.spawner then TriggerClientEvent(E..'cleanup',owner,a.id,a.net or 0)end
 publish()
end
function N.pursued(src)return groups[src]~=nil end
exports('UnderworldHandoffBlocked',function(src)
 if GetInvokingResource()~='frontier_outlaw' then return true end
 return N.pursued(src)
end)
local function groupEnd(src)
 local g=groups[src];if not g then return end
 groups[src]=nil;cooldown[src]=GetGameTimer()+C.cooldownMs
 for _,slot in pairs(g.slots)do if slot.actor then remove(slot.actor,false,false)end end
end
function N.stop(src)groupEnd(src)end
local function create(slot,slots,index,kind,town,src,anchor,target)
 if count()>=C.maxActors or kind=='response' and count('response')>=C.maxResponse or not anchor or not A.cid(src) then return end
 serial=serial+1;local id=('law:%d:%d'):format(os.time(),serial)
 local a={id=id,kind=kind,town=town,spawner=src,spawnerId=A.cid(src),anchor=anchor,model=C.towns[town].model,target=target,slots=slots,slot=index,deadline=GetGameTimer()+C.spawnTimeout,old={}}
 if type(GetAllPeds)=='function' then for _,ped in ipairs(GetAllPeds() or {})do a.old[ped]=true end end
 actors[id]=a;slot.actor=a
 TriggerClientEvent(E..'spawn',src,{id=id,model=a.model,point=anchor,min=18,max=40})
end
local function task(a,mode,target,force)
 if not exists(a.ped) or a.deadAt then return end
 local owner=native(NetworkGetEntityOwner,a.ped);if not owner or owner<=0 then return end
 local now=GetGameTimer()
 if force or owner~=a.owner or a.mode~=mode or a.taskTarget~=target or now-(a.lastTask or 0)>=C.taskMs then
  a.owner=owner;a.mode=mode;a.taskTarget=target;a.lastTask=now
  TriggerClientEvent(E..'task',owner,{id=a.id,net=a.net,mode=mode,target=target,point=target and A.pos(target) or a.patrolPoint or a.anchor})
 end
end
local function register(src,id,net)
 local a=type(id)=='string' and actors[id]
 if not a or a.spawner~=src or a.spawnerId~=A.cid(src) or type(net)~='number' or net%1~=0 or net<1 or net>65535 then return end
 if a.ped then if a.net==net then TriggerClientEvent(E..'accepted',src,id,net)end;return end
 if GetGameTimer()>a.deadline or GetPlayerRoutingBucket(src)~=0 then return end
 local ped=NetworkGetEntityFromNetworkId(net)
 if not exists(ped) or a.old[ped] or native(GetEntityType,ped)~=1 or native(NetworkGetEntityOwner,ped)~=src or native(GetEntityRoutingBucket,ped)~=0 or R.hash(native(GetEntityModel,ped))~=R.hash(joaat(a.model)) or not R.npcSpawnDistance(dist(pos(ped),a.anchor)) then return end
 for _,pl in pairs(core:GetPlayers())do if GetPlayerPed(pl.source)==ped then return end end
 if N.isOfficer(ped)then return end
 a.ped=ped;a.net=net;a.old=nil;a.aliveAt=GetGameTimer();a.patrolPoint=pos(ped)
 if type(SetEntityOrphanMode)=='function'then pcall(SetEntityOrphanMode,ped,2)end
 pcall(function()Entity(ped).state:set('frontierNpcLaw',id,true)end)
 TriggerClientEvent(E..'accepted',src,id,net);publish()
 local mode=a.kind=='patrol' and 'patrol' or select(2,R.npcResponse(stars(a.target)))
 if mode then task(a,mode,a.target,true)end
end
local function sighted(src,town)
 if stars(src)<2 or not town or A.officer(src) or A.restrained(src) or not A.alive(src) then return end
 local now=GetGameTimer();local g=groups[src]
 if g and g.who==A.cid(src) then g.lastSeen=now;return end
 if now<(cooldown[src] or 0)then return end
 groups[src]={who=A.cid(src),town=town,started=now,lastSeen=now,slots={},origin=A.pos(src)}
 A.notify(src,stars(src)>=4 and 'Law enforcement has located you. Armed reinforcements incoming.' or 'Law enforcement has located you. Stop and surrender to be taken alive.')
end
-- Only the trusted outlaw server can request a response after executing
-- a valid warrant. Wait for the verified crime journal before issuing leases.
exports('UnderworldWarrantResponse',function(src)
 if GetInvokingResource()~='frontier_outlaw' or not C.enabled or not A.ready or not A.ready() or not A.cid(src) or not A.pos(src) then return false end
 warrantResponses[src]={who=A.cid(src),origin=A.pos(src),expires=GetGameTimer()+45000}
 return true
end)
local function sightEvidence(src,w)
 local q=A.pos(src);local town=city(q)
 if not town or stars(src)<2 or type(w)~='table' or w.visible~=true or not R.ambientPopulation(w.population) or not civilians[R.hash(w.model)]then return end
 local v=R.xyz(w.p);local net=w.net
 if not v or dist(v,q)>C.civilianRange or type(net)~='number' or net%1~=0 or net<0 or net>65535 then return end
 local ped=net>0 and NetworkGetEntityFromNetworkId(net) or 0
 if exists(ped)then
  if native(GetEntityType,ped)~=1 or native(GetEntityRoutingBucket,ped)~=0 or dist(pos(ped),v)>5 or N.isOfficer(ped)then return end
  for _,pl in pairs(core:GetPlayers())do if GetPlayerPed(pl.source)==ped then return end end
  local m=R.hash(native(GetEntityModel,ped));if m~=0 and m~=R.hash(w.model)then return end
  local pop=native(GetEntityPopulationType,ped)
  if pop and pop~=0 and pop~=6 and not R.ambientPopulation(pop)then return end
 elseif not SheriffCrimeConfig.localFallback then return end
 -- Unsynchronized witnesses can initiate only this player's own existing wanted response.
 sighted(src,town)
end
local function activeActor(a,now)
 if not a.ped then if now>a.deadline or a.spawnerId~=A.cid(a.spawner)then remove(a,true,false)end;return false end
 if not exists(a.ped) or NetworkGetEntityFromNetworkId(a.net)~=a.ped then remove(a,true,false);return false end
 if a.deadAt then if now-a.deadAt>=10000 then remove(a,true,a.kind=='response')end;return false end
 if a.aliveAt and now-a.aliveAt>30000 then remove(a,true,false);return false end
 return true
end
local function tick(now)
 local towns,players={},{}
 for _,pl in pairs(core:GetPlayers())do
  local src=pl.source;local q=A.pos(src);local who=A.cid(src)
  if who and q then
   players[src]={p=q,who=who,town=city(q)}
   local town=players[src].town
   if town then
    local old=towns[town]
    if not old or dist(q,SheriffConfig.stations[town])<dist(old.p,SheriffConfig.stations[town]) then towns[town]={src=src,p=q}end
   end
  end
 end
 for src,w in pairs(warrantResponses)do
  local v=players[src];local officer=false
  for id in pairs(players)do if A.officer(id) then officer=true;break end end
  if officer or not v or v.who~=w.who or now>=w.expires or dist(v.p,w.origin)>75 or not A.alive(src) then warrantResponses[src]=nil
  elseif stars(src)>=2 then
   local nearest,d
   for id in pairs(C.towns)do local n=dist(v.p,SheriffConfig.stations[id]);if not d or n<d then nearest,d=id,n end end
   sighted(src,nearest);warrantResponses[src]=nil
  end
 end
 for town,c in pairs(C.towns)do
  local slots=patrols[town] or {};patrols[town]=slots
  local active=towns[town]
  for i=1,c.count do
   local slot=slots[i] or {};slots[i]=slot;local a=slot.actor
   if a then
    if active then
     a.emptyAt=nil
     local close=false
     local q=pos(a.ped)
     if not q then close=true else
      for _,v in pairs(players)do if v.town==town and dist(q,v.p)<=110 then close=true;break end end
     end
     if close then a.remoteAt=nil else a.remoteAt=a.remoteAt or now end
    else a.emptyAt=a.emptyAt or now;a.remoteAt=nil end
    if a.emptyAt and now-a.emptyAt>=C.leaveGrace or a.remoteAt and now-a.remoteAt>=25000 then remove(a,false,false)
    elseif activeActor(a,now) then
     local best,bestDist,mode
     for src,v in pairs(players)do
      local n=stars(src);local d=dist(pos(a.ped),v.p)
      if v.town==town and n>=2 and not A.officer(src) and not A.restrained(src) and A.alive(src) and d<=C.witnessRange and (not bestDist or d<bestDist)then best,bestDist,mode=src,d,n>=4 and 'lethal' or 'capture' end
     end
     if best then
      task(a,mode,best)
      if mode=='capture' and bestDist<=C.captureReach then
       if a.captureTarget~=best then a.captureTarget=best;a.captureAt=now end
       if now-(a.captureAt or now)>=C.captureMs then A.run(best,function()if A.alive(best) and not A.restrained(best) and stars(best)>=2 and stars(best)<=3 and dist(pos(a.ped),A.pos(best))<=C.captureReach then SheriffCrime.npcBook(best,town,C.sentenceSeconds)end end)end
      else a.captureTarget=nil;a.captureAt=nil end
     else a.captureTarget=nil;a.captureAt=nil;task(a,'patrol',nil)end
    end
   elseif active and now>=(slot.retryAt or 0) then
    -- Use the nearby player's stream region, rather than spawn every patrol
    -- on the far side of the city. Distinct slots choose distinct spawn leases.
    local anchor=active.p
    create(slot,slots,i,'patrol',town,active.src,anchor,nil)
   end
  end
 end
 for src,v in pairs(players)do
  if v.town and not A.officer(src) and not A.restrained(src) and A.alive(src) and N.near(v.p) then
   if stars(src)>=2 then sighted(src,v.town)
   elseif stars(src)==0 and now>=(gunRate[src] or 0)then
    gunRate[src]=now+5000
    local ok,armed=pcall(function()return exports.frontier_inventory:HasIntimidationWeapon(src)end)
    if ok and armed==true then A.run(src,function()if SheriffCrime.gun(src)then gunRate[src]=GetGameTimer()+30000 end end)end
   end
  end
 end
 for src,g in pairs(groups)do
  local v=players[src];local n,mode=R.npcResponse(stars(src))
  if not v or v.who~=g.who or n==0 or A.officer(src) or A.restrained(src) or not A.alive(src) or now-g.started>=C.pursuitMs or dist(v.p,g.origin)>300 then groupEnd(src)
  else
   for i,slot in pairs(g.slots)do
    if i>n then if slot.actor then remove(slot.actor,false,false)end;g.slots[i]=nil end
   end
   if mode~='capture' then g.captureAt=nil;g.capturePos=nil end
   for i=1,n do
    local slot=g.slots[i] or {};g.slots[i]=slot;local a=slot.actor
    if a then
     if activeActor(a,now)then
      task(a,mode,src)
      if mode=='capture' and a.aliveAt and now-a.aliveAt<=C.taskMs*2 and dist(pos(a.ped),v.p)<=C.captureReach then
       if not g.captureAt or dist(g.capturePos,v.p)>3.5 then g.captureAt=now;g.capturePos=v.p end
       if now-g.captureAt>=C.captureMs then
        A.run(src,function()
         if groups[src]==g and stars(src)>=2 and stars(src)<=3 and not A.restrained(src) and A.alive(src) and not a.deadAt and dist(pos(a.ped),A.pos(src))<=C.captureReach then
          if SheriffCrime.npcBook(src,g.town,C.sentenceSeconds)then groupEnd(src)end
         end
        end)
       end
      elseif mode=='capture' then g.captureAt=nil;g.capturePos=nil end
     else g.captureAt=nil;g.capturePos=nil end
    elseif not slot.exhausted and now>=(slot.retryAt or 0) then create(slot,g.slots,i,'response',g.town,src,v.p,src)end
   end
  end
 end
end
function N.init(adapter)
 A=adapter;GlobalState.frontierNpcLaw={}
 RegisterNetEvent(E..'register',function(id,net)if C.enabled and A.ready()then register(source,id,net)end end)
 RegisterNetEvent(E..'failed',function(id)local a=type(id)=='string' and actors[id];if a and a.spawner==source and not a.ped then remove(a,true,false)end end)
 RegisterNetEvent(E..'presence',function(id,net,alive)
  local a=type(id)=='string' and actors[id];if not a or a.net~=net or not exists(a.ped) or native(NetworkGetEntityOwner,a.ped)~=source or type(alive)~='boolean' then return end
  if alive then if not a.deadAt then a.aliveAt=GetGameTimer()end
  elseif not a.deadAt then a.deadAt=GetGameTimer();publish()end
 end)
 RegisterNetEvent(E..'sighted',function(w)
  local src=source;local now=GetGameTimer();if not C.enabled or not A.ready() or now<(spotRate[src] or 0)then return end
  spotRate[src]=now+4000;sightEvidence(src,w)
 end)
 local function clear(src)warrantResponses[src]=nil;groupEnd(src);profiles[src]=nil;spotRate[src]=nil;gunRate[src]=nil;cooldown[src]=nil end
 AddEventHandler('playerDropped',function()clear(source)end)
 AddEventHandler('frontier:playerUnloaded',function(p)clear(p.source)end)
 AddEventHandler('onResourceStop',function(r)if r==GetCurrentResourceName()then for _,a in pairs(actors)do remove(a,false,false)end;GlobalState.frontierNpcLaw={}end end)
 CreateThread(function()while true do
  if C.enabled and A.ready()then local ok,why=pcall(tick,GetGameTimer());if not ok then print('[frontier_sheriff] NPC law tick: '..tostring(why))end
  else for _,a in pairs(actors)do remove(a,false,false)end end
  Wait(C.tickMs)
 end end)
end
