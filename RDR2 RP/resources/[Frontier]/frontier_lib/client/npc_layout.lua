-- Pure placement helpers; no native calls. Keep the original configured point
-- unless two managed services would occupy the same space.
FrontierNpcLayout={}
local L=FrontierNpcLayout
function L.conflict(x,y,z,other,minimum)
 local dx,dy=x-other.x,y-other.y
 return math.abs(z-other.z)<1.6 and dx*dx+dy*dy<minimum*minimum
end
function L.candidates(x,y,z,heading)
 local out={{x=x,y=y,z=z}}
 local angle=math.rad(heading or 0)
 for _,radius in ipairs({1.8,2.4})do
  for _,degrees in ipairs({90,-90,0,180,45,-45,135,-135})do
   local a=angle+math.rad(degrees)
   out[#out+1]={x=x+radius*math.cos(a),y=y+radius*math.sin(a),z=z}
  end
 end
 return out
end
