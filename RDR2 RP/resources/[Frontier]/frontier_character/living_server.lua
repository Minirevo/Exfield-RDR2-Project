-- All journal data comes from existing authoritative systems. Optional
-- sections report errors separately; an absent table cannot blank the journal.
local C=FrontierLiving
local core,eco=exports.frontier_core,exports.frontier_economy
local Q,S,U,V=MySQL.query.await,MySQL.single.await,MySQL.update.await,MySQL.scalar.await
local Scan=FrontierState and FrontierState.scan or Q
local function cid(src)return core:GetPlayerCharacterId(src)end
local function check(ok,msg)if not ok then error(msg,0)end;return ok end
local function started(r)return GetResourceState(r)=='started'end
local function near(src,sites,reach)
 if GetPlayerRoutingBucket(src)~=0 then return end
 local ped=GetPlayerPed(src);if ped==0 or not DoesEntityExist(ped)then return end
 local p=GetEntityCoords(ped)
 for id,s in pairs(sites)do if (p.x-s.x)^2+(p.y-s.y)^2+(p.z-s.z)^2<=(reach or C.reach)^2 then return id,s end end
end
FrontierLiving.near=near
function FrontierLiving.journal(src,id)
 local out={groups={},now=os.time()}
 local function add(key,resource,sql,args,action)
  local g={key=key,action=action,rows={}}
  if started(resource)then
   local ok,data=pcall(Q,sql,args)
   if ok and type(data)=='table'then g.rows=data else g.unavailable=true;print('[frontier_journal] '..key..' unavailable')end
  else g.unavailable=true end
  out.groups[#out.groups+1]=g
 end
 add('employment','frontier_jobs',[[SELECT c.profession AS title,c.employer AS detail,s.work_seconds AS seconds,s.units AS quantity,s.state AS status FROM frontier_employment_shifts s JOIN frontier_employment_contracts c ON c.id=s.contract_id WHERE s.worker=? AND s.state='active' LIMIT 20]],{id},'employment')
 add('trade','frontier_trade',[[SELECT r.item_id AS title,c.state AS status,r.quantity-r.settled_quantity AS quantity,c.unit_minor AS amount,c.due_at AS due FROM frontier_trade_contracts c JOIN frontier_trade_requests r ON r.id=c.request_id WHERE (c.seller_id=? OR r.buyer_id=?) AND c.state='active' ORDER BY c.due_at LIMIT 50]],{id,id},'trade')
 add('freight','frontier_logistics',[[SELECT id AS title,state AS status,reward AS amount,deadline AS due FROM fl_contracts WHERE ((customer_type='character' AND customer_id=?) OR (carrier_type='character' AND carrier_id=?) OR carrier_actor=?) AND state NOT IN ('complete','cancelled','failed') ORDER BY deadline LIMIT 50]],{id,id,id},'freight')
 add('production','frontier_production',[[SELECT JSON_UNQUOTE(JSON_EXTRACT(payload,'$.name')) AS title,state AS status,due_at AS due,JSON_UNQUOTE(JSON_EXTRACT(payload,'$.batches')) AS quantity FROM frontier_production_station_jobs WHERE actor=? AND state IN ('queued','reserve','wage','manual','running','output','xp','return') ORDER BY created_at DESC LIMIT 50]],{id},'property')
 add('horseRentals','frontier_horses',[[SELECT name AS title,stable AS detail,status,JSON_UNQUOTE(JSON_EXTRACT(record,'$.rental.expires')) AS due FROM frontier_horses WHERE JSON_UNQUOTE(JSON_EXTRACT(record,'$.rental.renter'))=? AND status NOT IN ('dead','sold') LIMIT 50]],{id},'stable')
 add('wagonRentals','frontier_logistics',[[SELECT w.name AS title,r.home AS detail,r.state AS status,r.expires AS due FROM fl_transport_rentals r JOIN fl_wagons w ON w.id=r.wagon_id WHERE r.renter_type='character' AND r.renter_id=? AND r.state='active' LIMIT 50]],{id},'logistics')
 add('licenses','frontier_business',[[SELECT category AS title,active AS status,debt AS amount,next_tax AS due FROM fb_licenses WHERE owner_type='character' AND owner_id=? ORDER BY next_tax]],{id},'bankLicenses')
 add('medical','frontier_medical',[[SELECT CONCAT('MED-',id) AS title,status,amount_minor AS amount FROM frontier_medical_invoices WHERE patient=? AND status IN ('pending','reported','paying') LIMIT 50]],{id},'medicalbills')
 add('fines','frontier_sheriff',[[SELECT id AS title,status,amount FROM fs_fines WHERE suspect=? AND status IN ('pending','paying') LIMIT 50]],{id},'lawbills')
 add('events','frontier_events',[[SELECT template AS title,town AS detail,state AS status,expires AS due,reward AS amount FROM frontier_world_events WHERE actor=? AND state='open' LIMIT 20]],{id},'events')
 add('collections','frontier_business',[[SELECT item_id AS title,quantity,price AS amount,state AS status FROM fb_retail WHERE buyer=? AND state='paid' LIMIT 50]],{id},'business')
 if FrontierLiving.mailReady then
  local ok,n=pcall(V,"SELECT COUNT(*) FROM frontier_post WHERE recipient=? AND state='sent' AND deliver_at<=? AND read_at=0",{id,os.time()})
  if ok then out.unread=tonumber(n)or 0 end
 end
 return out
end
local function notify(src,msg)TriggerClientEvent('frontier_character:livingNotice',src,msg)end
local function notifyCharacter(id,msg)
 for _,p in pairs(core:GetPlayers())do if p.frontierCharacterId==id then notify(p.source,msg)end end
end
local function finish(row)
 if not started('frontier_economy') then return end
 local ok,why=eco:PostagePayment(row.id)
 if ok then
  if U("UPDATE frontier_post SET state='sent' WHERE id=? AND state='pending'",{row.id})==1 then
   notifyCharacter(row.sender,'Message posted.')
   if tonumber(row.deliver_at)<=os.time() and U('UPDATE frontier_post SET announced=1 WHERE id=? AND announced=0',{row.id})==1 then notifyCharacter(row.recipient,'A telegram has arrived at the post office.') end
  end
 elseif why=='insufficient_funds' or why=='insufficient_balance' then
  U("UPDATE frontier_post SET state='failed' WHERE id=? AND state='pending'",{row.id})
  notifyCharacter(row.sender,'Not enough cash for postage.')
 end
end
local pending,last={},{}
local function textOk(s,max)return type(s)=='string' and #s>0 and #s<=max and utf8.len(s)~=nil and not s:find('%z')end
function FrontierLiving.mail(src,id)
 check(FrontierLiving.mailReady,'Post office initializing.')
 local desk=near(src,C.desks)
 if desk and FrontierQuestRecord then FrontierQuestRecord(id,'post_visit') end
 local out={desk=desk,desks=C.desks,letterFee=C.letterFee,telegramFee=C.telegramFee,now=os.time()}
 out.inbox=Q([[SELECT m.id,m.kind,m.subject,m.sender_name,m.created,m.deliver_at,m.read_at,
 CASE WHEN m.kind='telegram' OR m.read_at>0 THEN m.body ELSE NULL END AS body
 FROM frontier_post m WHERE m.recipient=? AND m.state='sent' AND m.deliver_at<=? ORDER BY m.created DESC LIMIT 60]],{id,out.now})
 out.sent=Q([[SELECT id,kind,recipient_name,subject,created,deliver_at,state FROM frontier_post WHERE sender=? ORDER BY created DESC LIMIT 60]],{id})
 return out
end
RegisterNetEvent('frontier_character:postAction',function(seq,d)
 local src=source;local id=cid(src)
 if not id or not FrontierLiving.mailReady or type(seq)~='number' or type(d)~='table' then return end
 local t=GetGameTimer()
 if pending[src] or (last[src] and t-last[src]<500)then TriggerClientEvent('frontier_character:livingResult',src,seq,false,'Post office busy.');return end
 pending[src]=true;last[src]=t
 local ok,result=pcall(function()
  if d.op=='read'then
   check(type(d.id)=='string' and #d.id==36,'Invalid message.')
   local m=check(S("SELECT * FROM frontier_post WHERE id=? AND recipient=? AND state='sent' AND deliver_at<=?",{d.id,id,os.time()}),'Message unavailable.')
   check(m.kind=='telegram' or tonumber(m.read_at)>0 or near(src,C.desks),'Collect letters at a post office.')
   U('UPDATE frontier_post SET read_at=? WHERE id=? AND recipient=? AND read_at=0',{os.time(),d.id,id})
   return 'Message collected.'
  end
  check(near(src,C.desks),'Visit a post office.')
  if d.op=='lookup'then
   check(textOk(d.name,96),'Enter a character name.')
   local name=d.name:gsub('[%%_]','')
   check(#name>=2,'Enter at least two characters.')
   return Q("SELECT character_id AS id,full_name AS name FROM frontier_character_data WHERE full_name LIKE ? ORDER BY full_name LIMIT 12",{'%'..name..'%'})
  end
  check(d.op=='send' and (d.kind=='letter' or d.kind=='telegram'),'Invalid correspondence.')
  check(textOk(d.recipient,64) and d.recipient~=id and textOk(d.subject,80) and textOk(d.body,d.kind=='letter' and C.maxLetter or C.maxTelegram),'Invalid recipient or message length.')
  local target=check(S('SELECT character_id,full_name FROM frontier_character_data WHERE character_id=?',{d.recipient}),'Recipient unavailable.')
  local count=tonumber(V("SELECT COUNT(*) FROM frontier_post WHERE sender=? AND created>?",{id,os.time()-60}))or 0
  check(count<5,'Postage limit: five messages per minute.')
  local player=check(core:GetPlayer(src),'Character unavailable.')
  check(cid(src)==id,'Character changed.')
  local key=check(V('SELECT LOWER(UUID())'),'Post ID unavailable.')
  local fee=d.kind=='letter' and C.letterFee or C.telegramFee
  local now=os.time();local due=now+(d.kind=='letter' and C.letterDelay or 0)
  check(U([[INSERT INTO frontier_post(id,sender,sender_name,recipient,recipient_name,kind,subject,body,fee,created,deliver_at,state) VALUES(?,?,?,?,?,?,?,?,?,?,?,'pending')]],{key,id,player.name or id,target.character_id,target.full_name or target.character_id,d.kind,d.subject,d.body,fee,now,due})==1,'Post could not be saved.')
  finish({id=key,sender=id,recipient=target.character_id,deliver_at=due})
  return 'Post submitted. Check sent mail for payment status.'
 end)
 pending[src]=nil
 if cid(src)==id then TriggerClientEvent('frontier_character:livingResult',src,seq,ok,result)end
end)
AddEventHandler('playerDropped',function()last[source]=nil end)
MySQL.ready(function()
 Q([[CREATE TABLE IF NOT EXISTS frontier_post (
 id CHAR(36) PRIMARY KEY,sender VARCHAR(64) NOT NULL,sender_name VARCHAR(193) NOT NULL,
 recipient VARCHAR(64) NOT NULL,recipient_name VARCHAR(193) NOT NULL,
 kind VARCHAR(12) NOT NULL,subject VARCHAR(80) NOT NULL,body TEXT NOT NULL,fee INT UNSIGNED NOT NULL,
 created BIGINT UNSIGNED NOT NULL,deliver_at BIGINT UNSIGNED NOT NULL,read_at BIGINT UNSIGNED NOT NULL DEFAULT 0,
 state VARCHAR(12) NOT NULL,announced TINYINT NOT NULL DEFAULT 0,
 KEY inbox(recipient,state,deliver_at),KEY sent(sender,created),KEY recovery(state,created),KEY delivery(state,announced,deliver_at)
 ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]])
 FrontierLiving.mailReady=true
 CreateThread(function()
  while true do
   Wait(15000)
   local ok,err=pcall(function()
    for _,m in ipairs(Scan("SELECT id,sender,recipient,deliver_at FROM frontier_post WHERE state='pending' ORDER BY created LIMIT 10",nil,60))do finish(m)end
    for _,m in ipairs(Q("SELECT id,recipient,kind FROM frontier_post WHERE state='sent' AND announced=0 AND deliver_at<=? ORDER BY deliver_at LIMIT 20",{os.time()}))do
     if U('UPDATE frontier_post SET announced=1 WHERE id=? AND announced=0',{m.id})==1 then notifyCharacter(m.recipient,m.kind=='telegram' and 'A telegram has arrived.' or 'A letter is ready for collection.') end
    end
   end)
   if not ok then print('[frontier_post] '..tostring(err))end
  end
 end)
end)
