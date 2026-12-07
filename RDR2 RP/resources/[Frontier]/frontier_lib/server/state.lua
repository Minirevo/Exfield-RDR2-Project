-- Shared server-local state helpers. SQL is still authoritative for asset
-- commits. Only explicitly opted-in read projections and empty worker scans
-- are cached. No network events, client-supplied SQL or cached positive
-- transaction validation. Imported AFTER oxmysql and BEFORE resource scripts.
FrontierState={}
local F=FrontierState
local versions,cache={},{}
local count=0
local metrics={queries=0,ms=0,maxMs=0,readHits=0,idleHits=0,writes=0,errors=0,coalesced=0,slow=0}
local limits={1,2,5,10,20,50,100,250,500,1000,2500,5000,10000,math.huge}
local buckets,inFlight,peak={},0,0
local pending={}
local function percentile(p)
 local target=math.ceil(metrics.queries*p)
 if target==0 then return 'n/a' end
 local n=0
 for i,v in ipairs(limits)do
  n=n+(buckets[i] or 0)
  if n>=target then return v==math.huge and '>10000' or tostring(v) end
 end
 return 'n/a'
end
local function clone(x)
 if type(x)~='table' then return x end
 local r={};for k,v in pairs(x)do r[k]=clone(v)end;return r
end
F.copy=clone
local function family(t)
 if t:match('^fbank_')then return 'bank' end
 if t:match('^fp_')then return 'property' end
 if t:match('^fb_')then return 'business' end
 if t:match('^fl_') or t:match('^ft_')then return 'logistics' end
 if t:match('^fs_')then return 'sheriff' end
 if t:match('^ff_')then return 'farming' end
 if t:match('^fo_')then return 'outlaw' end
 if t:match('^frontier_stock_')then return 'inventory' end
 if t:match('^frontier_employment_')then return 'jobs' end
 if t:match('^frontier_auction_')then return 'trade' end
 if t:match('^frontier_skill_')then return 'skills' end
 if t:match('^frontier_world_')then return 'events' end
 return t:match('^frontier_([a-z]+)_')
end
local function names(sql)
 local set={}
 if type(sql)~='string' then return set end
 for t in sql:lower():gmatch('[%a_][%w_]*')do
  if t:match('^frontier_') or t:match('^f[blstfop]_') or t:match('^fbank_')then set[t]=true end
 end
 return set
end
local function dependencies(sql)
 local set=names(sql);local out={'*'}
 for t in pairs(set)do
  out[#out+1]=t
  local f=family(t);if f then out[#out+1]='@'..f end
 end
 table.sort(out);return out
end
local function stamp(keys)
 local a={};for i,k in ipairs(keys)do a[i]=tostring(versions[k] or 0)end
 return table.concat(a,':')
end
function F.version(sql)return stamp(dependencies(sql))end
local function apply(keys)
 for k in pairs(keys)do versions[k]=(versions[k] or 0)+1 end
end
local event='frontier:state:changed'
local resource=GetCurrentResourceName()
AddEventHandler(event,function(origin,keys)
 if origin~=resource and type(keys)=='table' then apply(keys)end
end)
function F.changed(keys)
 apply(keys);TriggerEvent(event,resource,keys)
end
local function mutation(sql,out)
 if type(sql)~='string' then return end
 local s=sql:lower():match('^%s*(.*)') or ''
 if s:match('^call%s')then
  local proc=s:match('^call%s+([%w_]+)')
  local f=proc and family(proc)
  if not f then out['*']=true;return end
  out['@'..f]=true
  if f=='trade' or f=='market' then
   out['@trade']=true;out['@market']=true;out['@inventory']=true;out['@economy']=true
  elseif f=='jobs' or f=='production' then
   out['@inventory']=true;out['@economy']=true;out['@market']=true;out['@logistics']=true
  elseif f=='bank' or f=='medical' or f=='business' then
   out['@economy']=true
  end
 elseif s:match('^insert%s') or s:match('^update%s') or s:match('^delete%s') or s:match('^replace%s') or s:match('^alter%s') or s:match('^truncate%s') then
  local found=names(s)
  if next(found)then for t in pairs(found)do out[t]=true end else out['*']=true end
 end
end
local function observe(method,sql,result)
 if result==nil or result==false or result==0 then return end
 if type(result)=='table' and tonumber(result.affectedRows)==0 then return end
 local keys={}
 if method=='transaction' and type(sql)=='table' then
  for _,q in ipairs(sql)do mutation(type(q)=='table' and (q.query or q[1]) or q,keys)end
 else mutation(sql,keys)end
 if next(keys)then metrics.writes=metrics.writes+1;F.changed(keys)end
end
-- Instrument await functions only: all returned values/errors remain identical.
-- Mutations broadcast invalidations; no implicit read caching or SQL rewriting.
for _,method in ipairs({'query','single','scalar','update','insert','transaction','prepare'})do
 local api=MySQL[method]
 if type(api)=='table' and type(api.await)=='function' then
  local original=api.await
  api.await=function(sql,args,...)
   local start=GetGameTimer()
   inFlight=inFlight+1;peak=math.max(peak,inFlight)
   local ok,result=pcall(original,sql,args,...)
   inFlight=inFlight-1
   local elapsed=math.max(0,GetGameTimer()-start)
   metrics.queries=metrics.queries+1;metrics.ms=metrics.ms+elapsed;metrics.maxMs=math.max(metrics.maxMs,elapsed)
   for i,v in ipairs(limits)do if elapsed<=v then buckets[i]=(buckets[i] or 0)+1;break end end
   if elapsed>=500 then
    metrics.slow=metrics.slow+1
    local op=type(sql)=='string' and (sql:match('^%s*[Cc][Aa][Ll][Ll]%s+([%w_]+)') or sql:match('^%s*(%a+)')) or method
    print(('[frontierdb/slow] %s %s %dms inflight=%d'):format(resource,op or method,elapsed,inFlight))
   end
   if not ok then metrics.errors=metrics.errors+1;observe(method,sql,true);error(result,0)end
   observe(method,sql,result)
   return result
  end
 end
end
local function lookup(mode,method,sql,args,ttl)
 local now=os.time()
 local key=mode..'\0'..method..'\0'..sql..'\0'..json.encode(args or {})
 local deps=dependencies(sql);local before=stamp(deps)
 local c=cache[key]
 if c and c.expires>now and c.stamp==before then
  if mode=='memo' or mode=='snapshot'then metrics.readHits=metrics.readHits+1 else metrics.idleHits=metrics.idleHits+1 end
  return clone(c.value)
 end
 if count>=4096 then
  for k,v in pairs(cache)do if v.expires<=now then cache[k]=nil;count=count-1 end end
  if count>=4096 then cache={};count=0 end
 end
 -- Only explicit read projections may share in-flight results. Never share
 -- transaction or recovery work. Copy before waking waiters; callers may
 -- mutate their own result immediately on return.
 local share=(mode=='memo' or mode=='snapshot') and type(promise)=='table' and type(promise.new)=='function' and Citizen and type(Citizen.Await)=='function'
 local flight=share and pending[key]
 if flight and flight.stamp==before then
  metrics.coalesced=metrics.coalesced+1
  local outcome=Citizen.Await(flight.result)
  if not outcome.ok then error(outcome.value,0) end
  if before==stamp(deps) then return clone(outcome.value) end
  before=stamp(deps);share=false
 end
 local mine
 if share then mine={stamp=before,result=promise.new()};pending[key]=mine end
 local ok,value=pcall(MySQL[method].await,sql,args or {})
 if mine then
  if pending[key]==mine then pending[key]=nil end
  mine.result:resolve({ok=ok,value=clone(value)})
 end
 if not ok then error(value,0) end
 local empty=method=='query' and type(value)=='table' and next(value)==nil
 local zero=method=='update' and tonumber(value)==0
 if before==stamp(deps) and ((mode=='memo' and value~=nil and not empty) or (mode=='snapshot' and type(value)=='table') or (mode=='scan' and empty) or (mode=='maintenance' and zero))then
  if not cache[key]then count=count+1 end
  cache[key]={stamp=before,expires=now+ttl,value=clone(value)}
 elseif cache[key]then cache[key]=nil;count=count-1 end
 return value
end
-- Positive rows are never cached by Scan. Time-based work has a short bounded
-- fallback even with no mutation. Journal writes wake scans immediately.
function F.scan(sql,args,ttl)return lookup('scan','query',sql,args,ttl or 300)end
function F.maintenance(sql,args,ttl)return lookup('maintenance','update',sql,args,ttl or 60)end
function F.memo(method,sql,args,ttl)return lookup('memo',method,sql,args,ttl or 300)end
function F.snapshot(sql,args,ttl)return lookup('snapshot','query',sql,args,ttl or 300)end
-- Local v4 UUIDs; SQL uniqueness and server-side authorization remain authoritative.
function F.uuid()
 return ('%08x-%04x-4%03x-%04x-%012x'):format(math.random(0,0xffffffff),math.random(0,0xffff),math.random(0,0xfff),math.random(0x8000,0xbfff),math.random(0,0xffffffffffff))
end
-- Due-time scheduler, instantiated per resource so callbacks never cross
-- resource boundaries. Only memory is polled; durable recovery is retained.
function F.scheduler(clock)
 clock=clock or GetGameTimer
 local tasks={}
 local api={}
 function api.add(name,options,fn)
  assert(type(name)=='string' and not tasks[name] and type(fn)=='function','invalid task')
  assert(type(options.interval)=='number' and options.interval>=100,'invalid interval')
  tasks[name]={name=name,fn=fn,interval=options.interval,min=options.min or 1000,
   watch=options.watch,version=options.watch and F.version(options.watch),next=clock(),last=-math.huge,
   runs=0,errors=0,maxMs=0}
 end
 function api.step()
  local now=clock();local chosen,deadline
  for _,t in pairs(tasks)do
   local due=t.next
   if t.watch and F.version(t.watch)~=t.version then due=math.min(due,math.max(now,t.last+t.min)) end
   if not deadline or due<deadline or (due==deadline and t.name<chosen.name) then chosen,deadline=t,due end
  end
  if not chosen or deadline>now then return math.max(1,math.min(500,deadline and deadline-now or 500)) end
  local t=chosen
  t.version=t.watch and F.version(t.watch)
  local ok,delay=pcall(t.fn)
  local finished=clock()
  t.last=finished;t.runs=t.runs+1;t.maxMs=math.max(t.maxMs,finished-now)
  if not ok then
   t.errors=t.errors+1;delay=math.max(t.interval,5000)
   t.version=t.watch and F.version(t.watch)
   print(('[frontier/scheduler] %s/%s failed; retry scheduled'):format(resource,t.name))
  end
  if type(delay)~='number' or delay~=delay then delay=t.interval end
  t.next=finished+math.max(t.min,math.min(300000,delay))
  return 0
 end
 function api.stats()
  local result={}
  for k,t in pairs(tasks)do result[k]={runs=t.runs,errors=t.errors,maxMs=t.maxMs,nextIn=math.max(0,t.next-clock())}end
  return result
 end
 return api
end
AddEventHandler('frontier:state:report',function(reset)
 print(('[frontierdb] %-24s SQL=%d ms=%d max=%d cache=%d idle-skips=%d writes=%d errors=%d p95<=%sms p99<=%sms slow=%d coalesced=%d inFlight=%d peak=%d'):format(resource,metrics.queries,metrics.ms,metrics.maxMs,metrics.readHits,metrics.idleHits,metrics.writes,metrics.errors,percentile(.95),percentile(.99),metrics.slow,metrics.coalesced,inFlight,peak))
 if reset then for k in pairs(metrics)do metrics[k]=0 end;buckets={};peak=inFlight end
end)
