-- Pure Lua fake database. Execute real layout, slot and commit code.
local function clone(x)
 if type(x)~='table'then return x end
 local r={};for k,v in pairs(x)do r[k]=clone(v)end;return r
end
local function serial(v)
 if type(v)=='string'then return string.format('%q',v)end
 if type(v)~='table'then return tostring(v)end
 local keys={};for k in pairs(v)do keys[#keys+1]=k end
 table.sort(keys,function(a,b)return tostring(a)<tostring(b)end)
 local s={};for _,k in ipairs(keys)do s[#s+1]=serial(k)..':'..serial(v[k])end
 return '{'..table.concat(s,',')..'}'
end
local encoded={}
json={encode=function(v)local s=serial(v);encoded[s]=clone(v);return s end,decode=function(s)return clone(encoded[s] or {})end}
function GetCurrentResourceName()return 'frontier_inventory'end
function AddEventHandler()end
function CreateThread()end
function RegisterCommand()end
FrontierLib={IsInteger=function(n)return n%1==0 end,Log=function()end}
InventoryConfig={DeltaCommits=true,LayoutCheckpointSeconds=300}
local db={revision=0,slots={[1]={item='bread',quantity=10,metadata='{}'}}}
local receipts,reads,writes,lost={},0,0,false
local id='p_f_test'
local function query(sql,args)
 if sql:match('^CALL')then
  writes=writes+1
  local key=args[1];if receipts[key] then return {{{code='ok',replayed=1}}}end
  local c=assert(encoded[args[4]])[1]
  assert(c.id==id)
  if c.revision~=db.revision then return {{{code='conflict'}}}end
  for _,slot in ipairs(c.removed or {})do db.slots[slot]=nil end
  for _,r in ipairs(c.entries)do db.slots[r.slot]={item=r.item,quantity=r.quantity,metadata=r.metadata,instance=r.instance}end
  db.revision=db.revision+1;receipts[key]=true
  if lost then lost=false;error('lost reply')end
  return {{{code='ok',replayed=0}}}
 end
 reads=reads+1
 local out={}
 for i,s in pairs(db.slots)do out[#out+1]={id=id,kind='player',slot_limit=6,weight_limit=10000,revision=db.revision,slot=i,item_id=s.item,quantity=s.quantity,metadata=s.metadata,instance_id=s.instance}end
 if #out==0 then out[1]={id=id,kind='player',slot_limit=6,weight_limit=10000,revision=db.revision}end
 return out
end
MySQL={query={await=query}}
local uuid=0
FrontierState={memo=function(_,sql,args)return query(sql,args)end,uuid=function()uuid=uuid+1;return 'operation-'..uuid end,changed=function()end}
dofile('server/database.lua')
Inventory.items.bread={name='Bread',grams=100,maxStack=20,metadata='{}',stackable=true,store=true}
Inventory.BeltEligible=function()return false end
dofile('server/slots.lua')
local function move(a,b,n,rev,token,action)
 local ok,p=Inventory.Arrange(id,action or 'move',{slot=a,target=b,quantity=n,revision=rev,layoutVersion=token},function()return true end)
 assert(ok,p);return p
end
local patch=move(1,2,10,0)
assert(patch.revision==1 and patch.slots[1].slot==2)
local baseline=reads
for i=1,100 do local a=i%2==1 and 2 or 1;patch=move(a,3-a,10,patch.revision,patch.layoutVersion)end
assert(reads==baseline and writes==0,'layout must not touch SQL during gameplay')
patch=move(2,3,4,patch.revision,patch.layoutVersion,'split')
assert(#patch.slots==2 and patch.slots[1].quantity+patch.slots[2].quantity==10)
patch=move(3,2,4,patch.revision,patch.layoutVersion)
assert(#patch.slots==1 and patch.slots[1].quantity==10)
assert(Inventory.FlushLayout(id) and writes==1 and db.revision==1)
assert(db.slots[2].quantity==10 and db.slots[1]==nil)
local savedToken=patch.layoutVersion
assert(Inventory.LayoutMatches(id,1,savedToken))
patch=move(2,4,10,1,savedToken)
lost=true
local ok,why=Inventory.FlushLayout(id);assert(not ok and why=='database_error')
assert(db.revision==2 and db.slots[4].quantity==10)
assert(not Inventory.Arrange(id,'sort',{revision=patch.revision,layoutVersion=patch.layoutVersion}))
assert(Inventory.FlushLayout(id) and db.revision==2,'receipt replay must not increment twice')
patch=move(4,5,10,2,patch.layoutVersion)
-- Another durable writer changes ownership/quantity before checkpoint.
db.revision=3;db.slots[4].quantity=8
ok,why=Inventory.FlushLayout(id);assert(not ok and why=='conflict')
assert(db.slots[4].quantity==8 and db.slots[5]==nil)
assert(not Inventory.LayoutMatches(id,3,patch.layoutVersion),'discarded visual revision cannot target changed goods')
local found,box=Inventory.Load(id);assert(found and box.slots[4].quantity==8)
print('Authoritative satchel checkpoint tests passed')
