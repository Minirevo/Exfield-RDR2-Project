-- Dedicated scene pools, not employer/merchant coordinates. Provisional anchors:
-- client terrain probe is mandatory; failed terrain leaves the mission retryable.
local C=FrontierEvents
local function p(name,x,y,z)return {name=name,x=x,y=y,z=z}end
C.locations={
 valentine={
  camp={p('Cumberland forest edge',-490,910,121),p('Heartlands creek camp',-187,595,113)},
  road={p('Heartlands south road',-442,535,105),p('Valentine western trail',-620,740,113)},
  work={p('Heartlands timber clearing',-665,620,104),p('Heartlands farm boundary',-130,690,117)},
  sick={p('Valentine east field shelter',-152,837,120),p('Heartlands roadside shelter',-388,610,108)},
  disturbance={p('Valentine south lane',-296,727,116),p('Valentine north approach',-366,875,120)},
  shop={p('Valentine General Store',-324.628,803.9818,116.88),p('Valentine Gunsmith',-280.4646,779.0331,119.254)},
  contact={p('Dakota river approach',-760,690,105),p('Heartlands fence line',-100,525,107)}},
 rhodes={
  camp={p('Scarlett Meadows woodland',1165,-1165,80),p('Southfield woodland',1460,-1575,74)},
  road={p('Rhodes north road',1210,-1125,83),p('Southfield trail',1440,-1455,80)},
  work={p('Scarlett Meadows field edge',1135,-1500,70),p('Rhodes timber clearing',1490,-1175,85)},
  sick={p('Rhodes west shelter',1195,-1360,77),p('Scarlett Meadows shelter',1470,-1410,79)},
  disturbance={p('Rhodes eastern lane',1408,-1325,78),p('Rhodes northern approach',1290,-1210,78)},
  shop={p('Rhodes General Store',1330.227,-1293.41,76.021),p('Rhodes Gunsmith',1323.04,-1321.56,77.889)},
  contact={p('Meadows hidden clearing',1080,-1260,73),p('Southern trail contact',1450,-1670,72)}},
 blackwater={
  camp={p('Great Plains western camp',-1060,-1350,55),p('Great Plains northern clearing',-1090,-1090,60)},
  road={p('Great Plains south road',-950,-1500,49),p('Blackwater western road',-1000,-1230,52)},
  work={p('Great Plains field boundary',-1110,-1450,55),p('Great Plains lumber clearing',-1150,-1170,63)},
  sick={p('Blackwater west shelter',-920,-1390,46),p('Great Plains camp shelter',-1030,-1150,53)},
  disturbance={p('Blackwater north lane',-805,-1190,43),p('Blackwater southern approach',-855,-1420,44)},
  shop={p('Blackwater General Store',-784.738,-1321.73,42.884),p('Blackwater Bait Shop',-756.069,-1360.76,43.724)},
  contact={p('Great Plains remote contact',-1200,-1300,60),p('Blackwater south clearing',-900,-1570,44)}},
 strawberry={
  camp={p('Big Valley woodland',-1990,-480,166),p('Hawk Eye creek clearing',-1680,-535,159)},
  road={p('Strawberry west trail',-1950,-390,165),p('Strawberry southern trail',-1815,-580,158)},
  work={p('Big Valley timber clearing',-2040,-330,171),p('Strawberry logging edge',-1705,-480,160)},
  sick={p('Big Valley shelter',-1920,-520,160),p('Strawberry east shelter',-1690,-350,165)},
  disturbance={p('Strawberry south lane',-1825,-455,159),p('Strawberry west approach',-1865,-340,165)},
  shop={p('Strawberry General Store',-1789.66,-387.918,159.32)},
  contact={p('Big Valley hidden contact',-2080,-460,171),p('Strawberry east creek',-1630,-420,165)}},
 annesburg={
  camp={p('Roanoke ridge camp',2740,1560,82),p('Roanoke woodland clearing',2685,1300,73)},
  road={p('Annesburg southern trail',2850,1090,48),p('Roanoke northern trail',2860,1530,52)},
  work={p('Annesburg industrial outskirts',2840,1430,56),p('Roanoke lumber clearing',2710,1400,80)},
  sick={p('Roanoke roadside shelter',2805,1120,58),p('Annesburg north shelter',2880,1460,52)},
  disturbance={p('Annesburg south approach',2900,1225,45),p('Annesburg northern lane',2925,1390,46)},
  shop={p('Annesburg Gunsmith',2948.16,1318.79,44.82)},
  contact={p('Roanoke hidden clearing',2660,1510,82),p('Annesburg western ridge',2780,1190,67)}},
 saintdenis={
  camp={p('Bayou woodland clearing',2310,-1070,43),p('Bayou remote camp',2230,-1340,42)},
  road={p('Saint Denis western approach',2360,-1450,44),p('Bayou north road',2390,-1050,43)},
  work={p('Saint Denis industrial outskirts',2560,-1520,44),p('Bayou timber clearing',2290,-1210,43)},
  sick={p('Bayou field shelter',2350,-1200,43),p('Saint Denis west shelter',2420,-1460,44)},
  disturbance={p('Saint Denis western lane',2470,-1340,48),p('Saint Denis southern lane',2620,-1480,44)},
  shop={p('Saint Denis General Store',2824.863,-1319.74,45.755),p('Saint Denis Gunsmith',2716.73,-1285.27,49.63)},
  contact={p('Bayou discreet contact',2200,-1190,42),p('Bayou southern contact',2350,-1580,42)}}
}
local types={fugitive='camp',disturbance='disturbance',robbery_report='shop',riding_accident='road',work_accident='work',sick_resident='sick',contraband='contact',rival_contact='camp',stolen_cargo='road'}
function C.shopId(p)
 return ({['Valentine General Store']='valentine',['Valentine Gunsmith']='valentinegunstore',['Rhodes General Store']='rhodes',['Rhodes Gunsmith']='rhodesgunstore',['Blackwater General Store']='blackwater',['Blackwater Bait Shop']='blackwaterfishing',['Strawberry General Store']='strawberry',['Annesburg Gunsmith']='annesburggunstore',['Saint Denis General Store']='saintdenis',['Saint Denis Gunsmith']='saintdgunstore'})[p.name]
end
-- Clerk headings copied from the actual Frontier shop catalogue. Fixed offsets
-- are on the customer side, rather than a random radius through the wall.
C.shopHeadings={valentine=-81.17,rhodes=68.88,blackwater=179.63,strawberry=56.96,saintdenis=-39.61,valentinegunstore=2.82,rhodesgunstore=350.17,saintdgunstore=44.58,annesburggunstore=91.34,blackwaterfishing=-90.8}
function C.sceneFor(e)
 local delivery=e.destination and e.destination~='' and tonumber(e.step)==2
 local town=delivery and e.destination or e.town
 local pool=C.locations[town]
 local choices=pool and pool[delivery and 'contact' or types[e.template]]
 if not choices or #choices==0 then return C.scenes[town] or C.towns[town]end
 if e.template=='robbery_report' and e.shopIndex and choices[e.shopIndex] then return choices[e.shopIndex] end
 local seed=tonumber(e.id:sub(delivery and 9 or 17,delivery and 14 or 22),16) or 0
 return choices[seed%#choices+1]
end
C.profiles={
 coward={reaction='flee',low=35,high=69,armed=false},
 nervous={reaction='threaten',low=49,high=78,armed=true},
 aggressive={reaction='threaten',low=64,high=85,armed=true},
 hostile={reaction='fight',low=74,high=94,armed=true},
 experienced={reaction='fight',low=81,high=98,armed=true}
}
C.fear={sampleMs=500,aimGain=11,shotGain=24,decay=7,shotCooldownMs=2000,holdMs=1500}
C.sceneProps={
 fugitive={'p_campfiredirt01x','mp001_p_mp_tent_leento03x','p_crate03x'},
 rival_contact={'p_campfiredirt01x','mp001_p_mp_tent_leento03x','p_chest01x'},
 riding_accident={'p_crate03x','p_barrel03x'},
 work_accident={'p_cs_woodpile01x','p_crate03x','p_barrel03x'},
 sick_resident={'mp001_p_mp_tent_leento03x','p_campfiredirt01x'},
 contraband={'p_chest01x','p_crate03x'},stolen_cargo={'p_crate03x','p_barrel03x'}
}
