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
