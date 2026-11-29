-- No generic trust grant for Market. Only the dedicated operations below.
local function caller()return GetInvokingResource()=='frontier_market' end
local function id(s)return type(s)=='string' and #s<=48 and s:match('^[a-z0-9_]+$') end
local function uuid(s)return type(s)=='string' and #s==36 and s:match('^[a-f0-9-]+$') end
local function box(merchant)
 if not id(merchant) then return false,'invalid_request' end
 local ok,m=Inventory.Db('scalar','SELECT id FROM frontier_market_merchants WHERE id=?',{merchant})
 if not ok then return false,m end
 if m~=merchant then return false,'forbidden' end
 local ready,e=Inventory.Ensure('mkt_'..merchant,'storage',200,100000000)
 if not ready then return false,e end
 return Inventory.Load('mkt_'..merchant)
end
exports('MarketStock',function(merchant)
 if not caller() then return false,'forbidden' end
 local ok,b=box(merchant);if not ok then return false,b end
 local out={}
 for _,s in pairs(b.slots) do out[s.item]=(out[s.item] or 0)+s.quantity end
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
 ok,stock=box(o.merchant);if not ok then return false,stock end
 if o.payer_type=='character' then
  if not o.payer_id:match('^f_[a-f0-9]+$') then return false,'forbidden' end
  ok,player=Inventory.Load('p_'..o.payer_id);if not ok then return false,player end
 elseif o.payer_type~='market_population' then return false,'forbidden' end
 local lines=json.decode(o.lines);if type(lines)~='table' or #lines<1 or #lines>20 then return false,'invalid_request' end
 for _,line in ipairs(lines) do
  if not id(line.id) or not Inventory.Int(line.quantity,100) then return false,'invalid_request' end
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
 if player then return Inventory.Commit(key,actor,fp,stock,player) end
 return Inventory.Commit(key,actor,fp,stock)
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
 if r.source_kind~='local' then return false,'forbidden' end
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
