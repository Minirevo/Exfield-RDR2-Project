-- Shared, explicit commodity catalogue. Unique and metadata-bearing items stay physical.
MarketCatalogV3={}
local V=MarketCatalogV3
V.sites={
 valentine_saloon={name="Valentine Saloon",kind='saloon',region='valentine',point={x=-313.8,y=805.1,z=118.98}},
 rhodes_saloon={name="Rhodes Saloon",kind='saloon',region='rhodes',point={x=1341.2,y=-1374.9,z=80.5}},
 blackwater_saloon={name="Blackwater Saloon",kind='saloon',region='blackwater',point={x=-813.7,y=-1317.7,z=43.9}},
 saintdenis_saloon={name="Saint Denis Saloon",kind='saloon',region='saint_denis',point={x=2635.1,y=-1225.5,z=53.4}},
 valentine={name='Valentine General Store',kind='general',region='valentine',point={x=-324.628,y=803.9818,z=116.88}},
 rhodes={name='Rhodes General Store',kind='general',region='rhodes',point={x=1330.227,y=-1293.41,z=76.021}},
 strawberry={name='Strawberry General Store',kind='general',region='strawberry',point={x=-1789.66,y=-387.918,z=159.32}},
 blackwater={name='Blackwater General Store',kind='general',region='blackwater',point={x=-784.738,y=-1321.73,z=42.884}},
 armadillo={name='Armadillo General Store',kind='general',region='armadillo',point={x=-3687.34,y=-2623.53,z=-13.43}},
 tumbleweed={name='Tumbleweed General Store',kind='general',region='tumbleweed',point={x=-5485.7,y=-2938.08,z=-0.299}},
 stdenis={name='Saint Denis General Store',kind='general',region='saint_denis',point={x=2824.863,y=-1319.74,z=45.755}},
 vanhorn={name='Van Horn General Store',kind='general',region='vanhorn',point={x=3025.42,y=561.791,z=43.722}},
 blackwaterfishing={name='Blackwater Bait Shop',kind='fishing',region='blackwater',point={x=-756.069,y=-1360.76,z=43.724}},
 wapiti={name='Wapiti Trading Post',kind='trading',region='valentine',point={x=449.7435,y=2216.437,z=245.3}},
 valentinegunstore={name='Valentine Gunsmith',kind='gunsmith',region='valentine',point={x=-280.4646,y=779.0331,z=119.254}},
 saintdgunstore={name='Saint Denis Gunsmith',kind='gunsmith',region='saint_denis',point={x=2716.73,y=-1285.27,z=49.63}},
 rhodesgunstore={name='Rhodes Gunsmith',kind='gunsmith',region='rhodes',point={x=1323.04,y=-1321.56,z=77.889}},
 annesburggunstore={name='Annesburg Gunsmith',kind='gunsmith',region='annesburg',point={x=2948.16,y=1318.79,z=44.82}},
 tumbleweedgunstore={name='Tumbleweed Gunsmith',kind='gunsmith',region='tumbleweed',point={x=-5506.42,y=-2964.27,z=-0.64}},
 valentinebutcher={name='Valentine Butcher',kind='butcher',region='valentine',point={x=-335.7698,y=762.8827,z=116.5357}},
 blackwaterbutcher={name='Blackwater Butcher',kind='butcher',region='blackwater',point={x=-752.7546,y=-1288.8815,z=43.3985}},
 saintdenisbutcher={name='Saint Denis Butcher',kind='butcher',region='saint_denis',point={x=2821.2917,y=-1327.5411,z=46.5656}},
}
V.products={
 saloon_chowder={'Corn chowder',95,.08,'food'},
 saloon_pancakes={'Berry pancakes',105,.08,'food'},
 saloon_apple_tart={'Apple tart',95,.08,'food'},
 saloon_salad={'Garden salad',75,.08,'food'},
 saloon_grilled_corn={'Grilled corn',55,.08,'food'},
 saloon_breakfast_toast={'Breakfast toast',80,.08,'food'},
 saloon_hot_milk={'Hot milk',45,.08,'food'},
 saloon_apple_punch={'Apple punch',55,.08,'food'},
 saloon_berry_spritzer={'Berry spritzer',60,.08,'food'},
 saloon_milk_coffee={'Milk coffee',75,.08,'food'},
 hospitality_coffee_beans={'Coffee beans',22,.08,'food'},
 hospitality_molasses={'Molasses',30,.08,'food'},
 saloon_stew={"Beef stew",115,.08,'food'},
 saloon_steak={"Steak dinner",145,.08,'food'},
 saloon_eggs={"Egg breakfast",75,.08,'food'},
 saloon_sandwich={"Meat sandwich",85,.08,'food'},
 saloon_soup={"Vegetable soup",65,.08,'food'},
 saloon_pie={"Berry pie",95,.08,'food'},
 saloon_fish={"Fish dinner",110,.08,'food'},
 saloon_roast={"Roast vegetables",70,.08,'food'},
 saloon_tea={"Herbal tea",40,.08,'food'},
 saloon_juice={"Berry juice",50,.08,'food'},
 saloon_milk={"Glass of milk",35,.08,'food'},
 saloon_coffee={"Coffee",55,.08,'food'},
 saloon_beer={"Beer",65,.08,'food'},
 saloon_whiskey={"Whiskey",110,.08,'food'},
 saloon_wine={"Berry wine",85,.08,'food'},
 saloon_brandy={"Brandy",125,.08,'food'},
 saloon_rum={"Rum",120,.08,'food'},
 apple={'Apple',15,.25,'food'},bandage={'Bandage',40,.08,'durable'},splint={'First-aid splint',65,.03,'durable'},tonic={'Health tonic',85,.03,'durable'},
 weapon_oil={'Weapon care supplies',75,.03,'durable'},maintenance_parts={'Maintenance supplies',175,.02,'durable'},gather_bait={'Fishing bait',5,.1,'durable'},
 cooked_meat={'Cooked meat',65,.3,'food'},farm_meat={'Farm meat',35,.2,'food'},
 farm_carrot={'Carrots',12,.16,'food'},farm_potato={'Potatoes',12,.18,'food'},farm_corn={'Corn',12,.18,'food'},
 farm_broccoli={'Broccoli',15,.10,'food'},farm_artichoke={'Artichokes',18,.08,'food'},farm_egg={'Eggs',12,.15,'food'},
 farm_tobacco={'Tobacco',18,.05,'durable'},farm_hay={'Hay',12,.08,'industrial'},farm_wool={'Wool',22,.05,'industrial'},
 farm_water={'Farm water',8,.05,'industrial'},farm_manure={'Manure',6,.03,'industrial'},farm_fertilizer={'Fertilizer',25,.03,'industrial'},farm_hide={'Farm hide',20,.04,'industrial'},
 gather_copper_ore={'Copper ore',24,.05,'industrial'},gather_gold_ore={'Gold ore',60,.02,'industrial'},gather_gold_dust={'Gold dust',15,.01,'industrial'},
 gather_gold_flakes={'Gold flakes',35,.01,'industrial'},gather_gold_nugget={'Gold nugget',100,.01,'industrial'},gather_clay={'Clay',10,.05,'industrial'},gather_sand={'Sand',10,.05,'industrial'},
 gather_herbs={'Herbs',12,.04,'industrial'},gather_berries={'Berries',12,.08,'food'},gather_hide={'Wild hide',20,.04,'industrial'},gather_steel={'Steel',140,.04,'industrial'},
 prod_copper={'Copper ingot',80,.03,'industrial'},prod_gold={'Refined gold',180,.01,'industrial'},prod_handle={'Tool handle',35,.05,'industrial'},
 prod_leather_strap={'Leather strap',25,.05,'industrial'},prod_nails={'Nails',12,.1,'industrial'},prod_brick={'Bricks',30,.05,'industrial'},
 prod_raw_pottery={'Raw pottery',30,.03,'industrial'},prod_glass={'Glass',35,.03,'industrial'},prod_bottle={'Glass bottles',30,.03,'industrial'},
 prod_preserved_fish={'Preserved fish',65,.08,'food'},prod_meal={'Prepared meal',95,.12,'food'},prod_herbal_extract={'Herbal extract',40,.03,'industrial'}
}
for _,crop in ipairs({'carrot','potato','corn','wheat','tobacco','cotton','broccoli','artichoke'}) do V.products['farm_seed_'..crop]={crop..' seeds',5,.025,'industrial'} end
for id,a in pairs(FrontierWeaponRules and FrontierWeaponRules.ammunition or {}) do if id~='ammo_arrow' then V.products[id]={a.name,a.price,.025,'durable'} end end
V.kinds={
 saloon={"saloon_chowder","saloon_pancakes","saloon_apple_tart","saloon_salad","saloon_grilled_corn","saloon_breakfast_toast","saloon_hot_milk","saloon_apple_punch","saloon_berry_spritzer","saloon_milk_coffee","saloon_stew","saloon_steak","saloon_eggs","saloon_sandwich","saloon_soup","saloon_pie","saloon_fish","saloon_roast","saloon_tea","saloon_juice","saloon_milk","saloon_coffee","saloon_beer","saloon_whiskey","saloon_wine","saloon_brandy","saloon_rum"},
 general={'hospitality_coffee_beans','hospitality_molasses','bread','water','apple','bandage','splint','tonic','weapon_oil','gather_bait','farm_hay','farm_fertilizer','farm_wheat','farm_corn'},
 trading={'bread','water','apple','bandage','splint','tonic','gather_bait'},
 butcher={'meat','cooked_meat','gather_fish','gather_pelt','gather_hide','farm_meat','farm_hide','farm_egg','farm_milk'},
 fishing={'gather_bait','gather_fish','prod_preserved_fish'},
 gunsmith={'weapon_oil','maintenance_parts'}
}
-- Shared regional trade goods. The same catalogue drives the market and shops.
V.localBuyers={
 general={'farm_wheat','farm_corn','farm_potato','farm_carrot','farm_egg','farm_milk','farm_wool','farm_cotton','farm_tobacco','flour','wood','wooden_planks','prod_nails','prod_leather','gather_herbs','gather_berries'},
 trading={'gather_pelt','gather_hide','gather_herbs','gather_berries','farm_wool','farm_hide','prod_leather'},
 butcher={'meat','gather_fish','gather_pelt','gather_hide','farm_meat','farm_hide','farm_egg','farm_milk'},
 fishing={'gather_fish','prod_preserved_fish'},
 gunsmith={'iron_ingot','gather_steel','prod_handle','prod_leather','prod_leather_strap','prod_nails'}
}
V.buySets={}
for kind,items in pairs(V.localBuyers)do
 local set={};V.buySets[kind]=set
 local existing={};for _,id in ipairs(V.kinds[kind])do existing[id]=true end
 for _,id in ipairs(items)do set[id]=true;if not existing[id]then V.kinds[kind][#V.kinds[kind]+1]=id end end
end
local baseNames={meat='Raw meat',gather_pelt='Animal pelt',gather_fish='Fresh fish',farm_wheat='Wheat',farm_milk='Milk',farm_cotton='Cotton',flour='Flour',wood='Wood',wooden_planks='Wooden planks',prod_leather='Tanned leather',iron_ingot='Iron ingot'}
for id in pairs(V.products) do if id:match('^farm_seed_') then V.kinds.general[#V.kinds.general+1]=id elseif id:match('^ammo_') then V.kinds.gunsmith[#V.kinds.gunsmith+1]=id end end
V.recipes={
 {'valentine_baker','valentine','bake','bread','Bakery'},
 {'rhodes_mill','rhodes','mill','flour','Grain mill'},
 {'strawberry_carpenter','strawberry','handle','prod_handle','Carpentry'},
 {'saint_denis_copperworks','saint_denis','copper','prod_copper','Copper works'},
 {'saint_denis_goldworks','saint_denis','refine_gold_ore','prod_gold','Gold refinery'},
 {'saint_denis_steelworks','saint_denis','steel','gather_steel','Steel works'},
 {'saint_denis_nailworks','saint_denis','nails','prod_nails','Nail works'},
 {'valentine_tannery','valentine','tan_farm_hide','prod_leather','Tannery'},
 {'rhodes_leatherworks','rhodes','leather_strap','prod_leather_strap','Leather works'},
 {'blackwater_kitchen','blackwater','cook','cooked_meat','Cookhouse'},
 {'valentine_kitchen','valentine','meal','prod_meal','Meal kitchen'},
 {'blackwater_cannery','blackwater','preserve_fish','prod_preserved_fish','Fish preservation'},
 {'rhodes_brickworks','rhodes','brick','prod_brick','Brick works'},
 {'rhodes_potteryworks','rhodes','shape','prod_raw_pottery','Clay works'},
 {'saint_denis_glassworks','saint_denis','glass','prod_glass','Glass works'},
 {'saint_denis_bottleworks','saint_denis','bottle','prod_bottle','Bottle works'},
 {'valentine_herbalworks','valentine','extract','prod_herbal_extract','Herbal workshop'},
 {'saint_denis_apothecary','saint_denis','tonic','tonic','Apothecary'},
 {'saint_denis_foundry','saint_denis','smelt','iron_ingot','Foundry'},
 {'strawberry_sawmill','strawberry','saw','wooden_planks','Sawmill'}
}
if ShopConfig then
 for kind,items in pairs(V.localBuyers)do for _,id in ipairs(items)do
  local catalog=ShopConfig.catalogs[kind];local p=V.products[id]
  if catalog and not catalog[id] then catalog[id]={id=id,name=p and p[1] or baseNames[id] or id,category='Regional trade goods',sell=1}end
 end end
 for site,s in pairs(V.sites) do
  ShopConfig.marketPilot[site]=ShopConfig.marketPilot[site] or {}
  for _,item in ipairs(V.kinds[s.kind] or {}) do ShopConfig.marketPilot[site][item]=true end
 end
end
if MarketConfig then
 local C=MarketConfig
 C.regions.armadillo={name='Armadillo',population=90,focus='Desert agriculture and trade',supply={}}
 C.regions.vanhorn={name='Van Horn',population=160,focus='Shipping and fishing',supply={}}
 C.regions.emerald_ranch={name='Emerald Ranch',population=120,focus='Agricultural production',supply={}}
 for id,r in pairs(V.products) do if not C.products[id] then C.products[id]={name=r[1],base=r[2],demand=r[3],supply=.85,category=r[4]} end end
 for id,p in pairs(C.products) do p.category=p.category or ((id=='bread' or id=='water' or id=='meat' or id=='farm_milk' or id=='gather_fish') and 'food' or 'industrial') end
 local points={valentine=C.primary.valentine_waterworks.point,rhodes=C.primary.rhodes_plantation.point,strawberry={x=-1810.5,y=-557,z=156.0},armadillo={x=-3700,y=-2644,z=-13.5},vanhorn={x=3009,y=571,z=43.7},tumbleweed={x=-5514.24,y=-3041.81,z=-2.39},saint_denis=C.harbour.point,blackwater=C.primary.blackwater_fish.point,annesburg=C.primary.annesburg_mine.point,emerald_ranch=C.primary.heartlands_farm.point,armadillo=V.sites.armadillo.point,vanhorn=V.sites.vanhorn.point,tumbleweed=V.sites.tumbleweed.point}
 local function source(id,reg,name,items)
  C.primary[id]={point=points[reg],items={}};C.merchants[id]={region=reg,name=name,kind='production',products={}}
  C.depotPoints[id]=points[reg]
  for _,item in ipairs(items) do local base=C.products[item].base;C.primary[id].items[item]={rate=6,cap=240,ask=math.max(2,math.ceil(base*.6))};table.insert(C.merchants[id].products,item) end
 end
 source('emerald_ranch_farm','emerald_ranch','Emerald Ranch Produce',{'farm_wheat','farm_hay','farm_corn','farm_potato','farm_carrot','farm_egg','farm_milk','farm_meat','farm_hide','farm_manure','farm_wool'})
 source('rhodes_fields','rhodes','Rhodes Crop Company',{'farm_tobacco','farm_cotton','farm_broccoli','farm_artichoke','farm_fertilizer','farm_egg','farm_milk','farm_manure','farm_wool','farm_meat'})
 C.primary.rhodes_fields.point={x=1010.883,y=-1741.42,z=46.57271};C.depotPoints.rhodes_fields=C.primary.rhodes_fields.point
 source('annesburg_metals','annesburg','Annesburg Metal Mines',{'gather_copper_ore','gather_gold_ore','gather_gold_dust','gather_gold_flakes','gather_gold_nugget'})
 source('rhodes_quarry','rhodes','Rhodes Clay and Sand Quarry',{'gather_clay','gather_sand'})
 source('strawberry_hunters','strawberry','Strawberry Hunters and Foragers',{'gather_herbs','gather_berries','gather_hide','gather_pelt','meat','apple'})
 source('vanhorn_fisheries','vanhorn','Van Horn Fisheries',{'gather_fish'})
 source('armadillo_waterworks','armadillo','Armadillo Waterworks',{'water','farm_water'})
 for item,p in pairs(C.products) do
  if not C.harbour.items[item] then local ask=math.max(3,math.ceil(p.base*.9));C.harbour.items[item]={rate=4,cap=180,ask=ask,bid=math.max(1,math.floor(ask*.55))};table.insert(C.merchants[C.harbour.id].products,item) end
 end
 for site,s in pairs(V.sites) do
  local m=(C.pilot[site] and C.pilot[site].merchant) or ({stdenis='saint_denis_store',rhodes='rhodes_store',strawberry='strawberry_store',tumbleweed='tumbleweed_store'})[site] or 'retail_'..site
  C.pilot[site]=C.pilot[site] or {merchant=m,items={}}
  C.merchants[m]={region=s.region,name=s.name,kind='retail',products={}};C.depotPoints[m]=s.point
  for _,item in ipairs(V.kinds[s.kind] or {}) do
   local p=C.products[item];local h=C.harbour.items[item];local d=C.pilot[site].items[item]
   if not d then local w=math.max(2,h.ask);d={seed=6,wholesale=w,retail=math.max(w+4,math.ceil(w*1.6))};C.pilot[site].items[item]=d end
   if V.buySets[s.kind] and V.buySets[s.kind][item] then d.localBuyer=true end
   table.insert(C.merchants[m].products,item)
  end
 end
 -- Regional standing buyers are sell-only, at existing wholesale counters.
 -- Their demand is separate from the counter's outgoing wholesale stock.
 C.exportBuyers={}
 local brokers={
  valentine={name='Valentine Regional Buyer',point=points.valentine,items={'meat','farm_meat','farm_wheat','farm_corn','farm_carrot','farm_potato','farm_egg','farm_milk','farm_wool','farm_hide','gather_pelt','gather_hide','gather_herbs','bread','flour','prod_leather','prod_meal'}},
  blackwater={name='Blackwater Regional Buyer',point=points.blackwater,items={'gather_fish','prod_preserved_fish','meat','cooked_meat','farm_meat','farm_milk','farm_egg','wood','wooden_planks','prod_handle','iron_ingot','prod_nails','prod_meal'}},
  strawberry={name='Strawberry Regional Buyer',point=points.strawberry,items={'wood','wooden_planks','prod_handle','gather_pelt','gather_hide','gather_herbs','gather_berries','prod_leather','prod_leather_strap','meat','farm_wheat','bread','flour'}},
  rhodes={name='Rhodes Regional Buyer',point=C.primary.rhodes_fields.point,items={'farm_wheat','farm_cotton','farm_tobacco','farm_hay','farm_corn','farm_broccoli','farm_artichoke','farm_carrot','farm_potato','farm_egg','farm_milk','farm_manure','farm_fertilizer','farm_wool','farm_hide','flour','prod_brick','gather_clay','gather_sand','prod_raw_pottery'}},
  annesburg={name='Annesburg Regional Buyer',point=points.annesburg,items={'coal','iron_ore','gather_stone','gather_copper_ore','gather_gold_ore','gather_gold_dust','gather_gold_flakes','gather_gold_nugget','iron_ingot','gather_steel','prod_copper','prod_gold','wood','wooden_planks','bread','prod_nails','prod_handle'}},
  vanhorn={name='Van Horn Regional Buyer',point=points.vanhorn,items={'gather_fish','prod_preserved_fish','meat','gather_pelt','gather_hide','wood','wooden_planks','prod_glass','prod_bottle','prod_leather','prod_leather_strap','prod_herbal_extract','tonic','farm_cotton','farm_tobacco','bread','flour'}}
 }
 for region,v in pairs(brokers)do
  local id='regional_export_'..region;local items={}
  C.exportBuyers[id]={point=v.point,items=items};C.depotPoints[id]=v.point
  C.merchants[id]={region=region,name=v.name,kind='wholesale',products={}}
  for _,item in ipairs(v.items)do
   local p=C.products[item];local h=C.harbour.items[item]
   if p and h then
    items[item]={bid=math.max(h.bid+1,math.floor(p.base*1.05)),cap=200,rate=12}
    table.insert(C.merchants[id].products,item)
   end
  end
 end
 -- Freight service companies have wallets, not artificial commodity offers.
 C.merchants.freight_valentine={region='valentine',name='Valentine Freight Company',kind='wholesale',products={}}
 C.merchants.freight_blackwater={region='blackwater',name='Blackwater Freight Company',kind='wholesale',products={}}
 C.funding.hourlyPer100=650 -- Provisional per-capita operating allowance in cents; tune after load test.
 C.funding.seed={retail=15000,production=18000,wholesale=12000}
 C.v3={points=points,taskBatch=3,auctionBatch=2,passSeconds=5,passBudgetMs=750,reviewSeconds=900,productionSeconds=900,sourceSeconds=900,demandSeconds=900}
 for _,r in ipairs(V.recipes) do r[2]=r[2]:gsub(' ','') end
 for _,reg in ipairs({'armadillo','vanhorn','emerald_ranch'}) do C.specialty.commissions.weaponProfiles[reg]='rancher' end
end

-- Outdoor exchange yards, shared across wholesalers in each region.
if MarketConfig then
 local C=MarketConfig
 local yards={valentine={x=-366,y=789,z=116.2},blackwater={x=-864.5,y=-1367,z=43.3},rhodes=C.primary.rhodes_fields.point,strawberry=C.primary.strawberry_mill.point,saint_denis=C.harbour.point,annesburg=C.primary.annesburg_mine.point,emerald_ranch=C.primary.heartlands_farm.point}
 for region,point in pairs(yards)do C.v3.points[region]=point end
 for _,group in ipairs({C.primary,C.wholesaleManufacturers,C.exportBuyers})do
  for id,p in pairs(group)do local yard=yards[C.merchants[id].region];if yard then p.point=yard;C.depotPoints[id]=yard end end
 end
 for _,p in pairs(C.pilot)do local yard=yards[C.merchants[p.merchant].region];if yard then C.depotPoints[p.merchant]=yard end end
end
