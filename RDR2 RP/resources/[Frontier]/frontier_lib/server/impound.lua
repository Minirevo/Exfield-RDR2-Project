-- Server-only town policy. Timer is intentionally reset on resource restart.
FrontierImpound={warning=600,delay=900,attendedRadius=20}
local I=FrontierImpound
I.zones={
 {id='valentine',name='Valentine',x=-310,y=805,z=118,r=125},
 {id='blackwater',name='Blackwater',x=-810,y=-1305,z=44,r=180},
 {id='rhodes',name='Rhodes',x=1330,y=-1300,z=77,r=135},
 {id='strawberry',name='Strawberry',x=-1795,y=-385,z=159,r=105},
 {id='saintdenis',name='Saint Denis',x=2670,y=-1280,z=51,r=290},
 {id='tumbleweed',name='Tumbleweed',x=-5505,y=-2935,z=-1,r=105},
 {id='armadillo',name='Armadillo',x=-3675,y=-2605,z=-13,r=105},
 {id='annesburg',name='Annesburg',x=2930,y=1310,z=45,r=115},
 {id='vanhorn',name='Van Horn',x=2995,y=560,z=44,r=95}
}
local function d2(a,b)return (a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2 end
function I.zone(p)
 if not p then return nil end
 for _,z in ipairs(I.zones)do
  if math.abs(p.z-z.z)<30 and (p.x-z.x)^2+(p.y-z.y)^2<=z.r*z.r then return z end
 end
end
function I.players()
 local out={}
 for _,id in ipairs(GetPlayers())do
  local src=tonumber(id);local ped=GetPlayerPed(src)
  if ped and ped~=0 and DoesEntityExist(ped) and GetPlayerRoutingBucket(src)==0 then out[#out+1]=GetEntityCoords(ped) end
 end
 return out
end
function I.attended(p,players)
 for _,q in ipairs(players)do if d2(p,q)<=I.attendedRadius^2 then return true end end
 return false
end
function I.nearest(p,sites)
 local best,id,dist
 for k,s in pairs(sites)do local d=d2(p,s);if not dist or d<dist then best,id,dist=s,s.id or k,d end end
 return best,id
end
function I.observe(old,p,speed,attended,now)
 local zone=I.zone(p)
 if not zone or type(speed)~='number' or speed>.35 or attended then return nil end
 if not old or old.zone~=zone.id or d2(old.point,p)>9 then
  return {zone=zone.id,point={x=p.x,y=p.y,z=p.z},since=now},nil,zone
 end
 local elapsed=now-old.since
 if elapsed>=I.delay then return old,'impound',zone end
 if elapsed>=I.warning and not old.warned then old.warned=true;return old,'warn',zone end
 return old,nil,zone
end
