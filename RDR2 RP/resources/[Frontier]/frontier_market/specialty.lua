-- Phase 7A. Passive, individual-item NPC sales; seller opt-in required.
local C,R=MarketConfig,MarketSpecialtyRules
local Q,S,U,V=MySQL.query.await,MySQL.single.await,MySQL.update.await,MySQL.scalar.await
local E,B,I=exports.frontier_economy,exports.frontier_business,exports.frontier_inventory
local nextMatch,nextRead,nextRecovery,cursor,overview,lastError=0,0,0,'',nil,nil
local P=C.performance
local busy=false
local anchors={
 valentine={-325,804},saint_denis={2511,-1457},blackwater={-876,-1365},rhodes={1433,-1295},
 annesburg={2789,1343},strawberry={-1817,-562},tumbleweed={-5514,-3042},armadillo={-3687,-2623},vanhorn={3025,562},emerald_ranch={1418,268}
}
local function region(p)
 local chosen,best=nil,math.huge
 for id,a in pairs(anchors) do
  local d=(p.x-a[1])^2+(p.y-a[2])^2
  if d<best then best=d;chosen=id end
 end
 return chosen
end
local function horseRegion(stable)
 return stable=='saintdenis' and 'saint_denis' or stable=='wapiti' and 'valentine' or C.regions[stable] and stable or nil
end
local function uid(v,max)return type(v)=='string' and #v>0 and #v<=max and v:match('^[a-f0-9%-]+$') end
local function jsonObject(s)
 if type(s)~='string' then return nil end
 local ok,d=pcall(json.decode,s);if ok and type(d)=='table' then return d end
end
local function say(src,msg)
 FrontierChatTo(src,{color={235,209,163},args={'Specialty Market',tostring(msg)}})
end
local function need(v,msg)if not v then error(msg or 'Unavailable',0) end;return v end
local function permission(src,company,stock)
 local who=exports.frontier_core:GetPlayerCharacterId(src)
 need(who and uid(company,32) and #company==32,'Invalid company or character')
 need(B:HasCompanyPermission(company,who,'trade'),'Company trade permission required')
 if stock then need(B:HasCompanyPermission(company,who,'stock') and B:HasCompanyPermission(company,who,'retrieve'),'Company stock and retrieve permissions required') end
 return who
end
local function amount(v)
 local n=tonumber(v);need(n and n%1==0 and n>=1 and n<=250000,'Enter price as whole cents (1–250000)')
 return n
end
local function seller(company,category,fixture,item)
 return B:MarketSpecialtySeller(company,category,fixture,item)
end
-- V4 only funds real sales. Compatibility wallets must still exist so the
-- immutable escrow intent has a valid region/payer foreign key.
local wallets={}
local function populationWallet(id)
 local cached=wallets[id];if cached then return cached end
 local row=S([[SELECT id,balance_minor FROM frontier_economy_accounts WHERE owner_type='market_population' AND owner_id=? AND account_type='bank' AND currency='USD']],{id})
 if not row then local ok,v=E:ProvisionMarketWallet('market_population',id);if ok then row=v end end
 if row then wallets[id]=row end;return row
end
local counterStatus={}
local function status(o,code,extra)
 local key=o.fixture_id..':'..o.item_id
 local t=extra or {};t.code=code;t.at=os.time();counterStatus[key]=t
end
local function guarded(src,fn)
 if src==0 then return false,'Player required' end
 if busy then return false,'Market busy, try again shortly.' end
 busy=true
 local ok,e=pcall(fn);busy=false
 if not ok then say(src,tostring(e));return false,tostring(e) end
 return true,'Request recorded; refresh to check settlement.'
end
local handlers={}
local function register(name,fn,restricted) handlers[name]=fn;RegisterCommand(name,fn,restricted) end
local function insert(company,info,category,reg,asset,item,fixture,metadata,updated,price)
 local id=need(V('SELECT LOWER(UUID())'),'ID unavailable')
 need(not S("SELECT id FROM frontier_market_specialty WHERE active_asset=?",{asset}),'Asset already listed or being purchased')
 local changed=U([[INSERT INTO frontier_market_specialty(id,company,seller_bank,region,category,asset_id,item_id,fixture_id,asset_snapshot,horse_updated,amount)
 VALUES(?,?,?,?,?,?,?,?,?,?,?)]],{id,company,info.bank,reg,category,asset,item,fixture,metadata,updated,price})
 need(changed==1,'Listing could not be saved')
 return id
end
local function stock(fixture)
 local ok,rows=I:MarketSpecialtyStock(fixture);need(ok,rows);return rows
end
local function stockOwner(company,fixture)
 return seller(company,'weapon',fixture) or seller(company,'tool',fixture)
end
register('specialtystock',function(src,args)return guarded(src,function()
 local company,fixture=args[1],args[2]
 permission(src,company,true);need(uid(fixture,39),'Usage: /specialtystock <company id> <storage fixture id>')
 local info=need(stockOwner(company,fixture),'Licensed company storage required')
 local reg=region(info)
 local shown=0
 for _,row in ipairs(stock(fixture)) do
  local m=jsonObject(row.metadata);local category=m and R.category(row.item,m)
  if category and seller(company,category,fixture) then
   local q,p=R.quote(category,row.item,m,reg)
   say(src,('%s | slot %d | %s | quality %s | %s'):format(row.item,row.slot,m.customName or category,tostring(m.quality),q and ('$%.2f (%s)'):format(q/100,p) or p))
   shown=shown+1;if shown>=25 then break end
  end
 end
 if shown==0 then say(src,'No eligible crafted weapons or tools in this storage.') end
end)end,false)
register('specialtylist',function(src,args)return guarded(src,function()
 local company,fixture,slot=args[1],args[2],tonumber(args[3])
 permission(src,company,true);need(uid(fixture,39) and slot and slot%1==0 and slot>0,'Usage: /specialtylist <company id> <fixture id> <slot> <price cents>')
 local price=amount(args[4]);need(stockOwner(company,fixture),'Licensed company storage required')
 local selected
 for _,r in ipairs(stock(fixture)) do if r.slot==slot then selected=r;break end end
 need(selected,'No transferable unique item in that slot')
 local m=need(jsonObject(selected.metadata),'Invalid item metadata')
 local category=need(R.category(selected.item,m),'Only crafted weapons and quality tools are supported')
 local info=need(seller(company,category,fixture),'Required company licence or storage grant missing')
 local reg=region(info);local q,p=R.quote(category,selected.item,m,reg)
 local id=insert(company,info,category,reg,selected.instance,selected.item,fixture,selected.metadata,0,price)
 say(src,('Listed %s for $%.2f in %s. %s | %s'):format(m.customName or selected.item,price/100,reg,q and ('Current NPC valuation $%.2f'):format(q/100) or p,id))
end)end,false)
register('specialtyhorses',function(src,args)return guarded(src,function()
 local company=args[1];permission(src,company,false);need(seller(company,'horse',''),'Agriculture or commerce licence required')
 for _,h in ipairs(Q("SELECT id,name,model,stable,status FROM frontier_horses WHERE owner_type='company' AND owner_id=? AND status='stored' ORDER BY name LIMIT 25",{company}) or {}) do
  local ok,r=exports.frontier_horses:MarketSpecialtyHorse(company,h.id)
  if ok then local m=jsonObject(r.record);local reg=horseRegion(r.stable);local q,p=R.quote('horse',r.model,m,reg)
   say(src,('%s | %s | %s | %s'):format(h.name,h.id,h.stable,q and ('$%.2f'):format(q/100) or p))
  end
 end
end)end,false)
register('specialtyhorse',function(src,args)return guarded(src,function()
 local company,asset=args[1],args[2]
 permission(src,company,false);need(uid(asset,32),'Usage: /specialtyhorse <company id> <horse id> <price cents>')
 local price=amount(args[3]);local info=need(seller(company,'horse',''),'Agriculture or commerce licence required')
 local ok,h=exports.frontier_horses:MarketSpecialtyHorse(company,asset);need(ok,h)
 local reg=need(horseRegion(h.stable),'Stable not in a supported region')
 local q,p=R.quote('horse',h.model,jsonObject(h.record),reg)
 local id=insert(company,info,'horse',reg,h.id,h.model,'',h.record,h.updated,price)
 say(src,('Listed %s for $%.2f. %s | %s'):format(h.name,price/100,q and ('Current NPC valuation $%.2f'):format(q/100) or p,id))
end)end,false)
register('specialtyoffers',function(src,args)return guarded(src,function()
 local company=args[1];permission(src,company,false)
 local rows=Q([[SELECT id,item_id,amount,state,issue,region,profile FROM frontier_market_specialty WHERE company=? ORDER BY created_at DESC LIMIT 20]],{company})
 for _,r in ipairs(rows or {}) do say(src,('%s | %s | $%.2f | %s | %s'):format(r.id,r.item_id,tonumber(r.amount)/100,r.state,r.issue or r.profile or r.region)) end
 if not rows or #rows==0 then say(src,'No specialty listings yet.') end
end)end,false)
register('specialtycancel',function(src,args)return guarded(src,function()
 local id=args[1];need(uid(id,36) and #id==36,'Usage: /specialtycancel <listing id>')
 local o=need(S('SELECT company,state FROM frontier_market_specialty WHERE id=?',{id}),'Listing not found')
 permission(src,o.company,false);if o.state=='commission' then
  need(U("UPDATE frontier_market_specialty SET state='refund',issue='Commission cancelled; NPC funds returning',reputation_delta=-3 WHERE id=? AND state='commission'",{id})==1,'Commission already changed')
  say(src,'Commission cancelled; reserved buyer funds will be returned. Reputation penalty applies.')
 else
  need(o.state=='open','Only unmatched listings or funded unfinished commissions can be cancelled')
  need(U("UPDATE frontier_market_specialty SET state='cancelled',completed_at=UTC_TIMESTAMP() WHERE id=? AND state='open'",{id})==1,'Listing already matched')
  say(src,'Listing cancelled. Goods remain in your ownership.')
 end
end)end,false)
local function mark(id,old,new,issue)
 return U([[UPDATE frontier_market_specialty SET state=?,issue=NULLIF(?,''),completed_at=IF(? IN ('done','failed'),UTC_TIMESTAMP(),completed_at),reputation_delta=IF(?='done' AND mode='commission',3,reputation_delta) WHERE id=? AND state=?]],{new,issue or '',new,new,id,old})
end
local function note(o,issue)
 if o.issue~=issue then U('UPDATE frontier_market_specialty SET issue=? WHERE id=? AND state=?',{tostring(issue):sub(1,200),o.id,o.state}) end
end
local function usage(o)
 return S([[SELECT COUNT(*) AS used,COALESCE(SUM(item_id=?),0) AS identical,COALESCE(SUM(amount),0) AS spend
 FROM frontier_market_specialty WHERE region=? AND category=? AND matched_at>=UTC_DATE()
 AND state IN ('pay','commission','goods','settle','done')]],{o.item_id,o.region,o.category})
end
local function availableMoney(wallet)
 -- Compatibility wallet identifies the region, but V4 creates only the
 -- escrow needed for a real player purchase. Daily category caps remain.
 return wallet and 250000 or 0
end
local function tryMatch(o)
 local info=seller(o.company,o.category,o.fixture_id)
 if not info or tonumber(info.bank)~=tonumber(o.seller_bank) then return note(o,'Company licence, account or storage unavailable') end
 if o.category~='horse' and region(info)~=o.region then return note(o,'Storage changed region; cancel and relist') end
 local price,profile=R.quote(o.category,o.item_id,jsonObject(o.asset_snapshot),o.region)
 if not price then return note(o,profile) end
 if tonumber(o.amount)>price then return note(o,('NPC valuation $%.2f; asking price too high'):format(price/100)) end
 local used=need(usage(o),'Demand unavailable')
 if not R.available(o.category,tonumber(used.used),tonumber(used.identical),tonumber(used.spend),tonumber(o.amount),C.specialty.caps) then return note(o,'Regional daily demand or spending limit reached') end
 local wallet=populationWallet('specialty_'..o.region)
 if not wallet or availableMoney(wallet)<tonumber(o.amount) then return note(o,'NPC population budget insufficient') end
 U([[UPDATE frontier_market_specialty SET state='pay',buyer_bank=?,profile=?,matched_at=UTC_TIMESTAMP(),issue=NULL WHERE id=? AND state='open']],{wallet.id,profile,o.id})
end
local function reputation(company)
 return R.reputation(V([[SELECT COALESCE(SUM(reputation_delta),0) FROM frontier_market_specialty WHERE company=? AND mode='commission' AND state IN ('done','failed')]],{company}))
end
local boardDay
local function generateBoard()
 local day=need(V("SELECT DATE_FORMAT(UTC_DATE(),'%Y-%m-%d')"),'Commission calendar unavailable')
 if day==boardDay then return end
 local P=C.specialty.commissions
 for reg in pairs(C.regions) do
  for category,d in pairs(P.regular) do
   local profile=category=='weapon' and (reg=='saint_denis' and 'citizen' or P.weaponProfiles[reg]) or category=='tool' and 'craftsman' or 'rancher'
   need(U([[INSERT IGNORE INTO frontier_market_specialty_requests(id,request_day,region,category,slot_no,profile,title,min_quality,min_condition,min_rep,amount,expires_at)
   VALUES(LOWER(UUID()),?,?,?,1,?,?,?,?,0,?,DATE_ADD(UTC_TIMESTAMP(),INTERVAL ? HOUR))]],{day,reg,category,profile,profile..' commission',d.quality,d.condition,d.amount,P.hours})~=nil,'Commission write failed')
  end
  local d=P.premium;local profile=P.weaponProfiles[reg]
  need(U([[INSERT IGNORE INTO frontier_market_specialty_requests(id,request_day,region,category,slot_no,profile,title,min_quality,min_condition,min_rep,amount,expires_at)
  VALUES(LOWER(UUID()),?,?,'weapon',2,?,?,?,?,?,?,DATE_ADD(UTC_TIMESTAMP(),INTERVAL ? HOUR))]],{day,reg,profile,'Premium '..profile..' commission',d.quality,d.condition,d.minRep,d.amount,P.premiumHours})~=nil,'Premium commission write failed')
  local batch=P.institutional[reg]
  if batch then
   local key=need(V('SELECT SHA2(?,256)',{'institution:'..day..':'..reg}),'Institution ID unavailable')
   for slot=1,batch.units do
    need(U([[INSERT IGNORE INTO frontier_market_specialty_requests(id,request_day,region,category,slot_no,batch_id,profile,title,min_quality,min_condition,min_rep,amount,expires_at)
    VALUES(LOWER(UUID()),?,?,?,?,?,?,?,?,?,?,?,DATE_ADD(UTC_DATE(),INTERVAL 3 DAY))]],{day,reg,batch.category,slot+2,key,batch.profile,batch.title,batch.quality,batch.condition,batch.minRep,batch.amount})~=nil,'Institutional commission write failed')
   end
  end
 end
 boardDay=day
end
register('specialtycommissions',function(src,args)return guarded(src,function()
 local reg=args[1];need(C.regions[reg],'Usage: /specialtycommissions <region id>')
 local rows=need(Q([[SELECT r.*,IF(r.batch_id='',1,(SELECT COUNT(*) FROM frontier_market_specialty_requests b WHERE b.batch_id=r.batch_id)) AS units,TIMESTAMPDIFF(HOUR,UTC_TIMESTAMP(),r.expires_at) AS hours_left FROM frontier_market_specialty_requests r
 LEFT JOIN frontier_market_specialty s ON s.id=r.id WHERE r.region=? AND r.expires_at>UTC_TIMESTAMP() AND s.id IS NULL ORDER BY r.request_day DESC,r.category,r.slot_no LIMIT 20]],{reg}),'Commission board unavailable')
 local seen={}
 for _,r in ipairs(rows) do
  if r.batch_id=='' or not seen[r.batch_id] then
   seen[r.batch_id]=true;local units=tonumber(r.units)
   say(src,('%s | %d × %s | quality %d, condition %d, reputation %d | $%.2f total | %dh | %s'):format(r.title,units,r.category,tonumber(r.min_quality),tonumber(r.min_condition),tonumber(r.min_rep),tonumber(r.amount)*units/100,tonumber(r.hours_left),r.id))
  end
 end
 if #rows==0 then say(src,'No unclaimed commissions in this region.') end
end)end,false)
register('specialtyreputation',function(src,args)return guarded(src,function()
 permission(src,args[1],false);say(src,'Company specialty reputation: '..reputation(args[1])..'/100')
end)end,false)
register('specialtyaccept',function(src,args)return guarded(src,function()
 local company,id=args[1],args[2];permission(src,company,false);need(uid(id,36) and #id==36,'Usage: /specialtyaccept <company id> <commission id>')
 local r=need(S([[SELECT * FROM frontier_market_specialty_requests WHERE id=? AND expires_at>UTC_TIMESTAMP()]],{id}),'Commission expired or unavailable')
 local batch=r.batch_id or ''
 local group=need(S([[SELECT COUNT(*) AS units,COALESCE(SUM(r.amount),0) AS total,COALESCE(SUM(s.id IS NOT NULL),0) AS taken,COALESCE(SUM(r.expires_at<=UTC_TIMESTAMP()),0) AS expired FROM frontier_market_specialty_requests r LEFT JOIN frontier_market_specialty s ON s.id=r.id WHERE r.id=? OR (r.batch_id<>'' AND r.batch_id=?)]],{id,batch}),'Commission group unavailable')
 local units,total=tonumber(group.units),tonumber(group.total)
 need(units>0 and tonumber(group.taken)==0 and tonumber(group.expired)==0,'Commission already accepted or expired')
 local info=need(seller(company,r.category,''),'Required company licence missing')
 need(reputation(company)>=tonumber(r.min_rep),'Company reputation too low')
 local used=need(usage({item_id='commission_'..r.category,region=r.region,category=r.category}),'Demand unavailable')
 local cap=C.specialty.caps[r.category]
 need(tonumber(used.used)+units<=cap.units and tonumber(used.spend)+total<=cap.budget,'Regional commission demand exhausted today')
 local wallet=need(S([[SELECT id,balance_minor FROM frontier_economy_accounts WHERE owner_type='market_population' AND owner_id=? AND account_type='bank' AND currency='USD']],{'specialty_'..r.region}),'Buyer reserve unavailable')
 need(availableMoney(wallet)>=total,'NPC commission budget insufficient')
 local n=U([[INSERT INTO frontier_market_specialty(id,company,seller_bank,region,category,asset_id,item_id,asset_snapshot,amount,buyer_bank,profile,mode,state,matched_at,deadline)
 SELECT r.id,?,?,r.region,r.category,CONCAT('commission:',r.id),CONCAT('commission_',r.category),'{}',r.amount,?,r.profile,'commission','pay',UTC_TIMESTAMP(),r.expires_at
 FROM frontier_market_specialty_requests r WHERE (r.id=? OR (r.batch_id<>'' AND r.batch_id=?)) AND r.expires_at>UTC_TIMESTAMP()]],{company,info.bank,wallet.id,id,batch})
 need(n==units,'Commission acceptance failed')
 say(src,('Accepted %d deliverable(s); escrow funding pending. Check /specialtyoffers for individual IDs and funded status before crafting.'):format(units))
end)end,false)
local function commission(company,id)
 local o=need(S([[SELECT s.*,r.min_quality,r.min_condition FROM frontier_market_specialty s JOIN frontier_market_specialty_requests r ON r.id=s.id WHERE s.id=? AND s.company=? AND s.mode='commission' AND s.state='commission' AND s.deadline>UTC_TIMESTAMP()]],{id,company}),'Commission not funded, expired or unavailable')
 return o
end
local function submit(o,asset,item,fixture,snapshot,updated)
 need(not S('SELECT id FROM frontier_market_specialty WHERE active_asset=?',{asset}),'Asset already listed; cancel the other listing first')
 local n=U([[UPDATE frontier_market_specialty SET asset_id=?,item_id=?,fixture_id=?,asset_snapshot=?,horse_updated=?,state='goods',issue=NULL
 WHERE id=? AND state='commission' AND deadline>UTC_TIMESTAMP()]],{asset,item,fixture,snapshot,updated,o.id})
 need(n==1,'Commission changed before submission')
end
register('specialtyfulfill',function(src,args)return guarded(src,function()
 local company,id,fixture,slot=args[1],args[2],args[3],tonumber(args[4]);permission(src,company,true)
 need(uid(id,36) and uid(fixture,39) and slot and slot%1==0 and slot>0,'Usage: /specialtyfulfill <company> <commission> <fixture> <slot>')
 local o=commission(company,id);need(o.category~='horse','Use /specialtyfulfillhorse for horses')
 local info=need(seller(company,o.category,fixture),'Required licence or storage unavailable');need(region(info)==o.region,'Submit from storage in the requested region')
 local selected;for _,r in ipairs(stock(fixture)) do if r.slot==slot then selected=r;break end end
 need(selected,'Unique item not found');local ok,why=R.commissionMatch(o,selected.item,jsonObject(selected.metadata));need(ok,why)
 submit(o,selected.instance,selected.item,fixture,selected.metadata,0);say(src,'Commission submitted. Exact item and payment will be settled by the worker.')
end)end,false)
register('specialtyfulfillhorse',function(src,args)return guarded(src,function()
 local company,id,asset=args[1],args[2],args[3];permission(src,company,false);need(uid(id,36) and uid(asset,32),'Usage: /specialtyfulfillhorse <company> <commission> <horse id>')
 local o=commission(company,id);need(o.category=='horse' and seller(company,'horse',''),'Horse commission or licence unavailable')
 local ok,h=exports.frontier_horses:MarketSpecialtyHorse(company,asset);need(ok,h);need(horseRegion(h.stable)==o.region,'Board horse in requested region')
 local valid,why=R.commissionMatch(o,h.model,jsonObject(h.record));need(valid,why)
 submit(o,h.id,h.model,'',h.record,h.updated);say(src,'Horse commission submitted for settlement.')
end)end,false)
local counterCursor=''
local counterReputation={}
local function customerRating(company,now)
 local v=counterReputation[company];if v and now<v.untilAt then return v.score end
 local row=S([[SELECT COALESCE(SUM(state='done'),0) AS good,COALESCE(SUM(state='failed'),0) AS bad FROM frontier_market_specialty WHERE company=? AND mode='counter' AND matched_at>=DATE_SUB(UTC_TIMESTAMP(),INTERVAL 7 DAY)]],{company})
 local score=math.max(0,math.min(100,50+math.min(50,tonumber(row and row.good) or 0)-3*(tonumber(row and row.bad) or 0)))
 counterReputation[company]={score=score,untilAt=now+300};return score
end
local hospitalityAlcohol={saloon_beer=true,saloon_whiskey=true,saloon_wine=true,saloon_brandy=true,saloon_rum=true}
local function everyday(now)
 local players=nil
 local function playerNear(info)
  if not players then players={};for _,p in pairs(exports.frontier_core:GetPlayers())do local ped=GetPlayerPed(p.source);if ped and ped~=0 and GetPlayerRoutingBucket(p.source)==0 then players[#players+1]=GetEntityCoords(ped)end end end
  for _,p in ipairs(players)do if (p.x-info.x)^2+(p.y-info.y)^2+(p.z-info.z)^2<=70^2 then return true end end;return false
 end
 for key,v in pairs(counterStatus)do if now-v.at>3600 then counterStatus[key]=nil end end
 local policy=C.specialty.everyday
 local scan=FrontierState and FrontierState.scan or Q
 local rows=need(scan([[SELECT f.id AS fixture_id,f.owner_id AS company,p.item_id,p.price,CONCAT(f.id,':',p.item_id) AS cursor_key
 FROM fb_prices p JOIN fb_fixtures f ON f.id=p.fixture_id JOIN fb_companies b ON b.id=f.owner_id AND b.status='active'
 WHERE f.kind='counter' AND f.owner_type='company' AND p.price>0
 ORDER BY (CONCAT(f.id,':',p.item_id)<=?),CONCAT(f.id,':',p.item_id) LIMIT ?]],{counterCursor,math.max(1,math.min(50,math.floor(tonumber(P.counterMatchBatch) or 12)))}),'Counter offers unavailable')
 for _,o in ipairs(rows) do
  counterCursor=o.cursor_key
  local function match()
   if not C.products[o.item_id] or (not MarketSimple and not policy.items[o.item_id])then return status(o,'no_market_product')end
   local info=seller(o.company,'commodity',o.fixture_id,o.item_id)
   if not info then return status(o,'license_or_grant')end
   if o.item_id:match('^farm_') and not B:VerifyLicense('company',o.company,'agriculture')then return status(o,'agriculture_license')end
   if hospitalityAlcohol[o.item_id] and not B:VerifyLicense('company',o.company,'alcohol')then return status(o,'alcohol_license')end
   local reg=region(info);local price=tonumber(o.price);local p=C.products[o.item_id];local h=C.harbour.items[o.item_id]
   if not C.regions[reg] or not price or price<1 then return status(o,'invalid_region_or_price')end
   local ceiling=R.counterCeiling(p,h,policy,info.layout)
   local customer
   if info.layout and info.layout.kind and info.layout.kind~='store' then
    customer=R.restaurantCustomer(o.item_id,tonumber(info.layout.quality)or 0,tonumber(info.layout.reputation)or 0)
    if customer then ceiling=math.max(1,math.floor(ceiling*customer.price))end
   end
   if info.layout and info.layout.open==false then return status(o,'venue_closed')end
   if price>ceiling then return status(o,'price_high',{ceiling=ceiling,region=reg})end
   local used=need(S([[SELECT COALESCE(SUM(quantity),0) AS used,COALESCE(SUM(matched_at>DATE_SUB(UTC_TIMESTAMP(),INTERVAL ? SECOND)),0) AS recent
   FROM frontier_market_specialty WHERE region=? AND category='commodity' AND item_id=? AND matched_at>=UTC_DATE() AND state IN ('pay','commission','goods','settle','done')]],{policy.interval,reg,o.item_id}),'Counter demand unavailable')
   local cap=math.max(policy.minDaily,math.floor(C.regions[reg].population*policy.unitsPer100/100))
   if tonumber(used.used)>=cap then return status(o,'daily_limit',{ceiling=ceiling,region=reg})end
   if tonumber(used.recent)>0 then return status(o,'recent_purchase',{ceiling=ceiling,region=reg})end
   local ok,n=I:MarketCounterStock(o.fixture_id,o.item_id)
   if not ok then return status(o,'stock_not_eligible')end
   local layout=info.layout or {}
   local manual=layout.kind and layout.kind~='store'
   if manual then
    if not layout.entrance or not playerNear(info) then return status(o,'service_offline')end
    local defined,def=I:HospitalityItemDefinition(o.item_id);if not defined or not def or (def.classification~='food' and def.classification~='drink')then return status(o,'service_food_only')end
    local pending=tonumber(V("SELECT COUNT(*) FROM frontier_market_specialty WHERE fixture_id=? AND state='pay' AND profile='hospitality:waiting'",{o.fixture_id}))or 0
    if pending>=math.min(4,math.max(1,layout.seats or 0)) then return status(o,'service_full')end
   elseif n<1 then return status(o,'out_of_stock')end
   local wallet=populationWallet(reg)
   if not wallet then return status(o,'wallet_unavailable')end
   local rating=customerRating(o.company,now)
   local layout=info.layout or {};if layout.open==false then return status(o,'venue_closed')end;local quality=math.max(.6,math.min(1.4,tonumber(layout.multiplier)or 1))
   local batch=math.max(1,math.floor(policy.maxBatch*(.75+rating/200)*quality))
   local quantity=math.min(manual and 1 or n,batch,customer and customer.quantity or batch,cap-tonumber(used.used),math.floor(availableMoney(wallet)/price))
   if quantity<1 then return status(o,'no_demand')end
   local asset=need(V('SELECT SHA2(?,256)',{o.cursor_key}),'Counter ID unavailable')
   if S('SELECT id FROM frontier_market_specialty WHERE active_asset=?',{asset}) then return status(o,'purchase_pending')end
   local id=need(V('SELECT LOWER(UUID())'),'ID unavailable')
   local profile=manual and 'hospitality:waiting' or customer and ('restaurant:'..customer.id) or 'everyday customer'
   local snapshot=customer and json.encode({customerType=customer.id}) or '{}'
   local changed=U([[INSERT INTO frontier_market_specialty(id,company,seller_bank,region,category,asset_id,item_id,fixture_id,asset_snapshot,quantity,amount,buyer_bank,profile,mode,state,matched_at,deadline)
   VALUES(?,?,?,?,'commodity',?,?,?,?,?,?,?,?,'counter','pay',UTC_TIMESTAMP(),IF(?='hospitality:waiting',DATE_ADD(UTC_TIMESTAMP(),INTERVAL 240 SECOND),NULL))]],{id,o.company,info.bank,reg,asset,o.item_id,o.fixture_id,snapshot,quantity,price*quantity,wallet.id,profile,profile})
   if changed==1 and manual then
    local ok,placed=pcall(function()return B:MarketCounterVisit(o.fixture_id,o.company,id,o.item_id,true,customer and customer.id,quantity)end)
    if not ok or not placed then U("UPDATE frontier_market_specialty SET state='failed',issue='No available guest seat',completed_at=UTC_TIMESTAMP() WHERE id=? AND state='pay' AND profile='hospitality:waiting'",{id})end
   end
   if changed==1 then status(o,'purchase_pending',{ceiling=ceiling,region=reg,quantity=quantity})else status(o,'write_failed')end
  end
  local ok,e=pcall(match);if not ok then status(o,'market_error');print('[frontier_market/counter] '..tostring(e))end
 end
end
local recoveryCursor=''
local Scan=FrontierState and FrontierState.scan or Q
local Maintenance=FrontierState and FrontierState.maintenance or U
local function recover()
 Maintenance([[UPDATE frontier_market_specialty SET state='failed',issue='Customer left before service',completed_at=UTC_TIMESTAMP() WHERE state='pay' AND profile='hospitality:waiting' AND deadline<=UTC_TIMESTAMP()]])
 Maintenance([[UPDATE frontier_market_specialty SET state='refund',issue='Commission expired; NPC funds returning',reputation_delta=-5 WHERE state='commission' AND deadline<=UTC_TIMESTAMP()]])
 for _,o in ipairs(Scan([[SELECT * FROM frontier_market_specialty WHERE state IN ('pay','goods','settle','refund') AND NOT (state='pay' AND profile='hospitality:waiting') ORDER BY (id<=?),id LIMIT ?]],{recoveryCursor,P.recoveryBatch}) or {}) do
  recoveryCursor=o.id
  if o.state=='goods' then
   local ok,e
   if o.category=='horse' then
    if GetResourceState('frontier_horses')=='started' then ok,e=exports.frontier_horses:MarketSpecialtyHorseTake(o.id) else ok,e=false,'Stable unavailable' end
   else ok,e=I:MarketSpecialtyTake(o.id) end
   if ok then mark(o.id,'goods','settle')
   elseif e=='unavailable' or e=='not_found' then mark(o.id,'goods','refund','Listed asset was removed or changed')
   else note(o,e or 'Goods operation pending') end
  else
   local ok,e=E:MarketSpecialtyPayment(o.id,o.state)
   if ok then
    if o.state=='pay' then mark(o.id,'pay',o.mode=='commission' and 'commission' or 'goods')
    elseif o.state=='settle' then
     local changed=mark(o.id,'settle','done')
     if changed==1 and o.mode=='counter'then
      local sent,why=pcall(function()return B:MarketCounterVisit(o.fixture_id,o.company,o.id,o.item_id,false,(jsonObject(o.asset_snapshot)or {}).customerType,tonumber(o.quantity))end);if not sent then print('[frontier_market/customer] '..tostring(why))end
      if o.profile=='hospitality:served' and GetResourceState('frontier_character')=='started'then local v=jsonObject(o.asset_snapshot);if v and type(v.servedBy)=='string'then pcall(function()exports.frontier_character:QuestProgress(v.servedBy,'hospitality_serve')end)end end
     end
    else mark(o.id,'refund','failed',o.issue or 'Refunded') end
   elseif o.state=='pay' and e=='insufficient_funds' then mark(o.id,'pay','failed','NPC funds exhausted before reservation; relist')
   else note(o,e or 'Payment pending') end
  end
 end
end
MarketSpecialty={}
function MarketSpecialty.step(now,admin)
 if busy or (now<nextRecovery and now<nextMatch and (not admin or now<nextRead)) then return end
 busy=true
 local ok,e=pcall(function()
  if now>=nextRecovery then recover();nextRecovery=os.time()+P.recoverySeconds end
  if now>=nextMatch then
   local rows=need(Scan([[SELECT * FROM frontier_market_specialty WHERE state='open' ORDER BY (id<=?),id LIMIT ?]],{cursor,P.specialtyMatchBatch}),'Listings unavailable')
   for _,o in ipairs(rows) do cursor=o.id;tryMatch(o) end
   -- Retain existing player commissions, but do not generate simulated NPC boards.
   if MarketSimple then everyday(now)end
   -- Bound each pass; deterministic scheduling, no random missed scans.
   nextMatch=os.time()+math.max(30,C.specialty.pollSeconds)
  end
 end)
 busy=false
 if ok and admin and now>=nextRead then
  ok,e=pcall(function()
  overview={asOf=now,orders=need(Q([[SELECT id,company,region,category,item_id,quantity,amount,profile,mode,state,issue,reputation_delta FROM frontier_market_specialty ORDER BY created_at DESC LIMIT 50]]),'Specialty overview unavailable'),
   usage=need(Q([[SELECT region,category,SUM(quantity) AS units,SUM(amount) AS spend FROM frontier_market_specialty WHERE matched_at>=UTC_DATE() AND state IN ('pay','commission','goods','settle','done') GROUP BY region,category]]),'Specialty demand unavailable'),caps=C.specialty.caps}
  end)
  nextRead=os.time()+P.adminOverviewSeconds
 end
 if not ok then nextRecovery=os.time()+P.recoverySeconds;nextMatch=os.time()+C.specialty.pollSeconds;nextRead=os.time()+P.adminOverviewSeconds end
 if ok then lastError=nil else local msg=tostring(e);if msg~=lastError then print('[frontier_market/specialty] '..msg) end;lastError=msg end
end
function MarketSpecialty.overview()return {data=overview,issue=lastError and 'Specialty market delayed; check server console' or nil} end

exports('MarketSpecialtyAction',function(src,company,mode,d)
 if GetInvokingResource()~='frontier_business' or type(d)~='table' then return false,'Forbidden' end
 local a=({
 list={'specialtylist',{company,d.fixture,tostring(d.slot),tostring(d.price)}},
 horse={'specialtyhorse',{company,d.asset,tostring(d.price)}},
 accept={'specialtyaccept',{company,d.id}},
 fulfill={'specialtyfulfill',{company,d.id,d.fixture,tostring(d.slot)}},
 fulfillhorse={'specialtyfulfillhorse',{company,d.id,d.asset}},
 cancel={'specialtycancel',{d.id}}
 })[mode]
 if not a then return false,'Unknown action' end
 return handlers[a[1]](src,a[2])
end)
exports('MarketSpecialtyView',function(src,company)
 if GetInvokingResource()~='frontier_business' then return nil end
 local who=permission(src,company,false)
 local out={reputation=reputation(company),items={},horses={},board={},orders={}}
 -- View-scoped only: all mutations still perform fresh authorization.
 local auth={}
 local function authorized(category,fixture)
  local key=category..':'..fixture
  if auth[key]==nil then auth[key]=seller(company,category,fixture) or false end
  return auth[key] or nil
 end
 local rows=Q([[SELECT s.id,s.asset_id,s.item_id,s.category,s.region,s.amount,s.state,s.issue,s.mode,s.profile,s.quantity,r.min_quality,r.min_condition,TIMESTAMPDIFF(HOUR,UTC_TIMESTAMP(),s.deadline) AS hours_left
 FROM frontier_market_specialty s LEFT JOIN frontier_market_specialty_requests r ON r.id=s.id WHERE s.company=? ORDER BY (s.state IN ('open','pay','commission','goods','settle','refund')) DESC,s.created_at DESC LIMIT 80]],{company})
 out.orders=rows or {}
 local active={}
 for _,o in ipairs(out.orders) do if o.state=='open' or o.state=='pay' or o.state=='goods' or o.state=='settle' or o.state=='refund' then active[o.asset_id]=true end end
 if B:HasCompanyPermission(company,who,'stock') and B:HasCompanyPermission(company,who,'retrieve') then
  for _,f in ipairs(Q("SELECT id FROM fb_fixtures WHERE owner_type='company' AND owner_id=? AND kind='storage' ORDER BY id LIMIT 20",{company}) or {}) do
   local info=authorized('weapon',f.id) or authorized('tool',f.id)
   if info then
    local reg=region(info)
    local ok,items=I:MarketSpecialtyStock(f.id)
    if ok then for _,r in ipairs(items) do
     local m=jsonObject(r.metadata);local cat=m and R.category(r.item,m)
     if cat and not active[r.instance] and authorized(cat,f.id) and #out.items<60 then
      local quote,profile=R.quote(cat,r.item,m,reg)
      out.items[#out.items+1]={name=m.customName or r.item,item=r.item,slot=r.slot,fixture=f.id,region=reg,category=cat,quality=m.quality,quote=quote,profile=profile}
     end
    end end
   end
  end
 end
 if authorized('horse','') and GetResourceState('frontier_horses')=='started' then
  for _,h in ipairs(Q("SELECT id,name FROM frontier_horses WHERE owner_type='company' AND owner_id=? AND status='stored' ORDER BY name LIMIT 25",{company}) or {}) do
   if not active[h.id] then
    local ok,r=exports.frontier_horses:MarketSpecialtyHorse(company,h.id)
    if ok then local reg=horseRegion(r.stable);if reg then
     local q,p=R.quote('horse',r.model,jsonObject(r.record),reg)
     out.horses[#out.horses+1]={id=h.id,name=h.name,region=reg,quote=q,profile=p}
    end end
   end
  end
 end
 local seen={}
 for _,r in ipairs(Q([[SELECT r.*,IF(r.batch_id='',1,(SELECT COUNT(*) FROM frontier_market_specialty_requests b WHERE b.batch_id=r.batch_id)) AS units,TIMESTAMPDIFF(HOUR,UTC_TIMESTAMP(),r.expires_at) AS hours_left
 FROM frontier_market_specialty_requests r LEFT JOIN frontier_market_specialty s ON s.id=r.id WHERE r.expires_at>UTC_TIMESTAMP() AND s.id IS NULL ORDER BY r.request_day DESC,r.region,r.category,r.slot_no LIMIT 150]]) or {}) do
  if (r.batch_id=='' or not seen[r.batch_id]) and authorized(r.category,'') then
   seen[r.batch_id]=true;out.board[#out.board+1]=r
  end
 end
 return out
end)

-- On-demand read-only information, no new polling or financial side effects.
exports('CounterMarketStatus',function(fid,items,layout)
 if GetInvokingResource()~='frontier_business' or type(fid)~='string' or type(items)~='table'then return {}end
 local out={}
 for item in pairs(items)do
  local p=C.products[item];local h=C.harbour.items[item]
  local cached=counterStatus[fid..':'..item]
  out[item]={code=cached and cached.code or 'awaiting_scan',at=cached and cached.at or nil,
   ceiling=p and R.counterCeiling(p,h,C.specialty.everyday,layout)or nil,reference=p and p.base or nil}
 end
 return out
end)
