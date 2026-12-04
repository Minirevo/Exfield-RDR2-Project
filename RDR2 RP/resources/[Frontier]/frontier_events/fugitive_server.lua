-- Networked fugitive encounter: the event registry owns the lease and outcome.
FrontierFugitiveServer={}
local F,C=FrontierFugitiveServer,FrontierEvents.fugitive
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
local function health(p)
 local ok,n=pcall(GetEntityHealth,p)
 return ok and type(n)=='number' and n or nil
end
local function pedOf(r)
 local p=r.net and NetworkGetEntityFromNetworkId(r.net)
 if not p or p==0 or p~=r.entity or not DoesEntityExist(p) or GetEntityType(p)~=1 then return nil end
 return p
end
local function officerPosition(src)
 if GetPlayerRoutingBucket(src)~=0 then return nil end
 return position(GetPlayerPed(src))
end
local function clear(id)
 local r=live[id];if not r then return end
 live[id]=nil
 local p=pedOf(r);if p then pcall(DeleteEntity,p)end
 TriggerClientEvent(E..'fugitiveClear',r.src,id)
 if r.owner and r.owner~=r.src then TriggerClientEvent(E..'fugitiveClear',r.owner,id)end
end
local function state(r)
 local p=pedOf(r);if not p then return end
 local owner=NetworkGetEntityOwner(p)
 if r.owner and r.owner~=owner and r.owner~=r.src then TriggerClientEvent(E..'fugitiveClear',r.owner,r.id)end
 r.owner=owner
 local data={id=r.id,net=r.net,phase=r.phase,officer=r.src,point=r.point,office=r.office,revision=r.revision}
 TriggerClientEvent(E..'fugitiveState',r.src,data)
 if owner and owner>0 and owner~=r.src then TriggerClientEvent(E..'fugitiveState',owner,data)end
end
local function phase(r,name)
 r.phase=name;r.since=GetGameTimer();r.aimAt=nil;r.cuffAt=nil;r.revision=(r.revision or 0)+1
 state(r)
end
local function fail(e,r,reason)
 if A.fail(e,reason) then A.notice(r.src,reason);clear(e.id);A.publish()end
end
local function valid(src,e,r)
 return e and e.template=='fugitive' and e.expires>os.time() and A.cid(src)==e.actor and A.eligible(src,'law') and (not r or r.src==src)
end
local function recoverEscort(e)
 if e.step==3 then return A.advance(e,2)end
 return true
end
local function request(src,id)
 local e=A.active(id)
 if not e or e.template~='fugitive' or not A.eligible(src,'law') or dist(officerPosition(src),A.scene(e))>C.activationRadius then return end
 if e.actor~='' and e.actor~=A.cid(src) then return end
 local r=live[id]
 if r then
  if r.net and r.src==src then state(r)end
  return
 end
 local ok,why=A.claim(src,e);if not ok then A.notice(src,why);return end
 if not recoverEscort(e) then return end
 local anchor=A.scene(e)
 local seed=tonumber(id:sub(1,6),16) or 0
 local angle=(seed%360)*math.pi/180
 local point={x=anchor.x+math.cos(angle)*14,y=anchor.y+math.sin(angle)*14,z=anchor.z,name=anchor.name}
 r={id=id,src=src,actor=e.actor,point=point,anchor=anchor,lease=id..':'..GetGameTimer(),untilAt=GetGameTimer()+25000,profile=seed%100,revision=0}
 live[id]=r;A.publish()
 TriggerClientEvent(E..'fugitiveSpawn',src,{id=id,lease=r.lease,point=point,model=C.model})
end
local function register(src,id,lease,net)
 local e,r=A.active(id),live[id]
 if not r or r.net or lease~=r.lease or GetGameTimer()>r.untilAt or not valid(src,e,r) then return end
 if type(net)~='number' or net%1~=0 or net<1 or net>65535 then return end
 local p=NetworkGetEntityFromNetworkId(net)
 local pos=position(p)
 if not pos or GetEntityType(p)~=1 or NetworkGetEntityOwner(p)~=src or (GetEntityModel(p)&0xffffffff)~=(GetHashKey(C.model)&0xffffffff) or dist(pos,r.point)>25 or dist(officerPosition(src),pos)>C.activationRadius+30 then return end
 if type(GetEntityRoutingBucket)=='function' and GetEntityRoutingBucket(p)~=0 then return end
 for _,player in ipairs(GetPlayers())do if GetPlayerPed(tonumber(player))==p then return end end
 for _,other in pairs(live)do if other.entity==p then return end end
 r.net=net;r.entity=p;r.lease=nil;r.startHealth=health(p);r.origin=pos
 TriggerClientEvent(E..'fugitiveAccepted',src,id,net)
 phase(r,e.step==2 and 'surrender' or 'patrol')
end
local function surrender(e,r)
 if e.step~=1 or not A.advance(e,2)then return end
 phase(r,'surrender');A.notice(r.src,'The suspect has surrendered. Approach and apply your handcuffs.');A.publish()
end
function F.begin(src,e)
 local r=live[e.id];if not valid(src,e,r) or not r then A.notice(src,'Find the suspect first.');return end
 local p=pedOf(r);local d=dist(officerPosition(src),position(p))
 if r.phase=='surrender' and e.step==2 then
  if d>C.cuffReach or (health(p) or 1)<=0 then A.notice(src,'Approach the living suspect.');return end
  if not A.cuffs(src) then A.notice(src,'Department handcuffs required.');return end
  if r.cuffAt then return end
  r.cuffAt=GetGameTimer()+C.cuffSeconds*1000
  TriggerClientEvent(E..'fugitiveCuff',src,e.id,C.cuffSeconds)
 elseif r.phase=='escort' and e.step==3 then
  if not r.office or d>5 or dist(officerPosition(src),r.office)>C.officeReach or dist(position(p),r.office)>C.officeReach then A.notice(src,'Bring the prisoner to the sheriff office.');return end
  if (health(p) or 1)<=0 then fail(e,r,'Suspect died. No arrest reward.');return end
  if A.complete(src,e) then clear(e.id);A.publish()end
 else A.notice(src,'The suspect must surrender before being cuffed.')end
end
function F.point(e)
 local r=live and live[e.id]
 return e.step==3 and r and r.office or A.scene(e)
end
function F.tick()
 local now=GetGameTimer()
 for id,r in pairs(live)do
  local e=A.active(id)
  if not valid(r.src,e,r) then
   if e and e.step==3 then recoverEscort(e);A.publish()end
   clear(id)
  elseif not r.net then
   if now>r.untilAt then clear(id);A.notice(r.src,'Suspect spawn timed out. Approaching again will retry.')end
  else
   local p=pedOf(r);local pos=position(p);local officer=officerPosition(r.src)
   if not p or not pos then
    if e.step==3 then recoverEscort(e);A.publish()end
    clear(id);A.notice(r.src,'Suspect left the network; return to the search area.')
   elseif not officer then clear(id)
   else
    local h=health(p);local d=dist(pos,officer)
    if h and h<=0 then fail(e,r,'Suspect died. Live arrest failed; no reward.')
    elseif r.phase=='escort' then
     if d>100 then fail(e,r,'You lost the prisoner. No reward.')
     else
      if NetworkGetEntityOwner(p)~=r.owner then state(r)end
     end
    elseif dist(pos,r.anchor)>C.escapeRadius or (r.phase~='patrol' and d>C.escapeRadius) then
     fail(e,r,'The fugitive escaped. No arrest reward.')
    elseif r.phase=='patrol' then
     if d<=C.detectRadius then
      r.origin=pos
      local reaction=r.profile<C.fleeChance and 'flee' or r.profile<C.fleeChance+C.fightChance and 'fight' or 'surrender'
      if reaction=='surrender' then surrender(e,r)
      else phase(r,reaction);A.notice(r.src,reaction=='flee' and 'The suspect spotted you and is running!' or 'The suspect is attacking! Subdue him or force surrender.')end
     elseif NetworkGetEntityOwner(p)~=r.owner then state(r)end
    elseif r.phase=='flee' or r.phase=='fight' then
     if NetworkGetEntityOwner(p)~=r.owner then state(r)end
     local hurt=h and r.startHealth and r.startHealth>0 and h<=r.startHealth*C.surrenderHealth and h<r.startHealth
     local pressured=r.aimAt and now-r.aimAt<=1800 and r.pressureSince and now-r.pressureSince>=C.pressureMs
     if d<=C.surrenderReach and ((hurt and now-r.since>=1000) or (pressured and (r.phase=='fight' or dist(pos,r.origin)>=C.minChaseDistance)))then
      surrender(e,r)
     elseif r.phase=='flee' and now-r.since>10000 and dist(pos,r.origin)<4 and d<=C.detectRadius then
      -- A blocked escape becomes resistance, not an automatic surrender.
      phase(r,'fight');A.notice(r.src,'The suspect is cornered and fighting back.')
     end
    elseif r.phase=='surrender' then
     if NetworkGetEntityOwner(p)~=r.owner then state(r)end
     if r.cuffAt then
      if d>C.cuffReach then r.cuffAt=nil;A.notice(r.src,'Cuffing interrupted: stay beside the suspect.')
      elseif now>=r.cuffAt then
       r.cuffAt=nil
       if not A.cuffs(r.src)then A.notice(r.src,'Department handcuffs required.')
       else
        local office=A.office(e)
        if not office then A.notice(r.src,'Handover office unavailable; try again.')
        elseif A.advance(e,3)then
         r.office=office;phase(r,'escort');A.notice(r.src,'Prisoner secured. Escort him to '..office.name..' on foot and hand him over.');A.publish()
        end
       end
      end
     end
    end
   end
  end
 end
end
function F.init(context)
 A=context;live={}
 RegisterNetEvent(E..'fugitiveRequest',function(id)
  local src=source;if type(id)~='string' then return end;A.lock(function()request(src,id)end)
 end)
 RegisterNetEvent(E..'fugitiveRegister',function(id,lease,net)
  local src=source;if type(id)~='string' then return end;A.lock(function()register(src,id,lease,net)end)
 end)
 RegisterNetEvent(E..'fugitiveCancel',function(id,lease)
  local src=source;local r=type(id)=='string' and live[id]
  if r and r.src==src and not r.net and r.lease==lease then clear(id)end
 end)
 RegisterNetEvent(E..'fugitiveAim',function(id)
  local src=source;local r=type(id)=='string' and live[id]
  if not r or r.src~=src or (r.phase~='flee' and r.phase~='fight') then return end
  local now=GetGameTimer();if r.lastAimRequest and now-r.lastAimRequest<500 then return end;r.lastAimRequest=now
  A.lock(function()
   local e=A.active(id)
   if live[id]~=r or not valid(src,e,r) or (r.phase~='flee' and r.phase~='fight') then return end
   if dist(officerPosition(src),position(pedOf(r)))>C.surrenderReach or not A.armed(src) then r.aimAt=nil;r.pressureSince=nil;return end
   if not r.aimAt or now-r.aimAt>1800 then r.pressureSince=now end
   r.aimAt=now
  end)
 end)
 RegisterNetEvent(E..'fugitiveDeath',function(id)
  local src=source;A.lock(function()
   local r=type(id)=='string' and live[id];local e=r and A.active(id)
   if r and valid(src,e,r) and dist(officerPosition(src),position(pedOf(r)))<C.escapeRadius then
    -- A local death report can only fail the reporting officer's own event.
    fail(e,r,'Suspect died. Live arrest failed; no reward.')
   end
  end)
 end)
 AddEventHandler('onResourceStop',function(r)if r==GetCurrentResourceName()then for id in pairs(live)do clear(id)end end end)
end
