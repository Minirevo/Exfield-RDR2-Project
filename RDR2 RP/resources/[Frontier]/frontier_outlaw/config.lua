OutlawConfig={
 reach=5, campGroundTolerance=40, gangFee=5000, maxGangs=24,maxMembers=12, maxTreasury=100000,
 tickSeconds=900, protectionSeconds=3600, protectionMin=60, protectionFame=100,
 robberySeconds=8, majorRobberySeconds=15, robberyCooldown=1800, npcRaidCooldown=1800, npcReserveFloor=175, majorPolice=1,
 intimidation={sampleMs=500,expiryMs=3000,shotCooldownMs=2000,aimGain=11,shotGain=24,decay=7,profiles={
  valentine={label='Ordinary',threshold=65},rhodes={label='Nervous',threshold=55},strawberry={label='Cautious',threshold=70},
  blackwater={label='Brave',threshold=85},saintdenis={label='Cautious',threshold=75},vanhorn={label='Brave',threshold=85},
  armadillo={label='Nervous',threshold=55},tumbleweed={label='Ordinary',threshold=65}
 }},
 -- All positions are in-game locations; contact counters are provisional.
 towns={
 valentine={name='Valentine',x=-324.628,y=803.9818,z=116.88,contact={x=-335.77,y=762.88,z=116.54},reserve=1200,region='New Hanover'},
 rhodes={name='Rhodes',x=1330.227,y=-1293.41,z=76.021,contact={x=1323.04,y=-1321.56,z=77.889},reserve=1000,region='Lemoyne'},
 strawberry={name='Strawberry',x=-1789.66,y=-387.918,z=159.32,contact={x=-1818.5,y=-411.5,z=158.0},reserve=800,region='West Elizabeth'},
 blackwater={name='Blackwater',x=-784.7386,y=-1321.73,z=42.884,contact={x=-752.75,y=-1288.88,z=43.39},reserve=1500,region='West Elizabeth'},
 saintdenis={name='Saint Denis',x=2824.863,y=-1319.74,z=45.755,contact={x=2821.29,y=-1327.54,z=46.56},reserve=1800,region='Lemoyne'},
 vanhorn={name='Van Horn',x=3025.42,y=561.791,z=43.722,contact={x=3025.42,y=561.791,z=43.722},reserve=850,region='New Hanover'},
 armadillo={name='Armadillo',x=-3687.34,y=-2623.53,z=-13.43,contact={x=-3671.0,y=-2641.0,z=-13.4},reserve=650,region='New Austin'},
 tumbleweed={name='Tumbleweed',x=-5485.7,y=-2938.08,z=-0.299,contact={x=-5506.42,y=-2964.27,z=-0.64},reserve=750,region='New Austin'}
 },
 gangs={
 odriscoll={name="O'Driscolls",specialty='theft',towns={valentine=65,strawberry=45,vanhorn=20}},
 raiders={name='Lemoyne Raiders',specialty='arms',towns={rhodes=65,saintdenis=15}},
 del_lobo={name='Del Lobos',specialty='smuggling',towns={armadillo=65,tumbleweed=65,blackwater=25}},
 syndicate={name='Saint Denis Syndicate',specialty='forgery',towns={saintdenis=65,vanhorn=40,blackwater=35}}
 },
 goods={
 outlaw_material={name='Underground workshop supplies',price=35,grams=250,max=80,kind='supply'},
 outlaw_moonshine={name='Illicit moonshine',price=140,grams=500,max=40,kind='bootlegging'},
 outlaw_opium={name='Contraband opium parcel',price=320,grams=150,max=20,kind='smuggling'},
 outlaw_tonic={name='Unlicensed tonic',price=180,grams=200,max=30,kind='bootlegging'},
 outlaw_forged_notes={name='Counterfeit notes (prop)',price=180,grams=20,max=30,kind='forgery'},
 outlaw_documents={name='Forged papers (prop)',price=650,grams=50,max=12,kind='forgery'},
 outlaw_jewels={name='Stolen jewellery',price=480,grams=120,max=15,kind='theft'},
 outlaw_bonds={name='Stolen bonds',price=900,grams=30,max=8,kind='theft'},
 outlaw_arms={name='Unregistered arms crate',price=2200,grams=2500,max=6,kind='arms'},
 outlaw_ammo={name='Restricted ammunition crate',price=350,grams=750,max=18,kind='arms'},
 outlaw_tobacco={name='Contraband tobacco',price=65,grams=150,max=50,kind='smuggling'},
 outlaw_pelts={name='Illicit pelt bundle',price=260,grams=800,max=20,kind='theft'},
 outlaw_gold={name='Stolen gold parcel',price=1200,grams=400,max=8,kind='theft'},
 outlaw_letters={name='Intercepted correspondence',price=500,grams=20,max=12,kind='forgery'}
 },
 -- Abstract fictional crafting. No real-world recipes, currency or functional forged IDs.
 recipes={
 moonshine={label='Bootlegger workshop',item='outlaw_moonshine',cost=3,out=2,seconds=50,skill='bootlegging'},
 tonic={label='Underground apothecary',item='outlaw_tonic',cost=4,out=2,seconds=60,skill='bootlegging'},
 papers={label='Forgery workshop',item='outlaw_documents',cost=10,out=1,seconds=80,skill='forgery'},
 notes={label='Counterfeit prop workshop',item='outlaw_forged_notes',cost=4,out=2,seconds=50,skill='forgery'},
 arms={label='Underground arms workshop',item='outlaw_arms',cost=35,out=1,seconds=120,skill='forgery'},
 ammo={label='Restricted supplies workshop',item='outlaw_ammo',cost=7,out=1,seconds=65,skill='forgery'}
 },
 firstNames={'Silas','Elias','Ruth','Clara','Jasper','Mabel','Amos','Nora','Caleb','Ivy','Edgar','Mae'},
 surnames={'Crowley','Holt','Graves','Mercer','Reed','Bishop','Ward','Kane','Voss','Blackwood'},
 traits={'Ambitious','Loyal','Vindictive','Cautious','Opportunistic','Ruthless'},
 ranks={[1]='Associate',[2]='Member',[3]='Captain',[4]='Leader'}
}

-- Managed NPC targets are separate from the regional crime ledger.
-- Positions mirror Frontier Shops and Bank counters; no native handles are sent to the server.
local C=OutlawConfig
C.targets={}
for id,t in pairs(C.towns)do
 C.targets[id]={town=id,name=t.name..' General Store',kind='general',resource='frontier_shops',x=t.x,y=t.y,z=t.z,reach=C.reach,robbery=true,threshold=C.intimidation.profiles[id].threshold}
end
local function target(id,town,name,kind,x,y,z,reach,threshold,robbery)
 C.targets[id]={town=town,name=name,kind=kind,resource=kind=='bank' and 'frontier_bank' or 'frontier_shops',x=x,y=y,z=z,reach=reach,threshold=threshold,robbery=robbery}
end
target('valentinegunstore','valentine','Valentine Gunsmith','gunsmith',-280.4646,779.0331,119.254,5,72,true)
target('saintdgunstore','saintdenis','Saint Denis Gunsmith','gunsmith',2716.73,-1285.27,49.63,5,72,true)
target('rhodesgunstore','rhodes','Rhodes Gunsmith','gunsmith',1323.04,-1321.56,77.889,5,70,true)
target('annesburggunstore','vanhorn','Annesburg Gunsmith','gunsmith',2948.16,1318.79,44.82,5,72,true)
target('tumbleweedgunstore','tumbleweed','Tumbleweed Gunsmith','gunsmith',-5506.42,-2964.27,-0.64,5,72,true)
target('bank_valentine','valentine','Valentine Bank','bank',-308.02,773.82,116.7,4,70,true)
target('bank_blackwater','blackwater','Blackwater Bank','bank',-813.18,-1277.60,43.68,4,80,true)
target('bank_saintdenis','saintdenis','Saint Denis Bank','bank',2644.08,-1292.21,52.29,4,75,true)
target('bank_rhodes','rhodes','Rhodes Bank','bank',1294.14,-1303.06,77.04,4,65,true)

-- Every current Frontier retail counter, including non-general shops.
target('blackwaterfishing','blackwater','Blackwater Bait Shop','fishing',-756.069,-1360.76,43.724,5,55,true)
target('wapiti','valentine','Wapiti Trading Post','trading',449.7435,2216.437,245.3,5,60,true)
target('valentinebutcher','valentine','Valentine Butcher','butcher',-335.7698,762.8827,116.5357,5,55,true)
target('blackwaterbutcher','blackwater','Blackwater Butcher','butcher',-752.7546,-1288.8815,43.3985,5,60,true)
target('saintdenisbutcher','saintdenis','Saint Denis Butcher','butcher',2821.2917,-1327.5411,46.5656,5,60,true)
C.shopCash={
 bank={minorMin=4000,minorMax=6000,majorMin=10000,majorMax=18000,capacity=25000},
 general={minorMin=800,minorMax=1800,majorMin=2500,majorMax=4500,capacity=6000},
 gunsmith={minorMin=1500,minorMax=3000,majorMin=4000,majorMax=7000,capacity=9000},
 butcher={minorMin=600,minorMax=1200,majorMin=1800,majorMax=3200,capacity=4500},
 fishing={minorMin=600,minorMax=1200,majorMin=1800,majorMax=3000,capacity=4000},
 trading={minorMin=800,minorMax=1600,majorMin=2200,majorMax=4000,capacity=5500}
}
for _,t in pairs(C.targets)do if t.robbery then t.cash=assert(C.shopCash[t.kind])end end

-- Staged railway freight encounters, NOT synchronized moving trains. All anchors
-- are configurable RP locations and require a live ground/streaming check.
C.underworld={
 lobbySeconds=75, objectiveSeconds=20, majorObjectiveSeconds=35, escapeSeconds=720,
 minEscapeDistance=850, majorEscapeDistance=1300, minEscapeSeconds=60, majorEscapeSeconds=100, travelSecondsPerMetre=.32,
 maxCrew=4, maxLive=6, warrantSeconds=1800, witnessSeconds=1800,npcWarningSeconds=30,
 -- Receiver coordinates use the existing regional contacts, not guessed fields.
 receivers={},
 -- These are established Frontier logistics destinations (not moving trains).
 -- Retain the old rail_valentine identifier for its reserve/cooldown history.
 rail={
  rail_valentine={town='valentine',name='Valentine freight yard',x=-366.0,y=789.0,z=116.2,reach=10,kind='rail',cash={minorMin=2200,minorMax=3800,majorMin=6000,majorMax=9000,capacity=14000}},
  rail_emerald={town='valentine',name='Emerald Ranch depot',x=1417.818,y=268.0298,z=89.61942,reach=10,kind='rail',cash={minorMin=2200,minorMax=3800,majorMin=6000,majorMax=9000,capacity=14000}},
  rail_blackwater={town='blackwater',name='Blackwater freight yard',x=-864.5,y=-1367.0,z=43.3,reach=10,kind='rail',cash={minorMin=2800,minorMax=4500,majorMin=7000,majorMax=11000,capacity=16000}}
 },
 stationRecipes={brewery={moonshine=true},apothecary={tonic=true},carpentry={papers=true,notes=true},gunsmith={arms=true,ammo=true}}
}

-- Remote gang-contact camps use the existing world-event camp anchors.
C.underworld.camps={
 valentine={name='Cumberland forest contact',x=-490,y=910,z=121},
 rhodes={name='Scarlett Meadows contact',x=1165,y=-1165,z=80},
 blackwater={name='Great Plains contact',x=-1060,y=-1350,z=55},
 strawberry={name='Big Valley contact',x=-1990,y=-480,z=166},
 saintdenis={name='Bayou contact',x=2310,y=-1070,z=43}
}

-- A known contact is the receiver, rather than a marker in wilderness.
for id,t in pairs(C.towns)do
 local c=t.contact
 C.underworld.receivers[id]={x=c.x,y=c.y,z=c.z,name=t.name..' underworld contact'}
end
