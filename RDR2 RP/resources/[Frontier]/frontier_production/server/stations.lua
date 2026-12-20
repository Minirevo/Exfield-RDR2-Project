local C,R=StationConfig,StationRules
local P,B,I,K,ECO=exports.frontier_property,exports.frontier_business,exports.frontier_inventory,exports.frontier_skills,exports.frontier_economy
local core=exports.frontier_core
local E='frontier_production:station:'
local Q,S,U=MySQL.query.await,MySQL.single.await,MySQL.update.await
local ready,busy=false,false
local views,work,intents,last={},{},{},{}
local active="('queued','reserve','wage','manual','running','output','xp','return')"
local function cid(src)return core:GetPlayerCharacterId(src)end
local function now()return os.time()end
local function tell(src,msg)TriggerClientEvent(E..'notice',src,tostring(msg))end
local function check(ok,msg)if not ok then error(msg or 'Denied',0)end end
local function id(v)return type(v)=='string' and #v==32 and v:match('^[a-f0-9]+$')end
local function uuid()
 local raw=MySQL.scalar.await('SELECT UUID()');check(type(raw)=='string','Database UUID unavailable')
 local k=raw:gsub('-',''):lower();check(id(k),'Invalid database UUID');return k
end
local function run(src,fn)
 if not ready then if src then tell(src,'Production stations not ready. Apply migration 002_stations.sql.') end;return end
 if busy then if src then tell(src,'Production busy; try again.') end;return end
 busy=true;local ok,err=pcall(fn);busy=false
 if not ok then
  print('[frontier_production/stations] '..tostring(err))
  if src then tell(src,err) end
 end
end
local function row(station)return S('SELECT * FROM frontier_production_stations WHERE id=?',{station})end
local function job(k)return S('SELECT * FROM frontier_production_station_jobs WHERE id=?',{k})end
local function count(station)return tonumber(MySQL.scalar.await('SELECT COUNT(*) FROM frontier_production_station_jobs WHERE station_id=? AND state IN '..active,{station})) or 0 end
local function characterBusy(who)return MySQL.scalar.await("SELECT id FROM frontier_production_station_jobs WHERE actor=? AND mode='manual' AND state IN "..active.." LIMIT 1",{who})~=nil end
local function validStock(st,stock)
 return type(stock)=='string' and stock~='' and B:ProductionStockValid(st.plot_id,st.owner_type,st.owner_id,stock)
end
local function ownerAccess(st,who,manage)
 return B:ProductionAccess(who,st.plot_id,st.owner_type,st.owner_id,manage)==true
end
local function assignOwner(who,st,company)
 check(type(company)=='string','Invalid owner')
 local typ,owner='character',who
 if company~='' then
  check(id(company) and B:ProductionAccess(who,st.plot_id,'company',company,true) and B:ProductionAccess(who,st.plot_id,'company',company,false),'Company manufacturing grant/license required')
  typ,owner='company',company
 end
 if st.owner_type==typ and st.owner_id==owner then return end
 check(count(st.id)==0,'Finish or cancel outstanding station jobs')
 local tx={{query="UPDATE frontier_production_stations SET owner_type=?,owner_id=?,grantor=?,input_stock='',output_stock='',employee=0 WHERE id=?",values={typ,owner,who,st.id}}}
 local function clear(companyId)
  tx[#tx+1]={query="UPDATE fb_production_orders SET state='closed' WHERE company_id=? AND station_id=? AND state='open'",values={companyId,st.id}}
  tx[#tx+1]={query="UPDATE fb_workplace_policies p JOIN fb_ranks r ON r.id=p.rank_id SET p.policy=JSON_REMOVE(p.policy,?) WHERE r.company_id=?",values={'$.facilities."'..st.id..'"',companyId}}
  tx[#tx+1]={query='DELETE FROM fb_workplace_names WHERE company_id=? AND facility_id=?',values={companyId,st.id}}
 end
 if st.owner_type=='company' then clear(st.owner_id) end;if typ=='company' then clear(owner) end
 check(MySQL.transaction.await(tx),'Station owner transfer failed')
end
exports('AssignPropertyStation',function(src,sid,fid,company)
 if GetInvokingResource()~='frontier_property' or not ready or busy then return false,'Production busy or unavailable' end
 busy=true
 local ok,msg=pcall(function()
  local who=cid(src);check(who and P:OwnerAtCamp(src,sid) and id(fid),'Plot owner at camp required')
  check(P:ProductionStation(false,sid,fid),'Registered station geometry unavailable')
  local st=row(fid)
  if st then
   check(st.plot_id==sid and (st.owner_type=='character' and st.owner_id==who or st.owner_type=='company' and B:CanManagePropertyCompany(who,st.owner_id)),'Station ownership permission required')
   assignOwner(who,st,company)
  else
   local typ,owner='character',who
   check(type(company)=='string','Invalid owner')
   if company~='' then check(id(company) and B:ProductionAccess(who,sid,'company',company,true) and B:ProductionAccess(who,sid,'company',company,false),'Company manufacturing grant/license required');typ,owner='company',company end
   U('INSERT INTO frontier_production_stations(id,plot_id,owner_type,owner_id,grantor) VALUES(?,?,?,?,?)',{fid,sid,typ,owner,who})
  end
 end);busy=false
 return ok,ok and 'Assigned' or tostring(msg)
end)
local function canUse(src,st)
 local p=P:ProductionStation(src,st.plot_id,st.id,st.grantor)
 if not p then return nil end
 local who=cid(src);if not who then return nil end
 local own=ownerAccess(st,who,false)
 if st.owner_type=='company' and own then
  local ok,scope=B:ProductionWorkplaceAccess(who,st.plot_id,st.owner_id,st.id)
  if not ok then return nil end
  if scope then p.workplace=scope;if scope.name then p.name=scope.name end;return p,true,false end
 end
 if not own and not (st.owner_type=='character' and p.canWork) then return nil end
 return p,own,p.isOwner and (st.owner_type=='character' or ownerAccess(st,who,true))
end
local function validStation(st)
 return st and P:ProductionStation(false,st.plot_id,st.id,st.grantor) and (st.owner_type=='character' or ownerAccess(st,st.grantor,false))
end
local function getBank(st,src)
 if st.owner_type=='company' then return B:GetCompanyAccount(st.owner_id,cid(src),'finance') end
 local ok,a=ECO:GetCharacterAccounts(src);if ok and a.characterId==st.owner_id then return a.bank.id end
end
local function getCounts(src,stock)
 local ok,box
 if stock then ok,box=I:GetStorageContents(stock) else ok,box=I:GetInventory(src) end
 local out={};if ok then for _,v in pairs(box.slots or {}) do out[v.item]=(out[v.item] or 0)+v.quantity end end
 return out,ok
end
local function recipes(kind)
 local out={}
 for _,v in pairs(C.recipes) do if v.station==kind then local copy={};for k,x in pairs(v)do copy[k]=x end;copy.qteMode=R.qteMode(v);out[#out+1]=copy end end
 table.sort(out,function(a,b)return a.name<b.name end);return out
end
local function snapshot(src,st,p,owns,manage)
 local who=cid(src)
 local bag=getCounts(src)
 local stocks=owns and B:ProductionStocks(who,st.plot_id,st.owner_type,st.owner_id) or {}
 local input=owns and validStock(st,st.input_stock) and getCounts(src,st.input_stock) or {}
 local jobs=Q('SELECT id,actor,mode,state,payload,due_at,issue FROM frontier_production_station_jobs WHERE station_id=? ORDER BY created_at DESC,id DESC LIMIT 25',{st.id})
 local list={}
 for _,j in ipairs(jobs) do
  local d=json.decode(j.payload)
  if (owns and not p.workplace) or j.actor==who then list[#list+1]={id=j.id,mode=j.mode,state=j.state,name=d.name,batches=d.batches,duration=d.duration,remaining=math.max(0,tonumber(j.due_at)-now()),issue=j.issue,cancel=(manage or owns or j.actor==who) and (j.state=='queued' or j.state=='manual' or j.state=='running')} end
 end
 local companies=p.isOwner and B:ProductionCompanies(who,st.plot_id) or {}
 local ok,skill=K:GetSkill(src,p.skill)
 local readyInput=owns and validStock(st,st.input_stock) or false
 local readyOutput=owns and validStock(st,st.output_stock) or false
 local maintenance=false;local serviced={}
 if not p.workplace and ({gunsmith=true,forge=true,anvil=true,carpentry=true})[p.kind] then local ok,rows=I:MaintenanceList(src,p.kind);maintenance=ok==true;if ok then serviced=rows end end
 local availableRecipes=recipes(p.kind)
 if p.workplace then
  local o=p.workplace.order;local filtered={}
  for _,r in ipairs(availableRecipes)do if (o and o.recipe==r.id and o.remaining>=r.quantity) or (not o and not p.workplace.needsOrder) then filtered[#filtered+1]=r end end
  availableRecipes=filtered
 end
 return {workplace=p.workplace,station={id=st.id,name=p.name,plot=p.plotName,kind=p.kind,ownerType=st.owner_type,ownerId=st.owner_id,employee=tonumber(st.employee)==1,input=st.input_stock,output=st.output_stock},
  maintenance=maintenance,serviceItems=serviced,recipes=availableRecipes,bag=bag,inputCounts=input,stocks=stocks,companies=companies,manage=manage==true,owns=owns==true,canNpc=not p.workplace and owns and readyInput and readyOutput and tonumber(st.employee)==1 and getBank(st,src)~=nil,
  inputReady=readyInput,outputReady=readyOutput,skill=ok and skill.level or 1,jobs=list,maxBatches=p.workplace and p.workplace.order and math.min(C.maxBatches,math.floor(p.workplace.order.remaining/tonumber(p.workplace.order.units_per_batch))) or C.maxBatches,wage=ProductionConfig.WageMinor,wageInterval=ProductionConfig.WageIntervalSeconds}
end
local function reply(src,view,seq,ok,msg,state)
 TriggerClientEvent(E..'response',src,view.ticket,seq,{ok=ok,message=msg,snapshot=state})
end
local function state(j,to,issue,due)
 U('UPDATE frontier_production_station_jobs SET state=?,issue=?,due_at=?,retry_at=0 WHERE id=? AND state=?',{to,issue or '',due or 0,j.id,j.state})
end
local function defer(j,issue)
 U('UPDATE frontier_production_station_jobs SET issue=?,retry_at=? WHERE id=? AND state=?',{tostring(issue):sub(1,100),now()+5,j.id,j.state})
end
local function transfer(j,action,route,items)
 return I:ApplyStationProduction(action,j.id,'station:'..j.id..':'..action,{route=route,items=items})
end
local function clearWork(src,msg)
 local w=work[src];work[src]=nil
 if w then TriggerClientEvent(E..'end',src,msg or '') end
end
local function stockRoute(st,d,which,src)
 local choice=d[which]
 if choice=='bag' then return 'p_'..cid(src) end
 local stock=which=='input' and st.input_stock or st.output_stock
 if choice=='storage' and validStock(st,stock) then return 's_'..stock end
end
local function routeValid(st,route)
 return route:sub(1,2)=='p_' or validStock(st,route:sub(3))
end
local function companyStockRight(st,who,perm)
 return st.owner_type~='company' or B:HasCompanyPermission(st.owner_id,who,perm)==true
end
local function labour(src,skill,batches,key)
 if GetResourceState('frontier_needs')~='started' then return false,'Needs unavailable' end
 if key then return exports.frontier_needs:SpendLabour(src,skill,key,batches) end
 return exports.frontier_needs:CanWork(src,skill,batches)
end
local function start(src,st,p,owns,d,key)
 if GetResourceState('frontier_jobs')=='started' and exports.frontier_jobs:IndustrialDuty(src) then error('End industrial duty before private station production',0) end
 local who=cid(src);local r=C.recipes[d.recipe];local n=tonumber(d.batches)
 check(r and r.station==p.kind and n and n%1==0 and n>=1 and n<=C.maxBatches,'Invalid recipe or batch count')
 check(d.mode=='manual' or d.mode=='npc','Invalid production mode')
 local npc=d.mode=='npc'
 local scope
 if p.workplace then
  check(not npc and d.input=='storage' and d.output=='storage','Company work uses linked company stock only')
  local ok,verified,why=B:ProductionWorkplaceAccess(who,st.plot_id,st.owner_id,st.id,r.id,n);check(ok and verified,why or 'Workplace permission changed');scope=verified
 end
 if r.manualOnly then check(not npc and n==1,'Specialist work requires one manual item') end
 local design
 if r.quality=='weapon' then local why;design,why=GunCraft.design(r,d.design);check(design,why) end
 if npc then
  check(owns and tonumber(st.employee)==1 and validStock(st,st.input_stock) and validStock(st,st.output_stock),'Hire a worker and link both stock chests')
  check(count(st.id)<C.maxQueue,'Station queue full')
  check(not MySQL.scalar.await("SELECT id FROM frontier_production_station_jobs WHERE station_id=? AND mode='manual' AND state IN "..active.." LIMIT 1",{st.id}),'Manual work in progress')
 else
  check(count(st.id)==0 and not characterBusy(who),'Finish the current work first')
  check(owns or (d.input=='bag' and d.output=='bag'),'Members must use their own inventory')
  local fit,why=labour(src,r.skill,n);check(fit,why)
 end
 local input=npc and 's_'..st.input_stock or stockRoute(st,d,'input',src)
 local output=npc and 's_'..st.output_stock or stockRoute(st,d,'output',src)
 check(input and output,'Select valid input and output')
 if not scope and input:sub(1,2)=='s_' then check(companyStockRight(st,who,'stock'),'Stock permission required') end
 if not scope and output:sub(1,2)=='s_' then check(companyStockRight(st,who,'deposit'),'Deposit permission required') end
 if input:sub(1,2)=='s_' and output:sub(1,2)=='p_' then check(companyStockRight(st,who,'retrieve'),'Retrieve permission required') end
 local bank=npc and getBank(st,src) or 0;check(bank,'Wage account unavailable or finance permission missing')
 local ok,skill
 if npc then ok,skill=K:GetCharacterSkill(st.grantor,r.skill) else ok,skill=K:GetSkill(src,r.skill) end
 check(ok,'Skill data unavailable')
 if design then local copy={};for k,v in pairs(r) do copy[k]=v end;copy.inputs=design.inputs;copy.design=design;r=copy end
 local roundMs,sweepMs,width=R.timing(r,skill.level)
 local m=R.materials(r,n);local counts,known=getCounts(src,input:sub(1,2)=='s_' and input:sub(3) or nil)
 check(known,'Input stock unavailable')
 for _,v in ipairs(m) do check((counts[v.id] or 0)>=v.count,'Missing '..v.id..': '..(v.count-(counts[v.id] or 0))) end
 local duration=(npc and r.npc or r.rounds*roundMs/1000)*n
 local payload={recipe=r.id,recipeSnapshot={output=r.output,quantity=r.quantity,quality=r.quality,material=r.material,design=design,hospitality=r.hospitality},rounds=r.rounds,roundMs=roundMs,sweepMs=sweepMs,width=width,stages=r.stages,name=r.name,batches=n,inputs=m,input=input,output=output,skill=r.skill,level=skill.level,equipment=p.equipment,
  maker=p.plotName or 'Workshop',duration=duration,wage=npc and math.ceil(duration*ProductionConfig.WageMinor/ProductionConfig.WageIntervalSeconds) or 0,bank=bank}
 if npc then payload.outputs=R.outputs(r,n,skill.level,'npc',0,p.equipment,payload.maker) end
 if scope and scope.order then
  local o=scope.order;check(tonumber(o.units_per_batch)==r.quantity and o.output_item==r.output,'Recipe changed; ask owner to recreate production order')
  -- The row-level condition guards against an owner closing an order between the view and insert.
  check(U([[INSERT INTO frontier_production_station_jobs(id,station_id,actor,mode,state,payload,created_at,company_order_id,company_order_units)
   SELECT ?,?,?,?,'queued',?,?,o.id,? FROM fb_production_orders o WHERE o.id=? AND o.company_id=? AND o.station_id=? AND o.state='open'
   AND o.target_units>=?+(SELECT COALESCE(SUM(j.company_order_units),0) FROM frontier_production_station_jobs j WHERE j.company_order_id=o.id AND j.state IN ('queued','reserve','manual','running','output','wage','return','xp','complete'))]],
   {key,st.id,who,d.mode,json.encode(payload),now(),r.quantity*n,o.id,st.owner_id,st.id,r.quantity*n})==1,'Production order changed')
 else
  U("INSERT INTO frontier_production_station_jobs(id,station_id,actor,mode,state,payload,created_at) VALUES(?,?,?,?,'queued',?,?)",{key,st.id,who,d.mode,json.encode(payload),now()})
 end
 if not npc then intents[key]=src end
 return 'Order submitted'
end
-- NPC cook uses the same durable job, materials, wage and output pipeline.
exports('QueueHospitalityNPC',function(sid,station,company,order,item,quantity,pickup)
 if GetInvokingResource()~='frontier_business' or not ready or busy or type(order)~='string' or not id(station) or not id(company) then return false end
 busy=true
 local success,reason=pcall(function()
  local st=row(station);local p=validStation(st) and P:ProductionStation(false,st.plot_id,st.id,st.grantor)
  check(p and st.plot_id==sid and st.owner_type=='company' and st.owner_id==company and (tonumber(st.employee)==1 or st.employee==true) and st.output_stock==pickup,'Hire cook and link kitchen output')
  check(count(st.id)==0 and validStock(st,st.input_stock) and validStock(st,st.output_stock),'Kitchen busy or storage missing')
  local r
  for _,v in pairs(C.recipes)do if v.station==p.kind and v.output==item and not v.manualOnly and not v.quality and (v.hospitality or ({stove=true,oven=true,prep=true,grill=true,coffee=true,bar=true,brewery=true})[v.station])then r=v;break end end
  check(r and type(quantity)=='number' and quantity>=1 and quantity<=5,'Recipe unavailable')
  local n=math.ceil(quantity/r.quantity);check(n<=C.maxBatches,'Invalid batches')
  local key=MySQL.scalar.await('SELECT MD5(?)',{'hospitality:'..order})
  check(id(key),'Invalid order ID');check(not job(key),'Already queued')
  local counts,known=getCounts(nil,st.input_stock);check(known,'Pantry unavailable')
  local materials=R.materials(r,n);for _,v in ipairs(materials)do check((counts[v.id]or 0)>=v.count,'Missing ingredient')end
  local bank=B:GetCompanyAccount(st.owner_id,st.grantor,'finance');check(bank,'Wage account unavailable')
  local ok,skill=K:GetCharacterSkill(st.grantor,r.skill);check(ok,'Skill unavailable')
  local duration=r.npc*n;local roundMs,sweepMs,width=R.timing(r,skill.level)
  local payload={recipe=r.id,recipeSnapshot={output=r.output,quantity=r.quantity,hospitality=r.hospitality},rounds=r.rounds,roundMs=roundMs,sweepMs=sweepMs,width=width,name=r.name,batches=n,inputs=materials,input='s_'..st.input_stock,output='s_'..st.output_stock,skill=r.skill,level=skill.level,equipment=p.equipment,maker=p.plotName or 'Kitchen',duration=duration,wage=math.ceil(duration*ProductionConfig.WageMinor/ProductionConfig.WageIntervalSeconds),bank=bank}
  payload.outputs=R.outputs(r,n,skill.level,'npc',0,p.equipment,payload.maker)
  check(U("INSERT IGNORE INTO frontier_production_station_jobs(id,station_id,actor,mode,state,payload,created_at) VALUES(?,?,?,'npc','queued',?,?)",{key,st.id,st.grantor,json.encode(payload),now()})==1,'Already queued')
 end)
 busy=false;return success,reason
end)
-- Use the existing timing, client QTE and server strike validation.
local function industrialStart(src,previous)
 check(GetResourceState('frontier_jobs')=='started','Employment unavailable')
 local ok,a=exports.frontier_jobs:IndustrialAssignment(src);check(ok,a)
 check((not work[src] or (previous and work[src]==previous and not previous.cancelled)) and not characterBusy(a.worker),'Finish current production first')
 if previous then check(a.shift==previous.industrial.shift and a.worker==previous.actor,'Duty changed') end
 local r=C.recipes[a.recipe]
 check(r and not r.quality and not r.manualOnly and r.output==a.output and r.quantity==a.quantity and r.skill==a.profession,'Employer recipe unavailable')
 local fit,why=labour(src,r.skill,1);check(fit,why)
 local function readStock()
  local counts=Q('SELECT item_id,quantity,reserved FROM frontier_stock_quantities WHERE container_id=?',{'mkt_'..a.merchant})
  check(counts,'Employer stock unavailable')
  local stock={};for _,v in ipairs(counts)do stock[v.item_id]={total=tonumber(v.quantity) or 0,reserved=tonumber(v.reserved) or 0} end
  return stock
 end
 local function shortages(stock)
  local missing={}
  for item,n in pairs(r.inputs)do
   local row=stock[item] or {total=0,reserved=0}
   if row.total-row.reserved<n then
    missing[#missing+1]=('%s: %d free / %d needed (%d in stock, %d reserved)'):format(item:gsub('^gather_',''):gsub('^prod_',''):gsub('_',' '),math.max(0,row.total-row.reserved),n,row.total,row.reserved)
   end
  end
  table.sort(missing);return missing
 end
 local stock=readStock();local missing=shortages(stock)
 if #missing>0 and GetResourceState('frontier_market')=='started' then
  local called,ok,why=pcall(function()return exports.frontier_market:IndustryEmergencyInputs(a.merchant,a.shift)end)
  if not called or not ok then print('[frontier_production/industry] Supply fallback: '..tostring(called and why or ok)) end
  stock=readStock();missing=shortages(stock)
 end
 check(#missing==0,'Employer missing materials — '..table.concat(missing,'; '))
 check(((stock[r.output] or {}).total or 0)+r.quantity<=1000,'Employer stock is full')
 local got,skill=K:GetSkill(src,r.skill);check(got,'Skill unavailable')
 local roundMs,sweepMs,width=R.timing(r,skill.level)
 local targets={};for i=1,r.rounds do targets[i]=math.random(25,75)/100 end
 local challenges=R.qteChallenges(r,targets,width,nil,true)
 local key=uuid();local w={challenges=challenges,inputs={},id=key,actor=a.worker,industrial=a,ms=roundMs*#targets,rounds=r.rounds,roundMs=roundMs,sweepMs=sweepMs,width=width,targets=targets,scores={},previous=previous and previous.id or nil,completed=previous and previous.completed or 0,earnedBonus=previous and previous.earnedBonus or 0,lastBonus=previous and previous.lastBonus or 0}
 check(cid(src)==a.worker and (not previous or (work[src]==previous and not previous.cancelled)),'Work stopped or character changed')
 w.started=GetGameTimer()+500;work[src]=w;views[src]=nil
 TriggerClientEvent(E..'work',src,{id=key,label=r.name..' · Company work',industrial=true,previous=w.previous,completed=w.completed,earnedBonus=w.earnedBonus,lastBonus=w.lastBonus,leadMs=500,ms=w.ms,targets=targets,challenges=challenges,rounds=r.rounds,batches=1,roundMs=roundMs,sweepMs=sweepMs,width=width,kind=r.station})
end
RegisterCommand('industry',function(src)
 if src>0 then run(src,function()industrialStart(src)end) end
end,false)
exports('EmploymentProductionBusy',function(who)
 if GetInvokingResource()~='frontier_jobs' then return false end
 for _,w in pairs(work)do if w.actor==who and w.industrial then return true end end
 return false
end)
local function finishIndustrial(src,w)
 local elapsed=GetGameTimer()-w.started
 if elapsed<w.ms then return end
 if w.cancelled or elapsed>w.ms+12000 then clearWork(src,'Company work stopped');return end
 local existing=S('SELECT worker FROM frontier_employment_industry_xp WHERE id=?',{w.id})
 if existing and existing.worker==w.actor then clearWork(src,'Company production already recorded');return end
 local ok,a=exports.frontier_jobs:IndustrialAssignment(src)
 if not ok or a.shift~=w.industrial.shift or a.recipe~=w.industrial.recipe or a.worker~=w.actor then clearWork(src,ok and 'Duty changed' or a);return end
 local r=C.recipes[a.recipe]
 local score=R.batchScore(w.scores,1,w.rounds)
 if not w.attempted then clearWork(src,'Production stopped: no QTE input. Start again when ready.');return end
 if w.cancelled or work[src]~=w then clearWork(src,'Company work stopped');return end
 local bonus=a.bonus>0 and math.max(1,math.floor(a.bonus*(.8+.2*score))) or 0
 local paid,why=labour(src,r.skill,1,w.id);if not paid then clearWork(src,tostring(why));return end
 if cid(src)~=w.actor or work[src]~=w or w.cancelled then clearWork(src,'Company work stopped');return end
 local rows=Q('CALL frontier_employment_industry_finish(?,?,?,?,?,?,?,?,?)',{w.id,a.shift,a.worker,a.merchant,r.skill,json.encode(r.inputs),r.output,r.quantity,bonus})
 local code=rows and rows[1] and rows[1][1] and rows[1][1].code
 if code=='ok' then
  w.completed=w.completed+1;w.lastBonus=bonus;w.earnedBonus=w.earnedBonus+bonus
 if GetResourceState('frontier_character')=='started' then pcall(function()exports.frontier_character:QuestProgress(w.actor,'station_visit')end)end;if GetResourceState('frontier_character')=='started' then pcall(function()exports.frontier_character:QuestProgress(w.actor,'craft_manual')end)end;if GetResourceState('frontier_character')=='started' then pcall(function()exports.frontier_character:QuestProgress(w.actor,'craft_output')end)end
  if w.cancelled then clearWork(src,'Production stopped · '..w.completed..' batches completed · +'..w.earnedBonus..' cents bonuses');return end
  -- Same player, fresh server-generated targets/ID, new stock and needs checks.
  -- Keep the old session locked until the next session is installed.
  local nextOk,nextWhy=pcall(industrialStart,src,w)
  if not nextOk then clearWork(src,'Production stopped · '..w.completed..' batches completed · +'..w.earnedBonus..' cents bonuses. '..tostring(nextWhy)) end
 elseif code then clearWork(src,'Production not completed: '..tostring(code)..'. No ingredients consumed by a rejected transaction.')
 else tell(src,'Settlement response unavailable; retrying the same batch.') end
end
local function action(src,st,p,owns,manage,name,d,key)
 local who=cid(src)
 if name=='refresh' then return 'Updated' end
 if p.workplace then check(name=='start' or name=='cancel','Company employees cannot change station configuration') end
 if name=='service' then
  check(({gunsmith=true,forge=true,anvil=true,carpentry=true})[p.kind] and count(st.id)==0 and not characterBusy(who),'Use an idle suitable workshop')
  local ok,why=I:MaintenanceService(src,p.kind,d.instance,'maint:'..key);check(ok,why);return 'Item serviced; identity and craftsmanship preserved'
 elseif name=='setup' then
  check(p.isOwner and manage and count(st.id)==0,'Plot owner and idle station required')
  check(st.owner_type=='character' and st.owner_id==who or st.owner_type=='company' and B:CanManagePropertyCompany(who,st.owner_id),'Station ownership permission required')
  assignOwner(who,st,d.company or '')
  return 'Ownership updated; link stock again'
 elseif name=='link' then
  check(manage and owns and count(st.id)==0,'Only management may link an idle station')
  local input,output=d.input or '',d.output or ''
  check(type(input)=='string' and type(output)=='string' and (input=='' or validStock(st,input)) and (output=='' or validStock(st,output)),'Select same-owner registered stock on this plot')
  U('UPDATE frontier_production_stations SET input_stock=?,output_stock=? WHERE id=?',{input,output,st.id})
  return 'Storage linked'
 elseif name=='hire' or name=='dismiss' then
  check(manage and owns and count(st.id)==0,'Management and idle station required')
  if name=='hire' then check(validStock(st,st.input_stock) and validStock(st,st.output_stock) and getBank(st,src),'Link storage and authorize wage account first') end
  U('UPDATE frontier_production_stations SET employee=? WHERE id=?',{name=='hire' and 1 or 0,st.id});return 'Staff updated'
 elseif name=='release' then
  check(manage and count(st.id)==0,'Resolve all outstanding jobs before release')
  U('DELETE FROM frontier_production_stations WHERE id=?',{st.id});views[src]=nil;TriggerClientEvent(E..'close',src);return 'Station released'
 elseif name=='start' then return start(src,st,p,owns,d,key)
 elseif name=='cancel' then
  check(id(d.job),'Invalid job');local j=job(d.job)
  check(j and j.station_id==st.id and (manage or (owns and not p.workplace) or j.actor==who),'Denied')
  if j.state=='queued' then intents[j.id]=nil;state(j,'cancelled')
  elseif j.state=='running' or j.state=='manual' then
   for player,w in pairs(work) do if w.id==j.id then clearWork(player,'Work cancelled') end end
   state(j,'return')
  else check(false,'Job cannot be cancelled during an atomic transfer or completed output') end
  return 'Cancellation requested'
 end
 check(false,'Unknown action')
end
RegisterNetEvent(E..'open',function(sid,fid)
 local src=source;if not id(sid) or not id(fid) then return end
 run(src,function()
  local who=cid(src);local p=P:ProductionStation(src,sid,fid)
  check(who and p,'Approach a placed station')
  local st=row(fid)
  if not st then
   check(p.isOwner,'Plot owner must initialize this station first')
   U("INSERT INTO frontier_production_stations(id,plot_id,owner_type,owner_id,grantor) VALUES(?,?,'character',?,?)",{fid,sid,who,who})
   st=row(fid)
  end
  check(st and st.plot_id==sid,'Station unavailable')
  local physical,owns,manage=canUse(src,st);check(physical,'No permission to operate this station')
  local view={station=fid,ticket=uuid(),actor=who,seq=0};views[src]=view
  TriggerClientEvent(E..'view',src,view.ticket,snapshot(src,st,physical,owns,manage))
 if GetResourceState('frontier_character')=='started' then pcall(function()exports.frontier_character:QuestProgress(who,'station_visit')end)end
 end)
end)
RegisterNetEvent(E..'request',function(ticket,seq,name,d)
 local src=source;local v=views[src]
 if not v or v.ticket~=ticket or v.actor~=cid(src) or type(seq)~='number' or seq%1~=0 or seq<1 or seq>2147483647 or type(name)~='string' or type(d)~='table' then return end
 if busy then return reply(src,v,seq,false,'Production busy; try again') end
 if seq==v.seq and v.response then return reply(src,v,seq,v.response.ok,v.response.msg,v.response.snapshot) end
 if seq<=v.seq then return end
 local tick=GetGameTimer();if last[src] and tick-last[src]<250 then return reply(src,v,seq,false,'Please wait briefly') end;last[src]=tick
 run(src,function()
  local st=row(v.station)
  local p,owns,manage;if st then p,owns,manage=canUse(src,st) end
  if not p then return reply(src,v,seq,false,'Move closer or check station permission') end
  local key=v.ticket:sub(1,24)..('%08x'):format(seq)
  local ok,msg=pcall(action,src,st,p,owns,manage,name,d,key)
  local fresh
  if views[src]==v then
   local loaded=row(st.id);local np,no,nm;if loaded then np,no,nm=canUse(src,loaded) end
   if np then local worked,x=pcall(snapshot,src,loaded,np,no,nm);if worked then fresh=x end end
   v.seq=seq;v.response={ok=ok,msg=tostring(msg),snapshot=fresh};reply(src,v,seq,ok,tostring(msg),fresh)
  end
 end)
end)
RegisterNetEvent(E..'close',function(ticket)local src=source;if views[src] and views[src].ticket==ticket then views[src]=nil end end)
RegisterNetEvent(E..'strike',function(k,round,pressedAt,edge,key)
 local src=source;local w=work[src]
 if not w or w.id~=k or w.actor~=cid(src) or type(round)~='number' or round%1~=0 or round<1 or round>#w.targets then return end
 local received=GetGameTimer()-w.started
 local elapsed=R.strikeElapsed(received,pressedAt,GetPlayerPing(src))
 if not elapsed then return end
 local q=w.challenges[round];local state=w.inputs[round] or {};w.inputs[round]=state
 local accepted,score,done,steps=R.qteInput(q,state,elapsed-(round-1)*w.roundMs,w.sweepMs,edge or 'down',key or 'SPACE')
 if not accepted then return end
 if w.industrial and (q.mode~='hold' or edge=='up') then w.attempted=true end
 w.scores[round]=score
 TriggerClientEvent(E..'strikeResult',src,k,round,score,done,steps)
end)
RegisterNetEvent(E..'finish',function(k)
 local src=source;local w=work[src];if not w or w.id~=k then return end
 run(src,function()
  if work[src]~=w then return end
  if w.industrial then return finishIndustrial(src,w) end
  local j=job(k);local st=j and row(j.station_id)
  if not j or j.state~='manual' or j.actor~=cid(src) then clearWork(src,'Work unavailable');return end
  local d=json.decode(j.payload);local p=st and canUse(src,st)
  local elapsed=GetGameTimer()-w.started
  if elapsed<w.ms then return end -- early finish request cannot consume or cancel an active batch
  if not p or elapsed>w.ms+12000 then state(j,'return','Work interrupted');clearWork(src,'Work interrupted; ingredients will be returned');return end
  local r=d.recipeSnapshot or C.recipes[d.recipe];check(r,'Recipe unavailable')
  local paid,why=labour(src,d.skill,d.batches,j.id)
  if not paid then state(j,'return',why);clearWork(src,why..'; ingredients will be returned');return end
  if not canUse(src,st) then state(j,'return','Authorization changed');clearWork(src,'Workplace access changed; ingredients will be returned');return end
  local scores={};for batch=1,d.batches do scores[batch]=R.batchScore(w.scores,batch,w.rounds) end
  if r.quality=='weapon' then d.outputs=GunCraft.output(r,d.level,scores[1],d.equipment,d.maker,j.actor,w.scores)
  else d.outputs=R.outputs(r,d.batches,d.level,'manual',scores,d.equipment,d.maker) end
  U("UPDATE frontier_production_station_jobs SET payload=?,state='output',due_at=0,retry_at=0 WHERE id=? AND state='manual'",{json.encode(d),k})
  clearWork(src,'Work finished; delivering product')
 end)
end)
RegisterNetEvent(E..'cancel',function(k)
 local src=source;local w=work[src];if not w or (w.id~=k and (not w.industrial or w.previous~=k)) then return end
 if w.industrial then
  w.cancelled=true
  if not busy then clearWork(src,'Production stopped · '..w.completed..' batches completed · +'..w.earnedBonus..' cents bonuses') end
  return
 end
 run(src,function()local j=job(k);if j and j.state=='manual' then state(j,'return','Manual work cancelled') end;clearWork(src,'Ingredients will be returned')end)
end)
local function step(j)
 local st=row(j.station_id);local d=json.decode(j.payload)
 if j.state=='queued' then
  local earlier=MySQL.scalar.await("SELECT id FROM frontier_production_station_jobs WHERE station_id=? AND id<>? AND state IN ('reserve','wage','manual','running','output','xp','return') LIMIT 1",{j.station_id,j.id})
  if earlier then return defer(j,'Waiting for station') end
  local first=MySQL.scalar.await("SELECT id FROM frontier_production_station_jobs WHERE station_id=? AND state='queued' ORDER BY created_at,id LIMIT 1",{j.station_id})
  if first~=j.id then return defer(j,'Waiting for earlier order') end
  if not validStation(st) or not routeValid(st,d.input) or not routeValid(st,d.output) then return state(j,'rejected','Station or storage no longer authorized') end
  if j.mode=='manual' and (not intents[j.id] or cid(intents[j.id])~=j.actor or not canUse(intents[j.id],st)) then intents[j.id]=nil;return state(j,'cancelled','Manual work not started') end
  state(j,'reserve')
 elseif j.state=='reserve' then
  -- Resolve the persisted reservation intent even after restart, then return if no longer authorized.
  local ok,err=transfer(j,'reserve',d.input,d.inputs)
  if not ok then
   if err=='insufficient_stock' then intents[j.id]=nil;state(j,'rejected',err) else defer(j,err) end;return
  end
  if not validStation(st) or not routeValid(st,d.input) or not routeValid(st,d.output) then return state(j,'return','Authorization changed') end
  if j.mode=='npc' then state(j,'wage')
  else
   local src=intents[j.id];intents[j.id]=nil
   if not src or cid(src)~=j.actor or not canUse(src,st) then return state(j,'return','Player unavailable') end
   local fit,why=labour(src,d.skill,d.batches);if not fit then return state(j,'return',why) end
   local rounds=d.rounds or 1;local roundMs=d.roundMs or C.roundMs;local sweepMs=d.sweepMs or C.sweepMs
   local targets={};for i=1,rounds*d.batches do targets[i]=math.random(25,75)/100 end
   local challenges=R.qteChallenges(C.recipes[d.recipe],targets,d.width or .18,nil,true)
   local w={challenges=challenges,inputs={},id=j.id,actor=j.actor,ms=roundMs*#targets,rounds=rounds,roundMs=roundMs,sweepMs=sweepMs,width=d.width or .18,targets=targets,scores={},station=j.station_id}
   state(j,'manual','',now()+math.ceil(w.ms/1000)+12)
   w.started=GetGameTimer()+500;work[src]=w;views[src]=nil
   TriggerClientEvent(E..'work',src,{id=j.id,label=d.name,leadMs=500,ms=w.ms,targets=targets,challenges=challenges,rounds=rounds,batches=d.batches,roundMs=roundMs,sweepMs=sweepMs,width=w.width,stages=d.stages,kind=(C.recipes[d.recipe] or {}).station})
  end
 elseif j.state=='wage' then
  -- Ledger receipt makes a crash between debit and state transition safe.
  local ok,err=ECO:DebitAccount(tonumber(d.bank),d.wage,{key='station:'..j.id..':wage',reason='Production worker wage',reference=j.id})
  if ok then state(j,'running','',now()+d.duration)
  elseif err=='insufficient_funds' then state(j,'return','Insufficient wage funds') else defer(j,err) end
 elseif j.state=='running' then
  if not validStation(st) then return state(j,'return','Station authorization revoked') end
  if tonumber(j.due_at)<=now() then state(j,'output') end
 elseif j.state=='manual' then
  local player
  for src,w in pairs(work) do if w.id==j.id then player=src;break end end
  if not player or not st or not canUse(player,st) or cid(player)~=j.actor or now()>tonumber(j.due_at) then
   if player then clearWork(player,'Work interrupted') end;state(j,'return','Manual work interrupted')
  end
 elseif j.state=='output' then
  if not validStation(st) or not routeValid(st,d.output) then return defer(j,'Output destination unavailable; restore authorization') end
  local ok,err=transfer(j,'finish',d.output,d.outputs)
  if ok then state(j,j.mode=='manual' and 'xp' or 'complete');if j.mode=='manual' and (d.recipe or ''):match('^saloon_') and GetResourceState('frontier_character')=='started'then pcall(function()exports.frontier_character:QuestProgress(j.actor,'hospitality_cook')end)end;if GetResourceState('frontier_character')=='started' then pcall(function()exports.frontier_character:QuestProgress(j.actor,'craft_output')end)end;if j.mode=='manual' then if GetResourceState('frontier_character')=='started' then pcall(function()exports.frontier_character:QuestProgress(j.actor,'craft_manual')end)end end;for _,player in pairs(core:GetPlayers()) do if player.frontierCharacterId==j.actor then tell(player.source,'Finished: '..d.name..' × '..d.batches) end end else defer(j,err) end
 elseif j.state=='xp' then
  local ok,err=K:GrantXP(j.actor,d.skill,20*d.batches,j.id)
  if ok then state(j,'complete') else defer(j,err) end
 elseif j.state=='return' then
  -- Always return reserved ingredients to the original container, never to a new owner.
  local ok,err=transfer(j,'return',d.input)
  if ok then state(j,'cancelled',j.issue) else defer(j,err) end
 end
end
exports('CompanyStationRecipes',function(kind)
 if GetInvokingResource()~='frontier_business' or not ready then return {} end
 local out={}
 for _,r in ipairs(recipes(kind))do out[#out+1]={id=r.id,name=r.name,output=r.output,quantity=r.quantity,inputs=r.inputs,qteMode=R.qteMode(r),hospitality=r.hospitality or ({stove=true,oven=true,prep=true,grill=true,coffee=true,bar=true,brewery=true})[r.station]} end
 return out
end)
exports('StationBound',function(fid)
 if GetInvokingResource()~='frontier_property' or not ready then return true end
 return row(fid)~=nil
end)
exports('StorageBound',function(stock)
 if GetInvokingResource()~='frontier_business' or not ready then return true end
 return MySQL.scalar.await('SELECT id FROM frontier_production_stations WHERE input_stock=? OR output_stock=? LIMIT 1',{stock,stock})~=nil
end)
AddEventHandler('frontier:playerUnloaded',function(p)views[p.source]=nil;work[p.source]=nil end)
AddEventHandler('playerDropped',function()local src=source;views[src]=nil;work[src]=nil;last[src]=nil end)
MySQL.ready(function()
 while not ready do
  local ok,err=pcall(function()
   Q('SELECT id FROM frontier_production_stations LIMIT 1');Q('SELECT id FROM frontier_production_station_jobs LIMIT 1')
   for key,def in pairs(C.items) do local saved,why=I:RegisterItem(key,def);check(saved,key..': '..tostring(why)) end
  end)
  if ok then ready=true;print('[frontier_production/stations] ready') else print('[frontier_production/stations] '..tostring(err));Wait(5000) end
 end
 while true do
  Wait(C.tickMs)
  if ProductionConfig.Enabled then run(nil,function()
   local jobs=(FrontierState and FrontierState.scan or Q)('SELECT * FROM frontier_production_station_jobs WHERE state IN '..active..' AND retry_at<=UNIX_TIMESTAMP() ORDER BY created_at,id LIMIT 100',nil,30)
   for _,j in ipairs(jobs) do local ok,err=pcall(step,j);if not ok then print('[frontier_production/stations] job '..j.id..': '..tostring(err));defer(j,'Worker error; see server console') end end
  end) end
 end
end)

RegisterCommand('productiondiagnostics',function(src)
 if src~=0 and not core:HasPermission(src,'frontier.production.admin') then return end
 local function report(msg)if src==0 then print(msg) else tell(src,msg) end end
 if not ready then return report('Production stations not ready') end
 for _,j in ipairs(Q("SELECT id,station_id,mode,state,issue FROM frontier_production_station_jobs WHERE state IN "..active.." ORDER BY created_at LIMIT 50")) do
  report(j.id..' station='..j.station_id..' '..j.mode..' '..j.state..' '..j.issue)
 end
 report('Do not delete pending jobs or change recorded routes. Restore authorization or storage capacity to recover.')
end,false)

CreateThread(function()
 local hasJournal=false;local nextCheck,nextXp=0,0
 while true do
  Wait(5000)
  if not busy then for src,w in pairs(work)do if w.industrial and (w.cancelled or cid(src)~=w.actor or GetGameTimer()-w.started>w.ms+12000) then clearWork(src,'Company work stopped · '..w.completed..' batches completed · +'..w.earnedBonus..' cents bonuses') end end end
  if not hasJournal and now()>=nextCheck then
   nextCheck=now()+60
   local ok,n=pcall(MySQL.scalar.await,[[SELECT COUNT(*) FROM information_schema.TABLES WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='frontier_employment_industry_xp']])
   hasJournal=ok and tonumber(n)==1
  end
  if hasJournal and now()>=nextXp then
   nextXp=now()+30
   local ok,err=pcall(function()
    for _,v in ipairs((FrontierState and FrontierState.scan or Q)('SELECT id,worker,skill FROM frontier_employment_industry_xp WHERE applied=0 ORDER BY id LIMIT 20') or {})do
     local granted=K:GrantXP(v.worker,v.skill,20,v.id)
     if granted then U('UPDATE frontier_employment_industry_xp SET applied=1 WHERE id=?',{v.id}) end
    end
   end)
   if not ok then print('[frontier_production/industry] '..tostring(err)) end
  end
 end
end)
