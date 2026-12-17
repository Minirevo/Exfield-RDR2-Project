FrontierBankRules={}
local R=FrontierBankRules
function R.int(n,a,b)return type(n)=='number' and n==n and n%1==0 and n>=a and n<=b end
function R.amount(s)
 if type(s)~='string' or #s>12 then return nil end
 local a,b=s:match('^(%d+)%.(%d%d?)$');if not a then a=s:match('^(%d+)$');b='' end
 if not a then return nil end
 local v=tonumber(a)*100+tonumber((b..'00'):sub(1,2))
 if R.int(v,1,100000000) then return v end
end
function R.number(id)return 'FN-'..string.format('%08d',id)end
function R.parseNumber(s)if type(s)~='string' or #s>20 then return nil end;local n=tonumber(s:upper():match('^FN%-(%d+)$'));if R.int(n,1,9007199254740991) then return n end end
function R.quote(p,rate,days)
 local total=p+math.ceil(p*rate/100);return total,math.ceil(total/days)
end
function R.status(loan,now)
 if loan.state~='active' then return loan.state end
 local days=math.max(0,math.min(tonumber(loan.days),math.floor((now-tonumber(loan.started))/86400)))
 local due=math.min(tonumber(loan.total),days*tonumber(loan.installment))
 return tonumber(loan.paid)<due and 'overdue' or 'active',math.max(0,due-tonumber(loan.paid))
end
function R.credit(paid,late,savings,maxLoan)
 if late>0 then return 'Restricted',0 end
 local coverage=math.max(0,tonumber(savings) or 0)/math.max(1,tonumber(maxLoan) or 10000)
 if paid>=3 or coverage>=1 then return 'Established',1 end
 if paid>=1 or coverage>=.5 then return 'Reliable',1 end
 if coverage>=.25 then return 'Saver',.85 end
 return 'New customer',0.6
end
