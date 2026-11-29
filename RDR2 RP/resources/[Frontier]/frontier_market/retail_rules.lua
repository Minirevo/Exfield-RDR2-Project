MarketRetailRules={}
function MarketRetailRules.total(p,lines)
 if type(lines)~='table' or #lines<1 or #lines>20 then return nil end
 local amount,seen=0,{}
 for _,l in ipairs(lines) do
  local d=type(l)=='table' and p.items[l.id]
  if not d or seen[l.id] or type(l.quantity)~='number' or l.quantity%1~=0 or l.quantity<1 or l.quantity>100 then return nil end
  seen[l.id]=true;amount=amount+d.retail*l.quantity
 end
 return amount
end
function MarketRetailRules.consume(stock,demand,budget,price)
 return math.max(0,math.min(stock,demand,math.floor(budget/price),100))
end
function MarketRetailRules.procure(stock,target,balance,reserved,price)
 return math.max(0,math.min(target-stock,math.floor(math.max(0,balance-reserved)/price),1000))
end

function MarketRetailRules.demand(pop,rate)
 return math.max(1,math.floor(pop*rate/100))
end
function MarketRetailRules.stockPolicy(demand,c)
 return math.ceil(demand*c.targetTicks*c.playerBuffer),
  math.ceil(demand*c.reorderTicks*c.playerBuffer),math.max(1,demand*c.minOrderTicks)
end
function MarketRetailRules.orderQuantity(stock,incoming,open,balance,reserved,price,target,minimum,minOrder,maxOrders,critical,physicalTrigger)
 local position=stock+incoming
 if (position>minimum and (not physicalTrigger or stock>minimum)) or open>=maxOrders then return 0 end
 local n=MarketRetailRules.procure(position,target,balance,reserved,price)
 if n<minOrder and stock>critical then return 0 end
 return n
end

-- Critical coverage only includes actual stock and goods already in delivery,
-- not a promise from an unassigned or player-held procurement request.
function MarketRetailRules.urgentNeed(stock,committed,demand,c)
 if stock+committed>demand*c.criticalTicks then return 0 end
 return math.max(0,demand*c.emergencyTargetTicks-stock-committed)
end
function MarketRetailRules.extraEmergency(stock,committed,demand,c,open,available,emergency,balance,reserved,price)
 if open<1 or open>c.maxOpenOrders or available>0 or emergency>0 or committed>0 then return 0 end
 return math.min(MarketRetailRules.urgentNeed(stock,committed,demand,c),math.floor(math.max(0,balance-reserved)/price))
end
