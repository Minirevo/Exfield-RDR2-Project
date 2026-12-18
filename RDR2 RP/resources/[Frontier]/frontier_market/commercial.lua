
local C=MarketConfig
local Q,S,U,V=MySQL.query.await,MySQL.single.await,MySQL.update.await,MySQL.scalar.await
local T,B=exports.frontier_trade,exports.frontier_business
local function uuid()return V('SELECT LOWER(UUID())') end
local function candidates(item,quote,buyer)
 return Q([[SELECT o.id,o.seller_id,o.seller_bank,o.item_id,o.market_id,o.available,o.unit_minor,x.fixture_id,b.name,
 COALESCE((SELECT GREATEST(0,LEAST(100,50+SUM(delta))) FROM frontier_market_commercial_contracts cc WHERE cc.company=o.seller_id AND cc.state='done'),50) AS reputation
 FROM frontier_trade_offers o JOIN fb_companies b ON b.id=o.seller_id AND b.status='active'
 JOIN fb_trade_routes x ON x.reference_id=o.id AND x.company_id=o.seller_id
 WHERE o.state='open' AND o.active_sale IS NULL AND o.expires_at>UTC_TIMESTAMP() AND o.available>0
 AND (?='' OR o.item_id=?) AND o.unit_minor<=? AND o.seller_id<>?
 ORDER BY o.unit_minor,reputation DESC,o.id LIMIT 100]],{item,item,quote,buyer}) or {}
end
local function eligible(o)
 if GetResourceState('frontier_business')~='started' then return nil end
 local p=B:MarketOfferPoint(o.seller_id,o.fixture_id,o.item_id)
 if p then return p end
end
MarketCommercial={}
function MarketCommercial.offers()
 local out={}
 for _,o in ipairs(candidates('',10000,'')) do
  if C.products[o.item_id] then
   local p=eligible(o)
   if p then out[#out+1]={kind='company_offer',merchant=o.seller_id,name=o.name,region=o.market_id,item=o.item_id,price=tonumber(o.unit_minor),quantity=tonumber(o.available),point=p,offer=o.id,reputation=tonumber(o.reputation)} end
  end
 end
 return out
end
function MarketCommercial.match(v,cycle)
 local r=S([[SELECT COALESCE(quote_minor,price_minor) AS quote,market_id FROM frontier_trade_requests WHERE id=? AND state='open' AND active_contract IS NULL]],{v.id})
 if not r then return false,'Request is no longer available' end
 local options={}
 local found=candidates(v.item_id,tonumber(r.quote),v.buyer_id)
 local dest=C.depotPoints[v.buyer_id]
 for _,o in ipairs(found) do
  local p=eligible(o)
  if p then
   local dist=dest and math.sqrt((p.x-dest.x)^2+(p.y-dest.y)^2+(p.z-dest.z)^2) or 0
   o.point=p;o.score=tonumber(o.unit_minor)+dist/5000+(100-tonumber(o.reputation))/100
   options[#options+1]=o
  end
 end
 table.sort(options,function(a,b)if a.score==b.score then return a.id<b.id end;return a.score<b.score end)
 for _,o in ipairs(options) do
  local n=math.min(tonumber(v.remaining),tonumber(o.available),C.commercial.maxQuantity)
  local rows=Q('CALL frontier_market_company_dispatch(?,?,?,?,?,?,?)',{v.id,o.id,uuid(),uuid(),n,json.encode(o.point),cycle})
  local code=rows and rows[1] and rows[1][1] and rows[1][1].code
  if code=='ok' then return true,'Matched player offer' end
 end
 if #options>0 then return false,'Offer or request changed during dispatch' end
 local n=tonumber(V([[SELECT COUNT(*) FROM frontier_trade_offers o JOIN fb_companies b ON b.id=o.seller_id AND b.status='active' WHERE o.item_id=? AND o.state='open' AND o.available>0 AND o.expires_at>UTC_TIMESTAMP() AND o.seller_id<>?]],{v.item_id,v.buyer_id})) or 0
 if n==0 then return false,'No player offer' end
 if #found==0 then return false,'Above buyer quote, busy or no trade route' end
 return false,'No eligible licensed storage location'
end

local nextMatch,cursor,diagnostics=0,'',{}
function MarketCommercial.step(cycle,now)
 if not cycle or now<nextMatch then return end
 local interval=math.max(5,C.commercial.pollSeconds or 30)
 nextMatch=now+interval
 local limit=C.commercial.matchBatch or 30
 -- Only funded, outstanding procurement; no new demand or currency creation.
 -- Rotate by request ID so a long list of unmatched orders cannot starve later ones.
 local rows=Q([[SELECT r.id,r.buyer_id,r.item_id,r.quantity-r.settled_quantity AS remaining
 FROM frontier_trade_requests r JOIN frontier_market_procurement p ON p.request_id=r.id
 WHERE r.state='open' AND r.active_contract IS NULL AND r.expires_at>UTC_TIMESTAMP()
 AND r.quantity>r.settled_quantity ORDER BY (r.id<=?),r.id LIMIT ?]],{cursor,limit})
 assert(rows,'Company matching query failed')
 local key='fast:'..math.floor(now/interval)
 for _,r in ipairs(rows) do
  cursor=r.id
  local ok,reason=MarketCommercial.match(r,key)
  diagnostics[r.id]={id=r.id,buyer=r.buyer_id,item=r.item_id,remaining=tonumber(r.remaining),reason=reason,matched=ok,at=now}
 end
 nextMatch=os.time()+interval
 for id,d in pairs(diagnostics) do if now-d.at>600 then diagnostics[id]=nil end end
end
function MarketCommercial.diagnostics()
 local out={};for _,d in pairs(diagnostics) do out[#out+1]=d end
 table.sort(out,function(a,b)if a.at==b.at then return a.id<b.id end;return a.at>b.at end)
 while #out>60 do table.remove(out) end
 return out
end

local freightCursor={}
function MarketCommercial.planFreight(merchant)
 local logistics=GetResourceState('frontier_logistics')=='started'
 local dest=C.depotPoints[merchant]
 local rows=Q([[SELECT d.id,d.quantity,r.item_id,r.bank_id,c.seller_id,s.supplier,cs.point_json,
  g.grams,bt.delivery_id AS bulk_transit FROM frontier_market_delivery_queue q STRAIGHT_JOIN frontier_trade_deliveries d ON d.id=q.delivery_id JOIN frontier_trade_contracts c ON c.id=d.contract_id
  JOIN frontier_trade_requests r ON r.id=c.request_id JOIN frontier_market_procurement p ON p.request_id=r.id
  LEFT JOIN frontier_market_supply s ON s.delivery_id=d.id
  LEFT JOIN frontier_market_bulk_transit bt ON bt.delivery_id=d.id
  LEFT JOIN frontier_market_company_supply cs ON cs.delivery_id=d.id
  JOIN frontier_inventory_items g ON g.id=r.item_id
  LEFT JOIN frontier_market_freight f ON f.delivery_id=d.id
  WHERE q.merchant=? AND r.buyer_id=q.merchant AND p.merchant=q.merchant AND d.state='complete' AND d.claimed_at IS NULL AND f.id IS NULL
  ORDER BY (q.delivery_id<=?),q.delivery_id LIMIT 5]],{merchant,freightCursor[merchant] or ''})
 if not rows then return false end
 if #rows==0 then return true end
 local counts={}
 if logistics and dest then local ok,v=exports.frontier_inventory:MarketStock(merchant);if not ok then return false end;counts=v end
 local scheduled=0
 for _,r in ipairs(rows) do
  freightCursor[merchant]=r.id
  local routed=false
  local origin=r.point_json and json.decode(r.point_json) or C.depotPoints[r.supplier]
  local region=C.merchants[merchant].region
  local demand=math.max(1,math.floor(C.regions[region].population*C.products[r.item_id].demand/100))
  local critical=(counts[r.item_id] or 0)<=demand*C.stockPolicy.criticalTicks
  if C.supply.producers[merchant] then critical=(counts[r.item_id] or 0)<(C.supply.producers[merchant].inputs[r.item_id] and C.supply.producers[merchant].inputs[r.item_id].minOrder or 12) end
  if not r.bulk_transit and logistics and dest and origin and not critical then
   local distance=math.sqrt((origin.x-dest.x)^2+(origin.y-dest.y)^2+(origin.z-dest.z)^2)
   if distance>=C.commercial.freightMinDistance then
    local id=uuid();local n=tonumber(r.quantity);local reward=math.min(2500,200+math.floor(distance/5)+n*2)
    local payload=json.encode({market=true,origin={x=origin.x,y=origin.y,z=origin.z,name=origin.name or (C.merchants[r.supplier] and C.merchants[r.supplier].name) or 'Company warehouse'},
     destination={x=dest.x,y=dest.y,z=dest.z,name=C.merchants[merchant].name},grams=tonumber(r.grams)*n,units=n,item=r.item_id,pickupSeconds=C.commercial.freightPickup,waitSeconds=C.commercial.freightWait})
    local saved=MySQL.transaction.await({
     {query="INSERT INTO frontier_market_freight(id,delivery_id,merchant) VALUES(?,?,?)",values={id,r.id,merchant}},
     {query=[[INSERT INTO fl_contracts(id,customer_type,customer_id,customer_bank,origin_id,destination_id,reward,payload,state,deadline,created_at)
      VALUES(?,'market',?,?,?,?,?,?,'fund',?,?)]],values={id,merchant,r.bank_id,r.supplier or 'company_wholesale',merchant,reward,payload,os.time()+C.commercial.freightWait,os.time()}}
    })
    if not saved then print('[frontier_market/freight] Could not schedule '..r.id);return false end
    routed=true;scheduled=scheduled+1
   end
  end
  if not routed then T:ClaimMarketDelivery(merchant,r.id) end
  if scheduled>=C.performance.freightPerPass then break end
  Wait(0)
 end
 return true
end

function MarketCommercial.drainFreight()
 local scan=FrontierState and FrontierState.scan or Q
 local rows=scan([[SELECT q.merchant,q.delivery_id,d.quantity,r.item_id FROM frontier_market_delivery_queue q
 JOIN frontier_trade_deliveries d ON d.id=q.delivery_id
 JOIN frontier_trade_contracts c ON c.id=d.contract_id JOIN frontier_trade_requests r ON r.id=c.request_id
 LEFT JOIN frontier_market_freight f ON f.delivery_id=q.delivery_id
 LEFT JOIN frontier_market_bulk_transit bt ON bt.delivery_id=q.delivery_id
 WHERE d.state='complete' AND d.claimed_at IS NULL AND f.id IS NULL AND bt.delivery_id IS NULL
 ORDER BY q.delivery_id LIMIT 5]])
 if not rows then return false end
 for _,r in ipairs(rows)do
  local ok,e=T:ClaimMarketDelivery(r.merchant,r.delivery_id)
  if not ok then print('[frontier_market] Legacy delivery '..r.delivery_id..': '..tostring(e))
  elseif MarketSimple and r.item_id then MarketSimple.sale('procurement:'..r.delivery_id,r.merchant,{{id=r.item_id,quantity=tonumber(r.quantity)}})end
 end
 return true
end
