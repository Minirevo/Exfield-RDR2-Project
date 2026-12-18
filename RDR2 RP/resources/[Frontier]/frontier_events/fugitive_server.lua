-- One networked scene lifecycle for all physical event types.
FrontierFugitiveServer={}
local F,C,R=FrontierFugitiveServer,FrontierEvents,FrontierSceneRules
local E='frontier_events:'
local A,live
local function dist(a,b)
 if not a or not b then return math.huge end
 return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2)
end
local function position(p)
 if not p or p==0 or not DoesEntityExist(p) then return nil end
 return GetEntityCoords(p)
end
local function pos(src)
 if GetPlayerRoutingBucket(src)~=0 then return nil end
 return position(GetPlayerPed(src))
end
local function pedOf(a)
 local p=a and a.net and NetworkGetEntityFromNetworkId(a.net)
 if not p or p==0 or not DoesEntityExist(p) or GetEntityType(p)~=1 then return nil end
 if p~=a.entity then
  local tag=Entity(p).state.frontierEventActor
  if type(tag)~='table' or tag.id~=a.eventId or tag.index~=a.index then return nil end
  a.entity=p
 end
 return p
end
local function valid(src,e,r)
 return e and r and e.actor==A.cid(src) and r.src==src and e.step==r.step and e.expires>os.time() and A.eligible(src,r.kind)
end
local shopSignature
local function publishShops()
 local shops,keys={},{}
 for _,r in pairs(live)do
  if r.started and r.shop and not r.shopEnded then shops[r.shop]=true end
 end
 for k in pairs(shops)do keys[#keys+1]=k end;table.sort(keys)
 local signature=table.concat(keys,':')
 if signature~=shopSignature then shopSignature=signature;GlobalState.frontierEventShopRaids=shops end
end
local function clear(id)
 local r=live[id];if not r then return end
 live[id]=nil;publishShops()
 local owners={[r.src]=true}
 for _,a in ipairs(r.actors)do
  local p=pedOf(a)
  if p then local owner=NetworkGetEntityOwner(p);if owner and owner>0 then owners[owner]=true end;pcall(DeleteEntity,p)end
  if a.owner and a.owner>0 then owners[a.owner]=true end
 end
 for owner in pairs(owners)do TriggerClientEvent(E..'sceneClear',owner,id)end
end
local function state(r,a)
 local p=pedOf(a);if not p then return end
 local owner=NetworkGetEntityOwner(p)
 if a.owner and a.owner~=owner and a.owner~=r.src then TriggerClientEvent(E..'sceneActorClear',a.owner,r.id,a.index)end
 a.owner=owner
 local opponent=a.opponent and r.actors[a.opponent]
 local data={id=r.id,index=a.index,net=a.net,phase=a.phase,kind=r.kind,template=r.template,actor=r.src,point=a.point,office=r.office,revision=a.revision,armed=a.profile and C.profiles[a.profile].armed or false,targetNet=opponent and opponent.net or nil,patient=a.patient,stable=a.stable,primary=a.index==1,shop=r.shop,mountNet=a.mountNet}
 TriggerClientEvent(E..'sceneActor',r.src,data)
 if owner and owner>0 and owner~=r.src then TriggerClientEvent(E..'sceneActor',owner,data)end
end
local function phase(r,a,name)
 a.phase=name;a.since=GetGameTimer();a.cuffAt=nil;a.revision=(a.revision or 0)+1;a.holdAt=nil
 state(r,a)
end
local function fail(e,r,reason)
 if A.fail(e,reason) then A.notice(r.src,reason);clear(e.id);A.publish()end
end
local function finish(e,r,mult,msg)
 if A.complete(r.src,e,mult,msg)then clear(e.id);A.publish();return true end
 return false
end
local function plan(e,src,kind)
 local anchor=A.scene(e);local seed=R.seed(e.id,0)
 local r={id=e.id,src=src,step=e.step,kind=kind,template=e.template,anchor=anchor,actors={},untilAt=GetGameTimer()+90000,lease=e.id..':'..GetGameTimer()}
 local count=1
 if kind=='law' then count=e.template=='robbery_report' and 1 or R.groupSize(seed);if e.template=='disturbance' then count=math.max(2,count)end
 elseif kind=='medical' and e.template=='work_accident' then count=1+seed%2
 elseif kind=='criminal' and e.step==1 and e.template~='contraband' then count=math.max(2,R.groupSize(seed)) end
 for i=1,count do
  local theta=(seed%360)*math.pi/180+(i-1)*2.399
  local radius=e.template=='robbery_report' and (i==1 and 2.2 or 3.5+i*.6) or i==1 and 0 or 3+i*1.6
  local point=e.template=='robbery_report' and R.shopPoint(anchor,C.shopHeadings[C.shopId(anchor)] or 0) or {x=anchor.x+math.cos(theta)*radius,y=anchor.y+math.sin(theta)*radius,z=anchor.z,name=anchor.name}
  local model=C.fugitive.model
  local profile=R.profile(R.seed(e.id,i))
  if e.template=='disturbance' then profile=i==1 and (seed%2==0 and 'coward' or 'aggressive') or 'coward' end
  if e.template=='robbery_report' and i==1 then profile='aggressive'end
  if kind=='criminal' and e.step==1 and e.template~='contraband' then profile=i==1 and 'hostile' or profile end
  if e.template=='work_accident' then model='S_M_M_UNIBUTCHERS_01' end
  local a={index=i,point=point,model=model,profile=profile,revision=0,phase='initializing',fear=0,patient=kind=='medical'}
  r.actors[i]=a
 end
 if e.template=='disturbance' then r.actors[1].opponent=2;r.actors[2].opponent=1 end
 if e.template=='robbery_report' then r.shop=A.shop(e,anchor)end
 return r
end
local function request(src,id)
 local e=A.active(id)
 if not e or not A.kind(e) or not A.eligible(src,A.kind(e)) or dist(pos(src),A.scene(e))>C.fugitive.activationRadius then return end
 if e.actor~='' and e.actor~=A.cid(src) then return end
 local r=live[id]
 if r then if r.src==src and r.registered then for _,a in ipairs(r.actors)do state(r,a)end end;return end
 local ok,why=A.claim(src,e);if not ok then A.notice(src,why);return end
 if A.kind(e)=='law' and e.step==3 and not A.advance(e,2) then return end
 r=plan(e,src,A.kind(e));live[id]=r
 A.publish()
 local actors={}
 for _,a in ipairs(r.actors)do actors[#actors+1]={index=a.index,point=a.point,model=a.model}end
 TriggerClientEvent(E..'sceneSpawn',src,{id=id,lease=r.lease,actors=actors,template=r.template,point=r.anchor,props=e.step==1 and C.sceneProps[e.template] or nil,shop=r.shop})
end
local function register(src,id,lease,nets)
 local e,r=A.active(id),live[id]
 if not r or not valid(src,e,r) or type(nets)~='table' or #nets~=#r.actors then return end
 if r.registered then
  if lease~=r.acceptedLease then return end
  for i,a in ipairs(r.actors)do if nets[i]~=a.net or not pedOf(a)then return end end
  TriggerClientEvent(E..'sceneAccepted',src,id,nets);for _,a in ipairs(r.actors)do state(r,a)end;return
 end
 if lease~=r.lease or GetGameTimer()>r.untilAt then return end
 local seen,found={},{}
 for i,a in ipairs(r.actors)do
  local n=nets[i]
  if type(n)~='number' or n%1~=0 or n<1 or n>65535 or seen[n]then return end
  seen[n]=true
  local p=NetworkGetEntityFromNetworkId(n);local q=position(p)
  if not q or GetEntityType(p)~=1 or NetworkGetEntityOwner(p)~=src or (GetEntityModel(p)&0xffffffff)~=(GetHashKey(a.model)&0xffffffff) or ((q.x-a.point.x)^2+(q.y-a.point.y)^2>22^2 or math.abs(q.z-a.point.z)>30) or dist(pos(src),q)>C.fugitive.activationRadius+30 then return end
  if type(GetEntityRoutingBucket)=='function' and GetEntityRoutingBucket(p)~=0 then return end
  for _,player in ipairs(GetPlayers())do if GetPlayerPed(tonumber(player))==p then return end end
  for _,other in pairs(live)do for _,v in ipairs(other.actors)do if v.entity==p then return end end end
  found[i]=p
 end
 for i,a in ipairs(r.actors)do
  a.entity=found[i];a.net=nets[i];a.eventId=id
  Entity(a.entity).state:set('frontierEventActor',{id=id,index=i},true)
  if type(SetEntityOrphanMode)=='function' then pcall(SetEntityOrphanMode,a.entity,2) end
  if a.patient then
   local ok,info=A.patientRegister(e,i)
   if not ok then clear(id);A.notice(src,'Medical patient registry unavailable; retry.');return end
   a.medical=info;a.stable=info and info.stable
  end
 end
 r.registered=true;r.acceptedLease=r.lease;r.lease=nil;r.initDeadline=GetGameTimer()+25000
 print(('[frontier_events] Scene registered %s %s at %s (%d actor(s))'):format(id,r.template,r.anchor.name,#r.actors))
 TriggerClientEvent(E..'sceneAccepted',src,id,nets)
 for _,a in ipairs(r.actors)do state(r,a)end
end
local function allSafe(r,except)
 for _,a in ipairs(r.actors)do
  if a~=except and not a.confirmedDead and a.phase~='surrender' and a.phase~='escaped' and a.phase~='escort' and a.phase~='secured' then return false end
 end
 return true
end
local function neutral(a)return a.confirmedDead or a.phase=='surrender' or a.phase=='secured' or a.phase=='escaped' end
local function startScene(e,r)
 r.started=true;r.nextMedical=GetGameTimer()+5000;r.shopUntil=GetGameTimer()+60000;publishShops()
 if r.shop then print(('[frontier_events] Robbery active: %s (%s)'):format(r.shop,r.id))end
 for _,a in ipairs(r.actors)do
  local initial='patrol'
  if r.kind=='medical' then initial=a.medical and a.medical.dead and 'patientDead' or a.medical and a.medical.down and 'patientDown' or r.template=='sick_resident' and 'patientRest' or 'patientInjured'
  elseif r.kind=='law' then
   if e.step==2 then initial=a.index==1 and 'surrender' or 'escaped'
   elseif r.template=='robbery_report' then initial='robbery'
   elseif r.template=='disturbance' and a.opponent then initial='brawl'end
  elseif r.kind=='criminal' then
   if e.step==2 or e.template=='contraband' then initial='contact'
   else initial='guard'end
  end
  phase(r,a,initial)
 end
 A.notice(r.src,r.kind=='medical' and 'Patients located. Use the normal medical chart to assess and treat them.' or r.kind=='law' and 'Incident located. Watch for additional suspects.' or 'Contact located.')
end
local function deadConfirmed(a)
 if not a.confirmedDead then return false end
 local p=pedOf(a);if not p then return false end
 -- Server health can be unavailable/zero from initialization in RedM. Only use it
 -- to contradict death if this actor previously had a valid replicated health value.
 if a.serverBaseline then local ok,h=pcall(GetEntityHealth,p);if ok and type(h)=='number' and h>0 and h>=a.serverBaseline*.5 then return false end end
 return true
end
function F.begin(src,e,index,action)
 local r=live[e.id]
 if not valid(src,e,r) or not r.started then A.notice(src,'Find and approach the incident first.');return end
 local a=r.actors[tonumber(index) or 1];if not a then return end
 local p=pedOf(a);local q=position(p);local d=dist(pos(src),q)
 if r.kind=='law' then
  if a.index==1 and (a.phase=='escort' or a.phase=='escortHold' or a.phase=='escortHorse') and d<=5 then
   if action=='hold' and a.phase=='escort' then phase(r,a,'escortHold');return end
   if action=='follow' and a.phase=='escortHold' then phase(r,a,'escort');return end
   if action=='loadHorse' and a.phase~='escortHorse' then
    local horse=GetResourceState('frontier_horses')=='started' and exports.frontier_horses:SheriffTransportHorse(src)
    if not horse or not position(horse) or GetEntitySpeed(horse)>1 or dist(pos(src),position(horse))>5 or dist(q,position(horse))>5 then return A.notice(src,'Bring your stopped registered horse beside the prisoner.')end
    a.mountNet=NetworkGetNetworkIdFromEntity(horse);a.mountEntity=horse;phase(r,a,'escortHorse');return
   end
   if action=='unloadHorse' and a.phase=='escortHorse' then
    if a.mountEntity and position(a.mountEntity) and GetEntitySpeed(a.mountEntity)>1 then return A.notice(src,'Stop the horse first.')end
    a.mountNet=nil;a.mountEntity=nil;phase(r,a,'escort');return
   end
  end
  if a.index==1 and deadConfirmed(a) and d<=4 then
   if not allSafe(r,a) then A.notice(src,'Secure the remaining threats before confirming the death.');return end
   finish(e,r,.15,'Suspect identified deceased. Reduced bounty');return
  end
  if action=='resolve' and r.template=='disturbance' and a.index==1 and a.phase=='surrender' and not C.profiles[a.profile].armed and d<=C.fugitive.cuffReach and allSafe(r,a) then
   finish(e,r,.65,'Disturbance peacefully resolved');return
  end
  if (a.phase=='surrender' or a.phase=='lassoed') and d<=C.fugitive.cuffReach then
   if not A.cuffs(src)then A.notice(src,'Department handcuffs required.');return end
   if a.cuffAt then return end
   a.cuffAt=GetGameTimer()+C.fugitive.cuffSeconds*1000
   TriggerClientEvent(E..'sceneCuff',src,r.id,a.index)
  elseif a.index==1 and a.phase=='escort' and r.office and d<=5 and dist(q,r.office)<=C.fugitive.officeReach and dist(pos(src),r.office)<=C.fugitive.officeReach then
   if not allSafe(r,a)then A.notice(src,'Other suspects remain active.');return end
   finish(e,r,1,'Prisoner delivered')
  else A.notice(src,'Secure the suspect before continuing.')end
 elseif r.kind=='medical' then
  if d>5 then return end
  local stable=0
  for _,patient in ipairs(r.actors)do
   local ok,info=A.patientStatus(e,patient.index,false)
   if not ok or not info then A.notice(src,'Patient status unavailable.');return end
   if info.stable then stable=stable+1 elseif not info.dead then A.notice(src,'Treat all living patients before closing the incident.');return end
  end
  if stable==0 then fail(e,r,'All patients died. No treatment payment.');return end
  finish(e,r,stable/#r.actors,'Incident treated; department payment')
 elseif r.kind=='criminal' then
  if e.step==1 and e.template~='contraband' then local v=pos(src);if not v or (v.x-r.anchor.x)^2+(v.y-r.anchor.y)^2>6^2 or math.abs(v.z-r.anchor.z)>30 then return end
  elseif d>5 then return end
  if e.step==1 then
   if e.template~='contraband' then
    for _,v in ipairs(r.actors)do if not neutral(v) then A.notice(src,'The cargo or documents are still guarded.');return end end
   end
   local ok,why=A.cargo(src,e,true)
   if not ok then A.notice(src,'Could not collect goods: '..tostring(why));return end
   if A.advance(e,2)then clear(e.id);A.publish();A.notice(src,'Goods recovered. Deliver them to the marked contact.')end
  else
   local ok,why=A.cargo(src,e,false)
   if not ok then A.notice(src,'Required goods missing: '..tostring(why));return end
   finish(e,r,1,'Goods delivered')
  end
 end
end
function F.debug(id)
 local r=live and live[id];if not r then return 'no scene registered/requested' end
 local out={('started=%s registered=%s actors=%d'):format(tostring(r.started),tostring(r.registered),#r.actors)}
 for _,a in ipairs(r.actors)do
  local p=pedOf(a);local q=position(p)
  out[#out+1]=('actor=%s phase=%s net=%s owner=%s pos=%s'):format(tostring(a.index),tostring(a.phase),tostring(a.net),tostring(p and NetworkGetEntityOwner(p)),q and ('%.2f %.2f %.2f'):format(q.x,q.y,q.z) or 'missing')
 end
 return table.concat(out,' | ')
end
function F.point(e)
 local r=live and live[e.id]
 return e.step==3 and r and r.office or A.scene(e)
end
local function pressure(r,a,now)
 if not a.lastFear or now-a.lastFear>C.fear.sampleMs*3 then
  a.fear=math.max(0,(a.fear or 0)-C.fear.decay);a.holdAt=nil
 end
 if a.fear>=C.profiles[a.profile].low and a.fear<=C.profiles[a.profile].high and a.lastFear and now-a.lastFear<=1500 then
  a.holdAt=a.holdAt or now
  local outcome=R.fearOutcome(C.profiles[a.profile],a.fear,now-a.holdAt,C.fear.holdMs)
  if outcome then return outcome end
 else a.holdAt=nil end
end
function F.tick()
 local now=GetGameTimer()
 for id,r in pairs(live)do
  local e=A.active(id)
  if not valid(r.src,e,r)then
   if e and r.kind=='law' and e.step==3 then A.advance(e,2);A.publish()end
   clear(id)
  elseif not r.registered then
   if now>r.untilAt then print('[frontier_events] Scene registration timed out '..id..' '..r.template);clear(id);A.notice(r.src,'Scene creation timed out. Approaching again will retry.')end
  else
   local officer=pos(r.src);local lost=false;local waiting=false;local allLive=true
   for _,a in ipairs(r.actors)do
    local p=pedOf(a)
    if not p then
     if not r.started or a.index==1 or not neutral(a) then
      a.missingSince=a.missingSince or now
      if now-a.missingSince>15000 then lost=true else waiting=true end
      break
     end
    else
     a.missingSince=nil
     if not a.live then allLive=false end
     local ok,h=pcall(GetEntityHealth,p)
     if ok and type(h)=='number' and h>0 and not a.confirmedDead then a.serverBaseline=a.serverBaseline or h end
    end
   end
   if lost or not officer then
    if r.kind=='law' and e.step==3 then A.advance(e,2);A.publish()end
    clear(id);A.notice(r.src,'Scene network state was lost. Return to the search area.')
   elseif waiting then
    -- Brief entity migration/streaming gaps must not terminate the mission.
   elseif r.started and r.kind~='law' and dist(officer,r.anchor)>C.fugitive.activationRadius+100 then
    clear(id);A.notice(r.src,'Scene streamed out. Return to the incident to continue.')
   elseif not r.started then
    if allLive then startScene(e,r)
    elseif now>r.initDeadline then clear(id);A.notice(r.src,'NPC health did not initialize. Scene will retry; no outcome recorded.')end
   else
    local main=r.actors[1]
    if r.shop and not r.shopEnded and now>=r.shopUntil then
     if (main.phase=='robbery' or main.phase=='threaten') and not main.confirmedDead then
      local ok,amount=A.shopLoot(e,r.shop)
      for _,a in ipairs(r.actors)do if a.phase=='robbery' or a.phase=='threaten' then phase(r,a,'flee')end end
      A.notice(r.src,ok and ('Robber escaped the counter with $'..string.format('%.2f',(tonumber(amount) or 0)/100)..'. Pursue the suspect!') or 'The robbers are leaving the shop. Pursue the suspect!')
     end
     r.shopEnded=true;publishShops()
    end
    if r.kind=='medical' then
     if now>=r.nextMedical then
      r.nextMedical=now+5000
      for _,a in ipairs(r.actors)do
       local ok,info=A.patientStatus(e,a.index,true)
       if ok and info then
        local old=a.stable;a.stable=info.stable;a.medical=info
        local mode=info.dead and 'patientDead' or info.stable and 'patientStable' or info.down and 'patientDown' or r.template=='sick_resident' and 'patientRest' or 'patientInjured'
        if a.phase~=mode then phase(r,a,mode)elseif old~=a.stable then state(r,a)end
       end
      end
     end
    else
     for _,a in ipairs(r.actors)do
      local p=pedOf(a);local q=position(p);local d=dist(officer,q)
      if deadConfirmed(a) then
       if a.phase~='dead' then phase(r,a,'dead');if a.index==1 and r.kind=='law'then A.notice(r.src,'Main suspect deceased. Confirm the body for a reduced reward.')end end
      elseif a.phase=='escort' or a.phase=='escortHold' or a.phase=='escortHorse' then
       if a.phase=='escortHorse' and (not position(a.mountEntity) or NetworkGetEntityFromNetworkId(a.mountNet)~=a.mountEntity or GetResourceState('frontier_horses')~='started' or exports.frontier_horses:SheriffTransportHorse(r.src)~=a.mountEntity) then a.mountNet=nil;a.mountEntity=nil;phase(r,a,'escort') end
       if d>100 then
        a.farSince=a.farSince or now
        if now-a.farSince>15000 then if a.index==1 then fail(e,r,'Gefangener entkommen. Keine Belohnung.');break else phase(r,a,'escaped')end end
       else a.farSince=nil end
      elseif a.phase=='secured' or a.phase=='surrender' or a.phase=='lassoed' then
       if a.phase=='lassoed' and R.ropeExpired(a,now) then
        local prior=a.beforeRope or 'flee';a.beforeRope=nil;a.ropeSamples=0;phase(r,a,prior);A.notice(r.src,'Suspect broke free of the rope.')
       elseif a.cuffAt then
        if d>C.fugitive.cuffReach then a.cuffAt=nil;A.notice(r.src,'Cuffing interrupted.')
        elseif now>=a.cuffAt then
         a.cuffAt=nil
         if A.cuffs(r.src)then
          if a.index==1 and r.kind=='law' then
           local office=A.office(e)
           if office and A.advance(e,3)then r.step=3;r.office=office;phase(r,a,'escort');A.notice(r.src,'Prisoner cuffed. Escort him to '..office.name..'.');A.publish()end
          else phase(r,a,'secured')end
         else A.notice(r.src,'Department handcuffs required.')end
        end
       end
      elseif a.phase~='escaped' and a.phase~='dead' then
       if dist(q,r.anchor)>C.fugitive.escapeRadius or (a.phase=='flee' and d>C.fugitive.escapeRadius)then
        if a.index==1 and r.kind=='law' then fail(e,r,'Main suspect escaped. No bounty.');break else phase(r,a,'escaped')end
       elseif a.phase=='patrol' or a.phase=='robbery' or a.phase=='brawl' or a.phase=='guard' then
        if d<=(a.phase=='robbery' and 7 or C.fugitive.detectRadius) then
         local profile=C.profiles[a.profile]
         local reaction=r.template=='disturbance' and (a.index==1 and 'threaten' or 'flee') or a.phase=='robbery' and 'threaten' or profile.reaction
         phase(r,a,reaction)
         if r.kind=='law' and a.index==1 then A.notice(r.src,reaction=='fight' and 'Armed suspect attacking!' or reaction=='flee' and 'The suspect is running!' or 'The suspect is threatening you. Intimidate him carefully.')end
        end
       elseif a.phase=='fight' or a.phase=='flee' or a.phase=='threaten' then
        local outcome=pressure(r,a,now)
        if outcome=='surrender' or (a.health and a.baseline and a.health>0 and a.health<=a.baseline*C.fugitive.surrenderHealth and d<=12)then
         if a.index~=1 or r.kind~='law' or e.step==2 or A.advance(e,2)then
          if a.index==1 and r.kind=='law'then r.step=2 end
          phase(r,a,'surrender');A.publish()
         end
        elseif a.phase=='threaten' and d<=3 and now-a.since>1500 then phase(r,a,'fight')end
       end
      end
      if live[id]~=r then break end
     end
    end
    if live[id]==r then
     for _,a in ipairs(r.actors)do
      local p=pedOf(a);if p and NetworkGetEntityOwner(p)~=a.owner then state(r,a)end
     end
    end
   end
  end
 end
end
function F.init(context)
 A=context;live={}
 RegisterNetEvent(E..'sceneRequest',function(id)
  local src=source;if type(id)~='string' then return end;A.lock(function()request(src,id)end)
 end)
 RegisterNetEvent(E..'sceneRegister',function(id,lease,nets)
  local src=source;if type(id)~='string' then return end;A.lock(function()register(src,id,lease,nets)end)
 end)
 RegisterNetEvent(E..'sceneCancel',function(id,lease)
  local src=source;local r=type(id)=='string' and live[id]
  if r and r.src==src and not r.registered and r.lease==lease then clear(id)end
 end)
 RegisterNetEvent(E..'sceneHealth',function(id,index,h,dead)
  local src=source;local r=type(id)=='string' and live[id]
  local a=r and type(index)=='number' and r.actors[index];local p=pedOf(a)
  if not r or not r.registered or not a or not p or NetworkGetEntityOwner(p)~=src or dist(pos(src),position(p))>180 then return end
  local now=GetGameTimer();if a.sampleAt and now-a.sampleAt<700 then return end;a.sampleAt=now
  if a.patient and r.started then return end
  R.healthSample(a,h,dead,now)
 end)
 -- Native rope evidence is sampled by the registered NPC's network owner.
 -- A completed hogtie can enter the normal custody workflow, but never
 -- completes an incident or awards a bounty on its own.
 RegisterNetEvent(E..'sceneLasso',function(id,index,lassoerNet,hogtied)
  local src=source;local r=type(id)=='string' and live[id];local a=r and type(index)=='number' and r.actors[index];local p=pedOf(a)
  if not r or not a or not r.started or r.kind~='law' or not p or not a.live or a.confirmedDead or NetworkGetEntityOwner(p)~=src then return end
  if not ({robbery=true,patrol=true,brawl=true,fight=true,flee=true,threaten=true,lassoed=true})[a.phase] then return end
  local officer=GetPlayerPed(r.src)
  if type(lassoerNet)~='number' or officer==0 or NetworkGetEntityFromNetworkId(lassoerNet)~=officer or dist(position(officer),position(p))>16 or dist(pos(src),position(p))>100 then return end
  local leased=GetResourceState('frontier_sheriff')=='started' and exports.frontier_sheriff:HasLassoLease(r.src)
  local now=GetGameTimer()
  if hogtied==true then
   if not leased and not (a.phase=='lassoed' and a.beforeRope) then return end
   if dist(position(officer),position(p))>C.fugitive.cuffReach+2 then return end
   a.ropeAt=now
   if not R.hogtieSample(a,now) then return end
   A.lock(function()
    local e=A.active(id)
    if live[id]~=r or not valid(r.src,e,r) or not ({robbery=true,patrol=true,brawl=true,fight=true,flee=true,threaten=true,lassoed=true})[a.phase] or deadConfirmed(a) then return end
    if dist(pos(r.src),position(p))>C.fugitive.cuffReach+2 then return end
    if a.index==1 then
     local office=A.office(e)
     if not office or not A.advance(e,3) then return end
     r.step=3;r.office=office;phase(r,a,'escort');A.notice(r.src,'Suspect bound and secured. Escort him to '..office.name..'.');A.publish()
    else phase(r,a,'secured');A.notice(r.src,'Accomplice bound and secured.')end
   end)
   return
  end
  if not leased then return end
  a.hogtie=nil
  if not R.ropeSample(a,now) or a.phase=='lassoed' then return end
  A.lock(function()
   if live[id]~=r or not valid(r.src,A.active(id),r) or not ({robbery=true,patrol=true,brawl=true,fight=true,flee=true,threaten=true})[a.phase] then return end
   a.beforeRope=a.phase;phase(r,a,'lassoed');A.notice(r.src,'Suspect caught alive. Approach and apply handcuffs.')
  end)
 end)
 exports('HasMountedPrisoner',function(src)
  if GetInvokingResource()~='frontier_horses' and GetInvokingResource()~='frontier_sheriff' then return true end
  for _,r in pairs(live)do if r.src==src then for _,a in ipairs(r.actors)do if a.phase=='escortHorse' then return true end end end end
  return false
 end)
 RegisterNetEvent(E..'scenePressure',function(id,index,aim,shot)
  local src=source;local r=type(id)=='string' and live[id];local a=r and type(index)=='number' and r.actors[index]
  if not r or not a or r.src~=src or not r.started or (a.phase~='fight' and a.phase~='flee' and a.phase~='threaten')then return end
  if aim~=true and shot~=true and (a.fear or 0)<=0 then return end
  local now=GetGameTimer();if a.sampleFear and now-a.sampleFear<C.fear.sampleMs-40 then return end;a.sampleFear=now
  A.lock(function()
   local e=A.active(id);if live[id]~=r or not valid(src,e,r)or dist(pos(src),position(pedOf(a)))>20 or not A.armed(src)then return end
   local acceptedShot=shot==true and (not a.lastShot or now-a.lastShot>=C.fear.shotCooldownMs)
   if acceptedShot then a.lastShot=now end
   local nextFear=A.fear(a.fear,aim==true,acceptedShot)
   if type(nextFear)~='number' then return end
   a.fear=nextFear;a.lastFear=now
   local profile=C.profiles[a.profile]
   if a.fear>profile.high then a.holdAt=nil;local reaction=profile.armed and 'fight' or 'flee';if a.phase~=reaction then phase(r,a,reaction)end
   elseif a.fear<profile.low then a.holdAt=nil
   else a.holdAt=a.holdAt or now end
   TriggerClientEvent(E..'sceneFear',src,id,index,a.fear<profile.low and 'Widersetzt sich' or a.fear>profile.high and 'Panisch' or 'Bereit aufzugeben',a.fear,profile.low,profile.high)
  end)
 end)
 exports('EventPatientAccess',function(src,id,index,net)
  if GetInvokingResource()~='frontier_medical' then return false end
  local r=type(id)=='string' and live[id];local e=r and A.active(id);local a=r and type(index)=='number' and r.actors[index]
  return r~=nil and r.started and r.kind=='medical' and e~=nil and e.expires>os.time() and e.actor==A.cid(src) and r.src==src and a~=nil and a.net==net and dist(pos(src),position(pedOf(a)))<=3.5
 end)
 AddEventHandler('onResourceStop',function(r)if r==GetCurrentResourceName()then for id in pairs(live)do clear(id)end end end)
end
