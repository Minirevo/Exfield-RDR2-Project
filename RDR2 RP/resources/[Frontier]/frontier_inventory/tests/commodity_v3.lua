Inventory={items={wood={grams=100,maxStack=10,stackable=true,transfer=true,store=true,metadata='{}'},tool={grams=500,maxStack=1,stackable=false,transfer=true,store=true,metadata='{}'}}}
function Inventory.Int(n,max)return type(n)=='number' and n>=1 and n<=max and n%1==0 end
dofile('server/slots.lua')
local function box(commercial,bulk)return {slots={},slot_limit=100,weight_limit=1000000,commercial=commercial,bulk=bulk} end
local a=box(true,false)
assert(Inventory.Place(a,{item='wood',quantity=500,metadata='{}'}))
assert(Inventory.Place(a,{item='wood',quantity=100,metadata='{}'}))
assert(a.slots[1].quantity==600 and a.slots[2]==nil)
assert(not Inventory.Move(a,1,2,100,true))
local ok,stack=Inventory.Take(a,1,20);assert(ok)
local p=box(false,false);assert(Inventory.Place(p,stack))
assert(p.slots[1].quantity==10 and p.slots[2].quantity==10)
assert(Inventory.Place(a,{item='tool',quantity=1,metadata='{"quality":50}',instance='unique-one'}))
assert(Inventory.Place(a,{item='tool',quantity=1,metadata='{"quality":80}',instance='unique-two'}))
assert(a.slots[2].instance=='unique-one' and a.slots[3].instance=='unique-two')
local npc=box(false,true);assert(Inventory.Place(npc,{item='wood',quantity=300,metadata='{}'}));npc.slots[1].reserved=250
assert(not Inventory.Take(npc,1,51));assert(Inventory.Take(npc,1,50));assert(npc.slots[1].quantity==250)
assert(not Inventory.Place(npc,{item='tool',quantity=1,metadata='{}',instance='unique-three'}))
print('Economy V3: bulk stock, reservations and unique item tests passed')
