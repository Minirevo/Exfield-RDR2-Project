-- No generic trust grant for Market. Only the dedicated operations below.
local function caller()return GetInvokingResource()=='frontier_market' end
local function id(s)return type(s)=='string' and #s<=48 and s:match('^[a-z0-9_]+$') end
local function uuid(s)return type(s)=='string' and #s==36 and s:match('^[a-f0-9-]+$') end
local function box(merchant)
 if not id(merchant) then return false,'invalid_request' end
 local ok,m=Inventory.Db('scalar','SELECT id FROM frontier_market_merchants WHERE id=?',{merchant})
 if not ok then return false,m end
 if m~=merchant then return false,'forbidden' end
 local loaded,b=Inventory.Load('mkt_'..merchant)
 if loaded or b~='not_found' then return loaded,b end
 local ready,e=Inventory.Ensure('mkt_'..merchant,'storage',200,100000000)
 if not ready then return false,e end
 return Inventory.Load('mkt_'..merchant)
end
exports('MarketStock',function(merchant)
 if not caller() then return false,'forbidden' end
 if not id(merchant) then return false,'invalid_request' end
 -- A stock overview never creates or locks an existing container.
 local ok,rows=Inventory.Db('query',[[SELECT m.id,c.id AS container,s.item_id,SUM(s.quantity-s.reserved) AS quantity
 FROM frontier_market_merchants m LEFT JOIN frontier_inventory_containers c ON c.id=?
 LEFT JOIN frontier_stock_quantities s ON s.container_id=c.id
 WHERE m.id=? GROUP BY m.id,c.id,s.item_id]],{'mkt_'..merchant,merchant})
 if not ok then return false,rows end
 if not rows[1] then return false,'forbidden' end
 if not rows[1].container then
  local loaded,b=box(merchant);if not loaded then return false,b end
  local out={};for _,s in pairs(b.slots) do out[s.item]=(out[s.item] or 0)+s.quantity end;return true,out
 end
 local out={};for _,r in ipairs(rows) do if r.item_id then out[r.item_id]=tonumber(r.quantity) end end
 return true,out
end)
exports('MarketSeed',function(merchant,item,n)
 if not caller() or not id(item) or not Inventory.Int(n,100) then return false,'forbidden' end
 local ok,b=box(merchant);if not ok then return false,b end
 local d=Inventory.items[item];if not d or not d.stackable or not d.transfer or not d.store then return false,'invalid_item' end
 local key='market:seed:'..merchant..':'..item
 local actor='resource:frontier_market'
 -- Quantity is bound to the persisted initial seed intent; do not change after rollout.
 local fp=json.encode({merchant,item,n})
 local checked,replay=Inventory.Replay(key,actor,fp);if not checked then return false,replay end
 if replay then return true,key end
 return Inventory.Change({key=key,actor=actor,fingerprint=fp},b,true,item,n)
end)
-- One-time stock buffer. No recurring free restock.
exports('MarketBufferStock',function(merchant,item)
 if not caller() or not id(merchant) or not id(item) then return false,'forbidden' end
 local known,row=Inventory.Db('single',[[SELECT quantity,state FROM frontier_market_stock_buffer WHERE merchant=? AND item_id=?]],{merchant,item})
 if not known then return false,row end
 if not row then return false,'invalid_request' end
 local n=tonumber(row.quantity)
 if not Inventory.Int(n,1000) then return false,'invalid_request' end
 local key='market:buffer:v1:'..merchant..':'..item
 local actor='resource:frontier_market'
 local fp=json.encode({merchant,item,n})
 local checked,replay=Inventory.Replay(key,actor,fp);if not checked then return false,replay end
 if replay then return true,key end
 if row.state~='pending' then return false,'missing_receipt' end
 local d=Inventory.items[item];if not d or not d.stackable or not d.transfer or not d.store then return false,'invalid_item' end
 local ok,b=box(merchant);if not ok then return false,b end
 return Inventory.Change({key=key,actor=actor,fingerprint=fp},b,true,item,n)
end)
exports('MarketDeliverRetail',function(order)
 if not caller() or not uuid(order) then return false,'forbidden' end
 local ok,o=Inventory.Db('single',"SELECT * FROM frontier_market_retail WHERE id=? AND state IN ('goods','settle','done')",{order})
 if not ok then return false,o end
 if not o then return false,'invalid_request' end
 local key='market:retail:'..order..':goods'
 local actor='resource:frontier_market'
 local fp=json.encode({order,o.merchant,o.payer_type,o.payer_id,o.lines})
 local known,replay=Inventory.Replay(key,actor,fp);if not known then return false,replay end
 if replay then return true,key end
 local stock,player
 if o.payer_type=='character' then
  if not o.payer_id:match('^f_[a-f0-9]+$') then return false,'forbidden' end
  local paid,receipt=Inventory.Db('scalar',[[SELECT id FROM frontier_economy_operations WHERE actor='market:commerce' AND request_key=? AND completed=1]],{'market:retail:'..order..':pay'})
  if not paid or not receipt then return false,'missing_payment' end
  ok,player=Inventory.Load('p_'..o.payer_id);if not ok then return false,player end
 elseif o.payer_type=='market_population' then
  -- Pre-cutover NPC orders may finish from their legacy physical stock.
  ok,stock=box(o.merchant);if not ok then return false,stock end
 else return false,'forbidden' end
 local lines=json.decode(o.lines);if type(lines)~='table' or #lines<1 or #lines>20 then return false,'invalid_request' end
 for _,line in ipairs(lines) do
  if not id(line.id) or not Inventory.Int(line.quantity,100) then return false,'invalid_request' end
  if player then
   local d=Inventory.items[line.id];if not d or not d.stackable or not d.store or not d.transfer then return false,'invalid_item' end
   local placed,e=Inventory.Place(player,{item=line.id,quantity=line.quantity,metadata=d.metadata});if not placed then return false,e end
  else
  local left=line.quantity
  for slot=1,stock.slot_limit do
   local s=stock.slots[slot]
   if s and s.item==line.id and not Inventory.IsDepartmentSupply(s) then
    local chunk=math.min(left,s.quantity)
    local taken,value=Inventory.Take(stock,slot,chunk);if not taken then return false,value end
    if player then local placed,e=Inventory.Place(player,value);if not placed then return false,e end end
    left=left-chunk;if left==0 then break end
   end
  end
  if left>0 then return false,'insufficient_stock' end
  end
 end
 if player then return Inventory.Commit(key,actor,fp,player) end
 return Inventory.Commit(key,actor,fp,stock)
end)

-- A real player sale fills independent NPC stock and removes the goods in
-- one revision-checked transaction. Payment is handled by the existing shop
-- order journal only after this receipt succeeds.
exports('MarketRetailSale',function(order,merchant,caps)
 if not caller() or not uuid(order) or not id(merchant) or type(caps)~='table' then return false,'forbidden' end
 local ok,o=Inventory.Db('single',[[SELECT s.* FROM frontier_shops_orders s JOIN frontier_market_merchants m ON m.id=? AND m.enabled=1 AND m.kind='retail' WHERE s.id=? AND s.mode='sell' AND s.state IN ('take','credit','done')]],{merchant,order})
 if not ok or not o then return false,ok and 'invalid_request' or o end
 local key='market:sale:'..order;local actor='resource:frontier_market'
 local fp=json.encode({order,merchant,o.character_id,o.lines})
 local verified,replay=Inventory.Replay(key,actor,fp);if not verified then return false,replay end;if replay then return true,key end
 if o.state~='take' then return false,'missing_receipt' end
 local lines=json.decode(o.lines)
 if type(lines)~='table' or #lines<1 or #lines>20 then return false,'invalid_request' end
 local player;ok,player=Inventory.Load('p_'..o.character_id);if not ok then return false,player end
 local seen={}
 for _,l in ipairs(lines)do
  local cap=caps[l.id];local d=Inventory.items[l.id]
  if l.marketSale~=true or seen[l.id] or not Inventory.Int(l.quantity,100) or not Inventory.Int(cap,1000) or not d or not d.stackable or not d.transfer or not d.store then return false,'invalid_request' end
  seen[l.id]=true
  local left=l.quantity
  for slot=1,player.slot_limit do
   local s=player.slots[slot]
   if s and s.item==l.id and s.metadata==d.metadata and not Inventory.IsDepartmentSupply(s) then
    local count=math.min(left,s.quantity);local taken,v=Inventory.Take(player,slot,count);if not taken then return false,v end
    left=left-count;if left==0 then break end
   end
  end
  if left>0 then return false,'insufficient_stock' end
 end
 return Inventory.Commit(key,actor,fp,player)
end)

-- Production converts inputs and output in the same atomic inventory revision.
exports('MarketManufacture',function(job)
 if not caller() or not uuid(job) then return false,'forbidden' end
 local ok,r=Inventory.Db('single',"SELECT * FROM frontier_market_manufacture WHERE id=? AND state IN ('pending','done')",{job})
 if not ok then return false,r end
 if not r then return false,'invalid_request' end
 local key='market:manufacture:'..job
 local actor='resource:frontier_market'
 local fp=json.encode({r.merchant,r.inputs_json,r.item_id,tonumber(r.quantity)})
 local checked,replay=Inventory.Replay(key,actor,fp)
 if not checked then return false,replay end
 if replay then return true,key end
 local b;ok,b=box(r.merchant);if not ok then return false,b end
 local valid,inputs=pcall(json.decode,r.inputs_json)
 local count=tonumber(r.quantity)
 local d=Inventory.items[r.item_id]
 if not valid or type(inputs)~='table' or not d or not d.stackable or not d.store or not Inventory.Int(count,100) then return false,'invalid_request' end
 local hasInput=false
 for item,n in pairs(inputs) do
  hasInput=true
  if not id(item) or not Inventory.Int(n,100) or item==r.item_id then return false,'invalid_request' end
  local left=n
  for slot=1,b.slot_limit do
   local s=b.slots[slot]
   if s and s.item==item and not Inventory.IsDepartmentSupply(s) then
    local chunk=math.min(left,s.quantity)
    local taken,e=Inventory.Take(b,slot,chunk);if not taken then return false,e end
    left=left-chunk;if left==0 then break end
   end
  end
  if left>0 then return false,'insufficient_stock' end
 end
 if not hasInput then return false,'invalid_request' end
 local placed,e=Inventory.Place(b,{item=r.item_id,quantity=count,metadata=d.metadata})
 if not placed then return false,e end
 return Inventory.Commit(key,actor,fp,b)
end)
-- NPC supply enters the same trade delivery box used by player contracts.
-- Imported goods are created only against a real locked, funded request.
exports('ReserveMarketSupply',function(delivery)
 if GetInvokingResource()~='frontier_trade' or not uuid(delivery) then return false,'forbidden' end
 local ok,r=Inventory.Db('single',[[SELECT s.* FROM frontier_market_supply s
 JOIN frontier_trade_deliveries d ON d.id=s.delivery_id JOIN frontier_trade_contracts c ON c.id=d.contract_id
 JOIN frontier_trade_requests q ON q.id=c.request_id
 WHERE s.delivery_id=? AND d.state='stock' AND c.active_delivery=d.id AND q.active_contract=c.id
 AND q.state='open' AND s.request_id=q.id AND s.contract_id=c.id AND s.supplier=c.seller_id AND s.item_id=q.item_id AND s.quantity=d.quantity]],{delivery})
 if not ok then return false,r end
 if not r then return false,'invalid_request' end
 local key=delivery..':stock'
 local actor='resource:frontier_trade'
 local n=tonumber(r.quantity)
 local fp=json.encode({delivery,r.supplier,r.item_id,n,true})
 local checked,replay=Inventory.Replay(key,actor,fp)
 if not checked then return false,replay end
 if replay then return true,key end
 local d=Inventory.items[r.item_id]
 if not d or not d.stackable or not d.transfer or not d.store or not Inventory.Int(n,100) then return false,'invalid_item' end
 local destId='trade_'..delivery
 local made,e=Inventory.Ensure(destId,'storage',200,100000000);if not made then return false,e end
 local dest;ok,dest=Inventory.Load(destId);if not ok then return false,dest end
 if r.source_kind=='import' and r.supplier=='market_external' then
  return Inventory.Change({key=key,actor=actor,fingerprint=fp},dest,true,r.item_id,n)
 end
 if r.source_kind~='local' and not (r.source_kind=='import' and r.supplier=='saint_denis_harbour') then return false,'forbidden' end
 local src;ok,src=box(r.supplier);if not ok then return false,src end
 local left=n
 for slot=1,src.slot_limit do
  local s=src.slots[slot]
  if s and s.item==r.item_id and not Inventory.IsDepartmentSupply(s) then
   local chunk=math.min(left,s.quantity)
   local taken,v=Inventory.Take(src,slot,chunk);if not taken then return false,v end
   local placed,err=Inventory.Place(dest,v);if not placed then return false,err end
   left=left-chunk;if left==0 then break end
  end
 end
 if left>0 then return false,'insufficient_stock' end
 return Inventory.Commit(key,actor,fp,src,dest)
end)

-- Primary production / port imports are capped, journalled and replay safe.
exports('MarketSourceRun',function(run)
 if not caller() or not uuid(run) then return false,'forbidden' end
 local ok,r=Inventory.Db('single',"SELECT * FROM frontier_market_source_runs WHERE id=? AND state='pending'",{run})
 if not ok or not r then return false,ok and 'invalid_request' or r end
 local n,cap=tonumber(r.quantity),tonumber(r.stock_cap)
 local d=Inventory.items[r.item_id]
 if not d or not d.stackable or not d.transfer or not d.store or not Inventory.Int(n,100) or not Inventory.Int(cap,1000) then return false,'invalid_item' end
 local key='market:source:'..run;local actor='resource:frontier_market';local fp=json.encode({r.merchant,r.item_id,n,cap})
 local checked,replay=Inventory.Replay(key,actor,fp);if not checked then return false,replay end
 if replay then return true,key end
 local b;ok,b=box(r.merchant);if not ok then return false,b end
 local count=0;for _,s in pairs(b.slots) do if s.item==r.item_id then count=count+s.quantity end end
 if count+n>cap then return false,'stock_cap' end
 return Inventory.Change({key=key,actor=actor,fingerprint=fp},b,true,r.item_id,n)
end)
exports('MarketExchangePosition',function(src)
 if not caller() then return false,'forbidden' end
 local who,p=Inventory.Session(src)
 if not who then return false,p end
 if GetResourceState('frontier_medical')=='started' and not exports.frontier_medical:CanAct(src) then return false,'restricted' end
 return true,{character=who,x=p.x,y=p.y,z=p.z,bucket=p.bucket}
end)
-- Personal satchel counts, filtered to transferable unmodified commodities.
exports('MarketExchangeOwned',function(src)
 if not caller() then return false,'forbidden' end
 local who=Inventory.Session(src);if not who then return false,'character_unavailable' end
 local ok,p=Inventory.Load('p_'..who);if not ok then return false,p end
 local out={}
 for _,s in pairs(p.slots)do
  local d=Inventory.items[s.item]
  if d and d.stackable and d.transfer and d.store and s.metadata==d.metadata and not Inventory.IsDepartmentSupply(s) then out[s.item]=(out[s.item] or 0)+s.quantity end
 end
 return true,out
end)
exports('MarketExchangeGoods',function(order)
 if not caller() or not uuid(order) then return false,'forbidden' end
 local ok,r=Inventory.Db('single',"SELECT * FROM frontier_market_exchange_orders WHERE id=? AND state='goods'",{order})
 if not ok or not r then return false,ok and 'invalid_request' or r end
 local n=tonumber(r.quantity);local reserve=tonumber(r.reserve_qty)
 local d=Inventory.items[r.item_id]
 if not d or not d.stackable or not d.transfer or not d.store or not Inventory.Int(n,500) or not r.character_id:match('^f_[a-f0-9]+$') then return false,'invalid_item' end
 local key='market:exchange:'..order..':goods';local actor='resource:frontier_market';local fp=json.encode({r.character_id,r.owner_type,r.owner_id,r.wagon_id,r.merchant,r.item_id,n,r.direction,reserve})
 local checked,replay=Inventory.Replay(key,actor,fp);if not checked then return false,replay end
 if replay then return true,key end
 if r.direction=='buy' then
  local paid,receipt=Inventory.Db('scalar',[[SELECT id FROM frontier_economy_operations WHERE actor='market:commerce' AND request_key=? AND completed=1]],{'market:retail:'..order..':exchange-pay'})
  if not paid or not receipt then return false,'missing_payment' end
 end
 local route='p_'..r.character_id
 if r.wagon_id~='' then
  if #r.wagon_id~=32 or not r.wagon_id:match('^[a-f0-9]+$') then return false,'invalid_request' end
  local known,w=Inventory.Db('single',[[SELECT owner_type,owner_id,state FROM fl_wagons WHERE id=?]],{r.wagon_id})
  if not known then return false,w end
  if not w or w.owner_type~=r.owner_type or w.owner_id~=r.owner_id or w.state~='world' then return false,'insufficient_stock' end
  route='lg_w_'..r.wagon_id
 elseif r.owner_type~='character' or r.owner_id~=r.character_id then return false,'forbidden' end
 local player;ok,player=Inventory.Load(route);if not ok then return false,player end
 if r.direction=='export' then
  if r.merchant~='saint_denis_harbour' and not ({regional_export_valentine=true,regional_export_blackwater=true,regional_export_strawberry=true,regional_export_rhodes=true,regional_export_annesburg=true,regional_export_vanhorn=true})[r.merchant] then return false,'forbidden' end
  return Inventory.Change({key=key,actor=actor,fingerprint=fp},player,false,r.item_id,n)
 end
 if r.direction~='buy' then return false,'invalid_request' end
 -- NPC wholesale stock is virtual; only the real recipient's inventory
 -- is persisted. Reuse the same durable key/fingerprint as legacy orders.
 return Inventory.Change({key=key,actor=actor,fingerprint=fp},player,true,r.item_id,n)
end)

exports('MarketFreightMove',function(id,phase)
 if GetInvokingResource()~='frontier_logistics' or not uuid(id) or (phase~='reserve' and phase~='deliver' and phase~='fallback' and phase~='direct') then return false,'forbidden' end
 local ok,r=Inventory.Db('single',[[SELECT m.delivery_id,m.merchant,f.state,d.quantity,q.item_id,q.buyer_id
 FROM frontier_market_freight m JOIN fl_contracts f ON f.id=m.id AND f.customer_type='market'
 JOIN frontier_trade_deliveries d ON d.id=m.delivery_id AND d.state='complete'
 JOIN frontier_trade_contracts c ON c.id=d.contract_id JOIN frontier_trade_requests q ON q.id=c.request_id
 JOIN frontier_market_procurement p ON p.request_id=q.id AND p.merchant=q.buyer_id
 WHERE m.id=?]],{id})
 if not ok or not r then return false,ok and 'invalid_request' or r end
 if r.merchant~=r.buyer_id or r.state~=phase then return false,'forbidden' end
 local key='market:freight:'..id..':'..phase;local actor='resource:frontier_logistics'
 local n=tonumber(r.quantity);local fp=json.encode({r.delivery_id,r.merchant,r.item_id,n,phase})
 local checked,replay=Inventory.Replay(key,actor,fp);if not checked then return false,replay end
 if replay then return true,key end
 local route='lg_f_'..id:gsub('-','');local from,to
 if phase=='reserve' then
  ok,from=Inventory.Load('trade_'..r.delivery_id);if not ok then return false,from end
  local made,e=Inventory.Ensure(route,'storage',200,100000000);if not made then return false,e end
  ok,to=Inventory.Load(route)
 elseif phase=='direct' then
  ok,from=Inventory.Load('trade_'..r.delivery_id);if not ok then return false,from end
  ok,to=box(r.merchant)
 else
  ok,from=Inventory.Load(route);if not ok then return false,from end
  ok,to=box(r.merchant)
 end
 if not ok then return false,to end
 local total=0
 for _,s in pairs(from.slots) do if s.item~=r.item_id then return false,'unexpected_goods' end;total=total+s.quantity end
 if total~=n then return false,'freight_stock_mismatch' end
 for slot=1,from.slot_limit do
  local s=from.slots[slot]
  if s then local taken,v=Inventory.Take(from,slot,s.quantity);if not taken then return false,v end;local placed,e=Inventory.Place(to,v);if not placed then return false,e end end
 end
 return Inventory.Commit(key,actor,fp,from,to)
end)

-- Specialty sales use the exact immutable inventory instance, not a fungible item count.
exports('MarketSpecialtyStock',function(fixture)
 if not caller() or type(fixture)~='string' or not fixture:match('^[a-f0-9]+$') or #fixture>39 then return false,'forbidden' end
 local ok,b=Inventory.Load('s_business_'..fixture);if not ok then return false,b end
 local out={}
 for slot,r in pairs(b.slots) do
  local d=Inventory.items[r.item]
  if r.instance and r.quantity==1 and d and d.transfer and d.store and not Inventory.IsDepartmentSupply(r) then
   out[#out+1]={slot=slot,item=r.item,instance=r.instance,metadata=r.metadata}
  end
 end
 return true,out
end)
exports('MarketSpecialtyTake',function(id)
 if not caller() or not uuid(id) then return false,'forbidden' end
 local ok,o=Inventory.Db('single',[[SELECT * FROM frontier_market_specialty WHERE id=? AND state IN ('goods','settle','done') AND category IN ('weapon','tool','commodity')]],{id})
 if not ok then return false,o end
 if not o then return false,'invalid_request' end
 local key='market:specialty:'..id..':goods'
 local actor='resource:frontier_market'
 local fp=json.encode({id,o.company,o.fixture_id,o.asset_id,o.item_id,o.asset_snapshot,tonumber(o.quantity)})
 local read,replay=Inventory.Replay(key,actor,fp);if not read then return false,replay end
 if replay then return true,key end
 local paid,receipt=Inventory.Db('scalar',[[SELECT id FROM frontier_economy_operations WHERE actor='market:commerce' AND request_key=? AND completed=1]],{'market:retail:'..id..':specialty-pay'})
 if not paid then return false,receipt end
 if not receipt then return false,'missing_payment' end
 local f,owner=Inventory.Db('scalar',[[SELECT id FROM fb_fixtures WHERE id=? AND owner_type='company' AND owner_id=? AND kind=?]],{o.fixture_id,o.company,o.category=='commodity' and 'counter' or 'storage'})
 if not f then return false,owner end
 if not owner then return false,'unavailable' end
 local container='s_business_'..o.fixture_id
 if o.category=='commodity' and o.profile=='hospitality:served' then
  local parsed,snapshot=pcall(json.decode,o.asset_snapshot or '{}')
  if parsed and type(snapshot)=='table' and snapshot.carry==id then
   local checked,row=Inventory.Db('single',[[SELECT order_id FROM fb_hospitality_dispatch WHERE order_id=? AND fixture_id=? AND source='NPC' AND item_id=? AND quantity=? AND state IN ('held','sent')]],{id,o.fixture_id,o.item_id,tonumber(o.quantity)})
   if not checked then return false,row end;if not row then return false,'unavailable' end
   container='hesc_'..id:gsub('-','')
  end
 end
 local loaded,b=Inventory.Load(container);if not loaded then return false,b end
 if o.category=='commodity' then
  local def=Inventory.items[o.item_id];local left=tonumber(o.quantity)
  if not def or not def.stackable or not def.transfer or not def.store or not Inventory.Int(left,100) then return false,'unavailable' end
  for slot=1,b.slot_limit do
   local r=b.slots[slot]
   if r and r.item==o.item_id and not r.instance and not Inventory.IsDepartmentSupply(r) then
    local chunk=math.min(left,r.quantity);local taken,why=Inventory.Take(b,slot,chunk);if not taken then return false,why end
    left=left-chunk;if left==0 then return Inventory.Commit(key,actor,fp,b) end
   end
  end
  return false,'unavailable'
 end
 for slot,r in pairs(b.slots) do
  if r.instance==o.asset_id and r.item==o.item_id then
   if r.quantity~=1 or r.metadata~=o.asset_snapshot or Inventory.IsDepartmentSupply(r) then return false,'unavailable' end
   local d=Inventory.items[r.item];if not d or not d.transfer or not d.store then return false,'unavailable' end
   local taken,why=Inventory.Take(b,slot,1);if not taken then return false,why end
   return Inventory.Commit(key,actor,fp,b)
  end
 end
 return false,'unavailable'
end)

exports('MarketCounterStock',function(fixture,item)
 if not caller() or type(fixture)~='string' or not fixture:match('^[a-f0-9]+$') or #fixture>39 or type(item)~='string' then return false,'forbidden' end
 local d=Inventory.items[item];if not d or not d.stackable or not d.transfer or not d.store then return false,'invalid_item' end
 local ok,b=Inventory.Load('s_business_'..fixture);if not ok then return false,b end
 local n=0;for _,r in pairs(b.slots) do if r.item==item and not r.instance and not Inventory.IsDepartmentSupply(r) then n=n+r.quantity end end
 return true,n
end)
