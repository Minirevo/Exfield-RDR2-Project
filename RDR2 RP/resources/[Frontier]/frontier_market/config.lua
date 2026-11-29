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
