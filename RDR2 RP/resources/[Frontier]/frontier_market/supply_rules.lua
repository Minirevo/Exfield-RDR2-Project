MarketSupplyRules={}
local R=MarketSupplyRules
function R.batches(stock,recipe,need,limit)
 local n=math.min(math.ceil(math.max(0,need)/recipe.quantity),limit)
 for item,count in pairs(recipe.inputs) do n=math.min(n,math.floor((stock[item] or 0)/count)) end
 return math.max(0,n)
end
function R.importDelay(item,producers,c)
 for _,p in pairs(producers) do if p.output==item then return c.finishedImportTicks end end
 return c.rawImportTicks
end
function R.eligible(age,c,kind,item,producers)
 return age>=(kind=='local' and c.localTicks or R.importDelay(item,producers,c))
end
