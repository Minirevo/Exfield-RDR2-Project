local function bounded(name,default,lo,hi)
 local n=GetConvarInt(name,default);return math.max(lo,math.min(hi,n))
end
local gate=FrontierDbQueue.new(bounded('frontier_db_concurrency',4,2,16),1,256)
local function caller()
 local r=GetInvokingResource()
 if type(r)=='string' and r:match('^frontier_[a-z_]+$') and r~='frontier_lib' then return r end
end
exports('AcquireDbSlot',function(background)
 local r=caller();if not r then return false end
 if background==true then return gate:tryBackground(r) end
 local p=promise.new()
 gate:submit(r,background==true,function(id)p:resolve(id)end)
 return Citizen.Await(p)
end)
exports('ReleaseDbSlot',function(id)
 local r=caller();return r and gate:release(r,id) or false
end)
AddEventHandler('onResourceStop',function(r)gate:stop(r)end)
AddEventHandler('frontier:state:report',function()
 local s=gate:stats()
 print(('[frontierdb] coordinator active=%d/%d background=%d foreground_wait=%d background_wait=%d grants=%d rejected=%d'):format(s.active,s.limit,s.backgroundActive,s.foregroundWaiting,s.backgroundWaiting,s.granted,s.rejected))
end)
