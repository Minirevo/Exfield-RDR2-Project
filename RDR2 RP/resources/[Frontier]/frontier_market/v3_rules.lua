MarketV3Rules={}
local R=MarketV3Rules
function R.nextDue(now,period,offset)
 return math.floor((now-offset)/period+1)*period+offset
end
function R.demand(pop,rate,factor,interval,epoch)
 -- Fractional demand carries across cycles. Region-wide, never per shop.
 local n=math.max(0,pop*rate/100*factor*interval/900)
 return math.max(0,math.floor((epoch+1)*n+1e-8)-math.floor(epoch*n+1e-8))
end
function R.allocate(offers,demand,budget,seed)
 local out={}
 if demand<=0 or budget<=0 then return out,0,budget end
 local cheapest=math.huge
 for _,v in ipairs(offers) do if v.stock>0 and v.price>0 then cheapest=math.min(cheapest,v.price) end end
 if cheapest==math.huge then return out,0,budget end
 local left=demand;local sold=0
 local score={}
 for i,o in ipairs(offers) do
  -- Price elasticity with modest reputation and deterministic random preference.
  local jitter=.85+((seed+i*7919)%31)/100
  score[i]=o.price>0 and o.stock>0 and (cheapest/o.price)^2*(.75+(o.reputation or 50)/200)*jitter or 0
 end
 -- Weighted allocation, then fill any remaining demand. One intent per offer.
 local sum=0;for _,v in ipairs(score) do sum=sum+v end
 local order={};for i,o in ipairs(offers) do order[i]=i end
 table.sort(order,function(a,b)if score[a]==score[b] then return offers[a].id<offers[b].id end;return score[a]>score[b] end)
 local function take(i,wanted)
  local o=offers[i];local n=math.max(0,math.min(wanted,left,o.stock-(out[i] or 0),(o.maxBatch or 100)-(out[i] or 0),math.floor(budget/math.max(1,o.price))))
  if score[i]<=0 or n<1 then return end
  out[i]=(out[i] or 0)+n;left=left-n;sold=sold+n;budget=budget-n*o.price
 end
 if sum>0 then for _,i in ipairs(order) do take(i,math.floor(demand*score[i]/sum)) end end
 for _,i in ipairs(order) do if left<=0 then break end;take(i,left) end
 local lines={};for _,i in ipairs(order) do if out[i] then lines[#lines+1]={offer=offers[i],quantity=out[i]} end end
 return lines,sold,budget
end
