-- All money in integer cents, time in verified real seconds.
EmploymentRules={}
local R=EmploymentRules
-- Gathering claims use compact lowercase hex IDs, not employment UUIDs.
function R.claimId(v)return type(v)=='string' and #v==32 and v:match('^[a-f0-9]+(last,now)return math.min(300,math.max(0,now-last))end
function R.payout(hourly,seconds,bonus)return math.floor(seconds*hourly/3600)+bonus end
function R.fee(hourly,seconds)return math.ceil(hourly*math.max(0,1-seconds/7200))end
function R.bonus(count,target,cost)
 local factor=count<target*.25 and .35 or count<target*.6 and .22 or count<target and .12 or 0
 return math.floor(cost*factor+.5)
end
)~=nil end
function R.elapsed(last,now)return math.min(300,math.max(0,now-last))end
function R.payout(hourly,seconds,bonus)return math.floor(seconds*hourly/3600)+bonus end
function R.fee(hourly,seconds)return math.ceil(hourly*math.max(0,1-seconds/7200))end
function R.bonus(count,target,cost)
 local factor=count<target*.25 and .35 or count<target*.6 and .22 or count<target and .12 or 0
 return math.floor(cost*factor+.5)
end
