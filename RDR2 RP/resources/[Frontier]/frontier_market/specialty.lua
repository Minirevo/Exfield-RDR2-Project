-- Phase 7A. Passive, individual-item NPC sales; seller opt-in required.
local C,R=MarketConfig,MarketSpecialtyRules
local Q,S,U,V=MySQL.query.await,MySQL.single.await,MySQL.update.await,MySQL.scalar.await
local E,B,I=exports.frontier_economy,exports.frontier_business,exports.frontier_inventory
local nextMatch,nextRead,cursor,overview,lastError=0,0,'',nil,nil
local busy=false
local anchors={
 valentine={-325,804},saint_denis={2511,-1457},blackwater={-876,-1365},rhodes={1433,-1295},
 annesburg={2789,1343},strawberry={-1817,-562},tumbleweed={-5514,-3042}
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
 TriggerClientEvent('chat:addMessage',src,{color={235,209,163},args={'Specialty Market',tostring(msg)}})
end
local function need(v,msg)if not v then error(msg or 'Unavailable',0) end;return v end
local function permission(src,company,stock)
 local who=exports.frontier_core:GetPlayerCharacterId(src)
 need(who and uid(company,32) and #company==32,'Invalid company or character')
 need(B:HasCompanyPermission(company,who,'trade'),'Company trade permission required')
 if stock then need(B:HasCompanyPermission(company,who,'stock'),'Company stock permission required') end
 return who
end
local function amount(v)
 local n=tonumber(v);need(n and n%1==0 and n>=1 and n<=250000,'Enter price as whole cents (1–250000)')
 return n
end
local function seller(company,category,fixture)
 return B:MarketSpecialtySeller(company,category,fixture)
end
local function guarded(src,fn)
 if src==0 then return end
 if busy then return say(src,'Market busy, try again shortly.') end
 busy=true
 local ok,e=pcall(fn);busy=false
 if not ok then say(src,tostring(e));print('[frontier_market/specialty] '..tostring(e)) end
end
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
RegisterCommand('specialtystock',function(src,args)guarded(src,function()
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
RegisterCommand('specialtylist',function(src,args)guarded(src,function()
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
RegisterCommand('specialtyhorses',function(src,args)guarded(src,function()
 local company=args[1];permission(src,company,false);need(seller(company,'horse',''),'Agriculture or commerce licence required')
 for _,h in ipairs(Q("SELECT id,name,model,stable,status FROM frontier_horses WHERE owner_type='company' AND owner_id=? AND status='stored' ORDER BY name LIMIT 25",{company}) or {}) do
  local ok,r=exports.frontier_horses:MarketSpecialtyHorse(company,h.id)
  if ok then local m=jsonObject(r.record);local reg=horseRegion(r.stable);local q,p=R.quote('horse',r.model,m,reg)
   say(src,('%s | %s | %s | %s'):format(h.name,h.id,h.stable,q and ('$%.2f'):format(q/100) or p))
  end
 end
end)end,false)
RegisterCommand('specialtyhorse',function(src,args)guarded(src,function()
 local company,asset=args[1],args[2]
 permission(src,company,false);need(uid(asset,32),'Usage: /specialtyhorse <company id> <horse id> <price cents>')
 local price=amount(args[3]);local info=need(seller(company,'horse',''),'Agriculture or commerce licence required')
 local ok,h=exports.frontier_horses:MarketSpecialtyHorse(company,asset);need(ok,h)
 local reg=need(horseRegion(h.stable),'Stable not in a supported region')
 local q,p=R.quote('horse',h.model,jsonObject(h.record),reg)
 local id=insert(company,info,'horse',reg,h.id,h.model,'',h.record,h.updated,price)
 say(src,('Listed %s for $%.2f. %s | %s'):format(h.name,price/100,q and ('Current NPC valuation $%.2f'):format(q/100) or p,id))
end)end,false)
RegisterCommand('specialtyoffers',function(src,args)guarded(src,function()
 local company=args[1];permission(src,company,false)
 local rows=Q([[SELECT id,item_id,amount,state,issue,region,profile FROM frontier_market_specialty WHERE company=? ORDER BY created_at DESC LIMIT 20]],{company})
 for _,r in ipairs(rows or {}) do say(src,('%s | %s | $%.2f | %s | %s'):format(r.id,r.item_id,tonumber(r.amount)/100,r.state,r.issue or r.profile or r.region)) end
 if not rows or #rows==0 then say(src,'No specialty listings yet.') end
end)end,false)
RegisterCommand('specialtycancel',function(src,args)guarded(src,function()
 local id=args[1];need(uid(id,36) and #id==36,'Usage: /specialtycancel <listing id>')
 local o=need(S('SELECT company,state FROM frontier_market_specialty WHERE id=?',{id}),'Listing not found')
 permission(src,o.company,false);need(o.state=='open','Only unmatched listings can be cancelled')
 need(U("UPDATE frontier_market_specialty SET state='cancelled',completed_at=UTC_TIMESTAMP() WHERE id=? AND state='open'",{id})==1,'Listing already matched')
 say(src,'Listing cancelled. Goods remain in your ownership.')
end)end,false)
local function mark(id,old,new,issue)
 return U([[UPDATE frontier_market_specialty SET state=?,issue=NULLIF(?,''),completed_at=IF(? IN ('done','failed'),UTC_TIMESTAMP(),completed_at) WHERE id=? AND state=?]],{new,issue or '',new,id,old})
end
local function note(o,issue)
 if o.issue~=issue then U('UPDATE frontier_market_specialty SET issue=? WHERE id=? AND state=?',{tostring(issue):sub(1,200),o.id,o.state}) end
end
local function usage(o)
 return S([[SELECT COUNT(*) AS used,COALESCE(SUM(item_id=?),0) AS identical,COALESCE(SUM(amount),0) AS spend
 FROM frontier_market_specialty WHERE region=? AND category=? AND matched_at>=UTC_DATE()
 AND state IN ('pay','goods','settle','done')]],{o.item_id,o.region,o.category})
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
 local wallet=S([[SELECT id,balance_minor FROM frontier_economy_accounts WHERE owner_type='market_population' AND owner_id=? AND account_type='bank' AND currency='USD']],{o.region})
 if not wallet or tonumber(wallet.balance_minor)<tonumber(o.amount) then return note(o,'NPC population budget insufficient') end
 U([[UPDATE frontier_market_specialty SET state='pay',buyer_bank=?,profile=?,matched_at=UTC_TIMESTAMP(),issue=NULL WHERE id=? AND state='open']],{wallet.id,profile,o.id})
end
local function recover()
 for _,o in ipairs(Q([[SELECT * FROM frontier_market_specialty WHERE state IN ('pay','goods','settle','refund') ORDER BY matched_at,id LIMIT 30]]) or {}) do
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
    if o.state=='pay' then mark(o.id,'pay','goods')
    elseif o.state=='settle' then mark(o.id,'settle','done')
    else mark(o.id,'refund','failed',o.issue or 'Refunded') end
   elseif o.state=='pay' and e=='insufficient_funds' then mark(o.id,'pay','failed','NPC funds exhausted before reservation; relist')
   else note(o,e or 'Payment pending') end
  end
 end
end
MarketSpecialty={}
function MarketSpecialty.step(now)
 if busy or now<nextRead then return end
 nextRead=now+5;busy=true
 local ok,e=pcall(function()
  recover()
  if now>=nextMatch then
   nextMatch=now+C.specialty.pollSeconds
   local rows=need(Q([[SELECT * FROM frontier_market_specialty WHERE state='open' ORDER BY (id<=?),id LIMIT 20]],{cursor}),'Listings unavailable')
   for _,o in ipairs(rows) do cursor=o.id;tryMatch(o) end
  end
  overview={asOf=now,orders=need(Q([[SELECT id,company,region,category,item_id,amount,profile,state,issue FROM frontier_market_specialty ORDER BY created_at DESC LIMIT 50]]),'Specialty overview unavailable'),
   usage=need(Q([[SELECT region,category,COUNT(*) AS units,SUM(amount) AS spend FROM frontier_market_specialty WHERE matched_at>=UTC_DATE() AND state IN ('pay','goods','settle','done') GROUP BY region,category]]),'Specialty demand unavailable'),caps=C.specialty.caps}
 end)
 busy=false
 if ok then lastError=nil else local msg=tostring(e);if msg~=lastError then print('[frontier_market/specialty] '..msg) end;lastError=msg end
end
function MarketSpecialty.overview()return {data=overview,issue=lastError and 'Specialty market delayed; check server console' or nil} end
