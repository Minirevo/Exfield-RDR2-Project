SheriffRules={}
local R,C=SheriffRules,SheriffConfig
function R.int(n,a,b)return type(n)=='number' and n==n and n%1==0 and n>=a and n<=b end
function R.text(v,n)return type(v)=='string' and #v>=3 and #v<=n and not v:find('[%c<>]') and utf8.len(v)~=nil end
function R.distance(a,b)if not a or not b then return math.huge end;return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2)end
function R.plan(rank,kind,id,count,owned,allowed)
 if not C.ranks[rank] then return nil end
 local req={}
 if kind=='kit' then local k=C.kits[id];if not k or rank<k.rank then return nil end;req=k.items
 elseif kind=='item' and R.int(count,1,60) then req={[id]=count} else return nil end
 local rows,total={},0
 for item,n in pairs(req)do local d=C.supplies[item];if not d or (allowed and not allowed(item) or not allowed and rank<d.rank) then return nil end
  local have=owned[item] or 0
  local q=kind=='kit' and math.max(0,math.min(n,d.max)-have) or math.min(n,math.max(0,d.max-have))
  if q>0 then rows[#rows+1]={item=item,count=q};total=total+q*d.price end
 end
 table.sort(rows,function(a,b)return a.item<b.item end);return rows,total
end
function R.can(rank,action)
 local min=({cuff=1,escort=1,report=1,search=2,seize=2,fine=2,jail=2,case=1,note=1,warrant=4,hire=4,dismiss=4,pardon=4,bounty=4})[action]
 return min and rank>=min or false
end
function R.tick(remaining,elapsed)return math.max(0,remaining-math.max(0,math.min(10,elapsed)))end

function R.held(status)return status=='cuffed' or status=='arrested'end
function R.quickTarget(expected,actual,range,limit)return type(expected)=='string' and expected==actual and range<=limit end
function R.lookScore(dot,range,limit)
 if range>limit or range<=0 or dot<.75 then return nil end
 return dot-range*.025
end
function R.quickAction(op)
 return ({refresh=true,identify=true,warrants=true,matchReport=true,verifyDetained=true,cuff=true,uncuff=true,escort=true,search=true,seize=true,arrest=true,jail=true,fine=true,warning=true,loadWagon=true,loadHorse=true,unload=true})[op]==true
end

function R.freeSeat(used,capacity)
 for i=1,capacity do if not used[i] then return i end end
end
function R.transportAllowed(status,officerDistance,prisonerDistance,reach,stationary)
 return R.held(status) and officerDistance<=reach and prisonerDistance<=reach and stationary==true
end
