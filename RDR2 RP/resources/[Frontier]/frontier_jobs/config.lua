-- Coordinates are provisional: check each prompt and NPC on the test server.
JobsConfig={
 boardSprite='blip_ambient_newspaper',employerSprite='blip_ambient_chore',productionSprite='blip_ambient_quartermaster',
 productionSprites={carpentry='blip_ambient_chore',metallurgy='blip_shop_blacksmith',blacksmithing='blip_shop_blacksmith',cooking='blip_supplies_food',milling='blip_supplies_food',leatherworking='blip_shop_tailor',medicine='blip_shop_doctor',glassmaking='blip_ambient_quartermaster',ceramics='blip_ambient_quartermaster'},
 employerSprites={timber='blip_ambient_chore',mine='blip_shop_blacksmith',quarry='blip_shop_blacksmith',prospect='blip_shop_blacksmith',butcher='blip_shop_butcher',fish='blip_shop_tackle',herbs='blip_shop_doctor'},
 boardReach=1.5,boardStream=35.0,
 boardProp='p_noticeboard01x', -- provisional asset, prompt still works if unavailable
 reach=2.0,employerReach=2.5,stream=85.0,spawnRetryMs=12000,fallbackPed='S_M_M_UNIBUTCHERS_01',duration=86400,postingDuration=604800,demandWindow=3600,defaultDemand=60,maxCompanyOpen=20,maxReward=100000,
 boards={
  valentine={name='Valentine saloon employment board',x=-311.3,y=805.4,z=118.98},
  strawberry={name='Strawberry employment board',x=-1789.66,y=-387.918,z=159.32},
  blackwater={name='Blackwater saloon employment board',x=-816.4,y=-1317.9,z=43.7},
  rhodes={name='Rhodes saloon employment board',x=1340.3,y=-1375.1,z=80.5},
  saint_denis={name='Saint Denis saloon employment board',x=2635.7,y=-1228.3,z=53.4},
  annesburg={name='Annesburg employment board',x=2935.0,y=1284.8,z=44.7}
 },
 employers={
  timber={name='Timber yard foreman',x=-552.5,y=527.0,z=97.7,heading=90,model='A_M_M_VALTOWNFOLK_01'},
  mine={name='Annesburg mining foreman',x=2789.5,y=1342.6,z=71.3,heading=90,model='A_M_M_ASBMINER_01'},
  butcher={name='Valentine butcher',x=-339.0,y=767.3,z=116.6,heading=90,model='S_M_M_UNIBUTCHERS_01'},
  fish={name='Blackwater fish buyer',x=-733.6,y=-1232.0,z=43.0,heading=90,model='A_M_M_BLWTOWNFOLK_01'},
  quarry={name='Rhodes quarry foreman',x=1352.3,y=-1375.1,z=80.5,heading=90,model='A_M_M_VALTOWNFOLK_01'},
  prospect={name='Annesburg prospecting foreman',x=2801.5,y=1342.6,z=71.3,heading=90,model='A_M_M_ASBMINER_01'},
  herbs={name='Valentine herbal workshop foreman',x=-299.3,y=805.4,z=118.98,heading=90,model='A_M_M_VALTOWNFOLK_01'}
 },
 -- Shared demand in contracts per rolling real-time hour. No daily player cap.
 -- Active contracts reserve a slot; completed work releases it after demandWindow.
 jobs={
  logging={demand=60,title='Lumberjack',employer='timber',description='Cut trees using the existing gathering system and bring timber to the yard.',item='wood',quantity=8,reward=160,onsite=true,loan='gather_axe_job'},
  mining={demand=60,title='Mine worker',employer='mine',description='Gather stone from suitable rocks and deliver it to the foreman.',item='gather_stone',quantity=10,reward=180,onsite=true,loan='gather_pickaxe_job'},
  hunting={demand=60,title='Hunting delivery',employer='butcher',description='Bring animal pelts from hunting to the butcher. Bring your own hunting equipment.',item='gather_pelt',quantity=5,reward=200,onsite=false},
  fishing={demand=60,title='Fishing delivery',employer='fish',description='Catch fresh fish and deliver them to the buyer. Bring your own rod and bait.',item='gather_fish',quantity=8,reward=200,onsite=false}
 },
 loans={
  gather_axe_job={name='Loaned lumber axe',grams=1800},
  gather_pickaxe_job={name='Loaned mining pickaxe',grams=2500}
 }
}

-- Delivery depots reuse existing town notice boards and the butcher employer.
-- No new physical NPCs; routes and arrival checks use the existing locations.
JobsConfig.marketDepots={
 valentine_store='valentine',valentine_butcher='butcher',blackwater_store='blackwater',
 valentine_baker='valentine',rhodes_mill='rhodes'
}
JobsConfig.marketBatch=10

-- Geographic filters are separate from the actual delivery depot.
JobsConfig.marketRegions={
 valentine={name='Valentine',state='New Hanover'},annesburg={name='Annesburg',state='New Hanover'},
 rhodes={name='Rhodes',state='Lemoyne'},saint_denis={name='Saint Denis',state='Lemoyne'},
 blackwater={name='Blackwater',state='West Elizabeth'},strawberry={name='Strawberry',state='West Elizabeth'},
 tumbleweed={name='Tumbleweed',state='New Austin'}
}

-- Industrial workplaces: provisional foreman positions.
JobsConfig.industry={
 ind_strawberry_sawmill={merchant='strawberry_sawmill',name='Strawberry Sawmill',profession='carpentry',recipe='saw',output='wooden_planks',quantity=3,quota=30,reward=160,point={x=-1777.66,y=-387.918,z=159.32}},
 ind_strawberry_carpenter={merchant='strawberry_carpenter',name='Strawberry Carpenter',profession='carpentry',recipe='handle',output='prod_handle',quantity=2,quota=20,reward=160,point={x=-1765.66,y=-387.918,z=159.32}},
 ind_saint_denis_foundry={merchant='saint_denis_foundry',name='Saint Denis Foundry',profession='metallurgy',recipe='smelt',output='iron_ingot',quantity=1,quota=10,reward=160,point={x=2706,y=-1440,z=45}},
 ind_saint_denis_nailworks={merchant='saint_denis_nailworks',name='Saint Denis Nail Works',profession='blacksmithing',recipe='nails',output='prod_nails',quantity=8,quota=80,reward=160,point={x=2718,y=-1440,z=45}},
 ind_valentine_baker={merchant='valentine_baker',name='Valentine Bakery',profession='cooking',recipe='bake',output='bread',quantity=3,quota=30,reward=160,point={x=-311.3,y=817.4,z=118.98}},
 ind_rhodes_mill={merchant='rhodes_mill',name='Rhodes Grain Mill',profession='milling',recipe='mill',output='flour',quantity=2,quota=20,reward=160,point={x=1340.3,y=-1387.1,z=80.5}},
 ind_valentine_tannery={merchant='valentine_tannery',name='Valentine Tannery',profession='leatherworking',recipe='tan_farm_hide',output='prod_leather',quantity=1,quota=10,reward=160,point={x=-323.3,y=817.4,z=118.98}},
 ind_rhodes_leatherworks={merchant='rhodes_leatherworks',name='Rhodes Leather Works',profession='leatherworking',recipe='leather_strap',output='prod_leather_strap',quantity=3,quota=30,reward=160,point={x=1328.3,y=-1387.1,z=80.5}},
 ind_saint_denis_glassworks={merchant='saint_denis_glassworks',name='Saint Denis Glass Works',profession='glassmaking',recipe='glass',output='prod_glass',quantity=2,quota=20,reward=160,point={x=2730,y=-1440,z=45}},
 ind_rhodes_brickworks={merchant='rhodes_brickworks',name='Rhodes Brick Works',profession='ceramics',recipe='brick',output='prod_brick',quantity=2,quota=20,reward=160,point={x=1316.3,y=-1387.1,z=80.5}},
 ind_rhodes_potteryworks={merchant='rhodes_potteryworks',name='Rhodes Pottery Works',profession='ceramics',recipe='shape',output='prod_raw_pottery',quantity=1,quota=10,reward=160,point={x=1352.3,y=-1387.1,z=80.5}},
 ind_valentine_herbalworks={merchant='valentine_herbalworks',name='Valentine Herbal Workshop (production)',profession='medicine',recipe='extract',output='prod_herbal_extract',quantity=1,quota=10,reward=160,point={x=-299.3,y=817.4,z=118.98}},
 ind_saint_denis_apothecary={merchant='saint_denis_apothecary',name='Saint Denis Apothecary',profession='medicine',recipe='tonic',output='tonic',quantity=1,quota=10,reward=160,point={x=2742,y=-1440,z=45}}
}
for site,p in pairs(JobsConfig.industry)do
 JobsConfig.employers[site]={name=p.name,x=p.point.x,y=p.point.y,z=p.point.z,heading=90,model='A_M_M_VALTOWNFOLK_01'}
end

-- Ranch/estate reference points. Foreman terrain height is resolved by existing NPC spawner.
JobsConfig.farms={
 farm_emerald={merchant='emerald_ranch_farm',name='Emerald Ranch',point={x=1417.818,y=268.0298,z=89.61942},heading=90,crops={'wheat','corn','potato'}},
 farm_braithwaite={merchant='rhodes_fields',name='Braithwaite Farm',point={x=1010.883,y=-1741.42,z=46.57271},heading=180,crops={'cotton','tobacco','broccoli'}}
}
for site,p in pairs(JobsConfig.farms)do
 JobsConfig.employers[site]={name=p.name..' foreman',x=p.point.x,y=p.point.y,z=p.point.z,heading=p.heading,model='A_M_M_VALFARMER_01'}
end

-- Hiring foremen use the existing logistics yards, not arbitrary town offsets.
JobsConfig.freight={
 freight_valentine={name='Valentine Freight Company',x=-366.0,y=789.0,z=116.2,heading=90},
 freight_blackwater={name='Blackwater Freight Company',x=-864.5,y=-1367.0,z=43.3,heading=0}
}
for id,p in pairs(JobsConfig.freight)do JobsConfig.employers[id]={name=p.name..' foreman',x=p.x,y=p.y,z=p.z,heading=p.heading,model='A_M_M_VALTOWNFOLK_01'} end
