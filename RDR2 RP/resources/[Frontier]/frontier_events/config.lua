FrontierEvents={
 checkSeconds=60, serviceTownRadius=1200, maxPhysical=6,maxEconomic=3, reach=5,stream=45,
 intervals={medical={600,1500},law={600,1500},criminal={900,2400},market={21600,43200},town={10800,28800}},
 towns={
 valentine={name='Valentine',x=-335.77,y=762.88,z=116.54},
 rhodes={name='Rhodes',x=1340.3,y=-1375.1,z=80.5},
 blackwater={name='Blackwater',x=-733.6,y=-1232,z=43},
 strawberry={name='Strawberry',x=-1789.66,y=-387.918,z=159.32},
 annesburg={name='Annesburg',x=2789.5,y=1342.6,z=71.3},
 saintdenis={name='Saint Denis',x=2694,y=-1440,z=45}
 },
 -- Dedicated scene anchors away from existing work counters; ground resolved on stream-in.
 scenes={
  valentine={name='Valentine outskirts',x=-405.0,y=728.0,z=115.0},
  rhodes={name='Rhodes outskirts',x=1245.0,y=-1245.0,z=77.0},
  blackwater={name='Blackwater outskirts',x=-902.0,y=-1270.0,z=44.0},
  strawberry={name='Strawberry outskirts',x=-1855.0,y=-460.0,z=160.0},
  annesburg={name='Annesburg outskirts',x=2885.0,y=1195.0,z=48.0},
  saintdenis={name='Saint Denis outskirts',x=2520.0,y=-1500.0,z=44.0}
 },
 fugitive={model='A_M_M_VALTOWNFOLK_01',activationRadius=70,detectRadius=23,escapeRadius=140,fleeChance=55,fightChance=35,minChaseDistance=8,surrenderHealth=.65,surrenderReach=12,pressureMs=2500,cuffSeconds=3,cuffReach=3.5,officeReach=16},
 templates={
 {id='riding_accident',kind='medical',title='Injured rider',body='A rider needs field assistance.',steps={'Locate and treat incident patients'},reward=450,duration=1200},
 {id='work_accident',kind='medical',title='Workplace injury',body='A worker needs emergency care.',steps={'Locate and treat incident patients'},reward=550,duration=1200},
 {id='sick_resident',kind='medical',title='Sick resident',body='A resident requests medical assistance.',steps={'Locate and treat incident patients'},reward=350,duration=1200},
 {id='disturbance',kind='law',title='Public disturbance',body='A witness requests a sheriff.',steps={'Resolve active disturbance','Secure main suspect','Escort to sheriff office'},reward=450,duration=1200},
 {id='fugitive',kind='law',title='Wanted suspect',body='A suspect has been reported nearby.',steps={'Locate and apprehend suspect','Cuff surrendered suspect','Escort to sheriff office'},reward=700,duration=1200},
 {id='robbery_report',kind='law',title='Active shop robbery',body='Witnesses report armed criminals at a shop.',steps={'Stop the robbery','Secure main suspect','Escort to sheriff office'},reward=500,duration=1200},
 {id='contraband',kind='criminal',title='Contraband courier',body='A contact has a discreet delivery assignment.',steps={'Collect assignment','Deliver sealed parcel'},reward=650,duration=1500},
 {id='rival_contact',kind='criminal',title='Rival gang intelligence',body='A contact offers information about a rival gang.',steps={'Collect sealed intelligence','Deliver intelligence'},reward=550,duration=1500},
 {id='stolen_cargo',kind='criminal',title='Stolen cargo tip',body='A contact requests recovery of a sealed package.',steps={'Collect recovered package','Deliver package'},reward=700,duration=1500},
 {id='import_shortage',kind='market',title='Import shipments delayed',body='Harbour supply is reduced and import prices are elevated.',item='wood',commodities={'wood','farm_cotton','iron_ore','flour','prod_leather','farm_tobacco'},ask=1.35,bid=1,rate=.55,duration=3600},
 {id='import_surplus',kind='market',title='Surplus cargo arrives',body='Extra cargo has lowered import prices and increased incoming supply.',item='farm_cotton',commodities={'farm_cotton','wood','coal','farm_wheat','flour','farm_corn'},ask=.85,bid=1,rate=1.5,duration=3600},
 {id='export_boom',kind='market',title='Foreign demand rises',body='Export buyers are offering higher prices for selected goods.',item='coal',commodities={'coal','prod_leather','iron_ingot','wooden_planks','gather_steel','prod_nails'},ask=1.35,bid=1.4,rate=1,duration=3600},
 {id='industrial_boom',kind='town',title='Industrial expansion',body='Industrial expansion increases demand for construction materials and industrial goods.',town='annesburg',item='iron_ore',bundle={'iron_ore','coal','gather_steel','iron_ingot','wood','wooden_planks','prod_nails'},ask=1.3,bid=1.35,rate=1,demand=1.5,localRate=1.2,duration=5400},
 {id='poor_harvest',kind='town',title='Poor harvest',body='Poor harvests increase demand for crops and food products.',town='rhodes',item='farm_wheat',bundle={'farm_wheat','farm_corn','farm_potato','flour','bread'},ask=1.3,bid=1,rate=.65,demand=1.3,localRate=.65,duration=5400},
 {id='festival',kind='town',title='Festival preparations',body='Merchants report demand for food ahead of festivities.',town='valentine',item='bread',bundle={'bread','water','cooked_meat','apple','farm_tobacco','prod_leather'},ask=1.2,bid=1.25,rate=1,demand=1.6,duration=5400}
 }}
