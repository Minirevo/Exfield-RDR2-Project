MarketConfig={
 -- Pilot products only; all other catalog entries retain their legacy behavior.
 pilot={
  valentine={merchant='valentine_store',items={bread={seed=16,target=24,minimum=8,retail=30,wholesale=22},water={seed=20,target=28,minimum=10,retail=20,wholesale=14}}},
  valentinebutcher={merchant='valentine_butcher',items={meat={seed=12,target=18,minimum=6,retail=35,wholesale=25}}},
  blackwater={merchant='blackwater_store',items={bread={seed=16,target=24,minimum=8,retail=30,wholesale=22},water={seed=20,target=28,minimum=10,retail=20,wholesale=14}}}
 },
 -- Retail reserve: 10h demand + 25% player margin; reorder after 7h + margin.
 stockPolicy={targetTicks=40,reorderTicks=28,playerBuffer=1.25,minOrderTicks=4,maxOpenOrders=4,criticalTicks=8,emergencyTargetTicks=12,emergencyWaitTicks=4},
 -- Real market prices; regional observation prices stay separate.
 pricing={normalRatio=.70,retailFloor=.85,retailCeiling=1.40,wholesaleFloor=.85,wholesaleCeiling=1.25,step=.05,minMargin=2},
 -- Daily NPC demand curve, sampled every 15 simulated minutes. Eight
 -- equally spaced 3h knots; their mean is 1. No additional money is issued.
 demandPattern={knots={.35,.55,1.65,1.25,.95,1.65,1.20,.40},offsets={valentine=0,blackwater=12,rhodes=4}},
 -- All waiting periods are processed market ticks (15 simulated minutes).
 supply={localTicks=8,rawImportTicks=16,finishedImportTicks=24,importPremium=1.20,maxDelivery=60,
  producers={
   rhodes_mill={recipe='mill_wheat',output='flour',target=144,reserve=48,lines=2,maxBatches=6,inputs={farm_wheat={seed=12,target=600,minimum=510,wholesale=6,minOrder=72,maxOpenOrders=4}}},
   valentine_baker={recipe='bake',output='bread',target=144,reserve=48,lines=2,maxBatches=6,inputs={flour={seed=6,target=400,minimum=340,wholesale=14,minOrder=48,maxOpenOrders=4},water={seed=4,target=200,minimum=170,wholesale=8,minOrder=24,maxOpenOrders=4}}}
  },
  imports={farm_wheat=true,water=true,meat=true,flour=true,bread=true}
 },
 tickSeconds=900,pollMs=15000,targetTicks=8,historyLimit=672,
 -- Phase 2: protected real USD wallets; no commerce yet.
 funding={enabled=true,hourlyPer100=200,capHours=4,seed={retail=1500,production=2500,wholesale=2000},
  capitalV1={valentine_store=8500,blackwater_store=13000,valentine_butcher=2000,valentine_baker=9000,rhodes_mill=7000}},
 initialStock=.8,priceFloor=.6,priceCeiling=2.5,priceStep=.08,priceSmoothing=.35,
 regions={
  valentine={name='Valentine',population=300,focus='Livestock and agriculture',supply={meat=1.25,farm_wheat=1.15,farm_milk=1.15}},
  saint_denis={name='Saint Denis',population=1200,focus='Industry and consumption',supply={iron_ingot=1.2,bread=1.05,prod_leather=1.15}},
  blackwater={name='Blackwater',population=450,focus='Fishing and commerce',supply={gather_fish=1.3,water=1.05}},
  rhodes={name='Rhodes',population=250,focus='Crops and textiles',supply={farm_wheat=1.35,farm_cotton=1.3,flour=1.1}},
  annesburg={name='Annesburg',population=200,focus='Mining and industry',supply={coal=1.55,iron_ore=1.35,gather_stone=1.2}},
  strawberry={name='Strawberry',population=150,focus='Timber and hunting',supply={wood=1.45,wooden_planks=1.35,gather_pelt=1.25}},
  tumbleweed={name='Tumbleweed',population=80,focus='Ranching and imports',supply={meat=1.1,water=.45,bread=.6}}
 },
 -- Cents; demand per 100 fictional population units per 15 minutes.
 products={
  bread={name='Bread',base=30,demand=1.2,supply=.9},
  water={name='Water bottle',base=20,demand=1.5,supply=.95},
  flour={name='Flour',base=24,demand=.7,supply=.85},
  meat={name='Raw meat',base=35,demand=.65,supply=.9},
  gather_fish={name='Fresh fish',base=35,demand=.4,supply=.8},
  farm_wheat={name='Wheat',base=12,demand=.8,supply=.9},
  farm_milk={name='Milk',base=20,demand=.35,supply=.9},
  farm_cotton={name='Cotton',base=25,demand=.25,supply=.8},
  wood={name='Wood',base=20,demand=.8,supply=.85},
  wooden_planks={name='Wooden planks',base=40,demand=.6,supply=.85},
  coal={name='Coal',base=25,demand=.6,supply=.85},
  iron_ore={name='Iron ore',base=30,demand=.45,supply=.8},
  iron_ingot={name='Iron ingot',base=65,demand=.3,supply=.8},
  gather_stone={name='Stone',base=15,demand=.45,supply=.9},
  gather_pelt={name='Animal pelt',base=20,demand=.2,supply=.85},
  prod_leather={name='Tanned leather',base=55,demand=.2,supply=.8}
 },
 -- Registry profiles have protected wallets in Phase 2; real commerce remains disabled.
 merchants={
  valentine_store={region='valentine',name='Valentine General Store',kind='retail',products={'bread','water'}},
  valentine_baker={region='valentine',name='Valentine Bakery',kind='production',inputs={'flour','water'},products={'bread'}},
  valentine_butcher={region='valentine',name='Valentine Butcher',kind='retail',products={'meat','gather_pelt'}},
  saint_denis_foundry={region='saint_denis',name='Saint Denis Foundry',kind='production',inputs={'iron_ore','coal'},products={'iron_ingot'}},
  saint_denis_store={region='saint_denis',name='Saint Denis General Store',kind='retail',products={'bread','water','prod_leather'}},
  blackwater_fish={region='blackwater',name='Blackwater Fish Buyer',kind='wholesale',products={'gather_fish'}},
  blackwater_store={region='blackwater',name='Blackwater General Store',kind='retail',products={'bread','water'}},
  rhodes_mill={region='rhodes',name='Rhodes Mill',kind='production',inputs={'farm_wheat'},products={'flour'}},
  rhodes_store={region='rhodes',name='Rhodes General Store',kind='retail',products={'bread','water','farm_cotton'}},
  annesburg_mine={region='annesburg',name='Annesburg Mining Company',kind='wholesale',products={'coal','iron_ore','gather_stone'}},
  strawberry_mill={region='strawberry',name='Strawberry Sawmill',kind='production',inputs={'wood'},products={'wooden_planks'}},
  strawberry_store={region='strawberry',name='Strawberry General Store',kind='retail',products={'bread','water'}},
  tumbleweed_store={region='tumbleweed',name='Tumbleweed General Store',kind='retail',products={'bread','water','meat'}}
 }
}

-- Phase 6A. Actual source stock, not regional shadow inventory.
-- Depot coordinates are configurable first-pass placement points.
MarketConfig.primary={
 heartlands_farm={point={x=1418.0,y=268.0,z=89.0},items={farm_wheat={rate=12,cap=480,ask=5},farm_milk={rate=3,cap=120,ask=9}}},
 annesburg_mine={point={x=2789.5,y=1342.6,z=71.3},items={coal={rate=8,cap=320,ask=12},iron_ore={rate=6,cap=240,ask=15},gather_stone={rate=5,cap=200,ask=7}}},
 strawberry_mill={point={x=-1789.66,y=-387.918,z=159.32},items={wood={rate=8,cap=320,ask=10}}},
 rhodes_plantation={point={x=1340.3,y=-1375.1,z=80.5},items={farm_cotton={rate=5,cap=200,ask=12}}},
 blackwater_fish={point={x=-733.6,y=-1232,z=43},items={gather_fish={rate=4,cap=160,ask=17}}},
 valentine_waterworks={point={x=-311.3,y=805.4,z=118.98},items={water={rate=7,cap=240,ask=9}}}
}
MarketConfig.merchants.heartlands_farm={region='valentine',name='Heartlands Farm',kind='production',products={'farm_wheat','farm_milk'}}
MarketConfig.merchants.rhodes_plantation={region='rhodes',name='Rhodes Plantation',kind='production',products={'farm_cotton'}}
MarketConfig.merchants.valentine_waterworks={region='valentine',name='Valentine Waterworks',kind='production',products={'water'}}
MarketConfig.merchants.annesburg_mine.products={'coal','iron_ore','gather_stone'}
MarketConfig.harbour={id='saint_denis_harbour',point={x=2694.0,y=-1440.0,z=45.0},reach=25,maxBatch=500,items={
 farm_wheat={rate=24,cap=350,ask=7,bid=4},bread={rate=20,cap=220,ask=22,bid=12},
 water={rate=20,cap=220,ask=12,bid=6},flour={rate=16,cap=220,ask=16,bid=9},
 meat={rate=12,cap=150,ask=24,bid=14},farm_milk={rate=6,cap=80,ask=13,bid=7},
 farm_cotton={rate=10,cap=160,ask=16,bid=9},wood={rate=16,cap=200,ask=14,bid=8},
 coal={rate=12,cap=180,ask=16,bid=9},iron_ore={rate=12,cap=180,ask=19,bid=11},
 gather_stone={rate=8,cap=120,ask=10,bid=5},gather_fish={rate=8,cap=100,ask=21,bid=13},
 wooden_planks={rate=8,cap=100,ask=26,bid=16},iron_ingot={rate=6,cap=100,ask=43,bid=27},
 gather_pelt={rate=6,cap=80,ask=15,bid=8},prod_leather={rate=6,cap=80,ask=37,bid=23}
}}
MarketConfig.merchants.saint_denis_harbour={region='saint_denis',name='Saint Denis Import & Export',kind='wholesale',products={}}
for item in pairs(MarketConfig.harbour.items) do table.insert(MarketConfig.merchants.saint_denis_harbour.products,item) end
MarketConfig.wholesaleManufacturers={
 rhodes_mill={point={x=1340.3,y=-1375.1,z=80.5},ask=14},
 valentine_baker={point={x=-311.3,y=805.4,z=118.98},ask=20}
}
-- Player priority window is longer; critical coverage remains protected.
MarketConfig.supply.localTicks=16
MarketConfig.supply.rawImportTicks=32
MarketConfig.supply.finishedImportTicks=48

-- Phase 6B: regional merchant margin, export floor and import spread.
local export={farm_wheat=7,bread=38,water=12,flour=20,meat=28,farm_milk=12,farm_cotton=16,wood=14,coal=16,iron_ore=20,gather_stone=10,gather_fish=23,wooden_planks=30,iron_ingot=46,gather_pelt=19,prod_leather=40}
for item,bid in pairs(export) do
 local h=MarketConfig.harbour.items[item];h.bid=bid;h.ask=math.ceil(bid*1.25)+1
end
for _,p in pairs(MarketConfig.pilot) do
 for item,d in pairs(p.items) do
  local bid=export[item];d.legacyRetail=d.retail
  d.wholesale=math.ceil(bid*1.12);d.retail=math.ceil(d.wholesale*1.65)
 end
end
MarketConfig.supply.producers.rhodes_mill.inputs.farm_wheat.wholesale=8
MarketConfig.supply.producers.valentine_baker.inputs.flour.wholesale=22
MarketConfig.supply.producers.valentine_baker.inputs.water.wholesale=13
MarketConfig.wholesaleManufacturers.rhodes_mill.ask=15
MarketConfig.wholesaleManufacturers.valentine_baker.ask=29
-- Larger wholesale production stocks; existing stock is not reset.
for _,p in pairs(MarketConfig.supply.producers) do p.target=384;p.reserve=48;p.lines=3;p.maxBatches=9 end
-- Geographic depot points used by both delivery and client presentation.
MarketConfig.depotPoints={
 valentine_store={x=-324.628,y=803.9818,z=116.88},
 valentine_butcher={x=-335.7698,y=762.8827,z=116.5357},
 blackwater_store={x=-784.738,y=-1321.73,z=42.884}
}
for id,p in pairs(MarketConfig.primary) do MarketConfig.depotPoints[id]=p.point end
for id,p in pairs(MarketConfig.wholesaleManufacturers) do MarketConfig.depotPoints[id]=p.point end
MarketConfig.depotPoints[MarketConfig.harbour.id]=MarketConfig.harbour.point
MarketConfig.commercial={matchTicks=1,maxQuantity=250,freightWait=900,freightPickup=43200,freightTransit=43200,freightMinDistance=250}

-- Phase 7: wall-clock company matching; simulation ages remain unchanged.
MarketConfig.commercial.pollSeconds=30
MarketConfig.commercial.matchBatch=10

-- Specialty demand caps are per region per real UTC day, not per simulation tick.
-- Wallet spending is still constrained by real NPC population balances.
MarketConfig.specialty={pollSeconds=30,caps={
 weapon={units=8,identical=3,budget=35000},
 tool={units=20,identical=6,budget=18000},
 horse={units=4,identical=2,budget=30000}
}}

-- Separate saved specialty spending from everyday grocery wallets; this avoids
-- permanent inability to afford high-value items in small towns.
MarketConfig.specialty.wallet={initial=10000,hourlyPer100=300,minimumHourly=150,cap=20000}
MarketConfig.specialty.everyday={interval=120,maxBatch=10,minBatch=5,unitsPer100=10,minDaily=10,pricePremium=1.15,
 items={bread=true,water=true,meat=true,flour=true,gather_fish=true,farm_milk=true}}

-- One public order of each category per region per day, plus one premium
-- weapon request for established gunsmiths. Rewards are experimental.
MarketConfig.specialty.commissions={
 hours=48,premiumHours=72,
 regular={weapon={quality=55,condition=90,amount=3000},tool={quality=50,condition=90,amount=850},horse={quality=50,condition=90,amount=4500}},
 premium={quality=75,condition=95,amount=6500,minRep=60},
 weaponProfiles={valentine='rancher',saint_denis='collector',blackwater='sheriff',rhodes='rancher',annesburg='citizen',strawberry='hunter',tumbleweed='citizen'}
}

-- Institutional batches reserve their full budget when accepted. Each delivered
-- unit is independently inspected and paid; missing units expire separately.
MarketConfig.specialty.commissions.institutional={
 valentine={category='weapon',profile='sheriff',title='Sheriff supply contract',units=2,quality=65,condition=95,amount=3500,minRep=50},
 blackwater={category='weapon',profile='sheriff',title='Sheriff supply contract',units=2,quality=65,condition=95,amount=3500,minRep=50},
 saint_denis={category='weapon',profile='sheriff',title='Police supply contract',units=3,quality=70,condition=95,amount=4000,minRep=60},
 annesburg={category='tool',profile='industrial',title='Mining company equipment contract',units=3,quality=65,condition=90,amount=1050,minRep=50}
}

-- Wall-clock maintenance is independent of simulation speed.
-- Slow SQL must not cause the worker to immediately repeat a heavy pass.
MarketConfig.performance={
 recoverySeconds=15, recoveryBatch=3, sourceRecoveryBatch=3, backgroundBudgetMs=1000, reviewSeconds=60,
 freightSeconds=10, overviewSeconds=60, adminOverviewSeconds=60,
 adminLeaseSeconds=30, fundingOverviewSeconds=120, ledgerSeconds=120,
 testMinTickSeconds=15, freightPerPass=3,
 companyMatchBatch=10, specialtyMatchBatch=10, counterMatchBatch=12
}
