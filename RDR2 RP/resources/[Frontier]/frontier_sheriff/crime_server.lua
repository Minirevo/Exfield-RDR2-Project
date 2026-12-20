-- Installed into the existing serialized sheriff registry; no client-supplied crime points or money.
SheriffCrime={}
local M,C,R=SheriffCrime,SheriffCrimeConfig,SheriffCrimeRules
local Q,S,U,V=MySQL.query.await,MySQL.single.await,MySQL.update.await,MySQL.scalar.await
local core,inv,eco,skills=exports.frontier_core,exports.frontier_inventory,exports.frontier_economy,exports.frontier_skills
local A,attempts,spent,reserved,rate,verified,observations=nil,{},{},{},{},{},{}
local nextInbox,nextExpiry=0,0
local decay={};local nextDecay=0
local function saveDecay(v)
 if type(SetResourceKvp)=='function' then SetResourceKvp('wanted-decay:'..v.who,json.encode({case=v.case,version=v.version,stars=v.stars,seconds=v.seconds}))end
end
local function loadDecay(who,p)
 local v={who=who,case=p.case_id,version=tonumber(p.updated),stars=tonumber(p.stars),seconds=0,last=GetGameTimer()}
 if type(GetResourceKvpString)=='function' then local raw=GetResourceKvpString('wanted-decay:'..who);local ok,d=pcall(json.decode,raw or '{}');if ok and type(d)=='table' and d.case==v.case and d.version==v.version and d.stars==v.stars then v.seconds=math.max(0,math.min(R.decaySeconds[v.stars],tonumber(d.seconds) or 0))end end
 return v
end
local localSpent={}
local crimeQueue,violenceSeen,damageProof,violenceRate,assetWatch={}, {}, {}, {}, {}
local deathQueue,npcMounts={},{};local nextMountSurvey=0
local mountEvidence,mountRate={},{}
local lawModels={};for _,name in ipairs(C.lawModels)do lawModels[R.hash(joaat(name))]=true end
local E='frontier_sheriff:crime:'
local humanModels={};for _,name in ipairs(C.humanModels)do humanModels[R.hash(joaat(name))]=true end
local function tx(rows)if not MySQL.transaction.await(rows)then error('Crime journal transaction failed',0)end end
local function sql(query,values)return {query=query,values=values}end
local function check(x,msg)return A.check(x,msg)end
local function send(src,msg)A.notify(src,msg)end
local function profile(who)return who and S("SELECT * FROM fs_crime_profiles WHERE active_actor=? AND state='active'",{who})end
local function byCase(id)return type(id)=='string' and S('SELECT * FROM fs_crime_profiles WHERE case_id=?',{id})end
local function exists(p)return p and p~=0 and DoesEntityExist(p)end
local function ep(p)if exists(p)then return GetEntityCoords(p)end end
local function dist(p,q)return SheriffRules.distance(p,q)end
local function point(src)return A.pos(src)end
local function region(p)
 local best,d=nil,math.huge
 for id,s in pairs(SheriffConfig.stations)do local n=dist(p,s);if n<d then best,d=id,n end end
 return best,d
end
local function playerPeds()local out={};for _,p in pairs(core:GetPlayers())do out[GetPlayerPed(p.source)]=true end;return out end
local function native(fn,p)
 if type(fn)~='function' then return nil end
 local ok,v=pcall(fn,p);if ok then return v end
end
local function ambient(p,players,claim)
 if not exists(p)then return false,'missing' end
 local typ=native(GetEntityType,p)
 if typ~=1 then return false,'not_ped type='..tostring(typ) end
 if players[p] or GetEntityRoutingBucket(p)~=0 then return false,'player or wrong routing bucket' end
 local pop=native(GetEntityPopulationType,p)
 local model=native(GetEntityModel,p)
 local human=native(IsPedHuman,p)
 if human~=nil then human=human==true or human==1 end
 local owner=claim and native(NetworkGetEntityOwner,p)==claim.src
 local ok,result=R.civilian(model,pop,human,claim and claim.model,claim and claim.population,owner,humanModels)
 if not ok then return false,('%s (server model=%s, population=%s, owner=%s)'):format(result,tostring(model),tostring(pop),tostring(native(NetworkGetEntityOwner,p)))end
 local hp,maxhp=native(GetEntityHealth,p),native(GetEntityMaxHealth,p)
 if type(hp)~='number' or hp<=0 then
  if type(maxhp)=='number' and maxhp>0 and hp==0 then return false,'dead' end
  if not (owner and claim.alive==true) then return false,'health_unknown' end
 end
 return true,result
end
local function resolve(net,claim)
 if net==0 then return nil,'missing' end
 if type(net)~='number' or net%1~=0 or net<1 or net>65535 then return nil,'invalid network ID' end
 local p=NetworkGetEntityFromNetworkId(net)
 local ok,why=ambient(p,playerPeds(),claim)
 if ok then return p,why end
 return nil,why
end
local function citizen(src)
 if not A.cid(src) or not point(src) or not A.capable(src) or A.officer(src) or A.transition(src)then return false end
 for _,r in ipairs({'frontier_medical','frontier_bank'})do
  if GetResourceState(r)=='started' then local ok,on=pcall(function()return exports[r]:IsOnDuty(src)end);if ok and on then return false end end
 end
 return true
end
local function sync(src,p)
 if src then
  local who=A.cid(src);local v=decay[src]
  if p and who and tonumber(p.stars)>0 then
   if not v or v.who~=who or v.case~=p.case_id or v.version~=tonumber(p.updated) or v.stars~=tonumber(p.stars) then v=loadDecay(who,p);decay[src]=v end
   v.department=p.department
  else
   if v and type(DeleteResourceKvp)=='function' then DeleteResourceKvp('wanted-decay:'..v.who)end
   decay[src]=nil
  end
 end
 if src and SheriffNpcLaw then SheriffNpcLaw.update(src,p)end
 if src then TriggerClientEvent(E..'status',src,p and {stars=tonumber(p.stars),bounty=tonumber(p.bounty),department=p.department,identified=p.identified==true or tonumber(p.identified)==1,decayRemaining=decay[src] and math.max(0,R.decaySeconds[tonumber(p.stars)]-math.floor(decay[src].seconds)) or nil} or false)end
end
local function closeRows(id,state)
 return {sql("UPDATE fs_crime_profiles SET active_actor=NULL,state=? WHERE case_id=? AND state='active'",{state,id}),
 sql("UPDATE fs_cases SET status='closed' WHERE id=?",{id}),
 sql("UPDATE fs_warrants SET status=? WHERE case_id=? AND status='active'",{state=='served' and 'served' or 'cancelled',id}),
 sql("UPDATE fs_dispatch d JOIN fs_crime_reports r ON r.dispatch_id=d.id SET d.status='closed' WHERE r.case_id=?",{id})}
end
local function expire(p)tx(closeRows(p.case_id,'expired'));sync(A.online(p.suspect_id),nil)end
local function current(who)
 local p=profile(who);if p and tonumber(p.expires)>0 and tonumber(p.expires)<=os.time()then expire(p);return nil end;return p
end
local function warrant(rows,id,who,name,dept,bounty,reason,now)
 rows[#rows+1]=sql([[INSERT INTO fs_warrants(id,case_id,suspect,suspect_name,officer,department,kind,reason,bounty,status,created)
 VALUES(?,?,?,?,?,?,'arrest',?,?,'active',?) ON DUPLICATE KEY UPDATE suspect=VALUES(suspect),suspect_name=VALUES(suspect_name),department=VALUES(department),reason=VALUES(reason),bounty=VALUES(bounty),status='active']],{id,id,who,name,'npc_report',dept,reason,bounty,now})
end
local function record(id,who,offence,dept,model,description,p,witness,knownName,patrolSeen,override)
 if V('SELECT id FROM fs_crime_reports WHERE id=?',{id})then return true end
 local def=check(C.offences[offence],'Invalid offence');check(SheriffConfig.stations[dept] and type(who)=='string' and #who<=64 and p,'Invalid crime record')
 local old=current(who);local now=os.time()
 local actor=A.online(who)
 patrolSeen=patrolSeen or (SheriffNpcLaw and SheriffNpcLaw.near(p) and (not actor or not A.officer(actor)))
 if patrolSeen then witness='officer';description='Patrol witnessed the offence. '..description end
 local n=override or R.patrolPoints(old and old.points,offence,patrolSeen);local stars,bounty=R.level(n)
 if old then bounty=math.max(bounty,tonumber(old.bounty)or 0)end
 local case=old and old.case_id or A.uid();local dispatch=A.uid()
 local identified=knownName~=nil or old and (old.identified==true or tonumber(old.identified)==1)
 local name=knownName or (identified and old.suspect_name) or ''
 local desc=(def.label..' · '..description):sub(1,255);local expiry=0
 local rows={}
 if old then
  rows[#rows+1]=sql([[UPDATE fs_crime_profiles SET department=?,points=?,stars=?,bounty=?,identified=?,suspect_name=?,model=?,description=?,updated=?,expires=? WHERE case_id=? AND state='active']],{dept,n,stars,bounty,identified and 1 or 0,name,model or 0,desc,now,expiry,case})
  rows[#rows+1]=sql('UPDATE fs_cases SET department=?,suspect=?,suspect_name=?,description=? WHERE id=?',{dept,identified and who or '',name,desc,case})
 else
  rows[#rows+1]=sql([[INSERT INTO fs_crime_profiles(case_id,suspect_id,active_actor,department,points,stars,bounty,identified,suspect_name,model,description,updated,expires) VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?)]],{case,who,who,dept,n,stars,bounty,identified and 1 or 0,name,model or 0,desc,now,expiry})
  rows[#rows+1]=sql([[INSERT INTO fs_cases(id,department,officer,suspect,suspect_name,title,description,created) VALUES(?,?,?,?,?,'Wanted investigation',?,?)]],{case,dept,'npc_report',identified and who or '',name,desc,now})
 end
 rows[#rows+1]=sql('INSERT INTO fs_crime_reports(id,case_id,dispatch_id,offence,department,witness,description,x,y,z,points,created) VALUES(?,?,?,?,?,?,?,?,?,?,?,?)',{id,case,dispatch,offence,dept,witness,desc,p.x,p.y,p.z,math.max(0,n-(old and tonumber(old.points) or 0)),now})
 rows[#rows+1]=sql('INSERT INTO fs_notes(case_id,officer,body,created) VALUES(?,?,?,?)',{case,witness,desc,now})
 rows[#rows+1]=sql("INSERT INTO fs_dispatch(id,reporter,category,description,x,y,z,created) VALUES(?,'crime_report','crime',?,?,?,?,?)",{dispatch,desc,p.x,p.y,p.z,now})
 if identified and stars>=2 then warrant(rows,case,who,name,dept,bounty,def.label,now)elseif old then rows[#rows+1]=sql("UPDATE fs_warrants SET status='cancelled' WHERE case_id=? AND status='active'",{case})end
 tx(rows)
 local src=A.online(who);if src then decay[src]=nil;if type(DeleteResourceKvp)=='function' then DeleteResourceKvp('wanted-decay:'..who)end;sync(src,profile(who));send(src,('Reported crime · %d star(s)'):format(stars))end
 for _,pl in pairs(core:GetPlayers())do local d=A.officer(pl.source)
  if d and R.visible(stars,dept,d.department)then send(pl.source,('Dispatch · %d star(s): %s'):format(stars,desc));TriggerClientEvent('frontier_sheriff:dispatch',pl.source,{id=dispatch,description=desc,x=p.x,y=p.y,z=p.z})end
 end
 return true
end
function M.gun(src)
 local who=A.cid(src);local p=point(src)
 if not who or deathQueue[who] or not A.npcAlive(src) or not p or A.officer(src) or not SheriffNpcLaw or not SheriffNpcLaw.near(p) then return false end
 local old=current(who);if old and tonumber(old.stars)>0 then return false end
 return record(A.uid(),who,'weapon_display',region(p),GetEntityModel(GetPlayerPed(src)),'Firearm drawn within sight of a city patrol.',p,'officer',nil,false)
end
function M.npcBook(src,dept,seconds,voluntary)
 local who=A.cid(src);if not who or not A.npcCustody or not A.npcAlive(src) or A.officer(src) or A.restrained(src) then return false end
 local p=current(who);if not p or (not voluntary and (tonumber(p.stars)<2 or tonumber(p.stars)>3)) or not SheriffConfig.stations[dept] then return false end
 local now=os.time();local c={case_id=p.case_id,officer='npc_patrol',department=dept,status='jailed',remaining=seconds,expires=0,suspect=who}
 local rows=closeRows(p.case_id,'served')
 rows[#rows+1]=sql('UPDATE fs_crime_profiles SET identified=1,suspect_name=? WHERE case_id=?',{A.name(src),p.case_id})
 rows[#rows+1]=sql('UPDATE fs_cases SET suspect=?,suspect_name=? WHERE id=?',{who,A.name(src),p.case_id})
 rows[#rows+1]=sql('INSERT INTO fs_notes(case_id,officer,body,created) VALUES(?,?,?,?)',{p.case_id,'npc_patrol',voluntary and 'Voluntary surrender; reduced sentence.' or 'Taken alive by NPC law enforcement; no player bounty paid.',now})
 rows[#rows+1]=sql('INSERT INTO fs_custody(suspect,case_id,officer,department,status,remaining,expires,updated) VALUES(?,?,?,?,?,?,?,?)',{who,c.case_id,c.officer,c.department,c.status,c.remaining,0,now})
 tx(rows);A.npcCustody(src,c);sync(src,nil);if SheriffNpcLaw and SheriffNpcLaw.stop then SheriffNpcLaw.stop(src)end;return true
end
function M.init()Q('SELECT case_id FROM fs_crime_profiles LIMIT 0');Q('SELECT id FROM fs_crime_inbox LIMIT 0');Q('SELECT actor FROM fs_pickpocket_cooldowns LIMIT 0')end
function M.public(src,dept)
 dept=dept or region(point(src))
 return Q([[SELECT case_id,department,stars,bounty,identified,suspect_name,description,updated FROM fs_crime_profiles
 WHERE state='active' AND (expires=0 OR expires>?) AND (department=? OR stars>=4) ORDER BY stars DESC,updated DESC LIMIT 60]],{os.time(),dept or ''})
end
function M.isAutomatic(id)return byCase(id)~=nil end
function M.allowed(id,dept)local p=byCase(id);return not p or (p.state=='active' and (tonumber(p.expires)==0 or tonumber(p.expires)>os.time()) and R.visible(p.stars,p.department,dept))end
function M.dispatchVisible(id,dept)
 local p=S('SELECT p.department,p.stars,p.state FROM fs_crime_reports r JOIN fs_crime_profiles p ON p.case_id=r.case_id WHERE r.dispatch_id=?',{id})
 return p and p.state=='active' and R.visible(p.stars,p.department,dept)
end
function M.noteVerified(officer,who)verified[officer]={who=who,untilAt=os.time()+120}end
function M.identify(src,d,id,t,who)
 local p=check(byCase(id),'No wanted report');local v=verified[src]
 check(v and v.who==who and v.untilAt>=os.time(),'Verify the person’s ID using the H menu first')
 check(M.allowed(id,d.department),'Report outside jurisdiction or no longer active')
 check(p.suspect_id==who,'This person does not match the recorded report')
 local name=A.name(t);local now=os.time()
 local rows={sql('UPDATE fs_crime_profiles SET identified=1,suspect_name=? WHERE case_id=?',{name,id}),sql('UPDATE fs_cases SET suspect=?,suspect_name=? WHERE id=?',{who,name,id}),sql('INSERT INTO fs_notes(case_id,officer,body,created) VALUES(?,?,?,?)',{id,d.id,'Identity verified in person and matched to report.',now})}
 if tonumber(p.stars)>=2 then warrant(rows,id,who,name,p.department,tonumber(p.bounty),'Confirmed wanted investigation',now)end
 tx(rows);sync(t,profile(who));return true
end
function M.manual(src,d,file,offence)
 check(d.rank==4 and file.status=='open' and file.suspect~='' and file.suspect~=d.id and file.department==d.department and not byCase(file.id),'Sheriff and an identified independent local case required')
 check(C.offences[offence],'Choose a recorded offence')
 local p=check(point(src),'Position unavailable')
 return record('manual:'..file.id,file.suspect,offence,d.department,0,('Officer-confirmed case: '..file.title):sub(1,180),p,'officer',file.suspect_name)
end
function M.close(src,d,id)
 local p=check(byCase(id),'Report unavailable')
 check(d.rank==4 and p.state=='active' and tonumber(p.stars)==1 and R.visible(p.stars,p.department,d.department),'Only a minor investigation can be closed; serious warrants require booking')
 check(not V('SELECT suspect FROM fs_custody WHERE case_id=? LIMIT 1',{id}),'Release any detained suspect first')
 local rows=closeRows(id,'resolved');rows[#rows+1]=sql('INSERT INTO fs_notes(case_id,officer,body,created) VALUES(?,?,?,?)',{id,d.id,'Minor investigation resolved by sheriff.',os.time()});tx(rows);sync(A.online(p.suspect_id),nil)
end
function M.book(src,d,who,c)
 local p=byCase(c.case_id);if not p then return false end
 check(M.allowed(c.case_id,d.department) and p.suspect_id==who and (p.identified==true or tonumber(p.identified)==1),'Identify the wanted suspect and resolve the correct case')
 local bounty=tonumber(p.bounty);local now=os.time();local rows=closeRows(c.case_id,'served')
 rows[#rows+1]=sql("UPDATE fs_custody SET status='jailed',remaining=?,expires=0,officer=?,department=?,updated=? WHERE suspect=? AND case_id=?",{c.remaining,d.id,d.department,now,who,c.case_id})
 if bounty>0 then
  local ok,ac=eco:GetCharacterAccounts(src);check(ok and ac.characterId==d.id,'Officer bank account unavailable')
  local debit=check(A.account(p.department),'Department treasury unavailable')
  rows[#rows+1]=sql("INSERT IGNORE INTO fs_payments(id,kind,department,character_id,debit_id,credit_id,amount,created) VALUES(?,'bounty',?,?,?,?,?,?)",{'crime:'..c.case_id,p.department,d.id,debit,ac.bank.id,bounty,now})
 end
 tx(rows);sync(A.online(who),nil);if bounty>0 then send(src,('Bounty $%.2f recorded for treasury settlement.'):format(bounty/100))end;return true
end
local function witness(src,victim)
 local p=point(src);local players=playerPeds();local best,range=nil,C.witnessRange
 for _,ped in ipairs(GetAllPeds())do
  if ped~=victim and ambient(ped,players)then local q=ep(ped);local d=dist(q,p);local h=native(GetEntityHeading,ped);if d<range and type(h)=='number' and R.facing(h,q,p)then best,range=ped,d end end
 end
 return best,range
end
local function cooldown(src,seconds,rejected)TriggerClientEvent(E..'cooldown',src,math.max(0,seconds),rejected==true)end
local function remaining(who)return who and math.max(0,(tonumber(V('SELECT next_at FROM fs_pickpocket_cooldowns WHERE actor=?',{who})) or 0)-os.time()) or 0 end
local function clear(src)local a=attempts[src];if a then reserved[a.key]=nil;attempts[src]=nil end end
local function rateOK(src)local n=GetGameTimer();if rate[src] and n-rate[src]<500 then return false end;rate[src]=n;return true end
local function validAttempt(src,a,evidence)
 if not a or a.who~=A.cid(src) or not citizen(src) then return false end
 if not a.localOnly then return resolve(a.net,a.claim)==a.ped and dist(point(src),ep(a.ped))<=C.reach+.4 end
 local here=point(src)
 if dist(here,a.origin)>C.localTravel then return false end
 if not evidence then return true end
 local p=R.xyz(evidence.p)
 return evidence.alive==true and R.hash(evidence.model)==a.claim.model and p and dist(p,a.origin)<=C.localTravel and dist(here,p)<=C.reach+.4
end
local function start(src,net,model,population,position,clientAlive)
 check(citizen(src) and GetResourceState('frontier_outlaw')=='started' and GetResourceState('frontier_skills')=='started','Pickpocketing unavailable')
 check(not attempts[src],'Finish the current attempt')
 local who=A.cid(src);local left=remaining(who)
 if left>0 then cooldown(src,left,true);return send(src,('Pickpocket cooldown: %d seconds remaining.'):format(left))end
 local claim={src=src,model=R.hash(model),population=R.ambientPopulation(population) and population or nil,alive=clientAlive==true}
 local origin=R.xyz(position)
 local ped,why=resolve(net,claim)
 if net~=0 then for i=1,6 do if ped then break end;Wait(150);ped,why=resolve(net,claim)end end
 check(citizen(src),'Character no longer available')
 local localOnly=not ped
 local key=net
 if localOnly then
  local _,townDistance=region(point(src))
  if not (R.localEligible(why,claim.model,claim.population,humanModels) and claim.alive and origin and townDistance<=C.localTownRange and dist(point(src),origin)<=C.reach+.4) then
   print(('[frontier_sheriff] Pickpocket NPC rejected: net=%s clientModel=%s clientPopulation=%s reason=%s'):format(tostring(net),tostring(claim.model),tostring(claim.population),tostring(why)))
   check(false,'Civilian unavailable: '..tostring(why))
  end
  key=R.localKey(claim.model,origin)
  check(not reserved[key] and (not localSpent[key] or localSpent[key]<=os.time()),'This civilian has already been approached')
 else
  check(dist(point(src),ep(ped))<=C.reach+.4,'Approach the civilian')
  check(not reserved[key] and not(spent[net] and spent[net].ped==ped),'This civilian has already been approached')
 end
 local now=os.time();check(A.cid(src)==who,'Character changed')
 local ok,skill=skills:GetSkill(src,'thievery');check(ok,'Thievery skill unavailable')
 U('INSERT INTO fs_pickpocket_cooldowns(actor,next_at) VALUES(?,?) ON DUPLICATE KEY UPDATE next_at=VALUES(next_at)',{who,now+(localOnly and C.localCooldown or C.pickCooldown)})
 local a={id=A.uid(),who=who,ped=ped,net=net,key=key,localOnly=localOnly,origin=origin,claim=claim,start=GetGameTimer()+C.leadMs,targets={},hits={},precise={},used={},width=math.min(480,C.baseWidth+math.floor((tonumber(skill.level) or 0)*2.5))}
 for i=1,C.rounds do a.targets[i]=math.random(650,C.roundMs-650)end
 attempts[src]=a;reserved[key]=src
 if localOnly then
  localSpent[key]=now+C.localCooldown
  print(('[frontier_sheriff] Pickpocket local ambient fallback: model=%s reason=%s'):format(claim.model,tostring(why)))
 else
  spent[net]={ped=ped,model=GetEntityModel(ped)}
  pcall(function()Entity(ped).state:set('frontierPocketSpent',true,true)end)
 end
 cooldown(src,localOnly and C.localCooldown or C.pickCooldown,false)
 TriggerClientEvent(E..'start',src,{id=a.id,net=net,localOnly=localOnly,lead=C.leadMs,roundMs=C.roundMs,targets=a.targets,width=a.width})
end
local function react(ped,src)
 local net=NetworkGetNetworkIdFromEntity(ped);local owner=NetworkGetEntityOwner(ped)
 if owner and owner>0 and net and net>0 then TriggerClientEvent(E..'react',owner,net,src)end
end
-- Server-side integrations enqueue validated offences, never client-selected amounts.
local function enqueue(src,offence,description,p,known,patrolSeen)
 local who=A.cid(src);if not who or deathQueue[who] or not A.npcAlive(src) or not C.offences[offence] or not p or #crimeQueue>=256 then return false end
 local dept=region(p);if not dept then return false end
 crimeQueue[#crimeQueue+1]={id=A.uid(),who=who,offence=offence,department=dept,model=GetEntityModel(GetPlayerPed(src)),description=tostring(description):sub(1,180),p={x=p.x,y=p.y,z=p.z},known=known and A.name(src) or nil,patrol=patrolSeen or (SheriffNpcLaw and (SheriffNpcLaw.near(p) or SheriffNpcLaw.near(point(src))) and not A.officer(src))}
 return true
end
function M.confirmed(src,offence,description,known)
 local p=point(src)
 return p and enqueue(src,offence,description,p,known) or false
end
local trusted={frontier_horses={horse_theft=true},frontier_logistics={wagon_theft=true,theft=true},frontier_outlaw={small_bank_robbery=true,bank_robbery=true,store_robbery=true,major_robbery=true,rail_robbery=true,illegal_workshop=true}}
exports('RecordVerifiedOffence',function(src,offence,description)
 local caller=GetInvokingResource()
 if not A or not A.ready() or not trusted[caller] or not trusted[caller][offence] or type(src)~='number' then return false end
 return M.confirmed(src,offence,description,false)
end)
local function reportPick(a,p,model,kind)
 local src=A.online(a.who);if deathQueue[a.who] or src and not A.npcAlive(src) then return false end
 return record(a.id,a.who,'pickpocket',region(p),model,('Witness report; appearance model %s; identity unconfirmed.'):format(tostring(model)),p,kind,nil,kind=='officer')
end
-- The suspect's client can see ordinary local civilians that OneSync never exposes.
-- Only this attempt's own suspect can be reported; no client-supplied identity or reward.
-- A real server entity must still pass model, owner, population and distance checks.
local function visibleWitness(src,a,evidence,p)
 if type(evidence)~='table' or type(evidence.witnesses)~='table' then return end
 local best,range=nil,C.witnessRange+.01
 local players=playerPeds()
 for i=1,math.min(4,#evidence.witnesses)do
  local w=evidence.witnesses[i]
  if type(w)=='table' and w.visible==true and w.alive==true and humanModels[R.hash(w.model)] and R.ambientPopulation(w.population) then
   local q=R.xyz(w.p);local net=w.net
   if q and type(net)=='number' and net%1==0 and net>=0 and net<=65535 and (net==0 or net~=a.net) and dist(q,p)<=C.witnessRange and (not a.origin or dist(q,a.origin)>.4) then
    local ped=net>0 and NetworkGetEntityFromNetworkId(net) or 0
    local ok=false
    if exists(ped)then
     ok=ped~=a.ped and ambient(ped,players,{src=src,model=w.model,population=w.population,alive=true}) and dist(ep(ped),q)<=3 and dist(ep(ped),p)<=C.witnessRange
    else
     -- Local witness evidence cannot prove NPC existence; bounded to own crime only.
     ok=C.localFallback
    end
    local d=dist(q,p)
    if ok and d<range then best={ped=exists(ped) and ped or nil,index=i};range=d end
   end
  end
 end
 return best,range
end
local function finish(src,id,evidence)
 local a=attempts[src];if not a or a.id~=id then return end
 if GetGameTimer()<a.start+C.rounds*C.roundMs-100 then return end
 local valid=validAttempt(src,a,a.localOnly and (type(evidence)=='table' and evidence or {}) or nil);clear(src);if not valid then return send(src,'Pickpocket interrupted.')end
 local hits=R.hitCount(a.hits);local success=hits==C.rounds
 local clean=success and R.hitCount(a.precise)==C.rounds
 local p=point(src);local model=GetEntityModel(GetPlayerPed(src))
 local reported=false;local pendingReport=false
 -- Roll for the victim first; gaze and head tracking do not affect this chance.
 if SheriffNpcLaw and SheriffNpcLaw.near(p) then
  reportPick(a,p,model,'officer');reported=true
 elseif math.random(100)<=R.victimChance(success,clean,a.localOnly) then
  reportPick(a,p,model,'victim');reported=true
  -- Always notify the actor's client as well, so the local victim can react.
  TriggerClientEvent(E..'localReact',src,a.id,0)
  if not a.localOnly then react(a.ped,src)end
 else
  local seen,range=visibleWitness(src,a,evidence,p)
  if seen then
   -- Do not roll again through the server fallback if a visible witness missed it.
   if math.random(100)<=R.witnessChance(range,clean) then
    reportPick(a,p,model,'bystander');reported=true
    TriggerClientEvent(E..'localReact',src,a.id,seen.index)
    if seen.ped then react(seen.ped,src)end
   end
  elseif not a.localOnly then
   local other,distance=witness(src,a.ped)
   if other and math.random(100)<=R.witnessChance(distance,clean) then
    local owner=NetworkGetEntityOwner(other);local net=NetworkGetNetworkIdFromEntity(other)
    if owner and owner>0 and net and net>0 then
     observations[a.id]={a=a,p=p,model=model,owner=owner,ped=other,net=net,src=src,untilAt=GetGameTimer()+3000}
     TriggerClientEvent(E..'observe',owner,a.id,net,src);pendingReport=true
    end
   end
  end
 end
 local result={id=a.id,hits=hits,total=C.rounds,success=success,clean=clean,reported=reported,pending=pendingReport}
 if not success then result.message='The civilian caught you. No loot recovered.';TriggerClientEvent(E..'result',src,result);return send(src,'Pickpocket failed. The civilian noticed you.')end
 local item=a.localOnly and (math.random(100)<=80 and 'outlaw_tobacco' or 'outlaw_letters') or R.loot(math.random(100))
 local ok,why=inv:AddItem(src,item,1,nil,'pocket:'..a.id)
 if not ok then result.success=false;result.message='Satchel unavailable: '..tostring(why);TriggerClientEvent(E..'result',src,result);return send(src,'Could not take the item: '..tostring(why))end
 skills:GrantXP(a.who,'thievery',6,a.id)
 local labels={outlaw_tobacco='Contraband tobacco',outlaw_letters='Intercepted correspondence',outlaw_jewels='Stolen jewellery',outlaw_bonds='Stolen bonds'}
 result.message='Recovered: '..(labels[item] or item);TriggerClientEvent(E..'result',src,result)
 send(src,'Pickpocket successful. '..(reported and 'A civilian reported you.' or 'Stolen item added to your satchel.'))
end
-- Damage events provide attacker attribution when OneSync emits them. Ambient
-- ped damage does not reliably emit these, so the actor's own bounded observation
-- is also supported. No client can create a wanted record for another player.
local function markDamage(src,net)
 if type(net)~='number' or net%1~=0 or net<1 or net>65535 then return end
 local who=A.cid(src);if not who or deathQueue[who] or not A.npcAlive(src) then return end
 local p=NetworkGetEntityFromNetworkId(net)
 if not exists(p) or native(GetEntityType,p)~=1 then return end
 local q,here=ep(p),point(src)
 if not q or not here or dist(here,q)>C.violenceRange then return end
 damageProof[who..':'..net]={untilAt=GetGameTimer()+15000,ped=p}
end
local function actorOfPed(p)
 for _,v in pairs(core:GetPlayers())do if GetPlayerPed(v.source)==p then return v.source end end
end
local function candidateWitness(src,p,victim,w)
 if type(w)~='table' or w.visible~=true or not R.ambientPopulation(w.population) or not humanModels[R.hash(w.model)] then return false end
 local q=R.xyz(w.p)
 if not q or dist(q,victim)>C.violenceWitnessRange or dist(q,p)>C.violenceRange+C.violenceWitnessRange or dist(q,victim)<.4 then return false end
 local net=w.net
 if type(net)~='number' or net%1~=0 or net<0 or net>65535 then return false end
 local ped=net>0 and NetworkGetEntityFromNetworkId(net) or 0
 if exists(ped)then
  local ok=ambient(ped,playerPeds(),{src=src,model=w.model,population=w.population,alive=true})
  if not ok or dist(ep(ped),q)>4 or dist(ep(ped),victim)>C.violenceWitnessRange then return false end
  return true,ped
 end
 return C.localFallback
end
local function violence(src,rows)
 local who=A.cid(src);local here=point(src)
 if not who or deathQueue[who] or not A.npcAlive(src) or not here or A.officer(src) or type(rows)~='table' then return end
 local now=GetGameTimer()
 if violenceRate[src] and now-violenceRate[src]<350 then return end
 violenceRate[src]=now
 for i=1,math.min(C.violenceBatch,#rows)do
  local v=rows[i]
  if type(v)=='table' and type(v.dead)=='boolean' and type(v.net)=='number' and v.net%1==0 and v.net>=0 and v.net<=65535 then
   local q=R.xyz(v.p);local model=R.hash(v.model);local net=v.net
   if q and dist(here,q)<=C.violenceRange and model~=0 then
    local ped=net>0 and NetworkGetEntityFromNetworkId(net) or 0
    local target=exists(ped) and actorOfPed(ped) or nil
    local isLaw=lawModels[model]==true or target and A.officer(target)~=nil
    local proof=damageProof[who..':'..net]
    local verified=proof and proof.untilAt>=now and proof.ped==ped
    local eligible=false
    if exists(ped) then
     local serverModel=R.hash(native(GetEntityModel,ped))
     local hp=native(GetEntityHealth,ped);local maxhp=native(GetEntityMaxHealth,ped)
     local knownDead=type(hp)=='number' and hp<=0 and type(maxhp)=='number' and maxhp>0
     local deathSource=native(GetPedSourceOfDeath,ped)
     local damageSource=native(GetPedSourceOfDamage,ped)
     local attributed=deathSource==GetPlayerPed(src) or damageSource==GetPlayerPed(src)
     local owner=native(NetworkGetEntityOwner,ped)==src
     local healthOK=not v.dead or knownDead or deathSource==GetPlayerPed(src) or (not target and owner and (not maxhp or maxhp<=0))
     eligible=ped~=GetPlayerPed(src) and native(GetEntityType,ped)==1 and GetEntityRoutingBucket(ped)==0 and dist(ep(ped),q)<=5 and (serverModel==model or serverModel==0 and not target and native(NetworkGetEntityOwner,ped)==src) and healthOK
     -- PvP is accepted only with server damage attribution; local NPC observations
     -- must refer to an ambient civilian or known ambient law model.
     if target then eligible=eligible and (verified or attributed)
     else eligible=eligible and (humanModels[model] or lawModels[model]) and (verified or attributed or owner and (R.ambientPopulation(v.population) or SheriffNpcLaw and SheriffNpcLaw.isOfficer(ped))) end
    elseif not v.player and C.localFallback and (humanModels[model] or lawModels[model]) and R.ambientPopulation(v.population) then
     local _,d=region(q);eligible=d<=C.violenceTownRange
    end
    if eligible and not v.dead then
     local hp=exists(ped) and native(GetEntityHealth,ped);local maxhp=exists(ped) and native(GetEntityMaxHealth,ped)
     eligible=R.reportableInjury(v.dead,v.intent,verified==true,hp,maxhp,v.loss)
    end
    if eligible then
     local key=who..':'..(exists(ped) and ('net:'..net..':'..ped) or ('local:'..R.localKey(model,q)))
     local old=violenceSeen[key]
     local progress=R.violenceProgress(old and old.state,v.dead)
     if progress then
      local seen,reporter=candidateWitness(src,here,q,v.witness)
      -- A surviving victim can report an assault; deaths require a witness,
      -- except an officer death which is recorded through the law registry.
      local patrolSeen=SheriffNpcLaw and (SheriffNpcLaw.near(here) or SheriffNpcLaw.near(q))
      local report=not v.dead or seen or isLaw or patrolSeen
      if report and enqueue(src,R.violenceOffence(v.dead,isLaw),v.dead and (isLaw and 'Law officer killed; incident reported.' or 'Fatal assault witnessed by civilian.') or 'Victim reported an assault.',q,false,patrolSeen) then
       violenceSeen[key]={state=progress,untilAt=now+C.violenceRetention*1000}
       if reporter then react(reporter,src)end
       if type(v.token)=='number' then TriggerClientEvent(E..'violentReaction',src,v.token,v.dead and seen==true)end
      end
     end
    end
   end
  end
 end
end
local function mountObservation(src,mount,rows)
 local who=A.cid(src);local here=point(src);local now=GetGameTimer()
 if not who or not here or deathQueue[who] or not A.npcAlive(src) or GetPlayerRoutingBucket(src)~=0 then return end
 if mountRate[src] and now-mountRate[src]<2000 then return end;mountRate[src]=now
 local v=mountEvidence[src];if not v or v.who~=who then v={who=who,npcs={}};mountEvidence[src]=v end
 local count=0;for e,w in pairs(v.npcs)do
  if w.untilAt<=now or not exists(e) or GetEntityModel(e)~=w.model then v.npcs[e]=nil else count=count+1 end
 end
 local function resolveNet(n)
  if type(n)~='number' or n%1~=0 or n<1 or n>65535 then return end
  local p=NetworkGetEntityFromNetworkId(n);if exists(p) and native(GetEntityType,p)==1 and GetEntityRoutingBucket(p)==0 then return p end
 end
 local self=GetPlayerPed(src);local e=resolveNet(mount)
 -- Fallback own mount must really be near the reporting character and have
 -- nearby synchronized ownership; continuous samples are required to move 7m.
 if e and e~=self and not humanModels[R.hash(GetEntityModel(e))] and native(NetworkGetEntityOwner,e)==src and dist(ep(e),here)<=3.5 then
  v.mount=e;v.mountUntil=now+6500
 else v.mount=nil;v.mountUntil=nil end
 if type(rows)~='table'then return end
 local players=playerPeds()
 for i=1,math.min(6,#rows)do
  local row=rows[i]
  if type(row)=='table'then
   local rider,horse=resolveNet(row.rider),resolveNet(row.mount)
   if rider and horse and rider~=horse and not players[horse] and not humanModels[R.hash(GetEntityModel(horse))] and dist(ep(rider),here)<=45 and dist(ep(horse),ep(rider))<=3.5 then
    local ok=ambient(rider,players,{src=src,model=row.model,population=row.population,alive=true})
    local authoritative=native(GetMount,rider)
    if ok and (authoritative==horse or (authoritative==nil or authoritative==0) and native(NetworkGetEntityOwner,rider)==src and native(NetworkGetEntityOwner,horse)==src) and (count<64 or v.npcs[horse])then
     if not v.npcs[horse]then count=count+1 end
     v.npcs[horse]={model=GetEntityModel(horse),untilAt=now+180000}
    end
   end
  end
 end
end
local function assetTick(now)
 -- Record actual NPC-ridden mounts, not every unregistered/wild horse.
 if now>=nextMountSurvey then
  nextMountSurvey=now+5
  local players=playerPeds();local count=0
  for e,v in pairs(npcMounts)do if v.untilAt<=now or not exists(e) or GetEntityModel(e)~=v.model then npcMounts[e]=nil else count=count+1 end end
  if next(players) and type(GetAllPeds)=='function' and type(GetMount)=='function'then
   for _,p in ipairs(GetAllPeds()or {})do
    if count>=128 then break end
    if not players[p] and humanModels[R.hash(native(GetEntityModel,p))]then
     local e=native(GetMount,p)
     if exists(e) and GetEntityRoutingBucket(e)==0 then
      if not npcMounts[e]then count=count+1 end
      npcMounts[e]={model=GetEntityModel(e),untilAt=now+1800}
     end
    end
   end
  end
 end
 -- Existing active player list; query asset ownership only after a sustained,
 -- server-confirmed mount/driver session. No new world simulation or per-frame SQL.
 local live={}
 for _,p in pairs(core:GetPlayers())do
  local src=p.source;local who=A.cid(src);local here=point(src);local ped=GetPlayerPed(src)
  if who and here and ped~=0 and not deathQueue[who] and A.npcAlive(src) then
   live[src]=true
   local mount=native(GetMount,ped)
   local evidence=mountEvidence[src];local ms=GetGameTimer()
   if (not mount or mount==0) and evidence and evidence.who==who and evidence.mountUntil and evidence.mountUntil>=ms and exists(evidence.mount) and dist(ep(evidence.mount),here)<=3.5 then mount=evidence.mount end
   local vehicle=native(function(x)return GetVehiclePedIsIn(x,false)end,ped)
   local kind,entity
   if mount and mount~=0 and exists(mount) then kind,entity='horse',mount
   elseif vehicle and vehicle~=0 and exists(vehicle) and native(function(x)return GetPedInVehicleSeat(x,-1)end,vehicle)==ped then kind,entity='wagon',vehicle end
   local old=assetWatch[src]
   if not entity then assetWatch[src]=nil
   elseif not old or old.entity~=entity or old.who~=who then assetWatch[src]={entity=entity,who=who,kind=kind,start=here}
   elseif not old.checked and R.assetMoved(old.start,here) then
    local resource=kind=='horse' and 'frontier_horses' or 'frontier_logistics'
    if GetResourceState(resource)=='started' then
     local ok,denied,label=pcall(function()return exports[resource]:CrimeUnauthorizedUse(src,entity)end)
     if ok and type(denied)=='boolean' then
      old.checked=true
      local observed=kind=='horse' and label=='unregistered' and (npcMounts[entity] or evidence and evidence.who==who and evidence.npcs[entity] and evidence.npcs[entity].untilAt>=ms and evidence.npcs[entity].model==GetEntityModel(entity))
      if denied==true or observed then enqueue(src,kind=='horse' and 'horse_theft' or 'wagon_theft',observed and 'Unauthorized use of an NPC-ridden horse.' or 'Unauthorized use of registered '..kind..': '..tostring(label or ''),here,false)end
     end
    end
   end
  end
 end
 for src in pairs(assetWatch)do if not live[src] then assetWatch[src]=nil end end
 for src in pairs(mountEvidence)do if not live[src] then mountEvidence[src]=nil;mountRate[src]=nil end end
end
local function clearWanted(who,reason)
 local p=profile(who);local rows=p and closeRows(p.case_id,'resolved') or {}
 if p then rows[#rows+1]=sql('INSERT INTO fs_notes(case_id,officer,body,created) VALUES(?,?,?,?)',{p.case_id,'registry',reason,os.time()})end
 rows[#rows+1]=sql('DELETE FROM fs_crime_inbox WHERE suspect_id=?',{who})
 tx(rows)
 for i=#crimeQueue,1,-1 do if crimeQueue[i].who==who then table.remove(crimeQueue,i)end end
 for id,o in pairs(observations)do if o.a.who==who then observations[id]=nil end end
 local src=A.online(who);if src then clear(src);sync(src,nil);if SheriffNpcLaw and SheriffNpcLaw.stop then SheriffNpcLaw.stop(src)end end
end
local pendingCrime
local function decayTick()
 local now=GetGameTimer()
 if now<nextDecay then return end;nextDecay=now+5000
 for src,v in pairs(decay)do
  if A.cid(src)~=v.who then saveDecay(v);decay[src]=nil
  else
   local delta=math.max(0,math.min(10,(now-v.last)/1000));v.last=now
   local here=point(src);local dept=here and region(here);local populated=false
   if here then for id,t in pairs(C.npcLaw.towns)do if dist(here,SheriffConfig.stations[id])<=t.radius+75 then populated=true;break end end end
   local pursued=SheriffNpcLaw and SheriffNpcLaw.pursued and SheriffNpcLaw.pursued(src)
   if R.decayEligible(v.stars,v.department,dept,populated,pursued,here and A.capable and A.capable(src))then
    v.seconds=v.seconds+delta
    if not v.savedAt or now-v.savedAt>=60000 then saveDecay(v);v.savedAt=now end
    if v.seconds>=R.decaySeconds[v.stars] and not pendingCrime(v.who) then
     local p=profile(v.who)
     if p and p.case_id==v.case and tonumber(p.updated)==v.version and tonumber(p.stars)==v.stars then
      if v.stars==1 then clearWanted(v.who,'Wanted record expired after eligible online time.')
      else
       local new=v.stars-1;local rows={sql('UPDATE fs_crime_profiles SET points=?,stars=?,bounty=?,expires=0,updated=? WHERE case_id=? AND state=\'active\'',{C.thresholds[new],new,C.bounties[new],os.time(),v.case})}
       if new<2 then rows[#rows+1]=sql("UPDATE fs_warrants SET status='cancelled' WHERE case_id=? AND status='active'",{v.case})
       else rows[#rows+1]=sql("UPDATE fs_warrants SET bounty=? WHERE case_id=? AND status='active'",{C.bounties[new],v.case})end
       tx(rows);sync(src,profile(v.who))
      end
      send(src,'Wanted level reduced after staying out of trouble.')
     else sync(src,p)end
    end
   end
  end
 end
end
pendingCrime=function(who)
 for _,j in ipairs(crimeQueue)do if j.who==who then return true end end
 for _,o in pairs(observations)do if o.a.who==who then return true end end
 return V('SELECT id FROM fs_crime_inbox WHERE suspect_id=? LIMIT 1',{who})~=nil
end
local function officeAction(src,action)
 local who=check(A.cid(src),'Character unavailable');local here=check(point(src),'Position unavailable')
 local dept,d=region(here);check(dept and d<=15,'Approach a sheriff office')
 check(A.capable(src) and not A.officer(src),'You cannot use the civilian desk right now')
 check(not pendingCrime(who),'A new crime report is pending; try again shortly')
 local p=check(current(who),'No active wanted record')
 if action=='surrender' then check(tonumber(p.stars)>0,'No active pursuit. Pay the outstanding bounty instead.');check(M.npcBook(src,dept,R.surrenderSeconds(tonumber(p.stars)),true),'Unable to surrender');return end
 check(action=='pay' and tonumber(p.stars)<=2,'Only one- and two-star records can be settled here')
 local amount=math.max(100,tonumber(p.bounty))
 local ok,a=eco:GetCharacterAccounts(src);check(ok and a.characterId==who,'Cash account unavailable')
 local paid,why=eco:DebitAccount(tonumber(a.cash.id),amount,{key='wanted-pay:'..p.case_id..':'..p.updated,reason='Voluntary bounty settlement',reference=p.case_id})
 check(paid,why or 'Payment failed')
 clearWanted(who,'Minor wanted record settled at sheriff office.');send(src,('Wanted record cleared for $%.2f.'):format(amount/100))
end
function M.officeAction(src,action)return officeAction(src,action)end
function M.personal(src)local p=current(A.cid(src));return p and {stars=tonumber(p.stars),bounty=tonumber(p.bounty),surrender=R.surrenderSeconds(tonumber(p.stars))} or nil end
function M.tick(now)
 for who,life in pairs(deathQueue)do
  local p=profile(who)
  -- Clear old, not-yet-booked incidents even when there is no wanted profile.
  if p and tonumber(p.stars)>0 then
   if tonumber(p.bounty)>0 then
    tx({sql("UPDATE fs_crime_profiles SET stars=0,points=0,expires=0,updated=? WHERE case_id=? AND state='active'",{now,p.case_id}),sql("UPDATE fs_dispatch d JOIN fs_crime_reports r ON r.dispatch_id=d.id SET d.status='closed' WHERE r.case_id=?",{p.case_id}),sql('INSERT INTO fs_notes(case_id,officer,body,created) VALUES(?,?,?,?)',{p.case_id,'registry','Confirmed death: active pursuit ended; outstanding bounty retained.',now}),sql('DELETE FROM fs_crime_inbox WHERE suspect_id=?',{who})})
   else clearWanted(who,'Confirmed death: pursuit ended.')end
  else U('DELETE FROM fs_crime_inbox WHERE suspect_id=?',{who})end
  for i=#crimeQueue,1,-1 do if crimeQueue[i].who==who then table.remove(crimeQueue,i)end end
  for id,o in pairs(observations)do if o.a.who==who then observations[id]=nil end end
  for key in pairs(damageProof)do if key:sub(1,#who+1)==who..':' then damageProof[key]=nil end end
  for key in pairs(violenceSeen)do if key:sub(1,#who+1)==who..':' then violenceSeen[key]=nil end end
  local src=A.online(who);if src then clear(src);assetWatch[src]=nil;mountEvidence[src]=nil;mountRate[src]=nil;violenceRate[src]=nil;sync(src,profile(who));if SheriffNpcLaw then SheriffNpcLaw.stop(src)end end
  deathQueue[who]=nil
 end
 for i=1,math.min(12,#crimeQueue)do local j=crimeQueue[1];record(j.id,j.who,j.offence,j.department,j.model,j.description,j.p,'incident',j.known,j.patrol);table.remove(crimeQueue,1)end
 assetTick(now)
 if now>=nextInbox then nextInbox=now+10
  for _,j in ipairs(Q('SELECT * FROM fs_crime_inbox ORDER BY created LIMIT 20'))do
   if record(j.id,j.suspect_id,j.offence,j.department,tonumber(j.model),j.description,{x=j.x,y=j.y,z=j.z},'shopkeeper',nil)then U('DELETE FROM fs_crime_inbox WHERE id=?',{j.id})end
  end
 end
 if now>=nextExpiry then nextExpiry=now+60
  local ms=GetGameTimer();for key,v in pairs(violenceSeen)do if v.untilAt<=ms then violenceSeen[key]=nil end end
  for key,v in pairs(damageProof)do if v.untilAt<=ms then damageProof[key]=nil end end
  for _,p in ipairs(Q("SELECT * FROM fs_crime_profiles WHERE state='active' AND expires>0 AND expires<=? LIMIT 40",{now}))do expire(p)end
  for key,expiry in pairs(localSpent)do if expiry<=now then localSpent[key]=nil end end
  for net,v in pairs(spent)do if not DoesEntityExist(v.ped) or NetworkGetEntityFromNetworkId(net)~=v.ped or GetEntityModel(v.ped)~=v.model then spent[net]=nil end end
 end
 decayTick()
 for src,a in pairs(attempts)do if GetGameTimer()>a.start+C.rounds*C.roundMs+2500 or not validAttempt(src,a)then clear(src);TriggerClientEvent(E..'cancel',src)end end
 for id,o in pairs(observations)do if GetGameTimer()>o.untilAt then observations[id]=nil end end
end
function M.install(adapter)
 A=adapter
 AddEventHandler('frontier:confirmedDeath',function(src,who,life)
  if GetInvokingResource()=='frontier_medical' and A.cid(src)==who then deathQueue[who]=life or true end
 end)
 if type(RegisterCommand)=='function' then
  local function admin(src)return src==0 or IsPlayerAceAllowed(src,SheriffConfig.adminAce)end
  RegisterCommand('clearwanted',function(src,args)if admin(src)then A.run(src,function()local t=tonumber(args[1]) or src;clearWanted(check(A.cid(t),'Target required'),'Admin cleared wanted record');send(src,'Wanted cleared.')end)end end,false)
  RegisterCommand('setwanted',function(src,args)if admin(src)then A.run(src,function()
   local t=tonumber(args[1]);local n=tonumber(args[2]);check(t and n and n%1==0 and n>=0 and n<=5,'Usage: /setwanted playerID 0-5')
   local who=check(A.cid(t),'Target unavailable');if n==0 then clearWanted(who,'Admin reset');return end
   local here=check(point(t),'Target position unavailable');record(A.uid(),who,'weapon_display',region(here),0,'Admin test wanted level',here,'registry',A.name(t),false,C.thresholds[n])
  end)end end,false)
  RegisterCommand('clearwantedall',function(src)if admin(src)then A.run(src,function()
   for _,p in ipairs(Q("SELECT suspect_id FROM fs_crime_profiles WHERE state='active'"))do clearWanted(p.suspect_id,'Admin global reset')end
   U('DELETE FROM fs_crime_inbox');for i=#crimeQueue,1,-1 do crimeQueue[i]=nil end;send(src,'All active wanted records cleared.')
  end)end end,false)
  RegisterCommand('paybounty',function(src)if src>0 then A.run(src,function()officeAction(src,'pay')end)end end,false)
  RegisterCommand('surrenderlaw',function(src)if src>0 then A.run(src,function()officeAction(src,'surrender')end)end end,false)
 end
 AddEventHandler('weaponDamageEvent',function(sender,data)
  if not A.ready() or type(data)~='table' then return end
  local src=tonumber(sender);if not src then return end
  markDamage(src,data.hitGlobalId)
  if type(data.hitGlobalIds)=='table' then for i=1,math.min(8,#data.hitGlobalIds)do markDamage(src,data.hitGlobalIds[i])end end
 end)
 RegisterNetEvent(E..'mountObservation',function(mount,rows)if A.ready()then mountObservation(source,mount,rows)end end)
 RegisterNetEvent(E..'violence',function(rows)local src=source;if A.ready()then violence(src,rows)end end)
 RegisterNetEvent(E..'begin',function(net,model,population,position,clientAlive)local src=source;if rateOK(src)then A.run(src,function()start(src,net,model,population,position,clientAlive)end)end end)
 RegisterNetEvent(E..'hit',function(id,i)
  local a=attempts[source];if not a or a.id~=id or type(i)~='number' or i%1~=0 or i<1 or i>C.rounds or a.used[i]then return end
  local elapsed=GetGameTimer()-a.start
  a.used[i]=true;a.hits[i]=R.hit(elapsed,i,a.targets[i],a.width);a.precise[i]=R.precise(elapsed,i,a.targets[i],a.width)
  TriggerClientEvent(E..'roundResult',source,a.id,i,a.hits[i])
 end)
 RegisterNetEvent(E..'finish',function(id,evidence)local src=source;if rateOK(src)then A.run(src,function()finish(src,id,evidence)end)end end)
 RegisterNetEvent(E..'cancel',function(id)local a=attempts[source];if a and a.id==id then clear(source)end end)
 RegisterNetEvent(E..'observed',function(id,visible)
  local src=source;local o=type(id)=='string' and observations[id]
  if not o or o.owner~=src or GetGameTimer()>o.untilAt or type(visible)~='boolean' then return end
  if not visible then observations[id]=nil;return end
  A.run(src,function()
   if observations[id]~=o then return end
   observations[id]=nil
   if NetworkGetEntityOwner(o.ped)==src and NetworkGetEntityFromNetworkId(o.net)==o.ped and ambient(o.ped,playerPeds()) and dist(ep(o.ped),o.p)<=C.witnessRange then reportPick(o.a,o.p,o.model,'bystander');react(o.ped,o.src);TriggerClientEvent(E..'witnessNotice',o.src,o.a.id)end
  end)
 end)
 RegisterNetEvent(E..'statusRequest',function()local src=source;if rateOK(src)then A.run(src,function()local who=A.cid(src);sync(src,current(who));cooldown(src,remaining(who),false)end)end end)
 AddEventHandler('playerDropped',function()if decay[source]then saveDecay(decay[source]);decay[source]=nil end;clear(source);verified[source]=nil;rate[source]=nil;violenceRate[source]=nil;assetWatch[source]=nil;mountEvidence[source]=nil;mountRate[source]=nil end)
 AddEventHandler('frontier:playerUnloaded',function(p)if decay[p.source]then saveDecay(decay[p.source]);decay[p.source]=nil end;clear(p.source);verified[p.source]=nil end)
 AddEventHandler('onResourceStop',function(r)if type(GetCurrentResourceName)=='function' and r==GetCurrentResourceName()then for _,v in pairs(decay)do saveDecay(v)end end end)
 AddEventHandler('frontier:playerLoaded',function(p)if A.ready()then A.run(p.source,function()sync(p.source,current(p.frontierCharacterId))end)end end)
end

function M.adminSet(target,n)
 local who=check(A.cid(target),'Target unavailable')
 check(type(n)=='number' and n%1==0 and n>=0 and n<=5,'Invalid wanted level')
 clearWanted(who,'Staff adjustment')
 if n>0 then local here=check(point(target),'Target position unavailable');record(A.uid(),who,'weapon_display',region(here),0,'Staff wanted adjustment',here,'registry',A.name(target),false,C.thresholds[n])end
end
