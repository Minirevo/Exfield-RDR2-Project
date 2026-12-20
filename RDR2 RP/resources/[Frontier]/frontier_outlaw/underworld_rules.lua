-- Pure rules for staged, server-owned fictional operations.
UnderworldRules={}
local R=UnderworldRules
function R.split(total,n,index)
 if n<1 or index<1 or index>n then return 0 end
 return math.floor(total/n)+(index<=total%n and 1 or 0)
end
function R.validCrew(major,count,police,minPolice)
 return count>=1 and count<=4 and (not major or count>=2 and police>=minPolice)
end
function R.stage(now,deadline,valid,atObjective,phase)
 if not valid or now>=deadline then return 'abort' end
 if phase=='work' and not atObjective then return 'abort' end
 return 'continue'
end
function R.suspicion(witnesses,inspection)
 return math.min(100,25*math.max(0,witnesses)+(inspection and 50 or 0))
end
function R.warrant(witnesses,inspection)return inspection==true and witnesses>=1 or witnesses>=3 end
function R.npcSearch(warrant,online,present,police,work)
 return warrant==true and online==true and present==true and police==0 and work==true
end
