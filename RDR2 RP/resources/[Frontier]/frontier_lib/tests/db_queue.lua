dofile('server/db_queue.lua')
local s=FrontierDbQueue.new(4,1,16);local ids={}
local function submit(k,b)s:submit(k,b,function(id)ids[k]=id end)end
submit('bg1',true);submit('bg2',true);assert(ids.bg1 and not ids.bg2)
submit('a',false);submit('b',false);submit('c',false);submit('d',false)
assert(s:stats().active==4 and not ids.d)
assert(not s:release('other',ids.a))
assert(s:release('a',ids.a) and ids.d and not ids.bg2)
assert(s:release('bg1',ids.bg1) and ids.bg2)
s:stop('bg2');assert(s:stats().backgroundActive==0)
assert(s:stats().active==3)
print('Database admission queue tests passed')
