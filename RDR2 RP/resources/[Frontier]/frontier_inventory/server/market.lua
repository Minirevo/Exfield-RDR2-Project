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
