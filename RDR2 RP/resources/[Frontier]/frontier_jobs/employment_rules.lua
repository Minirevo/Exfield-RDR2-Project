-- All money in integer cents, time in verified real seconds.
EmploymentRules={}
local R=EmploymentRules
-- Gathering claims use compact lowercase hex IDs, not employment UUIDs.
function R.claimId(v)return type(v)=='string' and #v==32 and v:match('^[a-f0-9]+$')~=nil end
function R.elapsed(last,now)return math.min(300,math.max(0,now-last))end
function R.payout(hourly,seconds,bonus)return math.floor(seconds*hourly/3600)+bonus end
function R.fee(hourly,seconds)return math.ceil(hourly*math.max(0,1-seconds/7200))end
function R.bonus(count,target,cost)
 local factor=count<target*.25 and .35 or count<target*.6 and .22 or count<target and .12 or 0
 return math.floor(cost*factor+.5)
end

-- A successful hunting catch is a two-output atomic reward; other jobs have one output.
function R.validExtra(prof,d)
 if prof=='hunting' then return d.item=='meat' and type(d.extra)=='table' and d.extra.item=='gather_pelt' and d.extra.count==1 end
 return d.extra==nil
end
function R.emptyPan(prof,d)
 return prof=='prospecting' and d.kind=='pan' and d.item==nil and d.count==0 and d.extra==nil
end

-- Existing SQL accepts at most 40 cents per completed batch. Use the full
-- range for labour, not a token demand premium. More complex batches pay more.
R.industrialBudget=6000
local rounds={saw=1,handle=1,smelt=2,nails=1,bake=2,mill=1,tan_farm_hide=2,leather_strap=1,glass=2,brick=2,shape=1,extract=1,tonic=3}
function R.industrialRounds(recipe)return rounds[recipe] or 1 end
function R.industrialHourly(position)
 return ({assistant=1200,worker=1800,specialist=2400})[position] or 0
end
function R.industrialReward(recipe,quota,quantity)
 return math.ceil(quota/math.max(1,quantity))*(50+20*R.industrialRounds(recipe))
end
function R.industryBonus(demand,quantity,remaining,complexity)
 local base=18+6*math.max(1,math.min(3,complexity or 1))
 return math.max(0,math.min(40,base+math.min(8,math.max(0,demand)*quantity),remaining))
end

R.freightBudget=6000
function R.freightHourly(position)return ({assistant=1800,worker=2400,specialist=3000})[position] or 0 end
