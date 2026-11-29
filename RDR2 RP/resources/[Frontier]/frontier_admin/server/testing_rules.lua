
FrontierAdminTestRules={}
local R=FrontierAdminTestRules
function R.number(v)
 if type(v)~='number' and type(v)~='string' then return nil end
 v=tonumber(v)
 if not v or v~=v or v==math.huge or v==-math.huge then return nil end
 return v
end
function R.coords(x,y,z,limits,marker)
 x,y,z=R.number(x),R.number(y),R.number(z)
 if not x or not y or math.abs(x)>limits.x or math.abs(y)>limits.y then return nil end
 if not marker and (not z or z<limits.zMin or z>limits.zMax) then return nil end
 return {x=x+0.0,y=y+0.0,z=marker and 0.0 or z+0.0}
end
function R.money(v,max)
 if type(v)~='string' or #v>16 or not (v:match('^%d+$') or v:match('^%d+%.%d%d?$')) then return nil end
 local n=tonumber(v);local cents=math.floor(n*100+.5)
 if cents<1 or cents>max then return nil end
 return cents
end
function R.item(id,n,max)
 n=R.number(n)
 if type(id)~='string' or #id>48 or not id:match('^[a-z0-9_]+$') or not n or n%1~=0 or n<1 or n>max then return nil end
 return n
end
