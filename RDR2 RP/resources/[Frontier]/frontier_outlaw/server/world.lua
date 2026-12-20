OutlawWorld={}
local W,C,R=OutlawWorld,OutlawConfig,OutlawRules
local Q,S,U,V=MySQL.query.await,MySQL.single.await,MySQL.update.await,MySQL.scalar.await
function W.uid()return assert(V("SELECT REPLACE(LOWER(UUID()),'-','')"),'Database unavailable')end
function W.sql(query,values)return {query=query,values=values or {}}end
function W.tx(rows)assert(MySQL.transaction.await(rows),'Database transaction failed')end
function W.log(rows,gang,town,npc,kind,detail)
 rows[#rows+1]=W.sql('INSERT INTO fo_history(gang_id,town,npc_id,kind,detail,created) VALUES(?,?,?,?,?,?)',{gang or '',town or '',npc or '',kind,detail,os.time()})
end
function W.points(town,gang)
 return tonumber(V('SELECT points FROM fo_influence WHERE town=? AND gang_id=?',{town,gang})) or 0
end
function W.share(town,gang)
 return R.share(W.points(town,gang),tonumber(V('SELECT COALESCE(SUM(points),0) FROM fo_influence WHERE town=?',{town})) or 0)
end
function W.influence(rows,town,gang,n)
 if gang=='' or not C.towns[town] then return end
 if n>0 then rows[#rows+1]=W.sql('INSERT INTO fo_influence(town,gang_id,points) VALUES(?,?,?) ON DUPLICATE KEY UPDATE points=LEAST(100,points+VALUES(points))',{town,gang,n})
 else rows[#rows+1]=W.sql('UPDATE fo_influence SET points=GREATEST(0,CAST(points AS SIGNED)+?) WHERE town=? AND gang_id=?',{n,town,gang})end
end
function W.relation(a,b)
 a,b=R.feud(a,b);return S('SELECT * FROM fo_relations WHERE gang_a=? AND gang_b=?',{a,b}) or {feud=0,pact_until=0}
end
function W.feud(rows,a,b,n)
 if a==b or a=='' or b=='' then return end
 a,b=R.feud(a,b)
 rows[#rows+1]=W.sql([[INSERT INTO fo_relations(gang_a,gang_b,feud,updated) VALUES(?,?,?,?) ON DUPLICATE KEY UPDATE feud=IF(pact_until>VALUES(updated),feud,LEAST(100,GREATEST(0,CAST(feud AS SIGNED)+?))),updated=VALUES(updated)]],{a,b,math.max(0,n),os.time(),n})
end
function W.npc(rows,gang,rank)
 local x=R.npc(C.firstNames[math.random(#C.firstNames)],C.surnames[math.random(#C.surnames)],C.traits[math.random(#C.traits)],rank)
 local id=W.uid()
 rows[#rows+1]=W.sql('INSERT INTO fo_nemeses(id,gang_id,name,trait,rank_no,combat,leadership,loyalty,ambition,created) VALUES(?,?,?,?,?,?,?,?,?,?)',{id,gang,x.name,x.trait,rank,x.combat,x.leadership,x.loyalty,x.ambition,os.time()})
 return id,x
end
function W.seed()
 Q([[CREATE TABLE IF NOT EXISTS fo_event_robberies (event_id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,site VARCHAR(48) NOT NULL,amount INT UNSIGNED NOT NULL,applied TINYINT NOT NULL DEFAULT 0) ENGINE=InnoDB;]])
 Q([[CREATE TABLE IF NOT EXISTS fo_event_outcomes (event_id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,gang_id VARCHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,town VARCHAR(24) NOT NULL,gain INT UNSIGNED NOT NULL,applied TINYINT NOT NULL DEFAULT 0) ENGINE=InnoDB;]])
 -- Idempotent upgrade; independent shop cash is not a customer or business account.
 Q([[CREATE TABLE IF NOT EXISTS fo_shop_cash (site VARCHAR(48) PRIMARY KEY, reserve INT UNSIGNED NOT NULL, next_robbery BIGINT UNSIGNED NOT NULL DEFAULT 0) ENGINE=InnoDB]])
 for id,t in pairs(C.targets)do if t.robbery then
  U('INSERT IGNORE INTO fo_shop_cash(site,reserve) VALUES(?,?)',{id,t.cash.capacity})
 end end
 -- Remove only legacy NPC-imposed cooldowns, never a recent player raid.
 U([[UPDATE fo_towns t SET t.next_robbery=0 WHERE t.next_robbery>? AND EXISTS (
 SELECT 1 FROM fo_history h WHERE h.town=t.id AND h.kind='raid' AND h.gang_id=t.last_robber AND ABS(CAST(h.created AS SIGNED)-(CAST(t.next_robbery AS SIGNED)-?))<=5
 ) AND NOT EXISTS (SELECT 1 FROM fo_orders o WHERE o.town=t.id AND o.kind='robbery' AND o.created>=CAST(t.next_robbery AS SIGNED)-?-5)]],{os.time(),C.robberyCooldown,C.robberyCooldown})
 for id,t in pairs(C.towns)do
  U('INSERT IGNORE INTO fo_towns(id,reserve) VALUES(?,?)',{id,t.reserve})
  for item,d in pairs(C.goods)do U('INSERT IGNORE INTO fo_market(town,item,stock,demand) VALUES(?,?,?,?)',{id,item,math.floor(d.max*.6),d.max})end
 end
 for id,g in pairs(C.gangs)do
  if not V('SELECT id FROM fo_gangs WHERE id=?',{id})then
   local rows={W.sql("INSERT INTO fo_gangs(id,name,kind,specialty,fame,treasury,created) VALUES(?,?,'npc',?,120,3500,?)",{id,g.name,g.specialty,os.time()})}
   for town,n in pairs(g.towns)do W.influence(rows,town,id,n)end
   for _,rank in ipairs({4,3,3,2,2})do W.npc(rows,id,rank)end
   W.tx(rows)
  end
 end
end
function W.dispatch(town,description,location)
 local p=location or C.towns[town];if not p then return end
 if GetResourceState('frontier_sheriff')=='started' then
  pcall(function()exports.frontier_sheriff:ReportCrime('underworld',description,{x=p.x,y=p.y,z=p.z})end)
 end
end
function W.tick(now)
 local last=tonumber(V('SELECT last_tick FROM fo_clock WHERE id=1')) or 0
 if now-last<C.tickSeconds then return false end
 local rows={W.sql('UPDATE fo_clock SET last_tick=? WHERE id=1',{now})}
 for id,t in pairs(C.targets)do if t.robbery then
  rows[#rows+1]=W.sql('UPDATE fo_shop_cash SET reserve=LEAST(?,reserve+?) WHERE site=?',{t.cash.capacity,math.ceil(t.cash.capacity*.25),id})
 end end
 if Underworld then Underworld.refill(rows)end
 local towns=Q('SELECT * FROM fo_towns')
 local all=Q('SELECT * FROM fo_gangs ORDER BY id')
 local npcs=Q("SELECT * FROM fo_gangs WHERE kind='npc' ORDER BY id")
 local influence=Q('SELECT * FROM fo_influence')
 local scores,totals,leaders={}, {}, {}
 for _,x in ipairs(influence)do
  scores[x.town]=scores[x.town] or {};scores[x.town][x.gang_id]=tonumber(x.points)
  totals[x.town]=(totals[x.town] or 0)+tonumber(x.points)
  local top=leaders[x.town];if not top or tonumber(x.points)>top.points then leaders[x.town]={id=x.gang_id,points=tonumber(x.points)}end
 end
 local byId={};for _,g in ipairs(all)do byId[g.id]=g end
 local market=Q('SELECT * FROM fo_market')
 for _,m in ipairs(market)do local d=C.goods[m.item];if d then
  local s=math.min(d.max,math.max(0,tonumber(m.stock)+math.random(1,math.max(1,math.floor(d.max*.15)))-math.random(0,math.max(1,math.floor(d.max*.1)))))
  local demand=math.min(d.max,math.max(0,tonumber(m.demand)+math.random(1,math.max(1,math.floor(d.max*.15)))-math.random(0,math.max(1,math.floor(d.max*.1)))))
  rows[#rows+1]=W.sql('UPDATE fo_market SET stock=?,demand=? WHERE town=? AND item=?',{s,demand,m.town,m.item})
 end end
 for _,t in ipairs(towns)do
  local d=C.towns[t.id];if d then
   rows[#rows+1]=W.sql('UPDATE fo_towns SET reserve=LEAST(?,reserve+?),heat=GREATEST(0,CAST(heat AS SIGNED)-3) WHERE id=?',{d.reserve,math.floor(d.reserve*.12),t.id})
   if t.protection~='' then
    local gang=byId[t.protection];local points=(scores[t.id] or {})[t.protection] or 0
    if not gang or not R.protection(R.share(points,totals[t.id] or 0),tonumber(gang.fame),tonumber(t.heat))then
     rows[#rows+1]=W.sql("UPDATE fo_towns SET protection='',next_protection=0 WHERE id=?",{t.id})
     W.log(rows,t.protection,t.id,nil,'protection','Town stopped paying protection.')
    elseif tonumber(t.next_protection)<=now then
     local amount=math.floor(d.reserve*.20)
     rows[#rows+1]=W.sql('UPDATE fo_gangs SET treasury=LEAST(?,treasury+?) WHERE id=?',{C.maxTreasury,amount,t.protection})
     rows[#rows+1]=W.sql('UPDATE fo_towns SET next_protection=? WHERE id=?',{now+C.protectionSeconds,t.id})
     W.log(rows,t.protection,t.id,nil,'protection','Town paid protection: '..amount..' cents.')
    end
   elseif leaders[t.id] then
    local top=leaders[t.id];local g=byId[top.id]
    if g and g.kind=='npc' and R.protection(R.share(top.points,totals[t.id] or 0),tonumber(g.fame),tonumber(t.heat))then
     rows[#rows+1]=W.sql('UPDATE fo_towns SET protection=?,next_protection=? WHERE id=?',{g.id,now+C.protectionSeconds,t.id})
     W.log(rows,g.id,t.id,nil,'protection','NPC gang demanded protection.')
    end
   end
  end
 end
 local alerts={};local raided={}
 local recent=Q("SELECT DISTINCT town FROM fo_history WHERE kind='raid' AND created>?",{now-C.npcRaidCooldown})
 for _,h in ipairs(recent)do raided[h.town]=true end
 -- One bounded strategic action per NPC faction, never a continuously spawned population.
 for _,g in ipairs(npcs)do
  local options={};for _,t in ipairs(towns)do if C.towns[t.id] then options[#options+1]=t end end
  local preferred={};for _,t in ipairs(options)do if ((scores[t.id] or {})[g.id] or 0)>0 then preferred[#preferred+1]=t end end
  local t=#preferred>0 and math.random(100)<=70 and preferred[math.random(#preferred)] or options[math.random(#options)];local rival=leaders[t.id]
  local own=(scores[t.id] or {})[g.id] or 0
  local relation=rival and rival.id~=g.id and W.relation(g.id,rival.id) or nil
  local leader=S("SELECT * FROM fo_nemeses WHERE gang_id=? AND state='active' ORDER BY rank_no DESC,leadership DESC LIMIT 1",{g.id})
  local roll=math.random(1,100);local trait=leader and leader.trait or ''
  if trait=='Ambitious' then roll=roll+10 elseif trait=='Cautious' then roll=roll-10 end
  if rival and rival.id~=g.id and relation and tonumber(relation.pact_until)<=now and roll>=45 then
   W.influence(rows,t.id,g.id,math.random(3,8));W.influence(rows,t.id,rival.id,-math.random(1,4));W.feud(rows,g.id,rival.id,math.random(3,8))
   W.log(rows,g.id,t.id,leader and leader.id,'rivalry','Challenged '..(byId[rival.id] and byId[rival.id].name or rival.id)..' for local influence.')
   if leader then rows[#rows+1]=W.sql('UPDATE fo_nemeses SET rival=?,grudge=LEAST(100,grudge+3),encounters=encounters+1 WHERE id=?',{rival.id,leader.id})end
   if roll>=90 then alerts[#alerts+1]={town=t.id,message='Witness reports rival gang activity in '..C.towns[t.id].name..'.'}end
  elseif roll>=65 and not raided[t.id] and tonumber(t.reserve)>=C.npcReserveFloor+100 and tonumber(t.next_robbery)<=now and own>=10 then
   local take=R.npcRaidAmount(tonumber(t.reserve),math.random(100,350),C.npcReserveFloor)
   raided[t.id]=true
   -- NPC raids compete for the same cash but use their own history-based cooldown.
   rows[#rows+1]=W.sql('UPDATE fo_gangs SET treasury=LEAST(?,treasury+?) WHERE id=? AND EXISTS(SELECT id FROM fo_towns WHERE id=? AND reserve>=? AND next_robbery<=?)',{C.maxTreasury,take,g.id,t.id,take+C.npcReserveFloor,now})
   rows[#rows+1]=W.sql('UPDATE fo_towns SET reserve=reserve-?,last_robber=?,heat=LEAST(100,heat+5) WHERE id=? AND reserve>=? AND next_robbery<=?',{take,g.id,t.id,take+C.npcReserveFloor,now})
   W.log(rows,g.id,t.id,leader and leader.id,'raid','NPC gang competed for the local robbery reserve.')
  else
   W.influence(rows,t.id,g.id,math.random(1,4))
   rows[#rows+1]=W.sql('UPDATE fo_gangs SET treasury=LEAST(?,treasury+?),fame=LEAST(10000,fame+1) WHERE id=?',{C.maxTreasury,math.random(50,150),g.id})
  end
  -- Nemesis succession: ambitious disloyal captain may replace an NPC leader.
  if leader and math.random(100)<=5 then
   local captain=S("SELECT * FROM fo_nemeses WHERE gang_id=? AND state='active' AND rank_no=3 AND ambition>75 AND loyalty<50 ORDER BY ambition DESC LIMIT 1",{g.id})
   if captain then
    rows[#rows+1]=W.sql('UPDATE fo_nemeses SET rank_no=3 WHERE id=?',{leader.id})
    rows[#rows+1]=W.sql('UPDATE fo_nemeses SET rank_no=4 WHERE id=?',{captain.id})
    W.log(rows,g.id,t.id,captain.id,'succession',captain.name..' displaced '..leader.name..' as leader.')
   end
  end
 end
 rows[#rows+1]=W.sql("UPDATE fo_contracts SET state='expired' WHERE state IN ('open','accepted') AND expires<=?",{now})
 rows[#rows+1]=W.sql("UPDATE fo_challenges SET state='expired' WHERE state='pending' AND expires<=?",{now})
 rows[#rows+1]=W.sql('DELETE FROM fo_invites WHERE expires<=?',{now})
 -- Generate at most one supply contract per NPC gang per tick, with a hard global cap.
 local open=tonumber(V("SELECT COUNT(*) FROM fo_contracts WHERE state IN ('open','accepted','settling')")) or 0
 for _,g in ipairs(npcs)do
  if open<24 and not V("SELECT id FROM fo_contracts WHERE gang_id=? AND state='open' LIMIT 1",{g.id})then
   local origin=towns[math.random(#towns)].id;local dest=towns[math.random(#towns)].id
   if origin~=dest then
    local goods={};for item,d in pairs(C.goods)do if d.kind~='supply' and (d.kind==g.specialty or d.kind=='smuggling')then goods[#goods+1]=item end end
    if #goods>0 then
     local item=goods[math.random(#goods)];local d=C.goods[item];local n=math.min(5,math.max(1,math.floor(d.max*.2)))
     local reward=math.ceil(d.price*n*1.6)
     rows[#rows+1]=W.sql('INSERT INTO fo_contracts(id,gang_id,origin,destination,item,quantity,reward,expires,created) VALUES(?,?,?,?,?,?,?,?,?)',{W.uid(),g.id,origin,dest,item,n,reward,now+3600,now})
     open=open+1
    end
   end
  end
 end
 W.tx(rows)
 for _,a in ipairs(alerts)do W.dispatch(a.town,a.message)end
 return true
end
