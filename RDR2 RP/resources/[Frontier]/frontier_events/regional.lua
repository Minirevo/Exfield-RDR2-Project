-- Regional Gazette V4. Economic phases are derived from durable ID and expiry.
FrontierRegionalEvents={}
local R=FrontierRegionalEvents
local function hash(id,salt)
 local n=salt or 0
 for i=1,#id do n=(n*31+id:byte(i))%2147483647 end
 return n
end
function R.duration(e,t)
 return math.floor((t.duration or 86400)*(80+hash(e.id,13)%41)/100)
end
function R.phase(e,t,now)
 if now>=e.expires then return 5,0 end
 if tonumber(e.format_version or 1)<4 then return 3,1 end
 local elapsed=1-(e.expires-now)/R.duration(e,t)
 if elapsed<.20 then return 1,0 elseif elapsed<.45 then return 2,.65 elseif elapsed<.75 then return 3,1 else return 4,.35 end
end
function R.scale(e,value,strength)
 local severity=(80+hash(e.id,29)%41)/100
 return math.max(.4,math.min(2,1+((value or 1)-1)*strength*severity))
end
local function label(i)
 return (i:gsub('^farm_',''):gsub('^prod_',''):gsub('^gather_',''):gsub('_',' '))
end
function R.article(e,t,phase,items,town)
 local names={}
 for _,i in ipairs(items) do names[#names+1]=label(i) end
 local place=t.kind=='market' and 'Territorial trade dispatch' or town
 local headlines={t.title,t.title..' — trade begins to shift',t.title..' — conditions intensify',t.title..' — conditions easing',t.title..' — final report'}
 local endings={
  'Merchants are advised to prepare ahead of the expected change in trade.',
  'The anticipated changes are now being felt at local counters and depots.',
  'Trading conditions have reached their most pronounced stage. Dealers are watching supplies closely.',
  'Reports suggest that trading conditions are beginning to return to their ordinary course.',
  'The exceptional trading conditions have ended. Merchants expect the ordinary course of trade to resume.'
 }
 return {key='world:'..e.id..':phase:'..phase,region=t.kind=='market' and 'global' or e.town,category=t.kind=='market' and 'trade' or (t.category or 'town'),headline=headlines[phase],body=place..' — '..t.body..' Goods of particular interest: '..table.concat(names,', ')..'. '..endings[phase],expires=phase==5 and 0 or e.expires}
end
-- Extend the six existing events, retaining their IDs for admin commands.
for _,t in ipairs(FrontierEvents.templates)do
 if t.item then t.duration=t.kind=='market' and 64800 or 86400 end
end
local rows={
{"cattle_fair","valentine","Cattle fair draws buyers","Ranchers expect a busy livestock fair; feed merchants and butchers are preparing for the crowds.","farm_hay,meat,farm_milk,farm_hide",1.2,1.3,1,1.6,1},
{"ranch_losses","valentine","Ranchers report livestock losses","Several herds have suffered illness. Local butchers anticipate fewer deliveries.","meat,farm_milk,farm_hide,farm_meat",1.3,1.25,1,1.25,0.55},
{"heartlands_bumper","valentine","Heartlands harvest exceeds expectations","Farmers expect plentiful grain and dairy supplies; dealers anticipate softer prices.","farm_wheat,farm_milk,flour,bread",0.85,0.85,1,0.85,1.6},
{"railway_works","valentine","Railway works approved","Railway representatives are seeking lumber, iron and provisions ahead of expansion.","wooden_planks,iron_ingot,prod_nails,coal,bread",1.3,1.3,1,1.7,1},
{"waterworks_repair","valentine","Waterworks repairs planned","Maintenance of the local waterworks will interrupt the usual supply of water.","water,farm_water",1.3,1.2,1,1.25,0.5},
{"cotton_contracts","rhodes","Textile orders reach the plantations","Textile merchants have placed substantial orders with local cotton growers.","farm_cotton,farm_wool,prod_leather",1.25,1.3,1,1.65,1},
{"tobacco_glut","rhodes","Tobacco warehouses fill","Growers anticipate a surplus after favourable growing conditions.","farm_tobacco,farm_cotton",0.8,0.85,1,0.8,1.7},
{"plantation_drought","rhodes","Dry weather threatens crops","Planters warn of reduced harvests and rising demand for water and provisions.","farm_corn,farm_wheat,farm_water,water,farm_fertilizer",1.3,1.2,1,1.4,0.55},
{"brickworks","rhodes","Brickmakers prepare for new orders","Building contractors are seeking clay, bricks and timber for new works.","gather_clay,gather_sand,prod_brick,wooden_planks",1.25,1.25,1,1.7,1.1},
{"dock_strike","saintdenis","Dock labour dispute threatens cargo","Shipping agents warn of slower unloading and scarce imported merchandise.","coal,iron_ingot,wooden_planks,flour,prod_leather",1.35,1.2,0.55,1.25,0.65},
{"foundry_orders","saintdenis","Foundry receives major orders","Foundry managers are seeking coal, iron and metalwork supplies.","coal,iron_ore,iron_ingot,gather_steel,prod_nails",1.25,1.35,1,1.75,1.1},
{"city_exhibition","saintdenis","City exhibition announced","Shopkeepers expect visitors to fill the city and buy food and refreshments.","bread,water,apple,cooked_meat,farm_tobacco",1.2,1.15,1,1.65,1},
{"glassworks","saintdenis","Glassworks seeks new materials","Bottlemakers are preparing extra production for commercial customers.","gather_sand,coal,prod_glass,prod_bottle",1.2,1.25,1,1.5,1.2},
{"mine_closure","annesburg","Mine maintenance interrupts output","A section of the mine will be closed for repairs, reducing available coal and ore.","coal,iron_ore,gather_stone",1.35,1.25,1,1.2,0.5},
{"gold_prospectors","annesburg","Prospectors arrive in mining country","New arrivals are seeking supplies, equipment and food near the workings.","bread,water,maintenance_parts,prod_handle",1.25,1.2,1,1.65,1},
{"copper_orders","annesburg","Copper merchants seek ore","Metal dealers report a rise in orders for copper and refined metal.","gather_copper_ore,prod_copper,coal",1.25,1.3,1,1.65,1.1},
{"miners_payday","annesburg","Mining wages bring trade","Local stores expect a busy period as mine workers receive their wages.","bread,water,meat,farm_tobacco,apple",1.15,1.2,1,1.55,1},
{"river_catch","blackwater","Fishermen report abundant catches","Fishing boats expect an unusually productive season; fish merchants anticipate plentiful stock.","gather_fish,prod_preserved_fish",0.8,0.85,1,0.9,1.75},
{"river_storm","blackwater","River storms delay fishing boats","Boatmen are keeping to shore as rough weather disrupts local catches.","gather_fish,prod_preserved_fish,meat",1.3,1.2,1,1.25,0.5},
{"town_growth","blackwater","New buildings planned in Blackwater","Contractors expect sustained demand for construction materials and provisions.","wooden_planks,prod_nails,prod_brick,iron_ingot,bread",1.25,1.25,1,1.65,1},
{"timber_shortage","strawberry","Timber crews face disruption","Reports from the hills suggest fewer logs will reach local mills.","wood,wooden_planks,prod_handle",1.35,1.25,1,1.2,0.55},
{"hunting_season","strawberry","Hunters anticipate a productive season","Traders expect plentiful hides, pelts and meat as hunting parties return.","gather_hide,gather_pelt,meat,prod_leather",0.85,0.85,1,0.9,1.7},
{"mountain_visitors","strawberry","Mountain visitors expected","Inns and shops anticipate increased demand for provisions and practical supplies.","bread,water,apple,bandage,farm_hay",1.2,1.15,1,1.55,1},
{"medical_supplies","strawberry","Physicians request additional supplies","Doctors are seeking herbs, bandages and restorative medicines to build their reserves.","gather_herbs,bandage,tonic,splint,prod_herbal_extract",1.25,1.2,1,1.65,1.1}
}
for _,r in ipairs(rows)do
 local goods={}
 for id in r[5]:gmatch('[^,]+')do goods[#goods+1]=id end
 FrontierEvents.templates[#FrontierEvents.templates+1]={id=r[1],kind='town',town=r[2],title=r[3],body=r[4],item=goods[1],bundle=goods,ask=r[6],bid=r[7],rate=r[8],demand=r[9],localRate=r[10],duration=86400}
end
