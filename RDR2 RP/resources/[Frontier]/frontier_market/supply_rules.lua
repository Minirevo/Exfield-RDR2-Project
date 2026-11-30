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

function R.capacity(tickSeconds,recipe,producer)
 return math.min(producer.maxBatches,math.floor(tickSeconds/recipe.seconds)*(producer.lines or 1))
end
function R.outputTarget(demand,producer)
 return math.min(producer.target,math.max(producer.reserve or 0,demand))
end

-- Up to 20 batches of operating supplies per five-minute merchant/item window.
-- No replacement of reserved goods or top-ups when one batch is available.
function R.emergencyInput(total,perBatch)
 if total>=perBatch then return 0,0 end
 local cap=math.min(100,perBatch*20)
 return math.max(0,cap-total),cap
end
function R.playerReserve(stock,recipe,batches)
 local out={};for item,n in pairs(stock)do out[item]=n end
 for item,n in pairs(recipe.inputs)do out[item]=math.max(0,(out[item] or 0)-n*batches) end
 return out
end
