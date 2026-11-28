-- Session-scoped test clock; never use its hours as UTC ledger dates.
MarketClock={}
local R=MarketClock
function R.allowed(rate)return rate==1 or rate==10 or rate==60 end
function R.new(now,token,rate)return {last=now,token=token,rate=rate,elapsed=0} end
function R.update(s,now)
 local delta=math.max(0,now-s.last)
 s.elapsed=s.elapsed+delta*s.rate;s.last=math.max(s.last,now)
 return s.elapsed
end
function R.change(s,now,rate)
 assert(R.allowed(rate),'Invalid speed')
 R.update(s,now);s.rate=rate
end
function R.testKey(id,token,hour)
 assert(type(token)=='string' and #token==32 and token:match('^[a-f0-9]+$'))
 assert(type(hour)=='number' and hour>=1 and hour%1==0)
 return 'market:test:'..id..':'..token..':'..math.floor(hour)
end
