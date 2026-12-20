PropertyConfig = {
    InitialRadius=100, ExpansionStep=25, MaxRadius=500, ExpansionBase=15000, ExpansionMultiplier=1.5,
    TownClearance=100, TaxBase=1000, TaxPeriod=604800, TaxGrace=604800,
    ForeclosureDeduction=30, ForeclosurePenalty=50, StreamDistance=350, InteractionDistance=5,
    PlacementDistance=30, MaxHeightOffset=5, ShopDistance=12, ShopHeightTolerance=6, TickMs=1000, StorageSlots=60, StorageGrams=100000,
    -- Ground probing is for camp props, construction markers and initial previews only.
    -- Completed structures and furniture use exact saved entity origins.
    GroundSearchTolerance=12, GroundModelOffsets={},
    -- Physical building assemblies. Preserve calibrated local-space offsets.
    Assemblies={
        bee_stable={parts={
            {model='bee_stableext',x=-0.100,y=0.100,z=0.000,heading=2.000},
            {model='bee_stableint',x=-0.660,y=-1.000,z=-0.270,heading=336.000}}},
        bee_mainhouse={parts={
            {model='bee_mainhouse_foundext',x=0.000,y=0.000,z=0.000,heading=0.000},
            {model='bee_mainhouse_wallext',x=-0.350,y=5.200,z=3.750,heading=0.000},
            {model='bee_mainhouse_int',x=-1.500,y=6.300,z=2.000,heading=0.000}}},
        bee_workerhouse={parts={
            {model='bee_workerexterior',x=0.000,y=0.000,z=0.000,heading=0.000},
            {model='bee_workerinterior',x=-0.900,y=0.425,z=0.050,heading=0.000}}},
        caligahall={parts={
            {model='caligahall_ext',x=0.000,y=0.000,z=0.000,heading=0.000},
            {model='caligahall_int',x=-0.500,y=-0.300,z=0.650,heading=0.000},
            {model='caligahall_roofext',x=0.560,y=1.080,z=9.150,heading=0.000}}},
    },
    Kit={id='settlement_kit',name='Settlement kit',grams=15000,price=25000},
    Camp={fire='p_campfiredirt01x',tent='mp001_p_mp_tent_leento03x',chest='p_chest01x',site='p_cs_woodpile01x'},
    Towns={
        {name='Valentine',x=-280,y=805,r=180},{name='Rhodes',x=1290,y=-1300,r=150,clearance=40},
        {name='Saint Denis',x=2690,y=-1250,r=550},{name='Blackwater',x=-875,y=-1330,r=240},
        {name='Strawberry',x=-1790,y=-390,r=170},{name='Annesburg',x=2930,y=1280,r=190},
        {name='Van Horn',x=2960,y=530,r=150},{name='Tumbleweed',x=-5515,y=-2940,r=160},
        {name='Armadillo',x=-3680,y=-2600,r=170},{name='Colter',x=-1350,y=2420,r=120},
        {name='Emerald Ranch',x=1410,y=270,r=150},{name='Lagras',x=2100,y=-620,r=120},
        {name='Wapiti',x=480,y=2220,r=140},{name='MacFarlane Ranch',x=-2380,y=-2370,r=140},
        {name='Fort Wallace',x=350,y=1480,r=140},{name='Sisika',x=3350,y=-650,r=250},
        {name='Braithwaite Manor',x=1010,y=-1730,r=150},{name='Caliga Hall',x=1740,y=-1370,r=180},
    },
    Shops={{name='Valentine General Store',x=-322.4,y=803.9,z=117.9},
        {name='Rhodes General Store',x=1328.7,y=-1293.4,z=77.0},
        {name='Blackwater General Store',x=-785.1,y=-1322.4,z=43.9}},
    Tools={property_hammer={name='Hammer',grams=1000,price=1500},property_saw={name='Saw',grams=1800,price=2200}},
    -- Crow Maps streamed house models; footprint and collision require live validation.
    -- Existing exterior keys remain stable for saved construction records.
    Exteriors={
        ranch={label='Beecher ranch house',category='Residential',model='bee_mainhouse_foundext',assembly='bee_mainhouse',indoorPart=3,radius=22,slots=60,materials={wood=45,wooden_planks=60,iron_ingot=12},seconds=600,value=75000,interior=true},
        workerhouse={label='Workers house',category='Residential',model='bee_workerexterior',assembly='bee_workerhouse',indoorPart=2,radius=16,slots=25,materials={wood=20,wooden_planks=25,iron_ingot=4},seconds=240,value=28000,interior=true},
        manor={label='Caliga Hall manor',category='Residential',model='caligahall_ext',assembly='caligahall',indoorPart=2,radius=30,slots=100,materials={wood=90,wooden_planks=120,iron_ingot=25},seconds=1200,value=160000,interior=true},
        stable={label='Small stable (2 horses / 1 wagon)',transport={horses=2,wagons=1},category='Livestock',model='bee_stableext',assembly='bee_stable',indoorPart=2,radius=18,slots=40,materials={wood=35,wooden_planks=45,iron_ingot=8},seconds=420,value=48000,interior=true},
        stable_medium={label='Medium stable (6 horses / 3 wagons)',transport={horses=6,wagons=3},category='Livestock',model='bee_stableext',assembly='bee_stable',indoorPart=2,radius=20,slots=60,materials={wood=60,wooden_planks=80,iron_ingot=16},seconds=600,value=80000,interior=true},
        stable_large={label='Large stable (12 horses / 6 wagons)',transport={horses=12,wagons=6},category='Livestock',model='bee_stableext',assembly='bee_stable',indoorPart=2,radius=24,slots=100,materials={wood=100,wooden_planks=140,iron_ingot=28},seconds=900,value=140000,interior=true},
        house3={label='Country house',category='Residential',model='free_house03',radius=15,slots=35,materials={wood=28,wooden_planks=35,iron_ingot=6},seconds=360,value=42000,interior=true},
        addhouse={label='Ranch annex',category='Residential',model='bee_addhouse',radius=10,slots=20,materials={wood=18,wooden_planks=20,iron_ingot=4},seconds=240,value=22000,interior=true},
        townhouse={label='Town house',category='Residential',model='bla_house2',radius=16,slots=40,materials={wood=35,wooden_planks=40,iron_ingot=8},seconds=420,value=50000,interior=true},
        coop={label='Chicken coop',category='Livestock',model='bee_chickencoop',radius=6,slots=0,materials={wood=10,wooden_planks=12,iron_ingot=2},seconds=120,value=9000,interior=false},
        silo={label='Silo',category='Storage',model='bee_silo',radius=9,slots=0,materials={wood=20,wooden_planks=25,iron_ingot=5},seconds=240,value=22000,interior=false},
        gazebo={label='Gazebo',category='Decoration',model='bee_gazebo',radius=8,slots=0,materials={wood=15,wooden_planks=18,iron_ingot=2},seconds=180,value=15000,interior=false},
        shack={label='Wooden cabin',category='Residential',model='free_house02',radius=10,slots=10,materials={wood=12,wooden_planks=12,iron_ingot=2},seconds=120,value=12000,interior=true},
        cabin={label='Large ranch house',category='Residential',model='free_house01',radius=14,slots=30,materials={wood=25,wooden_planks=30,iron_ingot=5},seconds=300,value=35000,interior=true},
        shelter={label='Field shelter',category='Agriculture',model='mp001_p_mp_tent_leento03x',radius=4,slots=0,materials={wood=8,wooden_planks=4},seconds=90,value=5000,interior=false},
        field={label='Field plot marker',category='Agriculture',model='p_haypile_wag01x',radius=8,slots=0,materials={wood=6},seconds=60,value=3000,interior=false},
        pen={label='Livestock pen marker',category='Livestock',model='p_haypile_wag01x',radius=6,slots=0,materials={wood=16,wooden_planks=8},seconds=120,value=8000,interior=false},
        workshop={label='Workshop shack',category='Industrial',model='free_house02',radius=10,slots=20,materials={wood=20,wooden_planks=18,iron_ingot=6},seconds=240,value=22000,interior=true},
        store={label='Trading cabin',category='Commercial',model='free_house01',radius=14,slots=30,materials={wood=25,wooden_planks=30,iron_ingot=8},seconds=300,value=35000,interior=true},
        warehouse={label='Storage cabin',category='Storage',model='bee_stableext',assembly='bee_stable',indoorPart=2,radius=18,slots=40,materials={wood=30,wooden_planks=35,iron_ingot=6},seconds=360,value=40000,interior=true},
    },
    -- Interior reference bounds are model-local, provisional until measured in-game.
    -- Multipart buildings use the calibrated interior component transform.
    IndoorBounds={
        free_house01={min={x=-6,y=-6,z=0},max={x=6,y=6,z=5}},
        free_house02={min={x=-4,y=-4,z=0},max={x=4,y=4,z=4}},
        free_house03={min={x=-5,y=-5,z=0},max={x=5,y=5,z=5}},
        bee_stableint={min={x=-7,y=-5,z=-1},max={x=7,y=5,z=5}},
        bee_mainhouse_int={min={x=-7,y=-6,z=-2},max={x=7,y=6,z=6}},
        bee_workerinterior={min={x=-5,y=-4,z=-1},max={x=5,y=4,z=4}},
        caligahall_int={min={x=-10,y=-8,z=-1},max={x=10,y=8,z=9}},
        bee_addhouse={min={x=-4,y=-4,z=0},max={x=4,y=4,z=4}},
        bla_house2={min={x=-5,y=-5,z=0},max={x=5,y=5,z=5}},
    },
    Interiors={
        watson={label='Small cabin',id=53250,x=-1817.708,y=658.421,z=131.0,slots=15,bounds=3,materials={wooden_planks=8,iron_ingot=2},seconds=90,value=8000},
        mountain={label='Mountain cabin',id=28162,x=-556.359,y=2702.787,z=317.932,slots=25,bounds=3,materials={wooden_planks=12,iron_ingot=3},seconds=120,value=12000},
        farmhouse={label='Farmhouse',id=13826,x=1371.018,y=-872.910,z=70.887,slots=40,bounds=4,materials={wooden_planks=20,iron_ingot=4},seconds=180,value=20000},
        lodge={label='Hunting lodge',id=2306,x=1700.901,y=1511.271,z=148.431,slots=50,bounds=4,materials={wooden_planks=25,iron_ingot=5},seconds=240,value=25000},
        barn={label='Barn',id=59650,x=-535,y=2670,z=319,slots=60,bounds=5,materials={wooden_planks=30,iron_ingot=6},seconds=300,value=30000},
        mansion={label='Mansion',id=25858,x=2823.755,y=274.417,z=46.380,slots=100,bounds=5,materials={wooden_planks=50,iron_ingot=12},seconds=480,value=50000},
    },
    Furniture={
        -- Production station kits: supplied model names, pending live placement/collision tests.
        property_station_sawmill={name="Sawmill",category='Production stations',model='p_workbenchdesk01x',grams=12000,slots=0,price=4500,value=4500,station='sawmill',dimensions={1.73,0.8,0.8},skill='carpentry'},
        property_station_carpentry={name="Carpenter's workbench",category='Production stations',model='mp005_s_posse_ammotable01x',grams=10000,slots=0,price=4000,value=4000,station='carpentry',dimensions={1.74,2.63,1.11},skill='carpentry'},
        property_station_smeltery={name="Smelting furnace",category='Production stations',model='mp006_p_mp_furnace01x',grams=18000,slots=0,price=8500,value=8500,station='smeltery',dimensions={0.89,0.95,2.05},skill='metallurgy'},
        property_station_forge={name="Blacksmith's forge",category='Production stations',model='p_forge01x',grams=16000,slots=0,price=7000,value=7000,station='forge',dimensions={1.3,1.84,3.93},skill='blacksmithing'},
        property_station_anvil={name="Anvil",category='Production stations',model='p_anvil01x',grams=14000,slots=0,price=4000,value=4000,station='anvil',dimensions={0.22,0.83,0.36},skill='blacksmithing'},
        property_station_tanning={name="Tanning rack",category='Production stations',model='p_towelrack01x',grams=6000,slots=0,price=2500,value=2500,station='tanning',dimensions={0.57,0.47,0.89},skill='leatherworking'},
        property_station_leatherwork={name="Leatherworking table",category='Production stations',model='mp005_s_posse_ammotable02x',grams=10000,slots=0,price=4000,value=4000,station='leatherwork',dimensions={3.01,3.56,1.35},skill='leatherworking'},
        property_station_stove={name="Cooking stove",category='Production stations',model='p_stove09x',grams=12000,slots=0,price=4500,value=4500,station='stove',dimensions={0.51,0.56,1.37},skill='cooking'},
        property_station_oven={name="Baking oven",category='Production stations',model='p_breadoven01x',grams=16000,slots=0,price=6000,value=6000,station='oven',dimensions={1.9,1.9,1.65},skill='cooking'},
        property_station_mill={name="Grain mill",category='Production stations',model='p_cs_grindingwheelx',grams=10000,slots=0,price=4000,value=4000,station='mill',dimensions={0.6,1.47,1.39},skill='milling'},
        property_station_kiln={name="Pottery kiln",category='Production stations',model='p_furnace01x',grams=16000,slots=0,price=6000,value=6000,station='kiln',dimensions={0.72,0.93,2.05},skill='ceramics'},
        property_station_pottery={name="Pottery wheel",category='Production stations',model='p_workbenchdesk01x',grams=8000,slots=0,price=3000,value=3000,station='pottery',dimensions={1.73,0.8,0.8},skill='ceramics'},
        property_station_glass={name="Glass furnace",category='Production stations',model='p_furnace02x',grams=18000,slots=0,price=8500,value=8500,station='glass',dimensions={0.63,0.67,1.08},skill='glassmaking'},
        property_station_apothecary={name="Apothecary table",category='Production stations',model='p_tablework03x',grams=10000,slots=0,price=4000,value=4000,station='apothecary',dimensions={0.82,0.58,1},skill='medicine'},
        property_station_jewellery={name="Jeweller's workbench",category='Production stations',model='p_tablework02x',grams=10000,slots=0,price=5000,value=5000,station='jewellery',dimensions={0.64,0.63,0.81},skill='jewellery'},
        property_station_gunsmith={name="Gunsmith's workbench",category='Production stations',model='mp005_s_posse_ammotable01x',grams=10000,slots=0,price=8500,value=8500,station='gunsmith',dimensions={1.74,2.63,1.11},skill='gunsmithing'},
        property_wagon_bench={name='Wagon construction bench',category='Production stations',model='mp005_p_mp_tableplank04x',grams=12000,slots=0,price=8000,value=8000},
        property_storage={name='Storage chest',category='Functional furniture',model='p_chest01x',grams=8000,slots=0,price=3500,value=3500},
        property_counter={name='Sales counter',category='Functional furniture',model='p_sawbucktable01x',grams=12000,slots=0,price=5000,value=5000},
        property_bed={name='Bed',category='Large furniture',model='p_bed01x',grams=10000,slots=5,price=4500,value=4500},
        property_chest={name='Decorative chest',category='Medium furniture',model='p_chest01x',grams=6000,slots=3,price=2500,value=2500},
        property_wardrobe={name='Wardrobe',category='Large furniture',model='p_armoir04x',grams=12000,slots=5,price=5500,value=5500},
        property_table={name='Workbench',category='Large furniture',model='p_sawbucktable01x',grams=10000,slots=5,price=4000,value=4000},
        property_chair={name='Chair',category='Small furniture',model='p_woodenchair01x',grams=3000,slots=2,price=1000,value=1000},
    },
    Permissions={'enter','storage','deliver','work','build','furnish','move','demolish','expand','members','finance','sell'},
    InteriorBucketBase=1500000000, InteriorBucketLimit=1999999999,
    -- Conservative catalogue only; configure extra road, water, mission and map exclusions before production.
    ExtraExclusions={}
}

-- Farming assemblies: exact medium layouts supplied by the in-game designer.
PropertyConfig.Assemblies.farm_livestock_small={parts={
{model='p_fence_cattle01x',x=-3.875,y=3.75,z=0,heading=0,terrain='slope'},
{model='p_fence_cattle01x',x=-0.125,y=3.75,z=0,heading=0,terrain='slope'},
{model='p_fence_cattle01x',x=3.875,y=3.75,z=0,heading=270,terrain='slope'},
{model='p_fence_cattle01x',x=3.875,y=-0.25,z=0,heading=270,terrain='slope'},
{model='p_fence_cattle01x',x=3.875,y=-3.75,z=0,heading=180,terrain='slope'},
{model='p_fence_cattle01x',x=0.125,y=-3.75,z=0,heading=180,terrain='slope'},
{model='p_fence_cattle01x',x=-3.625,y=-3.75,z=0,heading=90,terrain='slope'},
{model='p_fence_cattle01x',x=-3.625,y=0.25,z=0,heading=90,terrain='slope'},
{model='p_watertrough03x',x=-1.2916666666666665,y=2.5,z=0,heading=0,terrain='ground'},
{model='p_haybalestack03x',x=1.1625000000000005,y=1,z=0,heading=0,terrain='ground'}}}
PropertyConfig.Exteriors.farm_livestock_small={label='small livestock enclosure',category='Agriculture',model='p_fence_cattle01x',assembly='farm_livestock_small',radius=9,slots=0,materials={wood=8,wooden_planks=6},seconds=90,value=5000,interior=false,farm='livestock',size='small',width=7.75,length=7.5}
PropertyConfig.Assemblies.farm_livestock_medium={parts={
{model='p_fence_cattle01x',x=-7.875,y=7.75,z=0,heading=0,terrain='slope'},
{model='p_fence_cattle01x',x=-4.125,y=7.75,z=0,heading=0,terrain='slope'},
{model='p_fence_cattle01x',x=-0.125,y=7.75,z=0,heading=0,terrain='slope'},
{model='p_fence_cattle01x',x=3.875,y=7.75,z=0,heading=0,terrain='slope'},
{model='p_fence_cattle01x',x=7.875,y=7.75,z=0,heading=270,terrain='slope'},
{model='p_fence_cattle01x',x=7.875,y=3.75,z=0,heading=270,terrain='slope'},
{model='p_fence_cattle01x',x=7.875,y=-0.25,z=0,heading=270,terrain='slope'},
{model='p_fence_cattle01x',x=7.875,y=-4.25,z=0,heading=270,terrain='slope'},
{model='p_fence_cattle01x',x=7.875,y=-7.75,z=0,heading=180,terrain='slope'},
{model='p_fence_cattle01x',x=3.875,y=-7.75,z=0,heading=180,terrain='slope'},
{model='p_fence_cattle01x',x=-0.125,y=-7.75,z=0,heading=180,terrain='slope'},
{model='p_fence_cattle01x',x=-3.875,y=-7.75,z=0,heading=180,terrain='slope'},
{model='p_fence_cattle01x',x=-7.625,y=-7.75,z=0,heading=90,terrain='slope'},
{model='p_fence_cattle01x',x=-7.625,y=-3.75,z=0,heading=90,terrain='slope'},
{model='p_fence_cattle01x',x=-7.625,y=0,z=0,heading=90,terrain='slope'},
{model='p_fence_cattle01x',x=-7.625,y=3.75,z=0,heading=90,terrain='slope'},
{model='p_watertrough03x',x=-5.125,y=6.5,z=0,heading=0,terrain='ground'},
{model='p_haybalestack03x',x=1.125,y=5,z=0,heading=0,terrain='ground'}}}
PropertyConfig.Exteriors.farm_livestock_medium={label='medium livestock enclosure',category='Agriculture',model='p_fence_cattle01x',assembly='farm_livestock_medium',radius=15,slots=0,materials={wood=16,wooden_planks=12},seconds=180,value=10000,interior=false,farm='livestock',size='medium',width=15.75,length=15.5}
PropertyConfig.Assemblies.farm_livestock_large={parts={
{model='p_fence_cattle01x',x=-11.875,y=11.75,z=0,heading=0,terrain='slope'},
{model='p_fence_cattle01x',x=-7.875,y=11.75,z=0,heading=0,terrain='slope'},
{model='p_fence_cattle01x',x=-3.875,y=11.75,z=0,heading=0,terrain='slope'},
{model='p_fence_cattle01x',x=0.125,y=11.75,z=0,heading=0,terrain='slope'},
{model='p_fence_cattle01x',x=4.125,y=11.75,z=0,heading=0,terrain='slope'},
{model='p_fence_cattle01x',x=7.875,y=11.75,z=0,heading=0,terrain='slope'},
{model='p_fence_cattle01x',x=11.875,y=11.75,z=0,heading=270,terrain='slope'},
{model='p_fence_cattle01x',x=11.875,y=7.75,z=0,heading=270,terrain='slope'},
{model='p_fence_cattle01x',x=11.875,y=3.75,z=0,heading=270,terrain='slope'},
{model='p_fence_cattle01x',x=11.875,y=-0.25,z=0,heading=270,terrain='slope'},
{model='p_fence_cattle01x',x=11.875,y=-4.25,z=0,heading=270,terrain='slope'},
{model='p_fence_cattle01x',x=11.875,y=-8.25,z=0,heading=270,terrain='slope'},
{model='p_fence_cattle01x',x=11.875,y=-11.75,z=0,heading=180,terrain='slope'},
{model='p_fence_cattle01x',x=7.875,y=-11.75,z=0,heading=180,terrain='slope'},
{model='p_fence_cattle01x',x=3.875,y=-11.75,z=0,heading=180,terrain='slope'},
{model='p_fence_cattle01x',x=-0.125,y=-11.75,z=0,heading=180,terrain='slope'},
{model='p_fence_cattle01x',x=-4.125,y=-11.75,z=0,heading=180,terrain='slope'},
{model='p_fence_cattle01x',x=-7.875,y=-11.75,z=0,heading=180,terrain='slope'},
{model='p_fence_cattle01x',x=-11.625,y=-11.75,z=0,heading=90,terrain='slope'},
{model='p_fence_cattle01x',x=-11.625,y=-7.75,z=0,heading=90,terrain='slope'},
{model='p_fence_cattle01x',x=-11.625,y=-3.75,z=0,heading=90,terrain='slope'},
{model='p_fence_cattle01x',x=-11.625,y=0.25,z=0,heading=90,terrain='slope'},
{model='p_fence_cattle01x',x=-11.625,y=4.25,z=0,heading=90,terrain='slope'},
{model='p_fence_cattle01x',x=-11.625,y=8.25,z=0,heading=90,terrain='slope'},
{model='p_watertrough03x',x=-9.125,y=10.5,z=0,heading=0,terrain='ground'},
{model='p_haybalestack03x',x=-2.875,y=9,z=0,heading=0,terrain='ground'}}}
PropertyConfig.Exteriors.farm_livestock_large={label='large livestock enclosure',category='Agriculture',model='p_fence_cattle01x',assembly='farm_livestock_large',radius=20,slots=0,materials={wood=24,wooden_planks=18},seconds=270,value=15000,interior=false,farm='livestock',size='large',width=23.75,length=23.5}
PropertyConfig.Assemblies.farm_chicken_small={parts={
{model='p_chickenfence01x',x=-1.75,y=1.75,z=0,heading=0,terrain='slope'},
{model='p_chickenfence01x',x=-0.25,y=1.75,z=0,heading=0,terrain='slope'},
{model='p_chickenfence01x',x=1.75,y=1.75,z=0,heading=270,terrain='slope'},
{model='p_chickenfence01x',x=1.75,y=0,z=0,heading=270,terrain='slope'},
{model='p_chickenfence01x',x=1.75,y=-1.75,z=0,heading=180,terrain='slope'},
{model='p_chickenfence01x',x=0.25,y=-1.75,z=0,heading=180,terrain='slope'},
{model='p_chickenfence01x',x=-1.5,y=-1.75,z=0,heading=90,terrain='slope'},
{model='p_chickenfence01x',x=-1.5,y=0,z=0,heading=90,terrain='slope'},
{model='p_chickencoopcart01x',x=-0.25,y=0.75,z=-0.25,heading=180,terrain='fixed'}}}
PropertyConfig.Exteriors.farm_chicken_small={label='small chicken enclosure',category='Agriculture',model='p_chickenfence01x',assembly='farm_chicken_small',radius=6,slots=0,materials={wood=8,wooden_planks=6},seconds=90,value=5000,interior=false,farm='chicken',size='small',width=3.5,length=3.5}
PropertyConfig.Assemblies.farm_chicken_medium={parts={
{model='p_chickenfence01x',x=-3.5,y=3.5,z=0,heading=0,terrain='slope'},
{model='p_chickenfence01x',x=-1.75,y=3.5,z=0,heading=0,terrain='slope'},
{model='p_chickenfence01x',x=0,y=3.5,z=0,heading=0,terrain='slope'},
{model='p_chickenfence01x',x=1.75,y=3.5,z=0,heading=0,terrain='slope'},
{model='p_chickenfence01x',x=3.5,y=3.5,z=0,heading=270,terrain='slope'},
{model='p_chickenfence01x',x=3.5,y=1.75,z=0,heading=270,terrain='slope'},
{model='p_chickenfence01x',x=3.5,y=0,z=0,heading=270,terrain='slope'},
{model='p_chickenfence01x',x=3.5,y=-1.75,z=0,heading=270,terrain='slope'},
{model='p_chickenfence01x',x=3.5,y=-3.5,z=0,heading=180,terrain='slope'},
{model='p_chickenfence01x',x=2,y=-3.5,z=0,heading=180,terrain='slope'},
{model='p_chickenfence01x',x=0.25,y=-3.5,z=0,heading=180,terrain='slope'},
{model='p_chickenfence01x',x=-1.5,y=-3.5,z=0,heading=180,terrain='slope'},
{model='p_chickenfence01x',x=-3.25,y=-3.5,z=0,heading=90,terrain='slope'},
{model='p_chickenfence01x',x=-3.25,y=-1.75,z=0,heading=90,terrain='slope'},
{model='p_chickenfence01x',x=-3.25,y=0,z=0,heading=90,terrain='slope'},
{model='p_chickenfence01x',x=-3.25,y=1.75,z=0,heading=90,terrain='slope'},
{model='p_chickencoopcart01x',x=-0.5,y=1.5,z=-0.25,heading=180,terrain='fixed'},
{model='p_chickencoopcart01x',x=1.5,y=0,z=-0.25,heading=90,terrain='fixed'}}}
PropertyConfig.Exteriors.farm_chicken_medium={label='medium chicken enclosure',category='Agriculture',model='p_chickenfence01x',assembly='farm_chicken_medium',radius=8,slots=0,materials={wood=16,wooden_planks=12},seconds=180,value=10000,interior=false,farm='chicken',size='medium',width=7,length=7}
PropertyConfig.Assemblies.farm_chicken_large={parts={
{model='p_chickenfence01x',x=-5.25,y=5.25,z=0,heading=0,terrain='slope'},
{model='p_chickenfence01x',x=-3.5,y=5.25,z=0,heading=0,terrain='slope'},
{model='p_chickenfence01x',x=-1.75,y=5.25,z=0,heading=0,terrain='slope'},
{model='p_chickenfence01x',x=0,y=5.25,z=0,heading=0,terrain='slope'},
{model='p_chickenfence01x',x=1.75,y=5.25,z=0,heading=0,terrain='slope'},
{model='p_chickenfence01x',x=3.25,y=5.25,z=0,heading=0,terrain='slope'},
{model='p_chickenfence01x',x=5.25,y=5.25,z=0,heading=270,terrain='slope'},
{model='p_chickenfence01x',x=5.25,y=3.5,z=0,heading=270,terrain='slope'},
{model='p_chickenfence01x',x=5.25,y=1.75,z=0,heading=270,terrain='slope'},
{model='p_chickenfence01x',x=5.25,y=0,z=0,heading=270,terrain='slope'},
{model='p_chickenfence01x',x=5.25,y=-1.75,z=0,heading=270,terrain='slope'},
{model='p_chickenfence01x',x=5.25,y=-3.5,z=0,heading=270,terrain='slope'},
{model='p_chickenfence01x',x=5.25,y=-5.25,z=0,heading=180,terrain='slope'},
{model='p_chickenfence01x',x=3.5,y=-5.25,z=0,heading=180,terrain='slope'},
{model='p_chickenfence01x',x=1.75,y=-5.25,z=0,heading=180,terrain='slope'},
{model='p_chickenfence01x',x=0,y=-5.25,z=0,heading=180,terrain='slope'},
{model='p_chickenfence01x',x=-1.75,y=-5.25,z=0,heading=180,terrain='slope'},
{model='p_chickenfence01x',x=-3.25,y=-5.25,z=0,heading=180,terrain='slope'},
{model='p_chickenfence01x',x=-5,y=-5.25,z=0,heading=90,terrain='slope'},
{model='p_chickenfence01x',x=-5,y=-3.5,z=0,heading=90,terrain='slope'},
{model='p_chickenfence01x',x=-5,y=-1.75,z=0,heading=90,terrain='slope'},
{model='p_chickenfence01x',x=-5,y=0,z=0,heading=90,terrain='slope'},
{model='p_chickenfence01x',x=-5,y=1.75,z=0,heading=90,terrain='slope'},
{model='p_chickenfence01x',x=-5,y=3.5,z=0,heading=90,terrain='slope'},
{model='p_chickencoopcart01x',x=-2.25,y=3.25,z=-0.25,heading=180,terrain='fixed'},
{model='p_chickencoopcart01x',x=-0.25,y=1.75,z=-0.25,heading=90,terrain='fixed'}}}
PropertyConfig.Exteriors.farm_chicken_large={label='large chicken enclosure',category='Agriculture',model='p_chickenfence01x',assembly='farm_chicken_large',radius=11,slots=0,materials={wood=24,wooden_planks=18},seconds=270,value=15000,interior=false,farm='chicken',size='large',width=10.5,length=10.5}
PropertyConfig.Exteriors.farm_field_small={label='small crop field',category='Agriculture',model='p_handplow01x',radius=5,slots=0,materials={},seconds=60,value=0,interior=false,farm='field',size='small',width=5,length=5}
PropertyConfig.Exteriors.farm_field_medium={label='medium crop field',category='Agriculture',model='p_handplow01x',radius=9,slots=0,materials={},seconds=120,value=0,interior=false,farm='field',size='medium',width=10,length=10}
PropertyConfig.Exteriors.farm_field_large={label='large crop field',category='Agriculture',model='p_handplow01x',radius=16,slots=0,materials={},seconds=240,value=0,interior=false,farm='field',size='large',width=20,length=20}
PropertyConfig.Exteriors.farm_well={label='Farm well',category='Agriculture',model='p_well02x',radius=3,slots=0,materials={wood=12,wooden_planks=8,iron_ingot=2},seconds=120,value=4000,interior=false,farm='well',size='small',width=2,length=2}
PropertyConfig.Assemblies.farm_well={parts={{model='p_well02x',x=0,y=0,z=0,heading=0,terrain='ground'}}}
PropertyConfig.Exteriors.farm_well.assembly='farm_well'

-- Crop fields reuse the proven cattle fence geometry. Keep the existing exterior IDs
-- and economy; only the visual footprint and safe placement radius change.
PropertyConfig.FarmSignModel='p_sandwichboard01x'
local fieldEntranceParts={small={[5]=true,[6]=true},medium={[10]=true,[11]=true},large={[15]=true,[16]=true}}
for _,size in ipairs({'small','medium','large'}) do
    local source=PropertyConfig.Exteriors['farm_livestock_'..size]
    local field=PropertyConfig.Exteriors['farm_field_'..size]
    local parts={}
    for i,p in ipairs(PropertyConfig.Assemblies[source.assembly].parts) do
        if p.model=='p_fence_cattle01x' and not fieldEntranceParts[size][i] then
            parts[#parts+1]={model=p.model,x=p.x,y=p.y,z=p.z,heading=p.heading,terrain=p.terrain}
        end
    end
    local key='farm_field_'..size
    PropertyConfig.Assemblies[key]={parts=parts}
    field.assembly=key;field.model='p_fence_cattle01x'
    field.width=source.width;field.length=source.length;field.radius=source.radius
end
-- Put signs at the front edge, outside the entrance / enclosure.
for _,e in pairs(PropertyConfig.Exteriors) do
    if e.farm=='field' or e.farm=='livestock' or e.farm=='chicken' then
        local parts=PropertyConfig.Assemblies[e.assembly].parts
        parts[#parts+1]={model=PropertyConfig.FarmSignModel,x=e.width/2-0.8,y=-e.length/2-0.8,z=0,heading=0,terrain='ground',farmSign=true}
    end
end

-- Gathering supplies use the existing, idempotent general-store purchase flow.
local gatheringTools={axe={'Axe',1800,1200},pickaxe={'Pickaxe',2500,1500},shovel={'Shovel',1700,1000},pan={'Gold pan',500,700},knife={'Hunting knife',350,900},rod={'Fishing rod',600,1000}}
for kind,t in pairs(gatheringTools) do
 for material,m in pairs({crude={'Crude iron',.65},iron={'Iron',1},steel={'Steel',2},hardened={'Hardened steel',3.5}}) do
  PropertyConfig.Tools['gather_'..kind..'_'..material]={name=m[1]..' '..t[1],grams=t[2],price=math.floor(t[3]*m[2])}
 end
end
PropertyConfig.Tools.gather_bait={name='Fishing bait',grams=20,price=5}

-- Property V2 decoration kits. New asset models require live streaming/collision checks.
PropertyConfig.Furniture.property_fence_cattle={name='Cattle fence',category='Fences & boundaries',model='p_fence_cattle01x',grams=5000,slots=0,price=350,value=350,snapLength=4}
PropertyConfig.Furniture.property_fence_chicken={name='Low poultry fence',category='Fences & boundaries',model='p_chickenfence01x',grams=2500,slots=0,price=180,value=180,snapLength=1.75}
PropertyConfig.Furniture.property_barrel={name='Wooden barrel',category='Outdoor decoration',model='p_barrel03x',grams=3500,slots=0,price=350,value=350}
PropertyConfig.Furniture.property_crate={name='Wooden crate',category='Outdoor decoration',model='p_crate03x',grams=3000,slots=0,price=250,value=250}
PropertyConfig.Furniture.property_hay={name='Hay pile',category='Ranch decoration',model='p_haypile_wag01x',grams=3000,slots=0,price=250,value=250}
PropertyConfig.Furniture.property_sign={name='Standing sign',category='Outdoor decoration',model='p_sandwichboard01x',grams=2000,slots=0,price=300,value=300}
PropertyConfig.Furniture.property_lantern={name='Lantern',category='Small furniture',model='p_lantern05x',grams=800,slots=0,price=250,value=250}
PropertyConfig.Furniture.property_shelf={name='Wooden shelf',category='Interior furniture',model='p_shelfwall02x',grams=5000,slots=0,price=900,value=900}
PropertyConfig.Furniture.property_bench={name='Wooden bench',category='Interior furniture',model='p_bench03x',grams=4000,slots=0,price=700,value=700}
PropertyConfig.Furniture.property_outdoor_table={name='Outdoor work table',category='Outdoor decoration',model='mp005_p_mp_tableplank04x',grams=7000,slots=0,price=1600,value=1600}
PropertyConfig.Furniture.property_tent_shelter={name='Canvas shelter',category='Utility structures',model='mp001_p_mp_tent_leento03x',grams=6000,slots=0,price=1800,value=1800}
PropertyConfig.Furniture.property_tent_fire={name='Campfire decoration',category='Outdoor decoration',model='p_campfiredirt01x',grams=2000,slots=0,price=300,value=300}

-- Hospitality catalogue; all models are checked by the existing placement loader.
PropertyConfig.Furniture.property_dining_table={name="Dining table",category="Hospitality",model='p_sawbucktable01x',grams=8000,slots=0,price=2400,value=2400}
PropertyConfig.Furniture.property_bar_counter_decor={name="Bar counter decoration",category="Hospitality",model='p_sawbucktable01x',grams=12000,slots=0,price=3300,value=3300}
PropertyConfig.Furniture.property_card_table={name="Card table",category="Hospitality",model='p_tablepoker01x',grams=6000,slots=0,price=1800,value=1800}
PropertyConfig.Furniture.property_saloon_chair={name="Saloon chair",category="Hospitality",model='p_woodenchair01x',grams=3000,slots=0,price=850,value=850}
PropertyConfig.Furniture.property_saloon_bench={name="Saloon bench",category="Hospitality",model='p_bench15x',grams=4000,slots=0,price=800,value=800}
PropertyConfig.Furniture.property_bottle_shelf={name="Bottle shelf",category="Hospitality",model='p_sal_shelfset04x',grams=5000,slots=0,price=900,value=900}
PropertyConfig.Furniture.property_bed_single={name="Single bed",category="Residential",model='p_bed01x',grams=9000,slots=0,price=3800,value=3800}
PropertyConfig.Furniture.property_side_table={name="Side table",category="Residential",model='p_tablework03x',grams=4000,slots=0,price=1100,value=1100}
PropertyConfig.Furniture.property_dresser={name="Dresser",category="Residential",model='p_armoir04x',grams=9000,slots=0,price=2900,value=2900}
PropertyConfig.Furniture.property_footlocker={name="Footlocker",category="Residential",model='p_chest01x',grams=5000,slots=0,price=1700,value=1700}
PropertyConfig.Furniture.property_work_lamp={name="Work lamp",category="Lighting",model='p_lantern05x',grams=800,slots=0,price=250,value=250}
PropertyConfig.Furniture.property_supply_barrel={name="Supply barrel",category="Commercial",model='p_barrel03x',grams=3500,slots=0,price=350,value=350}
PropertyConfig.Furniture.property_supply_crate={name="Supply crate",category="Commercial",model='p_crate03x',grams=3000,slots=0,price=300,value=300}
PropertyConfig.Furniture.property_service_sign={name="Service sign",category="Commercial",model='p_sandwichboard01x',grams=2000,slots=0,price=300,value=300}
PropertyConfig.Furniture.property_picnic_table={name="Picnic table",category="Outdoor furniture",model='mp005_p_mp_tableplank04x',grams=7000,slots=0,price=1600,value=1600}
PropertyConfig.Furniture.property_cook_shelter={name="Cook shelter",category="Outdoor furniture",model='mp001_p_mp_tent_leento03x',grams=6000,slots=0,price=1800,value=1800}
PropertyConfig.Furniture.property_iron_stove_decor={name="Decorative stove",category="Residential",model='p_stove09x',grams=9000,slots=0,price=1900,value=1900}
PropertyConfig.Furniture.property_camp_brazier={name="Camp brazier",category="Outdoor furniture",model='p_campfiredirt01x',grams=2000,slots=0,price=300,value=300}
PropertyConfig.Furniture.property_wash_basin={name="Wash basin",category="Residential",model='p_washbasin01x',grams=1000,slots=0,price=350,value=350}
PropertyConfig.Furniture.property_round_table={name="Round table",category="Hospitality",model='p_table02x',grams=6000,slots=0,price=1400,value=1400}
PropertyConfig.Furniture.property_rug={name="Woven rug",category="Residential",model='p_ambfloorrug04x',grams=1800,slots=0,price=800,value=800}
PropertyConfig.Furniture.property_wall_clock={name="Wall clock",category="Residential",model='p_clock06x',grams=1000,slots=0,price=650,value=650}
PropertyConfig.Furniture.property_piano={name="Upright piano",category="Hospitality",model='p_piano02x',grams=18000,slots=0,price=6500,value=6500}
PropertyConfig.Furniture.property_candle={name="Table candle",category="Lighting",model='p_candle01x',grams=150,slots=0,price=100,value=100}
-- Known existing building assets, alternate commercial layouts.
PropertyConfig.Exteriors.saloon_cabin={label='Saloon cabin',category='Commercial',model='free_house01',radius=14,slots=30,materials={wood=28,wooden_planks=36,iron_ingot=6},seconds=360,value=38000,interior=true}
PropertyConfig.Exteriors.restaurant_house={label='Restaurant house',category='Commercial',model='bla_house2',radius=16,slots=40,materials={wood=36,wooden_planks=45,iron_ingot=8},seconds=450,value=52000,interior=true}
PropertyConfig.Exteriors.open_market_shelter={label='Open market shelter',category='Commercial',model='bee_gazebo',radius=8,slots=0,materials={wood=10,wooden_planks=16,iron_ingot=3},seconds=180,value=12000,interior=false}
PropertyConfig.Exteriors.catering_annex={label='Kitchen annex',category='Commercial',model='bee_addhouse',radius=10,slots=20,materials={wood=22,wooden_planks=26,iron_ingot=5},seconds=240,value=24000,interior=true}

-- Catalogue describes the actual assets, not fictitious model names.
-- Existing saved IDs stay compatible, including the former generic saloon.
PropertyConfig.Exteriors.saloon_cabin.label='Converted ranch cabin'
PropertyConfig.Exteriors.saloon_cabin.description='Existing cabin shell. Furnish it as a tavern; not a purpose-built saloon.'
PropertyConfig.Exteriors.restaurant_house.label='Converted town house'
PropertyConfig.Exteriors.restaurant_house.description='Existing town-house shell suitable for a small dining room.'
PropertyConfig.Assemblies.frontier_tavern_pavilion={parts={
 {model='bee_gazebo',x=0,y=0,z=0,heading=0}
}}
PropertyConfig.Exteriors.tavern_pavilion={label='Open-air tavern pavilion',category='Commercial',description='Open-sided covered venue. Furnish with a bar, tables and chairs.',model='bee_gazebo',assembly='frontier_tavern_pavilion',radius=10,slots=24,materials={wood=18,wooden_planks=26,iron_ingot=4},seconds=180,value=18000,interior=false,hospitality=true,venueBounds={x=5,y=5,z=4}}
PropertyConfig.Exteriors.grand_inn={label='Grand inn conversion',category='Commercial',description='Large multipart ranch house with an actual interior. Suitable for dining and accommodation.',model='bee_mainhouse_foundext',assembly='bee_mainhouse',indoorPart=3,radius=22,slots=60,materials={wood=48,wooden_planks=65,iron_ingot=12},seconds=600,value=78000,interior=true,hospitality=true}
PropertyConfig.Exteriors.saloon_cabin.hospitality=true
PropertyConfig.Exteriors.restaurant_house.hospitality=true
PropertyConfig.Exteriors.catering_annex.hospitality=true
PropertyConfig.Furniture.property_counter.description='Functional service counter: stock, prices and orders.'
PropertyConfig.Furniture.property_bar_counter_decor.description='Decoration only. Does not serve or sell products.'
PropertyConfig.Furniture.property_card_table.description='Functional gambling table.'
PropertyConfig.Furniture.property_saloon_chair.description='Customer seat when placed beside a dining table.'
PropertyConfig.Furniture.property_dining_table.description='Dining service: place chairs nearby.'
PropertyConfig.Furniture.property_round_table.description='Dining service: place chairs nearby.'
PropertyConfig.Camp.construction='mp001_p_mp_tent_leento03x'
-- Terrain variation warning threshold, not a hard placement rejection.
-- Independent structures can be individually adjusted in free placement.
PropertyConfig.MaxFoundationSlope=1.25
PropertyConfig.MaxGroupHeight=4.0
PropertyConfig.MaxManualHeight=3.0
PropertyConfig.AutoPlacementTilt=5.0
PropertyConfig.MaxPlacementTilt=8.0
PropertyConfig.CompanyMarkerCacheMs=30000
-- Legacy automatic-foundation model whitelist (no new automatic panels).
PropertyConfig.FoundationModels={'alp_rock_01','alp_rock_02','alp_rock_03','alp_rock_04','alp_rock_05','alp_rock_06','alp_rock_07','alp_rock_08','alp_rock_09','alp_rock_10'}
PropertyConfig.MaxFoundationProps=24
-- Keep the old rock list only for validation of already-saved foundations.
-- Existing automatic foundations are grandfathered until the building is moved. New walls are manual furniture kits.
PropertyConfig.FoundationWallModel='p_wallnbd01x'
-- Old footprint configuration, retained for compatibility with saved terrain records.
PropertyConfig.FoundationFootprints={}
PropertyConfig.Furniture.property_wall_plank={name='Wooden plank wall',category='Building components',model='p_plankwall_02',grams=6000,slots=0,price=600,value=600,role='construction'}
PropertyConfig.Furniture.property_wall_stone={name='Stone wall section',category='Building components',model='p_wallnbd01x',grams=12000,slots=0,price=1200,value=1200,role='construction'}
PropertyConfig.Furniture.property_wall_plaque={name='Wall plaque',category='Interior furniture',model='p_wallplaque01x',grams=2000,slots=0,price=250,value=250}

-- Native prop catalogue (existing placement loader rejects unavailable models).
-- Old item IDs remain unchanged; model geometry should be rechecked in-game.
PropertyConfig.Furniture.property_counter.model='p_countertravel01x'
PropertyConfig.Furniture.property_counter.name='Service counter / bar'
PropertyConfig.Furniture.property_dining_table.model='p_table_saloon01x'
PropertyConfig.Furniture.property_dining_table.name='Saloon dining table'

PropertyConfig.HospitalityRadius=40
PropertyConfig.HospitalityMaxLinks=128

PropertyConfig.Furniture.property_door_wood={name='Wooden entrance door',category='Doors',model='p_door04x',grams=5500,slots=0,price=1400,value=1400,door=true}

PropertyConfig.Furniture.property_door_saloon={name='Saloon door (single leaf)',category='Doors',model='p_doorsaloon02x',grams=5500,slots=0,price=1800,value=1800,door=true}

PropertyConfig.Furniture.property_door_barn={name='Barn door',category='Doors',model='p_door_barn_3m',grams=9000,slots=0,price=2000,value=2000,door=true}

PropertyConfig.Furniture.property_station_prep={name='Kitchen preparation table',category='Hospitality',model='p_tablechop01x',grams=10000,slots=0,price=2700,value=2700,station='prep',dimensions={1.0,1.0,1.1},skill='cooking'}

PropertyConfig.Furniture.property_station_grill={name='Grill station',category='Hospitality',model='p_stove09x',grams=12000,slots=0,price=3900,value=3900,station='grill',dimensions={1.0,1.0,1.1},skill='cooking'}

PropertyConfig.Furniture.property_station_coffee={name='Coffee & tea station',category='Hospitality',model='p_tablecoffee01x',grams=8000,slots=0,price=2600,value=2600,station='coffee',dimensions={1.0,1.0,1.1},skill='cooking'}

PropertyConfig.Furniture.property_station_bar={name='Drink preparation counter',category='Hospitality',model='p_sawbucktable01x',grams=12000,slots=0,price=3600,value=3600,station='bar',dimensions={1.0,1.0,1.1},skill='cooking'}

PropertyConfig.Furniture.property_station_brewery={name='Brewing & distilling station',category='Hospitality',model='p_still01x',grams=12000,slots=0,price=4800,value=4800,station='brewery',dimensions={1.0,1.0,1.1},skill='cooking'}

-- Scenario anchors above the placed chair/bench root. Adjust per model after
-- observing actual ped alignment in RedM; visual only, never affects payouts.
PropertyConfig.HospitalitySeatHeight={property_chair=.47,property_saloon_chair=.47,property_bench=.44,property_saloon_bench=.44}

-- 0.9.5.2 furniture review. Prefer specific original-world props, retain item IDs
-- and function. Alternatives are semantically similar, NOT arbitrary substitutes.
-- Source candidates: RedM Natives catalogue, Oak & Rocks propsets and user reports.
-- Native validity/geometry still depends on the running RedM build.
local F=PropertyConfig.Furniture
local alternatives={
 -- 0.9.5.3: user's live /propertymodels report found exactly these five entries unavailable.
 property_bench={'p_bench06x','p_bench15x','p_bench09x','p_bench18x'},
 property_saloon_bench={'p_bench06x','p_bench17x','p_benchnbx02x','p_bench03x'},
 property_rug={'p_ambfloorrug02x','p_ambfloorrug05x','p_ambfloorrug06x','p_ambfloorrug01x'},
 property_wall_clock={'p_clock09x','p_clock10x'},
 property_piano={'p_piano03x','p_nbmpiano01x','p_nbxpiano01x'},
 property_door_wood={'p_doornbd32x','p_door_clemens02x','p_door_nbx_dctr01xr_static'},
 property_door_saloon={'p_door_new_saloon02x','p_doorvh_saloon_l','p_doorvh_saloon_r'},
 property_door_barn={'p_door_barn_1x2_static'},
 property_bottle_shelf={'p_shelfwall02x','p_shelf01x'},
 property_shelf={'p_sal_shelfset04x','p_shelf01x'},
 property_station_stove={'p_stoveiron01x','p_stove01x'},
 property_station_grill={'p_stoveiron01x','p_stove01x'},
 property_iron_stove_decor={'p_stoveiron01x','p_stove01x'},
 property_card_table={'p_tablework02x','p_table05x'},
 property_station_prep={'p_tablework03x','p_tableplank04x'},
 property_station_coffee={'p_tablework02x','p_tablecoffee06x'},
 property_station_brewery={'p_barrel03x'},
 property_station_bar={'p_countertravel01x','p_tableplank04x'},
 property_counter={'p_sawbucktable01x','p_tableplank04x'},
 property_bar_counter_decor={'p_countertravel01x','p_tableplank04x'},
 property_dining_table={'p_table13x','p_sawbucktable01x'},
 property_round_table={'p_table05x'},
 property_table={'p_tableplank04x','p_tablework03x'},
 property_side_table={'p_tablecoffee06x','p_table05x'},
 property_outdoor_table={'p_tableplank04x','p_sawbucktable01x'},
 property_picnic_table={'p_tableplank04x','p_sawbucktable01x'},
 property_chair={'p_chair02x','p_chair05x'},
 property_saloon_chair={'p_chair05x','p_chair02x'},
 property_bed={'mp007_p_bed_nat01x'},
 property_bed_single={'mp007_p_bed_nat01x'},
 property_wardrobe={'p_cabinet08x'},
 property_dresser={'p_cabinet08x'},
 property_storage={'p_crate03x'}, -- storage functionality is attached to the item ID
 property_chest={'p_crate03x'},
 property_footlocker={'p_crate03x'},
 property_crate={'p_crate02x'},
 property_supply_crate={'p_crate02x'},
 property_barrel={'p_barrel09x'},
 property_supply_barrel={'p_barrel09x'},
 property_station_sawmill={'p_tableplank04x'},
 property_station_carpentry={'p_workbenchdesk01x','p_tableplank04x'},
 property_station_leatherwork={'p_workbenchdesk01x'},
 property_station_gunsmith={'p_workbenchdesk01x'},
 property_station_smeltery={'p_furnace01x','p_furnace02x'},
 property_station_kiln={'p_furnace02x'},
 property_station_glass={'p_furnace01x'},
 property_station_apothecary={'p_tablework02x'},
 property_station_jewellery={'p_tablework03x'},
 property_wagon_bench={'p_tableplank04x'},
 property_tent_shelter={'mp001_p_mp_tent_leento03x'},
}
for item,def in pairs(F)do def.modelAlternatives=alternatives[item] or {} end
F.property_door_saloon.description='One swinging leaf. Place a second leaf facing the opposite direction for a double saloon entrance.'
F.property_door_barn.description='Large single barn door. Recheck hinge position and clearance in preview.'

-- Quick retest list for the reported missing furniture (full scan still available).
PropertyConfig.FurnitureModelRetest={'property_bench','property_saloon_bench','property_piano','property_rug','property_wall_clock'}

-- Frontier 0.9.6: construction and furniture expansion. Native candidates are
-- intentionally separate from existing IDs. No additional paid resources required.
PropertyConfig.ExpansionFurniture={}
PropertyConfig.ExpansionBuildings={}
F.property_chair_bistro={name="Bistro chair",category="Seating",model="p_bistrochair01x",grams=3000,slots=0,price=900,value=900,modelAlternatives={},role="seat"}
PropertyConfig.HospitalitySeatHeight.property_chair_bistro=0.47
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_chair_bistro"
F.property_chair_windsor={name="Windsor chair",category="Seating",model="p_windsorchair03x",grams=3500,slots=0,price=1250,value=1250,modelAlternatives={},role="seat"}
PropertyConfig.HospitalitySeatHeight.property_chair_windsor=0.47
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_chair_windsor"
F.property_chair_wicker={name="Wicker chair",category="Seating",model="p_chairwicker03x",grams=2600,slots=0,price=1150,value=1150,modelAlternatives={},role="seat"}
PropertyConfig.HospitalitySeatHeight.property_chair_wicker=0.46
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_chair_wicker"
F.property_chair_rocking={name="Rocking chair",category="Seating",model="p_chairrocking03x",grams=5000,slots=0,price=1700,value=1700,modelAlternatives={},role="seat"}
PropertyConfig.HospitalitySeatHeight.property_chair_rocking=0.46
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_chair_rocking"
F.property_chair_arm={name="Armchair",category="Seating",model="p_armchair01x",grams=6500,slots=0,price=2400,value=2400,modelAlternatives={},role="seat"}
PropertyConfig.HospitalitySeatHeight.property_chair_arm=0.47
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_chair_arm"
F.property_chair_iron={name="Iron garden chair",category="Seating",model="p_chairironnbx01x",grams=6000,slots=0,price=1800,value=1800,modelAlternatives={},role="seat"}
PropertyConfig.HospitalitySeatHeight.property_chair_iron=0.47
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_chair_iron"
F.property_chair_folding={name="Folding camp chair",category="Seating",model="mp005_s_posse_foldingchair_01x",grams=2200,slots=0,price=750,value=750,modelAlternatives={},role="seat"}
PropertyConfig.HospitalitySeatHeight.property_chair_folding=0.45
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_chair_folding"
F.property_chair_private={name="Private dining chair",category="Seating",model="p_chair_privatedining01x",grams=4000,slots=0,price=1900,value=1900,modelAlternatives={},role="seat"}
PropertyConfig.HospitalitySeatHeight.property_chair_private=0.48
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_chair_private"
F.property_stool_bar={name="Bar stool",category="Seating",model="p_barstool01x",grams=2600,slots=0,price=750,value=750,modelAlternatives={},role="seat"}
PropertyConfig.HospitalitySeatHeight.property_stool_bar=0.75
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_stool_bar"
F.property_stool_wood={name="Wooden stool",category="Seating",model="p_stool13x",grams=1700,slots=0,price=450,value=450,modelAlternatives={},role="seat"}
PropertyConfig.HospitalitySeatHeight.property_stool_wood=0.45
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_stool_wood"
F.property_bench_log={name="Log bench",category="Seating",model="p_bench_log05x",grams=5500,slots=0,price=550,value=550,modelAlternatives={},role="seat"}
PropertyConfig.HospitalitySeatHeight.property_bench_log=0.43
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_bench_log"
F.property_bench_iron={name="Iron park bench",category="Seating",model="p_benchironnbx01x",grams=8000,slots=0,price=2100,value=2100,modelAlternatives={},role="seat"}
PropertyConfig.HospitalitySeatHeight.property_bench_iron=0.46
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_bench_iron"
F.property_bench_long={name="Long wooden bench",category="Seating",model="p_benchlong05x",grams=6000,slots=0,price=1000,value=1000,modelAlternatives={},role="seat"}
PropertyConfig.HospitalitySeatHeight.property_bench_long=0.44
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_bench_long"
F.property_sofa_plain={name="Parlor sofa",category="Seating",model="p_sofa01x",grams=13000,slots=0,price=4100,value=4100,modelAlternatives={},role="seat"}
PropertyConfig.HospitalitySeatHeight.property_sofa_plain=0.46
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_sofa_plain"
F.property_sofa_victorian={name="Victorian sofa",category="Seating",model="p_victoriansofa01x",grams=17000,slots=0,price=5900,value=5900,modelAlternatives={},role="seat"}
PropertyConfig.HospitalitySeatHeight.property_sofa_victorian=0.46
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_sofa_victorian"
F.property_table_dining03={name="Dining table III",category="Tables",model="p_tabledining03x",grams=8500,slots=0,price=2500,value=2500,modelAlternatives={},role="dining"}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_table_dining03"
F.property_table_dining04={name="Dining table IV",category="Tables",model="p_tabledining04x",grams=10000,slots=0,price=2800,value=2800,modelAlternatives={},role="dining"}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_table_dining04"
F.property_table_dining05={name="Dining table V",category="Tables",model="p_tabledining05x",grams=9000,slots=0,price=2700,value=2700,modelAlternatives={},role="dining"}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_table_dining05"
F.property_table_privatedining={name="Private dining table",category="Tables",model="p_table_privatedining01x",grams=11000,slots=0,price=3600,value=3600,modelAlternatives={},role="dining"}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_table_privatedining"
F.property_table_cloth={name="Cloth-covered table",category="Tables",model="p_table06cloth01x",grams=6500,slots=0,price=2100,value=2100,modelAlternatives={},role="dining"}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_table_cloth"
F.property_table_iron={name="Iron patio table",category="Tables",model="p_tableironnbx01x",grams=8000,slots=0,price=2200,value=2200,modelAlternatives={},role="dining"}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_table_iron"
F.property_table_plank={name="Plank dining table",category="Tables",model="p_tableplank04x",grams=6500,slots=0,price=1450,value=1450,modelAlternatives={},role="dining"}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_table_plank"
F.property_storage_trunk={name="Storage trunk",category="Functional furniture",model="p_chest02x",grams=8500,slots=0,price=3500,value=3500,modelAlternatives={},role="storage"}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_storage_trunk"
F.property_storage_ornate={name="Ornate storage chest",category="Functional furniture",model="mp009_p_mp_chestornate01x",grams=10000,slots=0,price=4400,value=4400,modelAlternatives={},role="storage"}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_storage_ornate"
F.property_storage_strongbox={name="Lockbox storage",category="Functional furniture",model="p_strongbox01x",grams=6000,slots=0,price=3900,value=3900,modelAlternatives={},role="storage"}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_storage_strongbox"
F.property_storage_cabinet={name="Storage cabinet",category="Functional furniture",model="p_cabinet06x",grams=13000,slots=0,price=4600,value=4600,modelAlternatives={},role="storage"}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_storage_cabinet"
F.property_storage_file={name="Storage filing cabinet",category="Functional furniture",model="mp005_p_mp_filecabinet04x",grams=10000,slots=0,price=4400,value=4400,modelAlternatives={},role="storage"}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_storage_file"
F.property_storage_crate={name="Cargo crate storage",category="Functional furniture",model="p_crate14x",grams=6500,slots=0,price=3300,value=3300,modelAlternatives={},role="storage"}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_storage_crate"
F.property_storage_shelves={name="Warehouse storage shelves",category="Functional furniture",model="p_shelflrg01x",grams=10000,slots=0,price=4200,value=4200,modelAlternatives={},role="storage"}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_storage_shelves"
F.property_counter_display={name="Display-case sales counter",category="Functional furniture",model="p_displaycasenbx01x",grams=14000,slots=0,price=5800,value=5800,modelAlternatives={},role="counter"}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_counter_display"
F.property_counter_display2={name="Display-case counter II",category="Functional furniture",model="p_displaycasenbx02x",grams=14000,slots=0,price=5800,value=5800,modelAlternatives={},role="counter"}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_counter_display2"
F.property_counter_doctor={name="Clinic reception counter",category="Functional furniture",model="p_counterdoctor01x",grams=12000,slots=0,price=5100,value=5100,modelAlternatives={},role="counter"}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_counter_doctor"
F.property_counter_desk={name="Merchant desk counter",category="Functional furniture",model="p_desk10x",grams=10500,slots=0,price=5000,value=5000,modelAlternatives={},role="counter"}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_counter_desk"
F.property_counter_buffet={name="Buffet service counter",category="Functional furniture",model="p_buffet02x_static",grams=13000,slots=0,price=5600,value=5600,modelAlternatives={},role="counter"}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_counter_buffet"
F.property_card_poker02={name="Poker table II",category="Hospitality",model="p_tablepoker02x",grams=7000,slots=0,price=1900,value=1900,modelAlternatives={},role="card"}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_card_poker02"
F.property_card_poker04={name="Poker table IV",category="Hospitality",model="p_tablepoker04x",grams=7500,slots=0,price=2100,value=2100,modelAlternatives={},role="card"}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_card_poker04"
F.property_card_blackjack={name="Gaming table (blackjack style)",category="Hospitality",model="p_tableblackjack01x",grams=8500,slots=0,price=2200,value=2200,modelAlternatives={},role="card"}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_card_blackjack"
F.property_wagon_bench_large={name="Wagon assembly workbench",category="Production stations",model="p_workbench02x",grams=16000,slots=0,price=8000,value=8000,modelAlternatives={},role="wagon"}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_wagon_bench_large"
F.property_door_clemens={name="Paneled entrance door",category="Doors",model="p_door_clemens02x",grams=5500,slots=0,price=1400,value=1400,modelAlternatives={"p_door04x"},role="door",door=true}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_door_clemens"
F.property_door_doctor={name="Solid clinic door",category="Doors",model="p_door_nbx_dctr01xr_static",grams=6500,slots=0,price=1800,value=1800,modelAlternatives={"p_door_clemens02x"},role="door",door=true}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_door_doctor"
F.property_door_saloon_left={name="Saloon door, left style",category="Doors",model="p_doorvh_saloon_l",grams=5500,slots=0,price=1800,value=1800,modelAlternatives={"p_doorsaloon02x"},role="door",door=true}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_door_saloon_left"
F.property_door_saloon_right={name="Saloon door, right style",category="Doors",model="p_doorvh_saloon_r",grams=5500,slots=0,price=1800,value=1800,modelAlternatives={"p_door_new_saloon02x"},role="door",door=true}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_door_saloon_right"
F.property_door_saloon_new={name="Alternative saloon swing door",category="Doors",model="p_door_new_saloon02x",grams=5500,slots=0,price=1800,value=1800,modelAlternatives={"p_doorsaloon02x"},role="door",door=true}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_door_saloon_new"
F.property_door_barn_static={name="Timber barn door",category="Doors",model="p_door_barn_1x2_static",grams=9000,slots=0,price=2000,value=2000,modelAlternatives={"p_door_barn_3m"},role="door",door=true}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_door_barn_static"
F.property_door_barn_panel={name="Barn door panel",category="Doors",model="p_barn_door_l",grams=10000,slots=0,price=2100,value=2100,modelAlternatives={"p_door_barn_1x2_static"},role="door",door=true}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_door_barn_panel"
F.property_gate_cattle={name="Cattle gate",category="Doors",model="p_gate_cattle01b",grams=7500,slots=0,price=900,value=900,modelAlternatives={"p_gate_cattle02a"},role="door",door=true}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_gate_cattle"
F.property_gate_picket={name="Picket garden gate",category="Doors",model="p_gate_picket_01l",grams=4000,slots=0,price=800,value=800,modelAlternatives={"p_gate_picket_01r"},role="door",door=true}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_gate_picket"
F.property_gate_stable={name="Stable gate",category="Doors",model="p_gate_stable02x",grams=8000,slots=0,price=1400,value=1400,modelAlternatives={"p_pro_stabledoor01x"},role="door",door=true}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_gate_stable"
F.property_bed_brass={name="Brass bed",category="Beds & bedroom",model="p_bed15brassx",grams=11500,slots=0,price=5100,value=5100,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_bed_brass"
F.property_bed_bunk={name="Bunk bed",category="Beds & bedroom",model="p_bedbunk03x",grams=12000,slots=0,price=4800,value=4800,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_bed_bunk"
F.property_bed_log={name="Log-frame bed",category="Beds & bedroom",model="p_bedlog01x",grams=10000,slots=0,price=3600,value=3600,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_bed_log"
F.property_bed_king={name="King-size bed",category="Beds & bedroom",model="p_bedking01x",grams=18500,slots=0,price=6400,value=6400,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_bed_king"
F.property_bed_naturalist={name="Naturalist cot",category="Beds & bedroom",model="mp007_p_bed_nat01x",grams=6500,slots=0,price=2550,value=2550,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_bed_naturalist"
F.property_bedroll={name="Camp bedroll",category="Beds & bedroom",model="p_bedrollopen03x",grams=1800,slots=0,price=350,value=350,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_bedroll"
F.property_wardrobe_plain={name="Plain wardrobe",category="Beds & bedroom",model="p_armoir02x",grams=10000,slots=0,price=3800,value=3800,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_wardrobe_plain"
F.property_wardrobe_tall={name="Tall wardrobe",category="Beds & bedroom",model="p_armoir05x",grams=14500,slots=0,price=5200,value=5200,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_wardrobe_tall"
F.property_dresser_drawers={name="Chest of drawers",category="Beds & bedroom",model="p_dresser05x",grams=8500,slots=0,price=2500,value=2500,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_dresser_drawers"
F.property_dresser_mirror={name="Dressing mirror",category="Beds & bedroom",model="p_dressmirror01x",grams=5500,slots=0,price=1800,value=1800,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_dresser_mirror"
F.property_wedding_chest={name="Decorative wedding chest",category="Beds & bedroom",model="p_weddingchest01x",grams=6500,slots=0,price=1800,value=1800,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_wedding_chest"
F.property_nightstand={name="Nightstand",category="Beds & bedroom",model="p_nightstand03x",grams=3000,slots=0,price=850,value=850,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_nightstand"
F.property_desk_writing={name="Writing desk",category="Office & study",model="p_desk01x",grams=8500,slots=0,price=2100,value=2100,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_desk_writing"
F.property_desk_office={name="Office desk",category="Office & study",model="p_desk09x",grams=10000,slots=0,price=3100,value=3100,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_desk_office"
F.property_case_book={name="Bookshelf",category="Office & study",model="p_bookcase01x",grams=7500,slots=0,price=1800,value=1800,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_case_book"
F.property_case_book_tall={name="Tall bookcase",category="Office & study",model="p_bookcase05x",grams=10000,slots=0,price=2600,value=2600,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_case_book_tall"
F.property_file_cabinet_decor={name="Decorative filing cabinet",category="Office & study",model="p_filecabinet02x",grams=7500,slots=0,price=1900,value=1900,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_file_cabinet_decor"
F.property_shelf_corner={name="Corner shelf",category="Shelves & cabinets",model="p_shelfcorner01x",grams=4000,slots=0,price=850,value=850,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_shelf_corner"
F.property_shelf_ornate={name="Ornate shelf",category="Shelves & cabinets",model="p_shelfornate01x",grams=5000,slots=0,price=1600,value=1600,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_shelf_ornate"
F.property_shelf_wall={name="Wall shelf II",category="Shelves & cabinets",model="p_shelfwall04x",grams=2500,slots=0,price=650,value=650,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_shelf_wall"
F.property_shelf_wine={name="Wine rack",category="Shelves & cabinets",model="p_shelfwine01x",grams=7000,slots=0,price=1750,value=1750,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_shelf_wine"
F.property_cabinet_china={name="China display cabinet",category="Shelves & cabinets",model="p_cabinetchina01x",grams=10000,slots=0,price=2800,value=2800,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_cabinet_china"
F.property_hutch_kitchen={name="Kitchen hutch",category="Shelves & cabinets",model="p_kitchenhutch01x",grams=8500,slots=0,price=2200,value=2200,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_hutch_kitchen"
F.property_cabinet_medical={name="Medicine cabinet",category="Shelves & cabinets",model="p_cabinetdoctor01x",grams=7000,slots=0,price=2200,value=2200,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_cabinet_medical"
F.property_cabinet_gun={name="Decorative gun cabinet",category="Shelves & cabinets",model="p_guncabinet01x",grams=10000,slots=0,price=3500,value=3500,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_cabinet_gun"
F.property_table_coffee_small={name="Coffee table",category="Tables",model="p_tablecoffee02x",grams=3500,slots=0,price=1000,value=1000,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_table_coffee_small"
F.property_table_end={name="End table",category="Tables",model="mp001_p_mp_endtable02x",grams=2800,slots=0,price=850,value=850,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_table_end"
F.property_table_side={name="Side table II",category="Tables",model="p_bamboosidetable01x",grams=2200,slots=0,price=650,value=650,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_table_side"
F.property_bath_tub={name="Bathtub",category="Bathroom",model="p_bath02x",grams=16000,slots=0,price=2400,value=2400,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_bath_tub"
F.property_bath_tub02={name="Bathtub II",category="Bathroom",model="p_bath03x",grams=19000,slots=0,price=3000,value=3000,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_bath_tub02"
F.property_basin_regal={name="Fine wash basin",category="Bathroom",model="p_washbasinregal01x",grams=4500,slots=0,price=950,value=950,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_basin_regal"
F.property_basin_set={name="Wash basin set",category="Bathroom",model="p_washbasinset01x",grams=3500,slots=0,price=800,value=800,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_basin_set"
F.property_mirror_wall={name="Wall mirror",category="Bathroom",model="p_mirror02x",grams=2000,slots=0,price=650,value=650,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_mirror_wall"
F.property_coatstand={name="Coat stand",category="Residential",model="p_coatstand01x",grams=3500,slots=0,price=1000,value=1000,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_coatstand"
F.property_lamp_table={name="Table lamp",category="Lighting",model="p_lamp05x",grams=1100,slots=0,price=400,value=400,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_lamp_table"
F.property_lamp_desk={name="Desk lamp",category="Lighting",model="p_lamp17x",grams=1300,slots=0,price=550,value=550,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_lamp_desk"
F.property_lamp_wall={name="Wall lamp",category="Lighting",model="p_lampwall01x",grams=1000,slots=0,price=450,value=450,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_lamp_wall"
F.property_lamp_wall_iron={name="Iron wall lamp",category="Lighting",model="p_walllampnbx01x",grams=1500,slots=0,price=650,value=650,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_lamp_wall_iron"
F.property_lamp_hanging={name="Hanging lamp",category="Lighting",model="p_lamphanging03x",grams=1800,slots=0,price=700,value=700,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_lamp_hanging"
F.property_lantern_hang={name="Hanging lantern",category="Lighting",model="p_lantern05xhang",grams=1000,slots=0,price=400,value=400,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_lantern_hang"
F.property_lantern_large={name="Large lantern",category="Lighting",model="p_lantern09x",grams=1200,slots=0,price=450,value=450,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_lantern_large"
F.property_chandelier={name="Chandelier",category="Lighting",model="p_chandelier01x",grams=6500,slots=0,price=1800,value=1800,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_chandelier"
F.property_chandelier_fine={name="Fine chandelier",category="Lighting",model="p_chandelier12x",grams=9000,slots=0,price=2500,value=2500,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_chandelier_fine"
F.property_candle_stand={name="Candlestick",category="Lighting",model="p_candlestick01x",grams=700,slots=0,price=350,value=350,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_candle_stand"
F.property_street_lamp={name="Street lamp",category="Lighting",model="p_streetlampnbx01x",grams=9500,slots=0,price=1800,value=1800,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_street_lamp"
F.property_rug02={name="Patterned rug",category="Rugs & textiles",model="p_ambfloorrug02x",grams=1800,slots=0,price=650,value=650,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_rug02"
F.property_rug05={name="Woven rug V",category="Rugs & textiles",model="p_ambfloorrug05x",grams=2000,slots=0,price=800,value=800,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_rug05"
F.property_rug06={name="Woven rug VI",category="Rugs & textiles",model="p_ambfloorrug06x",grams=2300,slots=0,price=900,value=900,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_rug06"
F.property_rug08={name="Woven rug VIII",category="Rugs & textiles",model="p_ambfloorrug08x",grams=2400,slots=0,price=950,value=950,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_rug08"
F.property_curtain_lace={name="Lace curtain",category="Rugs & textiles",model="p_curtainslace01x",grams=1000,slots=0,price=450,value=450,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_curtain_lace"
F.property_curtain_cloth={name="Cloth curtain",category="Rugs & textiles",model="p_clothcurtain03x",grams=1200,slots=0,price=420,value=420,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_curtain_cloth"
F.property_clock_alarm={name="Table alarm clock",category="Residential",model="p_alarmclock01x",grams=800,slots=0,price=450,value=450,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_clock_alarm"
F.property_clock09={name="Clock IX",category="Residential",model="p_clock09x",grams=1200,slots=0,price=650,value=650,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_clock09"
F.property_vase={name="Ornamental vase",category="Residential",model="p_vase05x",grams=1000,slots=0,price=350,value=350,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_vase"
F.property_plant_pot={name="Potted plant",category="Garden & ranch",model="p_plantpotnbx02x",grams=2500,slots=0,price=400,value=400,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_plant_pot"
F.property_plant_hanging={name="Hanging planter",category="Garden & ranch",model="p_plantpothangnbx01x",grams=1500,slots=0,price=420,value=420,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_plant_hanging"
F.property_plant_large={name="Large planter",category="Garden & ranch",model="p_planternbx01x",grams=5500,slots=0,price=750,value=750,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_plant_large"
F.property_trough_wood={name="Wooden trough",category="Garden & ranch",model="p_watertrough01x",grams=7000,slots=0,price=850,value=850,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_trough_wood"
F.property_trough_small={name="Small water trough",category="Garden & ranch",model="p_watertroughsml01x",grams=4000,slots=0,price=600,value=600,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_trough_small"
F.property_haystack={name="Hay bale stack",category="Garden & ranch",model="p_haybalestack03x",grams=5000,slots=0,price=450,value=450,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_haystack"
F.property_haybale={name="Hay bale",category="Garden & ranch",model="p_haybale01x",grams=2500,slots=0,price=180,value=180,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_haybale"
F.property_woodpile={name="Firewood pile",category="Garden & ranch",model="p_woodpile03x",grams=5500,slots=0,price=400,value=400,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_woodpile"
F.property_fence_picket={name="White picket fence",category="Fences & boundaries",model="p_fence_picket_w_01",grams=4500,slots=0,price=380,value=380,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_fence_picket"
F.property_fence_plank={name="Plank fence",category="Fences & boundaries",model="p_fence_plank01",grams=6000,slots=0,price=420,value=420,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_fence_plank"
F.property_fence_ranch={name="Ranch rail fence",category="Fences & boundaries",model="p_fence_cattle02x",grams=5500,slots=0,price=400,value=400,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_fence_ranch"
F.property_fence_wall={name="Garden wall section",category="Fences & boundaries",model="p_fence_wall01x",grams=12000,slots=0,price=800,value=800,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_fence_wall"
F.property_barrel_open={name="Open barrel",category="Outdoor decoration",model="p_barrel02x",grams=3000,slots=0,price=330,value=330,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_barrel_open"
F.property_barrel_stack={name="Barrel stack",category="Outdoor decoration",model="mp001_p_barreltriple01x",grams=7500,slots=0,price=860,value=860,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_barrel_stack"
F.property_crate_stack={name="Crate stack",category="Outdoor decoration",model="mp001_p_cratetriple01x",grams=7500,slots=0,price=750,value=750,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_crate_stack"
F.property_basket_wicker={name="Wicker basket",category="Outdoor decoration",model="p_basket02x",grams=700,slots=0,price=170,value=170,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_basket_wicker"
F.property_market_cart={name="Market pushcart",category="Commercial",model="p_marketcart01x",grams=8000,slots=0,price=1700,value=1700,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_market_cart"
F.property_bottle_wine_shelf={name="Display shelf",category="Hospitality",model="p_shelfset02x",grams=6000,slots=0,price=1200,value=1200,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_bottle_wine_shelf"
F.property_toolbox={name="Toolbox decoration",category="Workshop decor",model="p_toolbox01x",grams=2000,slots=0,price=400,value=400,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_toolbox"
F.property_toolrack={name="Tool rack",category="Workshop decor",model="p_toolrack01x",grams=5000,slots=0,price=950,value=950,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_toolrack"
F.property_sawhorse={name="Sawhorse",category="Workshop decor",model="p_sawhorse01x",grams=4500,slots=0,price=700,value=700,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_sawhorse"
F.property_winch={name="Workshop winch",category="Workshop decor",model="p_winch01x",grams=8500,slots=0,price=1400,value=1400,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_winch"
F.property_hideframe_decor={name="Hide frame decoration",category="Workshop decor",model="p_hideframe02x",grams=6000,slots=0,price=1000,value=1000,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_hideframe_decor"
F.property_medical_bed={name="Medical cot",category="Commercial",model="p_medbed01x",grams=10000,slots=0,price=2800,value=2800,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_medical_bed"
F.property_barber_chair={name="Barber chair",category="Commercial",model="p_barberchair01x",grams=14500,slots=0,price=3200,value=3200,modelAlternatives={}}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_barber_chair"
F.property_piano_nbx={name="Town piano",category="Hospitality",model="p_nbxpiano01x",grams=18000,slots=0,price=6500,value=6500,modelAlternatives={},role="piano"}
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_piano_nbx"
do local b=F.property_station_sawmill;local v={name="Timber cutting bench",category="Production stations",model="p_sawbucking01x",grams=12000,slots=0,price=4500,value=4500,modelAlternatives={}};v.station=b.station;v.skill=b.skill;v.dimensions={2.2,1.3,1.2};F.property_station_sawmill_sawhorse=v end
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_station_sawmill_sawhorse"
do local b=F.property_station_carpentry;local v={name="Carpentry workbench II",category="Production stations",model="p_workbench01x",grams=10000,slots=0,price=4000,value=4000,modelAlternatives={}};v.station=b.station;v.skill=b.skill;v.dimensions={2.1,1.4,1.3};F.property_station_carpentry_plain=v end
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_station_carpentry_plain"
do local b=F.property_station_smeltery;local v={name="Industrial smelting furnace",category="Production stations",model="p_furnace02x",grams=18000,slots=0,price=8500,value=8500,modelAlternatives={}};v.station=b.station;v.skill=b.skill;v.dimensions={2.0,2.0,2.4};F.property_station_smeltery_furnace=v end
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_station_smeltery_furnace"
do local b=F.property_station_tanning;local v={name="Hide tanning frame",category="Production stations",model="p_hideframe01x",grams=6000,slots=0,price=2500,value=2500,modelAlternatives={}};v.station=b.station;v.skill=b.skill;v.dimensions={2.4,1.2,2.1};F.property_station_tanning_hide=v end
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_station_tanning_hide"
do local b=F.property_station_tanning;local v={name="Large tanning frame",category="Production stations",model="mp005_p_mp_hideframe02x",grams=7000,slots=0,price=2800,value=2800,modelAlternatives={}};v.station=b.station;v.skill=b.skill;v.dimensions={2.8,1.6,2.3};F.property_station_tanning_posse=v end
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_station_tanning_posse"
do local b=F.property_station_leatherwork;local v={name="Leatherwork bench II",category="Production stations",model="mp005_s_posse_ammotable03x",grams=10000,slots=0,price=4000,value=4000,modelAlternatives={}};v.station=b.station;v.skill=b.skill;v.dimensions={3.2,3.0,1.5};F.property_station_leatherwork_alt=v end
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_station_leatherwork_alt"
do local b=F.property_station_stove;local v={name="Iron cooking range",category="Hospitality",model="p_stoveiron01x",grams=12000,slots=0,price=4500,value=4500,modelAlternatives={}};v.station=b.station;v.skill=b.skill;v.dimensions={1.6,1.4,1.7};F.property_station_stove_iron=v end
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_station_stove_iron"
do local b=F.property_station_stove;local v={name="Wood-burning cooking stove",category="Hospitality",model="p_woodburningstove01x",grams=12000,slots=0,price=4500,value=4500,modelAlternatives={}};v.station=b.station;v.skill=b.skill;v.dimensions={1.5,1.5,2.0};F.property_station_stove_wood=v end
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_station_stove_wood"
do local b=F.property_station_stove;local v={name="Cooking range II",category="Hospitality",model="p_stove06x",grams=13500,slots=0,price=4900,value=4900,modelAlternatives={}};v.station=b.station;v.skill=b.skill;v.dimensions={1.6,1.6,1.7};F.property_station_stove_large=v end
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_station_stove_large"
do local b=F.property_station_mill;local v={name="Grinding wheel mill",category="Production stations",model="p_grindingwheel01x",grams=10000,slots=0,price=4000,value=4000,modelAlternatives={}};v.station=b.station;v.skill=b.skill;v.dimensions={1.5,1.6,1.5};F.property_station_mill_wheel=v end
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_station_mill_wheel"
do local b=F.property_station_kiln;local v={name="Pottery furnace II",category="Production stations",model="mp006_p_mp_furnace01x",grams=16000,slots=0,price=6000,value=6000,modelAlternatives={}};v.station=b.station;v.skill=b.skill;v.dimensions={1.7,1.7,2.4};F.property_station_kiln_furnace=v end
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_station_kiln_furnace"
do local b=F.property_station_pottery;local v={name="Pottery worktable II",category="Production stations",model="p_tablework02x",grams=8000,slots=0,price=3000,value=3000,modelAlternatives={}};v.station=b.station;v.skill=b.skill;v.dimensions={1.7,1.2,1.2};F.property_station_pottery_table=v end
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_station_pottery_table"
do local b=F.property_station_glass;local v={name="Glass furnace II",category="Production stations",model="p_furnace01x",grams=18000,slots=0,price=8500,value=8500,modelAlternatives={}};v.station=b.station;v.skill=b.skill;v.dimensions={1.7,1.7,2.3};F.property_station_glass_alt=v end
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_station_glass_alt"
do local b=F.property_station_apothecary;local v={name="Apothecary laboratory table",category="Production stations",model="mp007_p_mp_naturalist_table01x",grams=10000,slots=0,price=4000,value=4000,modelAlternatives={}};v.station=b.station;v.skill=b.skill;v.dimensions={2.5,2.0,1.5};F.property_station_apothecary_nat=v end
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_station_apothecary_nat"
do local b=F.property_station_jewellery;local v={name="Jewellery work desk",category="Production stations",model="p_workbenchdesk01x",grams=10000,slots=0,price=5000,value=5000,modelAlternatives={}};v.station=b.station;v.skill=b.skill;v.dimensions={2.0,1.2,1.4};F.property_station_jewellery_desk=v end
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_station_jewellery_desk"
do local b=F.property_station_gunsmith;local v={name="Gunsmith bench II",category="Production stations",model="mp005_s_posse_ammotable04x",grams=10000,slots=0,price=8500,value=8500,modelAlternatives={}};v.station=b.station;v.skill=b.skill;v.dimensions={3.2,3.0,1.5};F.property_station_gunsmith_alt=v end
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_station_gunsmith_alt"
do local b=F.property_station_prep;local v={name="Kitchen prep table II",category="Hospitality",model="p_tablechop02x",grams=10000,slots=0,price=2700,value=2700,modelAlternatives={}};v.station=b.station;v.skill=b.skill;v.dimensions={1.8,1.2,1.2};F.property_station_prep_chop=v end
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_station_prep_chop"
do local b=F.property_station_grill;local v={name="Iron grill range",category="Hospitality",model="p_stoveiron02x",grams=12000,slots=0,price=3900,value=3900,modelAlternatives={}};v.station=b.station;v.skill=b.skill;v.dimensions={1.6,1.4,1.5};F.property_station_grill_iron=v end
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_station_grill_iron"
do local b=F.property_station_coffee;local v={name="Coffee counter II",category="Hospitality",model="p_tablecoffee07x",grams=8000,slots=0,price=2600,value=2600,modelAlternatives={}};v.station=b.station;v.skill=b.skill;v.dimensions={1.5,1.3,1.3};F.property_station_coffee_alt=v end
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_station_coffee_alt"
do local b=F.property_station_bar;local v={name="Drink mixing buffet",category="Hospitality",model="p_buffet03x",grams=12000,slots=0,price=3600,value=3600,modelAlternatives={}};v.station=b.station;v.skill=b.skill;v.dimensions={2.2,1.4,1.4};F.property_station_bar_buffet=v end
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_station_bar_buffet"
do local b=F.property_station_brewery;local v={name="Copper distillery",category="Hospitality",model="p_still02x",grams=12000,slots=0,price=4800,value=4800,modelAlternatives={}};v.station=b.station;v.skill=b.skill;v.dimensions={2.1,2.1,2.3};F.property_station_brewery_alt=v end
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_station_brewery_alt"
do local b=F.property_station_brewery;local v={name="Large distillery",category="Hospitality",model="p_still03x",grams=14500,slots=0,price=5300,value=5300,modelAlternatives={}};v.station=b.station;v.skill=b.skill;v.dimensions={2.7,2.7,2.6};F.property_station_brewery_large=v end
PropertyConfig.ExpansionFurniture[#PropertyConfig.ExpansionFurniture+1]="property_station_brewery_large"
PropertyConfig.Exteriors.camp_canvas={label="Canvas field camp",category="Residential",model="p_tentplain01x",radius=7,slots=8,materials={wood=10,wooden_planks=8,iron_ingot=2},seconds=120,value=10500,interior=false,description="Covered camp shelter, not a closed house."}
PropertyConfig.ExpansionBuildings[#PropertyConfig.ExpansionBuildings+1]="camp_canvas"
PropertyConfig.Exteriors.camp_military={label="Military-style field tent",category="Residential",model="p_tentarmypup02x_open",radius=6,slots=6,materials={wood=8,wooden_planks=6,iron_ingot=2},seconds=100,value=8000,interior=false,description="Open entrance canvas tent."}
PropertyConfig.ExpansionBuildings[#PropertyConfig.ExpansionBuildings+1]="camp_military"
PropertyConfig.Exteriors.camp_mountain={label="Mountain expedition tent",category="Residential",model="p_tentmountainmen01x",radius=7,slots=8,materials={wood=12,wooden_planks=8,iron_ingot=2},seconds=130,value=11000,interior=false,description="Freestanding expedition shelter."}
PropertyConfig.ExpansionBuildings[#PropertyConfig.ExpansionBuildings+1]="camp_mountain"
PropertyConfig.Exteriors.camp_north={label="Northern canvas shelter",category="Residential",model="p_tentnorth01x",radius=7,slots=8,materials={wood=12,wooden_planks=10,iron_ingot=2},seconds=140,value=12000,interior=false,description="Freestanding canvas shelter."}
PropertyConfig.ExpansionBuildings[#PropertyConfig.ExpansionBuildings+1]="camp_north"
PropertyConfig.Exteriors.field_clinic={label="Field clinic tent",category="Commercial",model="mp005_s_tentdoctor01x",radius=8,slots=12,materials={wood=15,wooden_planks=12,iron_ingot=4},seconds=180,value=18500,interior=false,description="Open field venue; furnish with clinic fixtures.",hospitality=true,venueBounds={x=4.8,y=4.8,z=4}}
PropertyConfig.ExpansionBuildings[#PropertyConfig.ExpansionBuildings+1]="field_clinic"
PropertyConfig.Exteriors.trader_shelter={label="Trader pavilion",category="Commercial",model="mp005_s_posse_tent_trader04x",radius=8,slots=12,materials={wood=14,wooden_planks=12,iron_ingot=4},seconds=180,value=18500,interior=false,description="Covered market and workshop venue.",hospitality=true,venueBounds={x=4.8,y=4.8,z=4}}
PropertyConfig.ExpansionBuildings[#PropertyConfig.ExpansionBuildings+1]="trader_shelter"
PropertyConfig.Exteriors.large_trader_shelter={label="Large trader camp",category="Commercial",model="mp005_s_posse_tent_trader07x",radius=10,slots=16,materials={wood=20,wooden_planks=16,iron_ingot=5},seconds=240,value=24000,interior=false,description="Large covered camp venue.",hospitality=true,venueBounds={x=6.0,y=6.0,z=4}}
PropertyConfig.ExpansionBuildings[#PropertyConfig.ExpansionBuildings+1]="large_trader_shelter"
PropertyConfig.Exteriors.tannery_shelter={label="Tannery shelter",category="Industrial",model="mp004_p_mptenttanner01x",radius=8,slots=10,materials={wood=16,wooden_planks=10,iron_ingot=4},seconds=180,value=18000,interior=false,description="Native tannery canopy; place a tanning station separately."}
PropertyConfig.ExpansionBuildings[#PropertyConfig.ExpansionBuildings+1]="tannery_shelter"
PropertyConfig.Exteriors.tool_shed={label="Small tool shed",category="Storage",model="p_toolshed01x",radius=4,slots=4,materials={wood=8,wooden_planks=8,iron_ingot=2},seconds=100,value=9500,interior=false,description="Small storage shed prop; no automatic storage inventory."}
PropertyConfig.ExpansionBuildings[#PropertyConfig.ExpansionBuildings+1]="tool_shed"
PropertyConfig.Exteriors.tool_shed2={label="Tool shed II",category="Storage",model="p_toolshed02x",radius=4,slots=4,materials={wood=10,wooden_planks=8,iron_ingot=2},seconds=100,value=10000,interior=false,description="Different tool shed model; furnish separately."}
PropertyConfig.ExpansionBuildings[#PropertyConfig.ExpansionBuildings+1]="tool_shed2"
PropertyConfig.Exteriors.outhouse={label="Wooden privy",category="Decoration",model="p_outhouse01x",radius=4,slots=0,materials={wood=6,wooden_planks=8,iron_ingot=2},seconds=100,value=6500,interior=false,description="Standalone outdoor utility structure."}
PropertyConfig.ExpansionBuildings[#PropertyConfig.ExpansionBuildings+1]="outhouse"
PropertyConfig.Exteriors.windmill={label="Ranch windmill",category="Agriculture",model="p_windmill01x",radius=9,slots=0,materials={wood=18,wooden_planks=20,iron_ingot=7},seconds=240,value=26000,interior=false,description="Decorative windmill; not a production machine."}
PropertyConfig.ExpansionBuildings[#PropertyConfig.ExpansionBuildings+1]="windmill"
PropertyConfig.Exteriors.native_lodge={label="Native lodge",category="Residential",model="p_tentmexican01x",radius=7,slots=8,materials={wood=12,wooden_planks=8,iron_ingot=2},seconds=120,value=11000,interior=false,description="Freestanding canvas structure."}
PropertyConfig.ExpansionBuildings[#PropertyConfig.ExpansionBuildings+1]="native_lodge"
PropertyConfig.Exteriors.optional_tipi={label="Tipi shelter (Spooni)",category="Residential",model="tippi3",radius=8,slots=10,materials={wood=12,wooden_planks=8,iron_ingot=2},seconds=140,value=12500,interior=false,description="Optional free Spooni Tipi resource.",requiresResource="spooni_tippi"}
PropertyConfig.ExpansionBuildings[#PropertyConfig.ExpansionBuildings+1]="optional_tipi"
PropertyConfig.Assemblies.cabin_courtyard={parts={{groundGroup=1,model="free_house01",x=-7,y=0,z=0,heading=0},{groundGroup=2,model="bee_gazebo",x=9,y=0,z=0,heading=0}}}
PropertyConfig.Exteriors.cabin_courtyard={label="Cabin and covered courtyard",category="Commercial",model="free_house01",assembly="cabin_courtyard",indoorParts={1},radius=22,slots=45,materials={wood=48,wooden_planks=58,iron_ingot=12},seconds=540,value=66000,interior=true,description="A cabin and separate open-sided dining pavilion.",hospitality=true}
PropertyConfig.ExpansionBuildings[#PropertyConfig.ExpansionBuildings+1]="cabin_courtyard"
PropertyConfig.Assemblies.workers_pair={parts={{groundGroup=1,model="bee_workerexterior",x=-8,y=0,z=0,heading=0},{groundGroup=1,model="bee_workerinterior",x=-8.9,y=0.425,z=0.05,heading=0},{groundGroup=2,model="bee_workerexterior",x=8,y=0,z=0,heading=0},{groundGroup=2,model="bee_workerinterior",x=7.1,y=0.425,z=0.05,heading=0}}}
PropertyConfig.Exteriors.workers_pair={label="Workers cottage pair",category="Residential",model="bee_workerexterior",assembly="workers_pair",indoorParts={2,4},radius=24,slots=50,materials={wood=43,wooden_planks=54,iron_ingot=10},seconds=480,value=59000,interior=true,description="Two complete calibrated workers houses, side by side."}
PropertyConfig.ExpansionBuildings[#PropertyConfig.ExpansionBuildings+1]="workers_pair"
PropertyConfig.Assemblies.annex_workyard={parts={{groundGroup=1,model="free_house02",x=-6,y=0,z=0,heading=0},{groundGroup=2,model="bee_addhouse",x=7,y=0,z=0,heading=180},{groundGroup=3,model="mp001_p_mp_tent_leento03x",x=0,y=8,z=0,heading=0}}}
PropertyConfig.Exteriors.annex_workyard={label="Workshop with annex and yard",category="Industrial",model="free_house02",assembly="annex_workyard",indoorParts={1,2},radius=22,slots=36,materials={wood=40,wooden_planks=42,iron_ingot=10},seconds=420,value=46000,interior=true,description="Separate workshop cabin, ranch annex and covered work area."}
PropertyConfig.ExpansionBuildings[#PropertyConfig.ExpansionBuildings+1]="annex_workyard"
PropertyConfig.Assemblies.town_market={parts={{groundGroup=1,model="bla_house2",x=-8,y=0,z=0,heading=0},{groundGroup=2,model="bee_gazebo",x=9,y=0,z=0,heading=0},{groundGroup=3,model="p_tentplain01x",x=9,y=10,z=0,heading=0}}}
PropertyConfig.Exteriors.town_market={label="Town house and market court",category="Commercial",model="bla_house2",assembly="town_market",indoorParts={1},radius=26,slots=55,materials={wood=55,wooden_planks=67,iron_ingot=13},seconds=600,value=76000,interior=true,description="Town house plus a covered market court with room for furnishings.",hospitality=true}
PropertyConfig.ExpansionBuildings[#PropertyConfig.ExpansionBuildings+1]="town_market"

-- Preserve established IDs and behaviours while exposing common roles to menus.
for id,role in pairs({property_storage='storage',property_counter='counter',property_card_table='card',property_wagon_bench='wagon',property_chair='seat',property_saloon_chair='seat',property_bench='seat',property_saloon_bench='seat',property_dining_table='dining',property_round_table='dining',property_picnic_table='dining',property_piano='piano'}) do
 PropertyConfig.Furniture[id].role=role
end
for _,d in pairs(PropertyConfig.Furniture) do d.role=d.role or (d.door and 'door') or (d.station and 'station') or 'decor' end

-- Local patrons remain cosmetic. At most eight gamblers plus four diners
-- per venue, sixteen patrons per observer, and three group starts per scan.
PropertyConfig.HospitalityGaming={scanMs=15000,visitSeconds=145,seatMs=105000,patronsPerVenue=8,tablesPerVenue=4,dinersPerVenue=4,clientTotal=16,streamMax=24,startBudget=3}
