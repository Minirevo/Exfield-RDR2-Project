FrontierMedicalConfig={
 -- Conservative effects: no animation clipsets, weapon stats or permanent speed changes.
 effects={enabled=true,sprint=true,blockFireBothArms=false,weakBlood=650,severePain=700},
 infection={enabled=true,checkTicks=12,dirtyChance=10,closedChance=28,progress=4},giveUpSeconds=300,tourniquetSafeTicks=36,
 tickMs=5000, max=1000, downBlood=350,wakeBlood=450,downPain=900,wakePain=700,
 bloodRecovery=3,bleedingScale=30,painRecovery=4,woundRecovery=2,bandageStrength=60,
 treatmentMs=5000,viewMs=120000,reach=3.0,tonicSeconds=180,tonicRelief=300,
 maxDamageReport=60,
 -- Guarded mode parameters established in the development lab.
 nativeBuffer=5000,nativeFlags={263,340,388},stateTimeoutMs=15000,guardRetryMs=5000,guardStartupMs=1500,
 reportInterval=500,reportRetryMs=1200,reportMinMs=350,maxRawGroup=2000,maxRawBatch=8000,maxGroups=48,
 rawPerWound=3,traumaPerRaw=2,downTrauma=650,wakeTrauma=450,traumaRecovery=8,
 downOxygen=350,wakeOxygen=650,drowningPerReport=75,oxygenRecovery=100,drowningQuietSeconds=5,
 drowningRawThreshold=250,deprivationPerPct=10,downDeprivation=850,wakeDeprivation=650,deprivationRecovery=10,
 regions={'head','chest','abdomen','left_arm','right_arm','left_leg','right_leg','unknown'},
 -- RDR3 bone tags verified against femga/rdr3_discoveries player_zero skeleton; unknown stays unknown.
 bones={ [21030]='head',[14283]='head',[14284]='head',[14288]='head',[54890]='head',[14410]='abdomen',[14411]='chest',[14412]='chest',[14413]='chest',[14414]='chest',[11569]='abdomen',[56200]='abdomen',[30226]='left_arm',[37873]='left_arm',[53675]='left_arm',[34606]='left_arm',[54802]='right_arm',[46065]='right_arm',[54187]='right_arm',[22798]='right_arm',[65478]='left_leg',[55120]='left_leg',[45454]='left_leg',[6884]='right_leg',[43312]='right_leg',[33646]='right_leg' },
 chartKey=0xF3830D8E,chartModifier=0x8FFC75D6,
 -- Professional medicine: gameplay tuning, not real clinical values.
 medicAce='frontier.medical.medic',adminAce='frontier.medical.admin',
 dispatch={automatic=true,reminderMs=60000,markerMove=10},
 rescue={enabled=true,noMedicMs=25000,unansweredMs=90000,retryMs=30000,maxActive=4,spawnMin=32,spawnMax=55,spawnTimeout=25000,travelTimeout=90000,treatMs=12000,reach=2.8,departMs=20000,departDistance=35,fee=800,model='U_M_M_VALDOCTOR_01'},
 operationSeconds=55,stageLeadMs=550,stagePingCapMs=150,shockDown=750,shockWake=450,
 equipment={stethoscope='Stethoscope',thermometer='Thermometer',surgical_kit='Surgical instrument kit'},
 procedures={
  resuscitate={label='Bewusstsein wiederherstellen',supply='saline_solution',stages=2,duration=2100,perfect=95,acceptable=190,xp=18},
  tourniquet={label='Apply tourniquet',supply='medical_tourniquet',stages=1,duration=2100,perfect=100,acceptable=200,xp=6},
  untourniquet={label='Remove tourniquet and dress wound',supply='bandage',stages=1,duration=2100,perfect=100,acceptable=200,xp=6},
  suture={label='Tiefe Wunde vernähen',supply='suture_kit',stages=2,duration=1800,perfect=85,acceptable=170,xp=18},
  extract={label='Fremdkörper entfernen',supply='surgical_supplies',instrument='surgical_kit',stages=3,duration=1600,perfect=65,acceptable=135,xp=28},
  haemostasis={label='Innere Blutung stillen',supply='surgical_supplies',instrument='surgical_kit',stages=3,duration=1650,perfect=70,acceptable=145,xp=32},
  repair={label='Organverletzung behandeln',supply='surgical_supplies',instrument='surgical_kit',stages=3,duration=1500,perfect=60,acceptable=130,xp=36},
  realign={label='Bruch richten',supply='medical_splint',stages=2,duration=1750,perfect=80,acceptable=160,xp=24},
  disinfect={label='Wunde reinigen',supply='antiseptic',stages=1,duration=2200,perfect=110,acceptable=225,xp=8},
  morphine={label='Morphin verabreichen',supply='morphine',stages=1,duration=2150,perfect=105,acceptable=215,xp=8},
  saline={label='Kreislauf stabilisieren',supply='saline_solution',stages=1,duration=2000,perfect=95,acceptable=190,xp=12}
 },
 items={bandage='Bandage',splint='Splint',tonic='Pain tonic'}
}
