OutlawWorld={}
local W,C,R=OutlawWorld,OutlawConfig,OutlawRules
local Q,S,U,V=MySQL.query.await,MySQL.single.await,MySQL.update.await,MySQL.scalar.await
function W.uid()if FrontierState then return (FrontierState.uuid():gsub('-',''))end;return assert(V("SELECT REPLACE(LOWER(UUID()),'-','')"),'Database unavailable')end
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
-- The old NPC-vs-NPC economy is retired. A session timer schedules
-- independent reserve restocking and real player-facing contract availability.
-- The persisted clock is read only at startup / first tick.
local lastTick
function W.tick(now)
 if not lastTick then lastTick=tonumber(V('SELECT last_tick FROM fo_clock WHERE id=1')) or now end
 if now-lastTick<math.max(300,C.tickSeconds)then return false end
 local rows={W.sql('UPDATE fo_clock SET last_tick=? WHERE id=1',{now})}
 for id,t in pairs(C.targets)do if t.robbery then
  rows[#rows+1]=W.sql('UPDATE fo_shop_cash SET reserve=LEAST(?,reserve+?) WHERE site=? AND reserve<?',{t.cash.capacity,math.ceil(t.cash.capacity*.25),id,t.cash.capacity})
 end end
 for item,d in pairs(C.goods)do
  rows[#rows+1]=W.sql('UPDATE fo_market SET stock=IF(stock<=?, ?,stock),demand=IF(demand<=?, ?,demand) WHERE item=? AND (stock<=? OR demand<=?)',{math.floor(d.max/4),d.max,math.floor(d.max/4),d.max,item,math.floor(d.max/4),math.floor(d.max/4)})
 end
 local towns=Q('SELECT * FROM fo_towns')
 local all=Q('SELECT * FROM fo_gangs ORDER BY id')
 local influence=Q('SELECT * FROM fo_influence')
 local scores,totals,byId={},{},{}
 for _,x in ipairs(influence)do
  scores[x.town]=scores[x.town] or {};scores[x.town][x.gang_id]=tonumber(x.points)
  totals[x.town]=(totals[x.town] or 0)+tonumber(x.points)
 end
 for _,g in ipairs(all)do byId[g.id]=g end
 for _,t in ipairs(towns)do local d=C.towns[t.id];if d then
  rows[#rows+1]=W.sql('UPDATE fo_towns SET reserve=LEAST(?,reserve+?),heat=GREATEST(0,CAST(heat AS SIGNED)-3) WHERE id=? AND (reserve<? OR heat>0)',{d.reserve,math.floor(d.reserve*.12),t.id,d.reserve})
  if t.protection~='' then
   local g=byId[t.protection];local points=(scores[t.id] or {})[t.protection] or 0
   if not g or not R.protection(R.share(points,totals[t.id] or 0),tonumber(g.fame),tonumber(t.heat))then
    rows[#rows+1]=W.sql("UPDATE fo_towns SET protection='',next_protection=0 WHERE id=?",{t.id})
   elseif g.kind=='player' and tonumber(t.next_protection)<=now then
    local amount=math.floor(d.reserve*.20)
    rows[#rows+1]=W.sql('UPDATE fo_gangs SET treasury=LEAST(?,treasury+?) WHERE id=?',{C.maxTreasury,amount,g.id})
    rows[#rows+1]=W.sql('UPDATE fo_towns SET next_protection=? WHERE id=?',{now+C.protectionSeconds,t.id})
    W.log(rows,g.id,t.id,nil,'protection','Town paid protection: '..amount..' cents.')
   end
  end
 end end
 rows[#rows+1]=W.sql("UPDATE fo_contracts SET state='expired' WHERE state IN ('open','accepted') AND expires<=?",{now})
 rows[#rows+1]=W.sql("UPDATE fo_challenges SET state='expired' WHERE state='pending' AND expires<=?",{now})
 rows[#rows+1]=W.sql('DELETE FROM fo_invites WHERE expires<=?',{now})
 local open,byGang=0,{}
 for _,r in ipairs(Q("SELECT gang_id,state,COUNT(*) AS n FROM fo_contracts WHERE state IN ('open','accepted','settling') GROUP BY gang_id,state"))do
  open=open+tonumber(r.n);if r.state=='open'then byGang[r.gang_id]=true end
 end
 if #towns>1 then for _,g in ipairs(all)do
  if g.kind=='npc' and open<24 and not byGang[g.id]then
   local origin=towns[math.random(#towns)].id;local dest=towns[math.random(#towns)].id
   if origin~=dest then
    local goods={};for item,d in pairs(C.goods)do if d.kind~='supply' and (d.kind==g.specialty or d.kind=='smuggling')then goods[#goods+1]=item end end
    if #goods>0 then
     local item=goods[math.random(#goods)];local d=C.goods[item];local n=math.min(5,math.max(1,math.floor(d.max*.2)))
     rows[#rows+1]=W.sql('INSERT INTO fo_contracts(id,gang_id,origin,destination,item,quantity,reward,expires,created) VALUES(?,?,?,?,?,?,?,?,?)',{W.uid(),g.id,origin,dest,item,n,math.ceil(d.price*n*1.6),now+3600,now})
     open=open+1
    end
   end
  end
 end end
 W.tx(rows);lastTick=now;return true
end
