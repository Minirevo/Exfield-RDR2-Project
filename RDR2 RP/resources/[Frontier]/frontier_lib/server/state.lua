-- Shared server-local state helpers. SQL is still authoritative for asset
-- commits. Only explicitly opted-in read projections and empty worker scans
-- are cached. No network events, client-supplied SQL or cached positive
-- transaction validation. Imported AFTER oxmysql and BEFORE resource scripts.
FrontierState={}
local F=FrontierState
local versions,cache={},{}
local count=0
local metrics={queries=0,ms=0,maxMs=0,readHits=0,idleHits=0,writes=0,errors=0,queueMs=0,maxQueueMs=0,deferred=0}
local background=setmetatable({},{__mode='k'})
local inFlight=0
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
   local start=GetGameTimer();local slot
   if type(GetResourceState)=='function' and GetResourceState('frontier_lib')=='started' then
    slot=exports.frontier_lib:AcquireDbSlot(background[coroutine.running()]==true)
    if not slot then
     if background[coroutine.running()]==true then metrics.deferred=metrics.deferred+1;error('frontier_db_background_deferred',0)end
     error('Frontier database admission queue unavailable',0)
    end
   end
   local queued=math.max(0,GetGameTimer()-start)
   metrics.queueMs=metrics.queueMs+queued;metrics.maxQueueMs=math.max(metrics.maxQueueMs,queued)
   start=GetGameTimer();inFlight=inFlight+1
   local ok,result=pcall(original,sql,args,...)
   local elapsed=math.max(0,GetGameTimer()-start);inFlight=inFlight-1
   if slot then exports.frontier_lib:ReleaseDbSlot(slot)end
   metrics.queries=metrics.queries+1;metrics.ms=metrics.ms+elapsed;metrics.maxMs=math.max(metrics.maxMs,elapsed)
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
  if mode=='memo' or mode=='snapshot' or mode=='optional'then metrics.readHits=metrics.readHits+1 else metrics.idleHits=metrics.idleHits+1 end
  return clone(c.value)
 end
 if count>=4096 then
  for k,v in pairs(cache)do if v.expires<=now then cache[k]=nil;count=count-1 end end
  if count>=4096 then cache={};count=0 end
 end
 local thread=coroutine.running();local prior=background[thread]
 if mode=='scan' or mode=='maintenance' then background[thread]=true end
 local ok,value=pcall(MySQL[method].await,sql,args or {})
 background[thread]=prior
 if not ok then
  if value=='frontier_db_background_deferred' and (mode=='scan' or mode=='maintenance') then return mode=='scan' and {} or 0 end
  error(value,0)
 end
 local empty=method=='query' and type(value)=='table' and next(value)==nil
 local zero=method=='update' and tonumber(value)==0
 if before==stamp(deps) and ((mode=='optional') or (mode=='memo' and value~=nil and not empty) or (mode=='snapshot' and type(value)=='table') or (mode=='scan' and empty) or (mode=='maintenance' and zero))then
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
-- Only explicit stable registry lookups may cache absence. Never use for
-- account provisioning, balances, receipts, or optimistic write checks.
function F.optional(method,sql,args,ttl)return lookup('optional',method,sql,args,ttl or 60)end
-- Local v4 UUIDs; SQL uniqueness and server-side authorization remain authoritative.
function F.uuid()
 return ('%08x-%04x-4%03x-%04x-%012x'):format(math.random(0,0xffffffff),math.random(0,0xffff),math.random(0,0xfff),math.random(0x8000,0xbfff),math.random(0,0xffffffffffff))
end
AddEventHandler('frontier:state:report',function(reset)
 print(('[frontierdb] %-24s SQL=%d ms=%d max=%d cache=%d idle-skips=%d writes=%d errors=%d queueMs=%d maxQueue=%d inFlight=%d deferred=%d'):format(resource,metrics.queries,metrics.ms,metrics.maxMs,metrics.readHits,metrics.idleHits,metrics.writes,metrics.errors,metrics.queueMs,metrics.maxQueueMs,inFlight,metrics.deferred))
 if reset then for k in pairs(metrics)do metrics[k]=0 end end
end)
