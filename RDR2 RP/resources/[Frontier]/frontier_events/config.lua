FrontierEvents={
 checkSeconds=60, maxPhysical=6,maxEconomic=3, reach=5,stream=45,
 intervals={medical={600,1500},law={600,1500},criminal={900,2400},market={1800,5400},town={7200,21600}},
 towns={
 valentine={name='Valentine',x=-335.77,y=762.88,z=116.54},
 rhodes={name='Rhodes',x=1340.3,y=-1375.1,z=80.5},
 blackwater={name='Blackwater',x=-733.6,y=-1232,z=43},
 strawberry={name='Strawberry',x=-1789.66,y=-387.918,z=159.32},
 annesburg={name='Annesburg',x=2789.5,y=1342.6,z=71.3},
 saintdenis={name='Saint Denis',x=2694,y=-1440,z=45}
 },
 templates={
 {id='riding_accident',kind='medical',title='Injured rider',body='A rider needs field assistance.',steps={'Assess patient','Stabilize injury'},reward=450,duration=1200},
 {id='work_accident',kind='medical',title='Workplace injury',body='A worker needs emergency care.',steps={'Assess patient','Provide first aid'},reward=550,duration=1200},
 {id='sick_resident',kind='medical',title='Sick resident',body='A resident requests medical assistance.',steps={'Examine patient','Provide supportive care'},reward=350,duration=1200},
 {id='disturbance',kind='law',title='Public disturbance',body='A witness requests a sheriff.',steps={'Interview witness','Resolve disturbance'},reward=450,duration=1200},
 {id='fugitive',kind='law',title='Wanted suspect',body='A suspect has been reported nearby.',steps={'Identify suspect','Take suspect into custody'},reward=700,duration=1200},
 {id='robbery_report',kind='law',title='Robbery report',body='A witness reports a recent robbery.',steps={'Interview witness','Record incident'},reward=500,duration=1200},
 {id='contraband',kind='criminal',title='Contraband courier',body='A contact has a discreet delivery assignment.',steps={'Collect assignment','Deliver sealed parcel'},reward=650,duration=1500},
 {id='rival_contact',kind='criminal',title='Rival gang intelligence',body='A contact offers information about a rival gang.',steps={'Meet contact','Return intelligence'},reward=550,duration=1500},
 {id='stolen_cargo',kind='criminal',title='Stolen cargo tip',body='A contact requests recovery of a sealed package.',steps={'Meet informant','Recover package'},reward=700,duration=1500},
 {id='import_shortage',kind='market',title='Import shipments delayed',body='Harbour supply is reduced and import prices are elevated.',item='wood',ask=1.35,bid=1,rate=.55,duration=3600},
 {id='import_surplus',kind='market',title='Surplus cargo arrives',body='Extra cargo has lowered import prices and increased incoming supply.',item='farm_cotton',ask=.85,bid=1,rate=1.5,duration=3600},
 {id='export_boom',kind='market',title='Foreign coal demand rises',body='Export buyers are offering higher prices for coal.',item='coal',ask=1.35,bid=1.4,rate=1,duration=3600},
 {id='industrial_boom',kind='town',title='Industrial expansion',body='Industrial demand lifts the export price of iron ore.',town='annesburg',item='iron_ore',ask=1.3,bid=1.35,rate=1,duration=5400},
 {id='poor_harvest',kind='town',title='Poor harvest',body='Reduced wheat supply increases harbour import prices.',town='rhodes',item='farm_wheat',ask=1.3,bid=1,rate=.65,duration=5400},
 {id='festival',kind='town',title='Festival preparations',body='Merchants report demand for food ahead of festivities.',town='valentine',item='bread',ask=1.2,bid=1.25,rate=1,duration=5400}
 }}
