FrontierInteractionRules={}
local R=FrontierInteractionRules
function R.rank(targets,p,cam,forward)
 local out={}
 for _,t in ipairs(targets)do
  local dx,dy,dz=t.x-p.x,t.y-p.y,t.z-p.z
  local squared=dx*dx+dy*dy+dz*dz
  if squared<=t.range*t.range then
   local dist=math.sqrt(squared)
   local x,y,z=t.x-cam.x,t.y-cam.y,t.z+.5-cam.z
   local n=math.sqrt(x*x+y*y+z*z)
   local dot=n>.01 and (x*forward.x+y*forward.y+z*forward.z)/n or 1
   out[#out+1]={target=t,distance=dist,score=dist/math.max(1,t.range)*.65+(1-dot)*1.5}
  end
 end
 table.sort(out,function(a,b)if (a.target.priority==2)~=(b.target.priority==2) then return a.target.priority==2 end;if a.score==b.score then local ap,bp=a.target.priority or 0,b.target.priority or 0;if ap~=bp then return ap>bp end;return a.target.key<b.target.key end;return a.score<b.score end)
 return out
end
