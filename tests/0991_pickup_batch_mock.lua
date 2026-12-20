-- Exercise the exact inventory export body with a copy-on-load mock of the
-- existing transaction API. No database changes before Commit.
local root='resources/[Frontier]/frontier_inventory/server/interface.lua'
local f=assert(io.open(root));local source=f:read('*a');f:close()
local start=assert(source:find("trusted('HospitalityPickupBatch'",1,true));local stop=assert(source:find("trusted('HospitalityPickup',",start,true))
local fn
function trusted(name,cb)assert(name=='HospitalityPickupBatch');fn=cb end
local function copy(t)if type(t)~='table'then return t end;local o={};for k,v in pairs(t)do o[k]=copy(v)end;return o end
json={encode=function(v)return table.concat(v,':')end};Config={Slots=8,WeightGrams=1000}
local fixture=('a'):rep(32);local who=('b'):rep(32);local key=('c'):rep(32)
local original={['s_business_'..fixture]={slots={{item='coffee',quantity=3},{item='meal',quantity=2}},slot_limit=8},['p_'..who]={slots={},slot_limit=8}}
local commits,receipts,fail=0,{},false
Inventory={
 Id=function(v,max)return type(v)=='string' and #v<=max end,
 Int=function(v,max)return type(v)=='number' and v>=1 and v<=max and v%1==0 end,
 items={coffee={stackable=true,transfer=true,store=true},meal={stackable=true,transfer=true,store=true}},
 IsDepartmentSupply=function(e)return e.department end,
 Replay=function(k,a,fp)return true,receipts[k]~=nil end,
 Load=function(k)local v=copy(original[k]);if v then v.id=k;return true,v end;return false,'not_found' end,
 Ensure=function()return true end,
 Take=function(b,s,n)local v=b.slots[s];assert(v and v.quantity>=n);v.quantity=v.quantity-n;return true,{item=v.item,quantity=n}end,
 Place=function(b,e)if fail and e.item=='meal'then return false,'full'end;b.slots[#b.slots+1]=e;return true end,
 Commit=function(k,actor,fp,a,b)commits=commits+1;receipts[k]=true;original[a.id]=copy(a);original[b.id]=copy(b);return true,k end
}
assert(load(source:sub(start,stop-1)))()
local needs={{item='coffee',quantity=2},{item='meal',quantity=1}}
assert(not fn('frontier_property',fixture,who,needs,key))
fail=true;assert(not fn('frontier_business',fixture,who,needs,key));assert(commits==0 and original['s_business_'..fixture].slots[1].quantity==3)
fail=false;assert(fn('frontier_business',fixture,who,needs,key));assert(commits==1 and original['s_business_'..fixture].slots[1].quantity==1 and original['p_'..who].slots[2].quantity==1)
assert(fn('frontier_business',fixture,who,needs,key));assert(commits==1)
assert(not fn('frontier_business',fixture,who,{{item='coffee',quantity=20},{item='meal',quantity=1}},('d'):rep(32)))
print('PASS: actual batch pickup boundary checks, atomic failure, exact successful transfer, replay and bounded request')
