-- Mock only the RedM/SQL boundary. Exercise the actual private read and recovery modules.
GetCurrentResourceName=function()return 'frontier_inventory'end
GetGameTimer=function()return 0 end
RegisterCommand=function()end
FrontierLib={IsInteger=function(n)return n%1==0 end,Log=function()end}
InventoryConfig={Slots=30,WeightGrams=100000,QuickAmmoCapacity=30}
local reads=0
MySQL={query={await=function(sql,args)
 reads=reads+1
 assert(sql:find('IN %(%,')==nil and sql:find('IN %(%?,%?,%?%)'))
 assert(args[1]=='e_test' and args[2]=='p_test' and args[3]=='r_test')
 return {{id='e_test',kind='storage',slot_limit=4,weight_limit=10000,revision=9,slot=1,item_id='weapon_lancaster',quantity=1,metadata='normal',instance_id='gun'},
         {id='p_test',kind='player',slot_limit=30,weight_limit=100000,revision=12,slot=5,item_id='ammo_repeater',quantity=3,metadata='issued'},
         {id='r_test',kind='storage',slot_limit=200,weight_limit=100000000,revision=1}}
end}}
dofile('server/database.lua')
local ok,boxes=Inventory.LoadPrivateMany({'r_test','p_test','e_test'})
assert(ok and reads==1 and boxes.e_test.revision==9 and boxes.e_test.slots[1].instance=='gun')
assert(boxes.p_test.slots[5].quantity==3 and next(boxes.r_test.slots)==nil)
assert(not Inventory.LoadPrivateMany({'s_public'}))
assert(not Inventory.LoadPrivateMany({'e_test','e_test'}))

local meta={
 normal={loaded=2,sheriff_department='strawberry',sheriff_officer='a'},
 orphan={loaded=0,checkout={token='old',rounds=2},sheriff_department='strawberry',sheriff_officer='a'},
 issued={sheriff_department='strawberry',sheriff_officer='a'},
 civilian={}
}
local function copy(t)local r={};for k,v in pairs(t)do r[k]=type(v)=='table' and copy(v) or v end;return r end
local encoded=0
json={decode=function(v)return copy(assert(meta[v],v))end,encode=function(v)
 if v.loaded==nil then assert(v.sheriff_department=='strawberry' and v.sheriff_officer=='a');return 'issued' end
 encoded=encoded+1;local k='encoded'..encoded;meta[k]=copy(v);return k
end}
dofile('weapons.lua')
dofile('server/slots.lua')
dofile('server/ammo_recovery.lua')
Inventory.items={weapon_lancaster={grams=100,maxStack=1},ammo_repeater={grams=1,maxStack=100,metadata='civilian',classification='ammo'}}
Inventory.LoadPrivateMany=function()return true,boxes end
Inventory.Uuid=function()return 'test-uuid'end
local commits=0
Inventory.Commit=function(_,_,_,...)commits=commits+1;return true end
local gun=boxes.e_test.slots[1]
ok=Inventory.RecoverAmmo('test',false)
assert(ok and commits==0 and gun.metadata=='normal','normal holsters must not write or refund')
gun.metadata='orphan'
ok=Inventory.RecoverAmmo('test',false)
assert(ok and commits==1 and meta[gun.metadata].loaded==0 and not meta[gun.metadata].checkout)
assert(boxes.e_test.slots[3].metadata=='issued' and boxes.e_test.slots[3].quantity==2,'issued rounds must retain ownership')
gun.metadata='orphan'
boxes.e_test.weight_limit=0;boxes.p_test.weight_limit=0;boxes.r_test.weight_limit=0
ok=Inventory.RecoverAmmo('test',false)
assert(ok and commits==2 and meta[gun.metadata].loaded==2 and not meta[gun.metadata].checkout,'full bags must keep remaining rounds on weapon')
print('Batched private reads and recovery passed')
