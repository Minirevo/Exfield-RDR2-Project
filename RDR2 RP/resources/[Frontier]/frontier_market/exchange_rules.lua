
MarketExchangeRules={}
local R=MarketExchangeRules
function R.stockRun(current,rate,cap)return math.max(0,math.min(rate,cap-current)) end
function R.ask(base,stock,cap,bid)
 local factor=1.15-.25*math.min(1,math.max(0,stock/math.max(1,cap)))
 return math.max((bid or 0)+1,math.floor(base*factor+.5))
end
-- A standing regional bid fades as the local buyer fills its quota. Cap
-- below any co-located NPC wholesale ask to prevent stationary resale loops.
function R.regionalBid(base,stock,cap,nearAsk)
 local ratio=math.max(0,math.min(1,stock/math.max(1,cap)))
 local bid=math.max(1,math.floor(base*(1.10-.30*ratio)+.5))
 if nearAsk then bid=math.max(0,math.min(bid,nearAsk-1))end
 return bid
end
function R.available(stock,reserved,protected)return math.max(0,stock-reserved-protected) end
function R.near(p,point,reach)
 return p and point and p.bucket==0 and (p.x-point.x)^2+(p.y-point.y)^2+(p.z-point.z)^2<=reach^2
end
function R.validQuantity(n,max)return type(n)=='number' and n%1==0 and n>=1 and n<=max end
