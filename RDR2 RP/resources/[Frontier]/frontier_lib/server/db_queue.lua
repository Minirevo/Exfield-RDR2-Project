-- Shared server-local admission queue, not a transaction manager.
-- At most one background scan occupies the driver at a time; ordinary
-- player requests retain the other slots. No SQL or credentials here.
FrontierDbQueue={}
function FrontierDbQueue.new(limit,backgroundLimit,maxQueued)
 local s={active={},foreground={},background={},count=0,bgCount=0,nextId=0,
  maxQueued=maxQueued,limit=limit,backgroundLimit=backgroundLimit,granted=0,rejected=0}
 local function remove(q)
  if #q==0 then return end
  return table.remove(q,1)
 end
 function s:pump()
  while self.count<self.limit do
   local r=remove(self.foreground)
   if not r and self.bgCount<self.backgroundLimit then r=remove(self.background)end
   if not r then break end
   self.nextId=self.nextId+1
   local id=self.nextId;self.active[id]=r;self.count=self.count+1
   if r.background then self.bgCount=self.bgCount+1 end
   self.granted=self.granted+1
   r.resolve(id)
  end
 end
 function s:submit(owner,background,resolve)
  if #self.foreground+#self.background>=self.maxQueued then self.rejected=self.rejected+1;resolve(false);return end
  local q=background and self.background or self.foreground
  q[#q+1]={owner=owner,background=background,resolve=resolve}
  self:pump()
 end
 function s:tryBackground(owner)
  if self.count>=self.limit or self.bgCount>=self.backgroundLimit or #self.foreground>0 then return false end
  local id;self:submit(owner,true,function(v)id=v end);return id or false
 end
 function s:release(owner,id)
  local r=self.active[id]
  if not r or r.owner~=owner then return false end
  self.active[id]=nil;self.count=self.count-1
  if r.background then self.bgCount=self.bgCount-1 end
  self:pump();return true
 end
 function s:stop(owner)
  for _,q in ipairs({self.foreground,self.background})do
   for i=#q,1,-1 do if q[i].owner==owner then local r=table.remove(q,i);r.resolve(false)end end
  end
  for id,r in pairs(self.active)do if r.owner==owner then
   self.active[id]=nil;self.count=self.count-1
   if r.background then self.bgCount=self.bgCount-1 end
  end end
  self:pump()
 end
 function s:stats()
  return {active=self.count,backgroundActive=self.bgCount,foregroundWaiting=#self.foreground,
   backgroundWaiting=#self.background,granted=self.granted,rejected=self.rejected,limit=self.limit}
 end
 return s
end
