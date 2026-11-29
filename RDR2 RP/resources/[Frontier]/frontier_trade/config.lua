TradeConfig = {
    Markets = { valentine = 'Valentine', saint_denis = 'Saint Denis', rhodes = 'Rhodes',
        strawberry = 'Strawberry', blackwater = 'Blackwater', tumbleweed = 'Tumbleweed', annesburg = 'Annesburg' },
    Products = { flour='Mehl', meat='Fleisch', wood='Holz', iron_ore='Eisenerz', coal='Kohle', cooked_meat='Gebratenes Fleisch', wooden_planks='Holzbretter', iron_ingot='Eisenbarren',  bread = 'Brot', apple = 'Apfel', water = 'Wasserflasche' },
    MaxQuantity = 1000,
    MaxUnitMinor = 10000,
    LifetimeHours = 24,
    WorkerIntervalMs = 5000,
    Batch = 20,
    EscalationHours = 6,
    EscalationPercent = 20,
    RegionalPricePercent = { valentine=100, saint_denis=110 },
    PropertyProvider = nil, -- Future resource exporting GetTradePropertyAccess(character,site,action).
    NpcTickMinutes = 15,
    NpcEnabled = false, -- Enable after testing supply and simulated treasury issuance.
    NpcMerchants = {
        npc_valentine_baker = { market='valentine',item='bread',target=12,minimum=6,maximum=24,produce=2,consume=1,price=25,chance=30 },
        npc_valentine_store = { market='valentine',item='bread',target=18,minimum=10,maximum=28,produce=0,consume=2,price=30,chance=40 },
    },
}

TradeConfig.Agricultural={}
TradeConfig.Products.farm_carrot='Carrots';TradeConfig.Agricultural.farm_carrot=true
TradeConfig.Products.farm_potato='Potatoes';TradeConfig.Agricultural.farm_potato=true
TradeConfig.Products.farm_corn='Corn';TradeConfig.Agricultural.farm_corn=true
TradeConfig.Products.farm_wheat='Wheat';TradeConfig.Agricultural.farm_wheat=true
TradeConfig.Products.farm_tobacco='Tobacco';TradeConfig.Agricultural.farm_tobacco=true
TradeConfig.Products.farm_cotton='Cotton';TradeConfig.Agricultural.farm_cotton=true
TradeConfig.Products.farm_broccoli='Broccoli';TradeConfig.Agricultural.farm_broccoli=true
TradeConfig.Products.farm_artichoke='Artichokes';TradeConfig.Agricultural.farm_artichoke=true
TradeConfig.Products.farm_hay='Hay';TradeConfig.Agricultural.farm_hay=true
TradeConfig.Products.farm_egg='Eggs';TradeConfig.Agricultural.farm_egg=true
TradeConfig.Products.farm_milk='Milk';TradeConfig.Agricultural.farm_milk=true
TradeConfig.Products.farm_wool='Wool';TradeConfig.Agricultural.farm_wool=true
TradeConfig.Products.farm_manure='Manure';TradeConfig.Agricultural.farm_manure=true
TradeConfig.Products.farm_fertilizer='Fertilizer';TradeConfig.Agricultural.farm_fertilizer=true
TradeConfig.Products.farm_hide='Hide';TradeConfig.Agricultural.farm_hide=true
TradeConfig.Products.farm_meat='Farm meat';TradeConfig.Agricultural.farm_meat=true
TradeConfig.Products.farm_seed_carrot='carrot seeds';TradeConfig.Agricultural.farm_seed_carrot=true
TradeConfig.Products.farm_seed_potato='potato seeds';TradeConfig.Agricultural.farm_seed_potato=true
TradeConfig.Products.farm_seed_corn='corn seeds';TradeConfig.Agricultural.farm_seed_corn=true
TradeConfig.Products.farm_seed_wheat='wheat seeds';TradeConfig.Agricultural.farm_seed_wheat=true
TradeConfig.Products.farm_seed_tobacco='tobacco seeds';TradeConfig.Agricultural.farm_seed_tobacco=true
TradeConfig.Products.farm_seed_cotton='cotton seeds';TradeConfig.Agricultural.farm_seed_cotton=true
TradeConfig.Products.farm_seed_broccoli='broccoli seeds';TradeConfig.Agricultural.farm_seed_broccoli=true
TradeConfig.Products.farm_seed_artichoke='artichoke seeds';TradeConfig.Agricultural.farm_seed_artichoke=true

-- Raw materials registered by frontier_gathering. Existing production materials retain their IDs.
for id,label in pairs({gather_stone='Stone',gather_copper_ore='Copper ore',gather_gold_ore='Gold ore',gather_clay='Clay',gather_sand='Sand',gather_gold_dust='Gold dust',gather_gold_flakes='Gold flakes',gather_gold_nugget='Gold nugget',gather_herbs='Wild herbs',gather_berries='Wild berries',gather_hide='Wild animal hide',gather_pelt='Animal pelt',gather_fish='Fresh fish',gather_steel='Steel ingot'}) do TradeConfig.Products[id]=label end

-- Standard manufactured commodities; quality-specific goods retain metadata in physical transfers/retail.
for id,label in pairs({prod_copper="Copper ingot",prod_gold="Refined gold",prod_leather="Tanned leather",prod_handle="Wooden tool handle",prod_leather_strap="Leather strap",prod_nails="Iron nails",prod_brick="Fired brick",prod_raw_pottery="Unfired pottery",prod_glass="Glass",prod_bottle="Glass bottle",prod_preserved_fish="Preserved fish",prod_meal="Prepared meal",prod_herbal_extract="Herbal extract"}) do TradeConfig.Products[id]=label end

TradeConfig.Markets.armadillo='Armadillo'
TradeConfig.Markets.vanhorn='Van Horn'
TradeConfig.Markets.emerald_ranch='Emerald Ranch'
TradeConfig.Products.farm_water='Farm water'
for _,id in ipairs({'bandage','splint','tonic','weapon_oil','maintenance_parts','gather_bait'}) do TradeConfig.Products[id]=id:gsub('_',' ') end

-- Finite-stock gunsmith commodities are also valid procurement products.
TradeConfig.Products.ammo_revolver='Revolver cartridges'
TradeConfig.Products.ammo_repeater='Repeater cartridges'
TradeConfig.Products.ammo_pistol='Pistol cartridges'
TradeConfig.Products.ammo_rifle='Rifle cartridges'
TradeConfig.Products.ammo_22='.22 cartridges'
TradeConfig.Products.ammo_rifle_elephant='Elephant rifle cartridges'
TradeConfig.Products.ammo_shotgun='Shotgun shells'
