RegisterCommand('frontierdbstats',function(src,args)
 if src~=0 and not IsPlayerAceAllowed(src,'frontier.admin') then return end
 TriggerEvent('frontier:state:report',args[1]=='reset')
end,false)

RegisterCommand('frontierdbflush',function(src)
 if src~=0 and not IsPlayerAceAllowed(src,'frontier.admin') then return end
 TriggerEvent('frontier:state:flush')
end,false)

-- Controlled, read-only benchmark. One query at a time; no player data.
local running=false
local function permitted(src)return src==0 or IsPlayerAceAllowed(src,'frontier.admin') end
local function summary(samples)
 if #samples==0 then return 'no completed samples' end
 table.sort(samples)
 local total=0;for _,v in ipairs(samples)do total=total+v end
 return ('n=%d avg=%.1fms p50=%dms p95=%dms max=%dms'):format(#samples,total/#samples,samples[math.ceil(#samples*.5)],samples[math.ceil(#samples*.95)],samples[#samples])
end
local function probe()
 local start=GetGameTimer()
 local ok,value=pcall(MySQL.scalar.await,'SELECT 1')
 return ok and tonumber(value)==1,math.max(0,GetGameTimer()-start)
end
RegisterCommand('frontierdbprobe',function(src,args)
 if not permitted(src) or running then return end
 running=true
 CreateThread(function()
  local samples,errors={},0
  for i=1,math.max(1,math.min(30,math.floor(tonumber(args[1]) or 5)))do
   local ok,ms=probe()
   if ok then samples[#samples+1]=ms else errors=errors+1 end
   print(('[frontierdbprobe] %d %dms ok=%s'):format(i,ms,tostring(ok)))
   Wait(50)
  end
  print('[frontierdbprobe] '..summary(samples)..' errors='..errors)
  running=false
 end)
end,false)
RegisterCommand('frontierdbmonitor',function(src,args)
 if not permitted(src) or running then return end
 local duration=math.max(10,math.min(600,math.floor(tonumber(args[1]) or 60)))*1000
 local deadline=GetGameTimer()+duration
 local drift,driftMax={},0
 running=true
 CreateThread(function()
  while running and GetGameTimer()<deadline do
   local start=GetGameTimer();Wait(100)
   local d=math.max(0,GetGameTimer()-start-100);drift[#drift+1]=d;driftMax=math.max(driftMax,d)
  end
 end)
 CreateThread(function()
  local samples,errors={},0
  while GetGameTimer()<deadline do
   local start=GetGameTimer();local ok,ms=probe()
   if ok then samples[#samples+1]=ms else errors=errors+1 end
   if not ok or ms>=100 then print(('[frontierdbmonitor] %s probe=%dms ok=%s serverDriftMax=%dms'):format(os.date('!%H:%M:%S'),ms,tostring(ok),driftMax)) end
   Wait(math.max(0,2000-(GetGameTimer()-start)))
  end
  running=false
  print('[frontierdbmonitor] SQL '..summary(samples)..' errors='..errors)
  print('[frontierdbmonitor] server scheduler drift '..summary(drift))
  TriggerEvent('frontier:state:report',false)
 end)
end,false)

-- On-demand read-only performance overview. No additional SQL is issued.
local driftRing,driftIndex={},0
CreateThread(function()
 while true do local started=GetGameTimer();Wait(500);driftIndex=driftIndex%120+1;driftRing[driftIndex]=math.max(0,GetGameTimer()-started-500)end
end)
local collectors,sequence={},0
local cached,cachedAt
AddEventHandler('frontier:state:sample',function(token,resource,data)
 local c=collectors[token];if c and type(resource)=='string' and resource:match('^frontier_') and type(data)=='table'then c.resources[resource]=data end
end)
AddEventHandler('frontier:state:work',function(token,resource,data)
 local c=collectors[token];if c and type(resource)=='string' and resource:match('^frontier_') and type(data)=='table'then c.work[resource]=data end
end)
local function countEntities(name)
 local fn=_G[name];if type(fn)~='function'then return nil end
 local ok,v=pcall(fn);if not ok or type(v)~='table'then return nil end
 return #v
end
local function performanceSnapshot()
 local now=GetGameTimer()
 if cached and now-cachedAt<2000 then return cached end
 sequence=sequence%2147483646+1;local token=sequence
 local out={resources={},work={},players=#GetPlayers(),at=os.time(),windowSeconds=60}
 collectors[token]=out
 TriggerEvent('frontier:state:collect',token)
 TriggerEvent('frontier:performance:collect',token)
 Wait(50)
 collectors[token]=nil
 local samples={};for _,d in pairs(driftRing)do samples[#samples+1]=d end;table.sort(samples)
 out.drift={samples=#samples,p95=samples[math.ceil(#samples*.95)],max=samples[#samples]}
 out.entities={peds=countEntities('GetAllPeds'),vehicles=countEntities('GetAllVehicles'),objects=countEntities('GetAllObjects')}
 cached,cachedAt=out,GetGameTimer();return out
end
exports('PerformanceSnapshot',function()
 if GetInvokingResource()~='frontier_admin' then return nil end
 return performanceSnapshot()
end)
RegisterCommand('frontierperf',function(src)
 if not permitted(src)then return end
 local v=performanceSnapshot()
 local rows={};for name,d in pairs(v.resources)do rows[#rows+1]={name=name,data=d}end
 table.sort(rows,function(a,b)return a.data.queries>b.data.queries end)
 print(('[frontierperf] players=%d drift-p95=%sms entities=%s'):format(v.players,tostring(v.drift.p95 or 'n/a'),json.encode(v.entities)))
 for _,row in ipairs(rows)do local d=row.data;print(('[frontierperf] %-24s SQL/60s=%d avg=%dms p95<=%sms max=%dms slow=%d errors=%d active=%d'):format(row.name,d.queries,d.average,d.p95,d.max,d.slow,d.errors,d.inFlight))end
end,false)
