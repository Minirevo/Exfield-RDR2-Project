-- Fictional Frontier RP gameplay, all amounts integer USD cents.
SheriffConfig={
 adminAce='frontier.sheriff.admin',reach=5,fieldReach=3.5, fieldKey=0x24978A28, identificationSeconds=30, arrestSeconds=1800,
 salarySeconds=600,fundingSeconds=3600,initialFunding=10000,hourlyFunding=5000,treasuryCap=50000,
 fineMax=20000,fineDue=86400,maxJailMinutes=90,cuffSeconds=900,
 ranks={
  [1]={name='Recruit',salary=35,limit=4000},
  [2]={name='Deputy',salary=50,limit=11000},
  [3]={name='Senior Deputy',salary=65,limit=15000},
  [4]={name='Sheriff',salary=80,limit=20000}
 },
 -- Existing VORP station and prison coordinates, no VORP police dependency.
 stations={
  valentine={name="Valentine Sheriff's Office",x=-277.73,y=804.84,z=119.38},
  strawberry={name="Strawberry Sheriff's Office",x=-1807.03,y=-348.47,z=164.65},
  blackwater={name="Blackwater Sheriff's Office",x=-761.95,y=-1272.62,z=44.05},
  rhodes={name="Rhodes Sheriff's Office",x=1361.57,y=-1303.4,z=77.77},
  saintdenis={name="Saint Denis Police Department",x=2508.46,y=-1308.56,z=48.95},
  tumbleweed={name="Tumbleweed Sheriff's Office",x=-5529.55,y=-2929.25,z=-1.36},
  annesburg={name="Annesburg Sheriff's Office",x=2907.11,y=1313.93,z=44.94},
  armadillo={name="Armadillo Sheriff's Office",x=-3624.7,y=-2601.96,z=-13.34}
 },
 jail={x=3339.07,y=-669.41,z=45.83,heading=194.42,radius=50},
 release={x=2518.42,y=-1308.34,z=49.01,heading=275.49},
 supplies={
  bread={label='Bread ration',price=20,max=5,rank=1},apple={label='Apple',price=15,max=5,rank=1},water={label='Drinking water',price=15,max=5,rank=1},cooked_meat={label='Cooked meat ration',price=40,max=3,rank=1},
  bandage={label='Field bandage',price=25,max=10,rank=1},tonic={label='Pain tonic',price=75,max=5,rank=1},
  weapon_cattleman={label='Cattleman service revolver',price=1500,max=1,rank=1},
  weapon_schofield={label='Schofield service revolver',price=2500,max=1,rank=2},
  weapon_lancaster={label='Lancaster service repeater',price=4000,max=1,rank=2},
  weapon_pump={label='Pump-action service shotgun',price=4500,max=1,rank=2},
  ammo_revolver={label='Revolver cartridges',price=8,max=36,rank=1},
  ammo_repeater={label='Repeater cartridges',price=10,max=42,rank=2},
  ammo_shotgun={label='Shotgun shells',price=15,max=20,rank=2},
  law_cuffs={label='Department handcuffs',price=100,max=1,rank=1},
  law_badge={label='Service badge',price=50,max=1,rank=1},
  weapon_oil={label='Weapon care supplies',price=25,max=3,rank=1}
 },
 kits={
  rations={label='Patrol provisions',rank=1,items={bread=3,water=3,apple=2,cooked_meat=1}},
  firstaid={label='Patrol first aid',rank=1,items={bandage=5,tonic=2}},
  patrol={label='Standard patrol',rank=1,items={weapon_cattleman=1,ammo_revolver=36,law_cuffs=1,law_badge=1}},
  field={label='Field patrol',rank=2,items={weapon_schofield=1,weapon_lancaster=1,ammo_revolver=36,ammo_repeater=42,law_cuffs=1,law_badge=1}},
  response={label='High-risk response',rank=2,items={weapon_schofield=1,weapon_pump=1,ammo_revolver=36,ammo_shotgun=20,law_cuffs=1,law_badge=1}}
 }
}

-- Dedicated, temporary department fleet. Spawn on clear ground near an office.
SheriffConfig.transport={model='wagonprison01x',horse='a_c_horse_shire_darkbay',officeRadius=25,reach=5,leaseSeconds=60,
 wagonSlots={{x=-.45,y=-1.05,z=.65,heading=90.0},{x=.45,y=-1.05,z=.65,heading=-90.0}},
 horseOffset={x=0.0,y=-.7,z=.95,heading=90.0}}

SheriffConfig.service={lassoRank=1,horseRank=1,lassoLeaseMs=16000}
