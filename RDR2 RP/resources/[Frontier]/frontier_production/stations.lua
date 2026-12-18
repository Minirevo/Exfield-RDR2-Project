-- Station recipes are separate from legacy orders, which retain their frozen snapshots.
StationConfig={maxQueue=3,maxBatches=10,tickMs=1000,equipment=75,recipes={},items={}}
local C=StationConfig
C.roundMs=3000 -- 2.4s sweep, 0.6s result display
C.sweepMs=2400
C.targetWidth=.12
-- Same material tiers and quality curve as gathering. Regression test compares both.
local materials={crude={label='Crude iron',uses=60,yield=.85},iron={label='Iron',uses=120,yield=1},steel={label='Steel',uses=220,yield=1.2},hardened={label='Hardened steel',uses=350,yield=1.4}}
local toolNames={axe='Axe',pickaxe='Pickaxe',shovel='Shovel',pan='Gold pan',knife='Hunting knife',rod='Fishing rod',sickle='Sickle'}
local function encodeTool(material,q,maker)
 local m=materials[material];local durability,yield=1,1
 if q<20 then durability,yield=.65,.8 elseif q<40 then durability,yield=.85,.9 elseif q<60 then durability,yield=1,1 elseif q<80 then durability,yield=1.25,1.15 elseif q<95 then durability,yield=1.5,1.3 else durability,yield=1.8,1.5 end
 local uses=math.floor(m.uses*durability+.5)
 return ('{"condition":100,"material":%s,"materialId":%s,"quality":%d,"maxUses":%d,"uses":%d,"yield":%.4f,"manufacturer":%s}'):format(json.encode(m.label),json.encode(material),q,uses,uses,m.yield*yield,json.encode(maker))
end
local function item(id,name,grams,unique)
 C.items[id]={name=name,description=name,grams=grams,maxStack=unique and 1 or 40,category='Manufacturing'}
end
item('prod_copper','Copper ingot',700)
item('prod_gold','Refined gold',30)
item('prod_leather','Tanned leather',450)
item('prod_handle','Wooden tool handle',250)
item('prod_leather_strap','Leather strap',100)
item('prod_leather_pouch','Leather pouch',350,true)
item('prod_nails','Iron nails',50)
item('prod_horseshoe','Horseshoe',300,true)
item('prod_brick','Fired brick',800)
item('prod_raw_pottery','Unfired pottery',400)
item('prod_pottery','Clay pottery',500,true)
item('prod_glass','Glass',250)
item('prod_bottle','Glass bottle',180)
item('prod_preserved_fish','Preserved fish',350)
item('prod_meal','Prepared meal',450)
item('prod_herbal_extract','Herbal extract',100)
item('prod_gold_ring','Gold ring',25,true)
local function recipe(id,station,skill,name,inputs,output,count,manual,npc,quality)
 C.recipes[id]={id=id,station=station,skill=skill,name=name,inputs=inputs,output=output,quantity=count,manual=manual,npc=npc,quality=quality}
end
recipe('saw','sawmill','carpentry','Saw planks',{wood=2},'wooden_planks',3,8,90)
recipe('handle','carpentry','carpentry','Shape tool handles',{wooden_planks=1},'prod_handle',2,6,60)
recipe('medical_splint','carpentry','carpentry','Shape first-aid splints',{wooden_planks=1},'splint',2,6,60)
recipe('smelt','smeltery','metallurgy','Smelt iron',{iron_ore=2,coal=1},'iron_ingot',1,10,120)
recipe('copper','smeltery','metallurgy','Smelt copper',{gather_copper_ore=2,coal=1},'prod_copper',1,10,120)
recipe('refine_gold_dust','smeltery','metallurgy','Refine gold dust',{gather_gold_dust=6,coal=1},'prod_gold',1,10,120)
recipe('refine_gold_flakes','smeltery','metallurgy','Refine gold flakes',{gather_gold_flakes=3,coal=1},'prod_gold',1,10,120)
recipe('refine_gold_nugget','smeltery','metallurgy','Refine gold nugget',{gather_gold_nugget=1,coal=1},'prod_gold',1,10,120)
recipe('refine_gold_ore','smeltery','metallurgy','Smelt gold ore',{gather_gold_ore=2,coal=1},'prod_gold',1,10,120)
recipe('steel','forge','blacksmithing','Refine steel',{iron_ingot=1,coal=2},'gather_steel',1,10,120)
recipe('nails','anvil','blacksmithing','Forge nails',{iron_ingot=1},'prod_nails',8,6,60)
recipe('horseshoe','anvil','blacksmithing','Forge horseshoe',{iron_ingot=1},'prod_horseshoe',1,8,90,true)
for _,kind in ipairs({'axe','pickaxe','shovel','pan','knife','rod','sickle'}) do
 for _,material in ipairs({'crude','iron','steel','hardened'}) do
  local metal=(material=='steel' or material=='hardened') and 'gather_steel' or 'iron_ingot'
  local cost=material=='hardened' and 3 or material=='crude' and 1 or 2
  local inputs={[metal]=cost,prod_handle=1}
  if material=='hardened' then inputs.coal=1 end
  recipe('tool_'..kind..'_'..material,'anvil','blacksmithing',materials[material].label..' '..toolNames[kind],inputs,'gather_'..kind..'_'..material,1,10,180,'tool')
  C.recipes['tool_'..kind..'_'..material].material=material
 end
end
recipe('tan_pelt','tanning','leatherworking','Tan animal pelt',{gather_pelt=1,water=1},'prod_leather',1,8,120)
recipe('tan_hide','tanning','leatherworking','Tan wild hide',{gather_hide=1,water=1},'prod_leather',1,8,120)
recipe('tan_farm_hide','tanning','leatherworking','Tan farm hide',{farm_hide=1,water=1},'prod_leather',1,8,120)
-- Existing unique property furniture kits remain the actual placeable output IDs.
recipe('leather_strap','leatherwork','leatherworking','Cut leather straps',{prod_leather=1},'prod_leather_strap',3,6,60)
recipe('leather_pouch','leatherwork','leatherworking','Sew leather pouch',{prod_leather=2,prod_leather_strap=1},'prod_leather_pouch',1,10,180,true)
recipe('carpentry_chest','carpentry','carpentry','Build storage chest',{wooden_planks=5,prod_nails=4},'property_storage',1,10,180,true)
recipe('table','carpentry','carpentry','Build workbench',{wooden_planks=4,prod_nails=4},'property_table',1,10,180,true)
recipe('chair','carpentry','carpentry','Build chair',{wooden_planks=3,prod_nails=2},'property_chair',1,8,120,true)
recipe('cook','stove','cooking','Cook meat',{meat=1},'cooked_meat',1,6,60)
recipe('cook_farm','stove','cooking','Cook farm meat',{farm_meat=1},'cooked_meat',1,6,60)
recipe('meal','stove','cooking','Cook meal',{cooked_meat=1,farm_potato=1},'prod_meal',1,8,90)
recipe('preserve_fish','stove','cooking','Preserve fish',{gather_fish=1,coal=1},'prod_preserved_fish',1,8,90)
recipe('bake','oven','cooking','Bake bread',{flour=2,water=1},'bread',3,8,90)
recipe('mill','mill','milling','Mill wheat',{farm_wheat=3},'flour',2,6,60)
recipe('brick','kiln','ceramics','Fire bricks',{gather_clay=2,coal=1},'prod_brick',2,8,120)
recipe('shape','pottery','ceramics','Shape clay',{gather_clay=2,water=1},'prod_raw_pottery',1,6,60)
recipe('pottery','kiln','ceramics','Fire pottery',{prod_raw_pottery=1,coal=1},'prod_pottery',1,8,120,true)
recipe('glass','glass','glassmaking','Melt glass',{gather_sand=2,coal=1},'prod_glass',2,10,120)
recipe('bottle','glass','glassmaking','Shape bottles',{prod_glass=1,coal=1},'prod_bottle',2,8,90)
recipe('extract','apothecary','medicine','Prepare herbal extract',{gather_herbs=2,water=1},'prod_herbal_extract',1,6,60)
recipe('root_extract','apothecary','medicine','Prepare medicinal root extract',{gather_roots=2,water=1},'prod_herbal_extract',1,6,60)
recipe('aromatic_extract','apothecary','medicine','Prepare aromatic extract',{gather_aromatics=2,water=1},'prod_herbal_extract',1,6,60)
recipe('berry_extract','apothecary','medicine','Prepare berry extract',{gather_berries=3,water=1},'prod_herbal_extract',1,6,60)
recipe('cactus_extract','apothecary','medicine','Prepare desert fruit extract',{gather_cactus=2,water=1},'prod_herbal_extract',1,6,60)
recipe('tonic','apothecary','medicine','Prepare tonic',{prod_herbal_extract=1,prod_bottle=1},'tonic',1,8,90)
recipe('ring','jewellery','jewellery','Make gold ring',{prod_gold=1},'prod_gold_ring',1,10,180,true)

-- Freight components are manufactured through the established station/QTE system.
local components={
 {'logistics_frame','Wagon frame',8000,'carpentry','carpentry',{wooden_planks=8,prod_nails=12},4},
 {'logistics_wheel','Wagon wheel',3500,'carpentry','carpentry',{wooden_planks=4,prod_nails=4},3},
 {'logistics_axle','Wagon axle',6000,'anvil','blacksmithing',{iron_ingot=4,coal=1},4},
 {'logistics_fittings','Iron wagon fittings',1500,'anvil','blacksmithing',{iron_ingot=2},2},
 {'logistics_harness','Draft harness',2000,'leatherwork','leatherworking',{prod_leather=4,prod_leather_strap=3},3},
 {'logistics_lockpick','Lockpick',50,'anvil','blacksmithing',{iron_ingot=1},2},
}
for _,p in ipairs(components) do
 item(p[1],p[2],p[3],true)
 recipe(p[1],p[4],p[5],p[2],p[6],p[1],1,p[7]*3,120,p[1]~='logistics_lockpick')
 C.recipes[p[1]].componentRounds=p[7]
end
-- Complexity determines the number of timed actions per batch, not the number of output units.
recipe('saloon_stew','stove','cooking',"Beef stew",{farm_meat=1,farm_potato=1,water=1},'saloon_stew',2,8,120)
C.recipes.saloon_stew.componentRounds=2
recipe('saloon_steak','stove','cooking',"Steak dinner",{cooked_meat=1,farm_potato=1},'saloon_steak',1,8,120)
C.recipes.saloon_steak.componentRounds=2
recipe('saloon_eggs','stove','cooking',"Egg breakfast",{farm_egg=2,bread=1},'saloon_eggs',2,8,120)
C.recipes.saloon_eggs.componentRounds=2
recipe('saloon_sandwich','stove','cooking',"Meat sandwich",{bread=1,cooked_meat=1},'saloon_sandwich',2,8,120)
C.recipes.saloon_sandwich.componentRounds=2
recipe('saloon_soup','stove','cooking',"Vegetable soup",{farm_carrot=1,farm_potato=1,water=1},'saloon_soup',2,8,120)
C.recipes.saloon_soup.componentRounds=2
recipe('saloon_pie','oven','cooking',"Berry pie",{flour=1,gather_berries=2},'saloon_pie',2,8,120)
C.recipes.saloon_pie.componentRounds=2
recipe('saloon_fish','stove','cooking',"Fish dinner",{gather_fish=1,farm_potato=1},'saloon_fish',1,8,120)
C.recipes.saloon_fish.componentRounds=2
recipe('saloon_roast','oven','cooking',"Roast vegetables",{farm_carrot=1,farm_potato=1,farm_corn=1},'saloon_roast',2,8,120)
C.recipes.saloon_roast.componentRounds=2
recipe('saloon_tea','stove','cooking',"Herbal tea",{gather_herbs=1,water=1},'saloon_tea',2,8,120)
C.recipes.saloon_tea.componentRounds=2
recipe('saloon_juice','stove','cooking',"Berry juice",{gather_berries=2,water=1},'saloon_juice',2,8,120)
C.recipes.saloon_juice.componentRounds=2
recipe('saloon_milk','stove','cooking',"Glass of milk",{farm_milk=1},'saloon_milk',2,8,120)
C.recipes.saloon_milk.componentRounds=2
recipe('saloon_beer','stove','cooking',"Beer",{farm_wheat=2,water=1},'saloon_beer',2,8,120)
C.recipes.saloon_beer.componentRounds=3
recipe('saloon_whiskey','stove','cooking',"Whiskey",{farm_corn=3,prod_bottle=1},'saloon_whiskey',3,8,120)
C.recipes.saloon_whiskey.componentRounds=3
recipe('saloon_wine','stove','cooking',"Berry wine",{gather_berries=3,prod_bottle=1},'saloon_wine',3,8,120)
C.recipes.saloon_wine.componentRounds=3
recipe('saloon_brandy','stove','cooking',"Brandy",{apple=3,prod_bottle=1},'saloon_brandy',3,8,120)
C.recipes.saloon_brandy.componentRounds=3
recipe('saloon_chowder','stove','cooking','Corn chowder',{farm_corn=2,farm_milk=1,water=1},'saloon_chowder',2,8,130)
C.recipes.saloon_chowder.componentRounds=2;C.recipes.saloon_chowder.hospitality=true;C.recipes.saloon_chowder.qteMode='hold'
recipe('saloon_pancakes','grill','cooking','Berry pancakes',{flour=1,farm_egg=1,gather_berries=1},'saloon_pancakes',2,8,150)
C.recipes.saloon_pancakes.componentRounds=3;C.recipes.saloon_pancakes.hospitality=true;C.recipes.saloon_pancakes.qteMode='rhythm'
recipe('saloon_apple_tart','oven','cooking','Apple tart',{flour=1,apple=2,farm_egg=1},'saloon_apple_tart',2,8,150)
C.recipes.saloon_apple_tart.componentRounds=3;C.recipes.saloon_apple_tart.hospitality=true;C.recipes.saloon_apple_tart.qteMode='hold'
recipe('saloon_salad','prep','cooking','Garden salad',{farm_carrot=1,farm_broccoli=1},'saloon_salad',2,8,80)
C.recipes.saloon_salad.componentRounds=2;C.recipes.saloon_salad.hospitality=true;C.recipes.saloon_salad.qteMode='sequence'
recipe('saloon_grilled_corn','grill','cooking','Grilled corn',{farm_corn=2},'saloon_grilled_corn',2,8,100)
C.recipes.saloon_grilled_corn.componentRounds=2;C.recipes.saloon_grilled_corn.hospitality=true;C.recipes.saloon_grilled_corn.qteMode='rhythm'
recipe('saloon_breakfast_toast','prep','cooking','Breakfast toast',{bread=1,saloon_eggs=1,cooked_meat=1},'saloon_breakfast_toast',2,8,95)
C.recipes.saloon_breakfast_toast.componentRounds=2;C.recipes.saloon_breakfast_toast.hospitality=true;C.recipes.saloon_breakfast_toast.qteMode='sequence'
recipe('saloon_hot_milk','coffee','cooking','Hot milk',{farm_milk=1},'saloon_hot_milk',2,8,80)
C.recipes.saloon_hot_milk.componentRounds=2;C.recipes.saloon_hot_milk.hospitality=true;C.recipes.saloon_hot_milk.qteMode='hold'
recipe('saloon_apple_punch','bar','cooking','Apple punch',{apple=2,water=1},'saloon_apple_punch',2,8,90)
C.recipes.saloon_apple_punch.componentRounds=2;C.recipes.saloon_apple_punch.hospitality=true;C.recipes.saloon_apple_punch.qteMode='precision'
recipe('saloon_berry_spritzer','bar','cooking','Berry spritzer',{gather_berries=1,water=1},'saloon_berry_spritzer',2,8,85)
C.recipes.saloon_berry_spritzer.componentRounds=2;C.recipes.saloon_berry_spritzer.hospitality=true;C.recipes.saloon_berry_spritzer.qteMode='precision'
recipe('saloon_milk_coffee','coffee','cooking','Milk coffee',{hospitality_coffee_beans=1,farm_milk=1,water=1},'saloon_milk_coffee',2,8,120)
C.recipes.saloon_milk_coffee.componentRounds=3;C.recipes.saloon_milk_coffee.hospitality=true;C.recipes.saloon_milk_coffee.qteMode='hold'
recipe('saloon_coffee','coffee','cooking','Coffee',{hospitality_coffee_beans=1,water=1},'saloon_coffee',2,8,90)
C.recipes.saloon_coffee.componentRounds=2;C.recipes.saloon_coffee.hospitality=true;C.recipes.saloon_coffee.qteMode='hold'
recipe('saloon_rum','brewery','cooking','Rum',{hospitality_molasses=2,water=1,prod_bottle=1},'saloon_rum',2,8,240)
C.recipes.saloon_rum.componentRounds=3;C.recipes.saloon_rum.hospitality=true;C.recipes.saloon_rum.qteMode='hold'
for id,station in pairs({saloon_steak='grill',saloon_eggs='grill',saloon_fish='grill',saloon_sandwich='prep',saloon_tea='coffee',saloon_juice='bar',saloon_milk='bar',saloon_beer='brewery',saloon_whiskey='brewery',saloon_wine='brewery',saloon_brandy='brewery'})do
 local r=C.recipes[id];local k=id..'_specialized';local copy={};for a,b in pairs(r)do copy[a]=b end
 copy.id=k;copy.station=station;copy.npc=station=='brewery' and 240 or 90;copy.hospitality=true
 copy.qteMode=({grill='rhythm',prep='sequence',coffee='hold',bar='precision',brewery='hold'})[station]
 C.recipes[k]=copy
end
for id,r in pairs(C.recipes)do if id:match('^saloon_')then r.hospitality=true end end
local tiers={root_extract=1,aromatic_extract=1,berry_extract=1,cactus_extract=1,saw=1,handle=1,medical_splint=1,nails=1,smelt=2,copper=2,refine_gold_dust=2,refine_gold_flakes=2,refine_gold_nugget=2,refine_gold_ore=2,steel=2,horseshoe=2,tan_pelt=2,tan_hide=2,tan_farm_hide=2,leather_strap=1,leather_pouch=3,carpentry_chest=3,table=3,chair=2,cook=1,cook_farm=1,meal=2,preserve_fish=1,bake=2,mill=1,brick=2,shape=1,pottery=3,glass=2,bottle=2,extract=1,tonic=3,ring=4}
local toolTiers={crude=2,iron=3,steel=4,hardened=5}
for id,r in pairs(C.recipes) do
 r.rounds=assert(r.material and toolTiers[r.material] or r.componentRounds or tiers[id],'Missing production tier: '..id)
 r.manual=r.rounds*C.roundMs/1000
 local kind=id:match('^tool_([^_]+)_');local labels={axe='Axes',pickaxe='Pickaxes',shovel='Shovels',pan='Gold pans',knife='Knives',rod='Fishing rods',sickle='Sickles'}
 r.category=r.hospitality and 'Hospitality' or labels[kind] or (id:match('^logistics_') and 'Wagon components' or (r.quality and 'Crafted goods' or 'Materials & supplies'))
 r.difficulty=({'Basic','Easy','Intermediate','Advanced','Expert'})[r.rounds]
end

StationRules={}
local R=StationRules
R.encodeTool=encodeTool
function R.npcQuality(level,random)
 return (random or math.random)(0,math.max(0,math.min(100,math.floor(level))))
end
function R.manualQuality(level,score,equipment)
 return math.max(0,math.min(100,math.floor(level*.4+math.max(0,math.min(1,score))*40+equipment*.2+.5)))
end
function R.score(elapsed,target)
 return math.max(0,1-math.abs((elapsed%1600)/1600-target)/.185)
end
-- A single sweep per round, with a hard time window. Missing rounds count as zero.
function R.roundScore(elapsed,round,roundMs,sweepMs,target,width)
 local relative=elapsed-(round-1)*roundMs
 if relative<0 or relative>sweepMs then return nil end
 local distance=math.abs(relative/sweepMs-target)
 local limit=width or .18
 -- The displayed green area is inclusive, including both edges.
 if distance>limit+1e-9 then return 0 end
 return .25+.75*math.max(0,1-distance/limit)
end
-- Client strike time is accepted only within a bounded server-observed transit window.
-- The server still chooses the target and calculates the result, never accepts a score.
function R.strikeElapsed(received,claimed,ping)
 if type(claimed)~='number' or claimed%1~=0 or claimed<0 or type(received)~='number' then return nil end
 local budget=math.max(100,math.min(350,(tonumber(ping) or 0)+100))
 local offset=received-claimed
 if offset< -25 or offset>budget then return nil end
 return claimed
end
function R.batchScore(scores,batch,rounds)
 local total=0
 for i=(batch-1)*rounds+1,batch*rounds do total=total+(scores[i] or 0) end
 return total/rounds
end
function R.materials(recipe,n)
 local out={}
 for id,count in pairs(recipe.inputs) do out[#out+1]={id=id,count=count*n} end
 table.sort(out,function(a,b)return a.id<b.id end);return out
end
function R.outputs(recipe,n,level,mode,score,equipment,maker)
 if not recipe.quality then
  local count=recipe.quantity*n
  if recipe.hospitality and mode=='manual' then
   for batch=1,n do local performance=type(score)=='table' and (score[batch]or 0)or tonumber(score)or 0;if performance>=.85 then count=count+1 end end
  end
  return {{id=recipe.output,count=count}}
 end
 local out={}
 for j=1,recipe.quantity*n do
  local performance=type(score)=='table' and (score[math.floor((j-1)/recipe.quantity)+1] or 0) or score
  local q=mode=='npc' and R.npcQuality(level) or R.manualQuality(level,performance,equipment)
  local meta=recipe.quality=='tool' and encodeTool(recipe.material,q,maker) or json.encode({quality=q,manufacturer=maker})
  out[#out+1]={id=recipe.output,count=1,metadata=meta}
 end
 return out
end

function R.timing(r,level)
 local widths={.20,.15,.11,.075,.05,.04,.03}
 local sweeps={3000,2700,2500,2000,1600,1450,1300}
 local i=math.min(7,r.rounds)
 local width=widths[i]*(1+.2*math.max(0,math.min(99,(level or 1)-1))/99)
 local sweep=sweeps[i]
 if r.manualOnly then return 10000,3000,width end
 return sweep+600,sweep,width
end

-- Manual interaction profiles only; recipes, NPC duration, output and settlement stay unchanged.
local stationModes={sawmill='rhythm',carpentry='rhythm',anvil='rhythm',mill='rhythm',
 smeltery='hold',forge='hold',oven='hold',kiln='hold',glass='hold',stove='hold',
 tanning='sequence',leatherwork='sequence',pottery='hold',apothecary='sequence'}
function R.qteMode(r)
 if not r or r.manualOnly or r.station=='gunsmith' then return 'precision' end
 if r.qteMode then return r.qteMode end
 if r.id=='extract' then return 'hold' end
 if r.id=='shape' then return 'hold' end
 return stationModes[r.station] or 'precision'
end
function R.qteChallenges(r,targets,width,random,mixed)
 random=random or math.random
 local primary=R.qteMode(r);local out={}
 local rotation={precision='sequence',sequence='precision',hold='precision',rhythm='precision'}
 local offset=mixed and random(0,2) or 0
 if r and r.hospitality then mixed=false end
 for i,target in ipairs(targets)do
  local mode=primary
  if mixed and (i+offset)%3==2 then mode=rotation[primary] elseif mixed and (i+offset)%3==0 then mode=primary=='rhythm' and 'hold' or 'rhythm' end
  local q={mode=mode,target=target,width=width,keys={'SPACE'},positions={target}}
  if mode=='hold' then
   q.target=.35+target*.35;q.width=math.max(.15,width);q.positions={q.target}
  elseif mode=='rhythm' then
   q.positions={.28,.72};q.keys={'SPACE','SPACE'};q.width=math.max(.12,math.min(.18,width))
  elseif mode=='sequence' then
   q.positions={.18,.5,.82};q.keys={}
   for k=1,3 do q.keys[k]=random(1,2)==1 and 'SPACE' or 'E' end
   -- Always require both controls at least once.
   if q.keys[1]==q.keys[2] and q.keys[2]==q.keys[3] then q.keys[3]=q.keys[1]=='SPACE' and 'E' or 'SPACE' end
   q.width=math.max(.12,math.min(.15,width))
  end
  out[i]=q
 end
 return out
end
local function timingScore(position,target,width)
 local distance=math.abs(position-target)
 if distance>width+1e-9 then return 0 end
 return .25+.75*math.max(0,1-distance/width)
end
-- Each server-owned round state accepts only ordered inputs, bounded by the actual round clock.
-- Return accepted, cumulative score, round complete, steps done. No client score accepted.
function R.qteInput(q,state,relative,sweep,edge,key)
 if type(relative)~='number' or relative<0 or relative>sweep or state.done then return false end
 if q.mode=='hold' then
  if key~='SPACE' then return false end
  if edge=='down' and not state.down then
   state.down=relative
   if relative>sweep*.35 then state.done=true;return true,0,true,1 end
   return true,0,false,0
  elseif edge=='up' and state.down and relative>=state.down then
   state.done=true
   return true,timingScore((relative-state.down)/sweep,q.target,q.width),true,1
  end
  return false
 end
 if edge~='down' or (key~='SPACE' and key~='E') or (state.last and relative-state.last<80) then return false end
 local index=(state.step or 0)+1
 if index>#q.keys then return false end
 state.last=relative;state.step=index
 local score=key==q.keys[index] and timingScore(relative/sweep,q.positions[index],q.width) or 0
 state.total=(state.total or 0)+score;state.done=index==#q.keys
 return true,state.total/#q.keys,state.done,index
end
