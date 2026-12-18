local C,R=ShopConfig,ShopRules
local E='frontier_shops:'
local inv,eco,core=exports.frontier_inventory,exports.frontier_economy,exports.frontier_core
local Q,S,U,V=MySQL.query.await,MySQL.single.await,MySQL.update.await,MySQL.scalar.await
local ready,busy=false,false
local sessions,last={},{}
local integrationWarnings={}
local function optional(resource,method,call)
 if GetResourceState(resource)~='started' then return false,resource..' is not started' end
 local ok,success,result=pcall(call)
 if ok and success then return true,result end
 local why=tostring(ok and result or success)
 local key=resource..':'..method
 if not integrationWarnings[key] or GetGameTimer()-integrationWarnings[key]>30000 then
  integrationWarnings[key]=GetGameTimer()
  print(('[frontier_shops] Optional integration %s unavailable: %s. Update/restart %s.'):format(key,why,resource))
 end
 return false,why
end
local function cid(src) return core:GetPlayerCharacterId(src) end
local function need(ok,msg) if not ok then error(msg,0) end return ok end
local function msg(src,m) TriggerClientEvent(E..'notice',src,tostring(m)) end
local function uuid() return V('SELECT LOWER(UUID())') end
local function position(src) local ok,p=inv:ShopPosition(src);if ok then return p end end
local function underRaid(site)
 if GetResourceState('frontier_outlaw')~='started' then return false end
 local ok,on=pcall(function()local id=site=='stdenis' and 'saintdenis' or site;return exports.frontier_outlaw:IsStoreUnderRaid(id) or exports.frontier_outlaw:IsNpcThreatened(id)end)
 return ok and on==true
end
local function valid(src,v)
 return v and cid(src)==v.character and not underRaid(v.site) and R.near(position(src),C.sites[v.site],C.reach)
end
local function nearGeneral(src)
 local p=position(src)
 for _,site in pairs(C.sites) do if site.kind=='general' and R.near(p,site,C.reach) then return true end end
 return false
end
exports('NearGeneralStore',function(src)
 return GetInvokingResource()=='frontier_farming' and nearGeneral(src)
end)
local function available(site)
 local out,sourceCatalog={},{}
 local kind=C.sites[site].kind
 for id,d in pairs(C.catalogs[kind]) do sourceCatalog[id]=d end
 if kind=='general' then
  if GetResourceState('frontier_property')=='started' then
   local ok,items=optional('frontier_property','ShopCatalog',function() return exports.frontier_property:ShopCatalog() end)
   if ok then for id,d in pairs(items) do if not sourceCatalog[id] then sourceCatalog[id]=d end end end
  end
  if GetResourceState('frontier_farming')=='started' then
   local ok,items=optional('frontier_farming','ShopSupplies',function() return exports.frontier_farming:ShopSupplies() end)
   if ok then for id,d in pairs(items) do sourceCatalog[id]=d end end
  end
 end
 for id,d in pairs(sourceCatalog) do
  local ok,def=inv:ShopDefinition(id)
  if ok then
   local w=FrontierWeaponRules.models[id]
   local spec=w and {capacity=w.capacity,slot=w.slot==2 and 'Sidearm' or 'Primary',ammo=FrontierWeaponRules.ammunition[w.ammo].name} or nil
   out[id]={id=id,name=d.name,description=def.description,grams=def.grams,maxStack=def.maxStack,category=d.category,buy=d.buy,sell=d.sell,icon=d.icon,spec=spec}
  end
 end
 local managed=C.marketPilot and C.marketPilot[site]
 if managed then
  local ok,live=optional('frontier_market','GetRetailCatalog',function()return exports.frontier_market:GetRetailCatalog(site) end)
  for id in pairs(managed) do
   local d=out[id]
   if d then
    local v=ok and live[id]
    d.market=true;d.stock=v and v.stock or 0;d.marketUnavailable=not v
    d.buy=d.buy and (v and v.price or d.buy) or nil
    -- Direct replenishment opportunity instead of NPC procurement contracts.
    d.sell=v and v.buyback or nil;d.buybackSpace=v and v.buybackSpace or 0
   end
  end
 end
 return out
end
local function view(src,v)
 if sessions[src]~=v or not valid(src,v) then sessions[src]=nil;TriggerClientEvent(E..'close',src);return end
 local ok,accounts=eco:GetCharacterAccounts(src);need(ok and accounts.characterId==v.character,'Cash account unavailable.')
 local ok2,bag=inv:GetInventory(src);need(ok2,'Inventory unavailable.')
 local counts={};for _,e in pairs(bag.slots or {}) do counts[e.item]=(counts[e.item] or 0)+e.quantity end
 local catalog=available(v.site)
 local list={};for id,d in pairs(catalog) do d.owned=counts[id] or 0;list[#list+1]=d end
 table.sort(list,function(a,b)return a.category==b.category and a.name<b.name or a.category<b.category end)
 local orders=Q("SELECT `id`,`mode`,`state`,`total`,`lines` AS basket_json,`issue`,`receipt`,`created` FROM `frontier_shops_orders` WHERE `character_id`=? ORDER BY `created` DESC,`id` DESC LIMIT 40",{v.character})
 for _,o in ipairs(orders) do o.lines=json.decode(o.basket_json);o.basket_json=nil end
 local farm,farmUnavailable=false,false
 if C.sites[v.site].kind=='general' then
  local ok,d=optional('frontier_farming','ShopFarmData',function() return exports.frontier_farming:ShopFarmData(src) end)
  if ok then farm=d else farmUnavailable=true end
 end
 v.farmAvailable=farm~=false
 v.ticket=uuid()
 v.marketPrices={};v.marketBuybacks={}
 for id,d in pairs(catalog) do if d.market and not d.marketUnavailable then v.marketPrices[id]=d.buy;v.marketBuybacks[id]=d.sell end end
 if sessions[src]==v and valid(src,v) then TriggerClientEvent(E..'view',src,{ticket=v.ticket,shop=C.sites[v.site].name,kind=C.types[C.sites[v.site].kind],cash=accounts.cash.balance_minor,weight=bag.weight,weightLimit=bag.weightLimit,catalog=list,orders=orders,farm=farm,farmUnavailable=farmUnavailable,maxQuantity=C.maxQuantity}) end
end
local function state(id,old,new,issue)
 return U('UPDATE frontier_shops_orders SET state=?,issue=? WHERE id=? AND state=?',{new,issue or '',id,old})==1
end
local function options(o,op) return {key='shops:'..o.id..':'..op,reason='Frontier shop '..op,reference=o.id} end
local function definite(e) return ({slots=true,weight=true,capacity=true,quantity=true,insufficient_stock=true,invalid_item=true,invalid_request=true,forbidden=true,invalid_metadata=true})[e]==true end
local function progress(o)
 local amount,account=tonumber(o.total),tonumber(o.account)
 if o.state=='market' then
  local ok,r=optional('frontier_market','ProcessPlayerRetail',function()return exports.frontier_market:ProcessPlayerRetail(o.id) end)
  if not ok then return false,r end
  if r.state=='done' or r.state=='failed' then
   U("UPDATE frontier_shops_orders SET state=?,receipt=?,issue=? WHERE id=? AND state='market'",{r.state,r.receipt or '',r.issue or '',o.id})
  else return false,'Market checkout pending' end
 elseif o.state=='debit' then
  local ok,r=eco:DebitAccount(account,amount,options(o,'purchase'))
  if ok then U("UPDATE frontier_shops_orders SET state='grant',receipt=?,issue='' WHERE id=? AND state='debit'",{r.operationId,o.id})
  elseif r=='insufficient_funds' or definite(r) or r=='invalid_account' or r=='invalid_amount' then state(o.id,'debit','failed',r)
  else return false,r end
 elseif o.state=='grant' then
  local ok,r=inv:ShopBasket(o.character_id,o.id,'grant',o.lines)
  if ok then state(o.id,'grant','done')
  elseif definite(r) then state(o.id,'grant','refund',r)
  else return false,r end
 elseif o.state=='refund' then
  local ok,r=eco:CreditAccount(account,amount,options(o,'refund'))
  if not ok then return false,r end
  U("UPDATE frontier_shops_orders SET state='failed',receipt=? WHERE id=? AND state='refund'",{r.operationId,o.id})
 elseif o.state=='take' then
  local lines=json.decode(o.lines)
  local managed=lines and lines[1] and lines[1].marketSale==true
  local ok,r
  if managed then
   if GetResourceState('frontier_market')~='started' then return false,'Market settlement pending' end
   ok,r=exports.frontier_market:ProcessPlayerSale(o.id)
  else ok,r=inv:ShopBasket(o.character_id,o.id,'take',o.lines) end
  if ok then state(o.id,'take','credit')
  elseif definite(r) then state(o.id,'take','failed',r)
  else return false,r end
 elseif o.state=='credit' then
  local ok,r=eco:CreditAccount(account,amount,options(o,'sale'))
  if not ok then return false,r end
  U("UPDATE frontier_shops_orders SET state='done',receipt=? WHERE id=? AND state='credit'",{r.operationId,o.id})
 end
 return true
end
local function advance(id)
 for i=1,4 do
  local o=S('SELECT * FROM frontier_shops_orders WHERE id=?',{id})
  if not o or o.state=='done' or o.state=='failed' then return o end
  local ok,why=progress(o);if not ok then print('[frontier_shops] Pending '..id..': '..tostring(why));return o end
 end
 return S('SELECT * FROM frontier_shops_orders WHERE id=?',{id})
end
local function run(src,fn)
 if not ready then return msg(src,'Shop is not ready. Check server startup.') end
 if busy then return msg(src,'Shop is busy. Try again shortly.') end
 local t=GetGameTimer();if last[src] and t-last[src]<250 then return end;last[src]=t
 busy=true;local ok,err=pcall(fn);busy=false
 if not ok then print('[frontier_shops] '..tostring(err));msg(src,tostring(err)) end
end
RegisterNetEvent(E..'open',function(site)
 local src=source;run(src,function()
  need(type(site)=='string' and C.sites[site],'Unknown shop.')
  need(not underRaid(site),'Shop is temporarily closed due to threats.')
  local character=need(cid(src),'Load a character first.')
  local v={site=site,character=character};need(valid(src,v),'Move closer to the shop counter.')
  sessions[src]=v;view(src,v)
 if C.sites[site].kind=='general' then if GetResourceState('frontier_character')=='started' then pcall(function()exports.frontier_character:QuestProgress(character,'shop_visit')end)end end
 end)
end)
RegisterNetEvent(E..'close',function(ticket)
 local v=sessions[source];if v and v.ticket==ticket then sessions[source]=nil end
end)
RegisterNetEvent(E..'refresh',function(ticket)
 local src=source;run(src,function()local v=sessions[src];need(v and v.ticket==ticket and valid(src,v),'Shop session expired.');view(src,v) end)
end)
RegisterNetEvent(E..'checkout',function(ticket,mode,lines)
 local src=source;run(src,function()
  local v=sessions[src];need(v and v.ticket==ticket and valid(src,v),'Shop session expired.')
  -- Farm orders can only use tickets issued with a working integration.
  if v.farmAvailable then need(not S('SELECT id FROM ff_orders WHERE id=?',{(ticket:gsub('-',''))}),'This ticket already has a farm delivery. Refresh.') end
  local previous=S('SELECT id FROM frontier_shops_orders WHERE id=? AND character_id=?',{ticket,v.character})
  if previous then advance(ticket);msg(src,'Existing transaction recovered. See receipts.');view(src,v);return end
  local catalog=available(v.site)
  local normalized,total=R.basket(catalog,mode,lines,C);need(normalized,total)
  local managed,legacy=false,false
  for _,line in ipairs(normalized) do
   local d=catalog[line.id]
   if d.market then
    managed=true;need(not d.marketUnavailable and (mode=='buy' and line.quantity<=d.stock or mode=='sell' and d.sell and line.quantity<=d.buybackSpace),'Shop stock or demand changed. Refresh or try later.')
    if (mode=='buy' and (not v.marketPrices or v.marketPrices[line.id]~=d.buy)) or (mode=='sell' and (not v.marketBuybacks or v.marketBuybacks[line.id]~=d.sell)) then
     msg(src,'Market price changed. Review the refreshed basket before confirming again.');view(src,v);return
    end
    -- This is the server-verified price, never a client-supplied value.
    line.unitMinor=mode=='buy' and d.buy or d.sell
    if mode=='sell' then line.marketSale=true end
   else legacy=true end
  end
  need(not (managed and legacy),'Buy market-stock goods in a separate basket for this pilot.')
  local ok,a=eco:GetCharacterAccounts(src);need(ok and a.characterId==v.character,'Cash unavailable.')
  if mode=='buy' then need(a.cash.balance_minor>=total,'Not enough cash.') end
  local payload=json.encode(normalized)
  local checked,why=inv:ShopBasket(v.character,ticket,mode=='buy' and 'previewGrant' or 'previewTake',payload);need(checked,why=='weight' and 'Satchel too heavy.' or why=='slots' and 'Not enough satchel slots.' or why=='insufficient_stock' and 'Not enough goods in your satchel.' or tostring(why))
  need(valid(src,v),'Move closer to the shop.')
  U([[INSERT INTO frontier_shops_orders(id,character_id,shop,mode,state,account,total,`lines`,created)
   VALUES(?,?,?,?,?,?,?,?,?) ON DUPLICATE KEY UPDATE id=id]],{ticket,v.character,v.site,mode,managed and mode=='buy' and 'market' or (mode=='buy' and 'debit' or 'take'),a.cash.id,total,payload,os.time()})
  local o=advance(ticket)
  if o and o.state=='done' then msg(src,mode=='buy' and 'Purchase complete. Goods are in your satchel.' or 'Sale complete. You received cash.')
  elseif o and o.state=='failed' then msg(src,'Transaction failed or refunded: '..tostring(o.issue))
  else msg(src,'Transaction saved. It will finish automatically; check receipts.') end
  view(src,v)
 end)
end)
RegisterNetEvent(E..'farmOrder',function(ticket,d)
 local src=source;run(src,function()
  local v=sessions[src];need(v and v.ticket==ticket and valid(src,v) and C.sites[v.site].kind=='general','Shop session expired.')
  need(v.farmAvailable and GetResourceState('frontier_farming')=='started','Agricultural deliveries unavailable. Refresh the shop after farming has started.')
  need(type(d)=='table' and type(d.item)=='string' and type(d.facility)=='string','Select goods and destination.')
  need(not S('SELECT id FROM frontier_shops_orders WHERE id=?',{ticket}),'This ticket already has a retail order. Refresh.')
  local called,ok,message=pcall(function() return exports.frontier_farming:ShopFarmOrder(src,d,(ticket:gsub('-',''))) end)
  if not called then print('[frontier_shops] Farm delivery unavailable: '..tostring(ok));msg(src,'Farm delivery unavailable. Refresh and check pending orders before retrying.');return end
  msg(src,message or (ok and 'Farm order accepted.' or 'Farm order failed.'))
  view(src,v)
 end)
end)
AddEventHandler('playerDropped',function()sessions[source]=nil;last[source]=nil end)
MySQL.ready(function()
 local ok,err=pcall(function() S('SELECT `id`,`character_id`,`mode`,`state`,`total`,`lines`,`issue`,`receipt`,`created` FROM `frontier_shops_orders` LIMIT 1') end)
 if not ok then print('[frontier_shops] Apply sql/001_shops.sql: '..tostring(err));return end
 ready=true;print('[frontier_shops] Ready — unified general stores / safe integration v1.2')
 CreateThread(function()
  while true do
   Wait(5000)
   if not busy then
    busy=true
    local good,e=pcall(function()
     for _,o in ipairs((FrontierState and FrontierState.scan or Q)("SELECT id FROM frontier_shops_orders WHERE state IN ('debit','grant','refund','take','credit','market') ORDER BY created LIMIT 30")) do advance(o.id) end
    end)
    busy=false;if not good then print('[frontier_shops] Recovery: '..tostring(e)) end
   end
  end
 end)
end)
