SheriffCrimeConfig={
 thresholds={10,25,60,120,200},bounties={0,350,1200,3000,7500},
 offences={
 weapon_display={label='Drawn firearm in town',points=10},pickpocket={label='Pickpocketing',points=10},theft={label='Repeated theft',points=15},assault={label='Assault',points=20},horse_theft={label='Horse theft',points=25},wagon_theft={label='Wagon theft',points=30},
 small_bank_robbery={label='Small bank robbery',points=40},rail_robbery={label='Railway freight robbery',points=40},illegal_workshop={label='Unlawful workshop',points=40},store_robbery={label='Store robbery',points=40},major_robbery={label='Major robbery',points=60},escape={label='Escape from custody',points=40},bank_robbery={label='Bank robbery',points=75},murder={label='Murder',points=80},officer_attack={label='Killing a law officer',points=100}},
 -- NPC law: shared active city patrols, bounded response groups, all timing in ms.
 npcLaw={enabled=true,tickMs=2000,witnessRange=25,civilianRange=30,spawnTimeout=25000,retryMs=15000,taskMs=4000,pursuitMs=180000,cooldownMs=60000,leaveGrace=25000,captureReach=2.8,captureMs=4000,sentenceSeconds=300,maxActors=24,maxResponse=12,
  towns={valentine={count=2,radius=220,model='s_m_m_ambientlawrural_01'},strawberry={count=1,radius=180,model='s_m_m_ambientlawrural_01'},blackwater={count=2,radius=280,model='s_m_m_ambientblwpolice_01'},rhodes={count=1,radius=210,model='s_m_m_ambientlawrural_01'},saintdenis={count=3,radius=480,model='s_m_m_ambientsdpolice_01'},tumbleweed={count=1,radius=180,model='s_m_m_ambientlawrural_01'},annesburg={count=1,radius=230,model='s_m_m_ambientlawrural_01'},armadillo={count=1,radius=180,model='s_m_m_ambientlawrural_01'}}},
 -- Local ambient fallback: limited loot and persistent cooldown, not authoritative NPC evidence.
 -- General crime detection: bounded observation and asset-use sampling, no NPC police spawning.
 violenceRange=80,violenceWitnessRange=28,violenceTownRange=300,violenceBatch=8,violenceRetention=900,assetDistance=7,
 localFallback=true,localCooldown=180,localTownRange=350,localTravel=7,localNoticeChance=15,
 minorExpiry=1800,pickCooldown=90,reach=2.2,witnessRange=12,witnessCloseRange=6,victimNoticeChance=15,cleanVictimNoticeChance=5,cleanWitnessClose=10,cleanWitnessFar=3,witnessClose=25,witnessFar=10,cleanTimingFraction=.55,roundMs=2200,rounds=2,baseWidth=280,leadMs=1400,latencyMs=180,
 loot={{item='outlaw_tobacco',weight=55},{item='outlaw_letters',weight=26},{item='outlaw_jewels',weight=16},{item='outlaw_bonds',weight=3}},
 -- Ambient civilian model names (RedMenu ped catalogue; exclude law, prisoners and corpses).
 -- https://github.com/TomGrobbe/RedMenu/blob/master/RedMenu/RedMenuClient/data/PedModels.cs
 lawModels={'s_m_m_ambientblwpolice_01','s_m_m_ambientlawrural_01','s_m_m_ambientsdpolice_01','s_m_m_dispatchlawrural_01','s_m_m_dispatchleaderpolice_01','s_m_m_dispatchleaderrural_01','s_m_m_dispatchpolice_01','s_m_m_marshallsrural_01','s_m_m_tumdeputies_01','s_m_m_valdeputy_01'},
 humanModels={
  's_m_m_valcowpoke_01','s_m_m_asbcowpoke_01','s_m_m_blwcowpoke_01','s_m_m_rhdcowpoke_01','s_m_m_sdcowpoke_01','s_m_m_strcowpoke_01','s_m_m_strlumberjack_01','s_m_m_racrailworker_01','s_m_m_stgsailor_01','s_m_m_trainstationworker_01','s_m_m_bwmworker_01','s_m_m_cghworker_01','s_m_m_cktworker_01','s_m_m_mapworker_01','s_m_o_cktworker_01','s_f_m_bwmworker_01','s_f_m_cghworker_01','s_f_m_mapworker_01',
  'a_f_m_armtownfolk_01','a_f_m_armtownfolk_02','a_f_m_asbtownfolk_01','a_f_m_bivfancytravellers_01','a_f_m_blwtownfolk_01',
  'a_f_m_blwtownfolk_02','a_f_m_blwupperclass_01','a_f_m_btchillbilly_01','a_f_m_btcobesewomen_01','a_f_m_bynfancytravellers_01',
  'a_f_m_familytravelers_cool_01','a_f_m_familytravelers_warm_01','a_f_m_gamhighsociety_01','a_f_m_grifancytravellers_01','a_f_m_guatownfolk_01',
  'a_f_m_htlfancytravellers_01','a_f_m_lagtownfolk_01','a_f_m_lowersdtownfolk_01','a_f_m_lowersdtownfolk_02','a_f_m_lowersdtownfolk_03',
  'a_f_m_lowertrainpassengers_01','a_f_m_middlesdtownfolk_01','a_f_m_middlesdtownfolk_02','a_f_m_middlesdtownfolk_03','a_f_m_middletrainpassengers_01',
  'a_f_m_nbxslums_01','a_f_m_nbxupperclass_01','a_f_m_nbxwhore_01','a_f_m_rhdprostitute_01','a_f_m_rhdtownfolk_01',
  'a_f_m_rhdtownfolk_02','a_f_m_rhdupperclass_01','a_f_m_rkrfancytravellers_01','a_f_m_roughtravellers_01','a_f_m_sclfancytravellers_01',
  'a_f_m_sdchinatown_01','a_f_m_sdfancywhore_01','a_f_m_sdobesewomen_01','a_f_m_sdserversformal_01','a_f_m_sdslums_02',
  'a_f_m_strtownfolk_01','a_f_m_tumtownfolk_01','a_f_m_tumtownfolk_02','a_f_m_uppertrainpassengers_01','a_f_m_valprostitute_01',
  'a_f_m_valtownfolk_01','a_f_m_vhtprostitute_01','a_f_m_vhttownfolk_01','a_f_m_waptownfolk_01','a_f_o_blwupperclass_01',
  'a_f_o_btchillbilly_01','a_f_o_guatownfolk_01','a_f_o_lagtownfolk_01','a_f_o_sdchinatown_01','a_f_o_sdupperclass_01',
  'a_f_o_waptownfolk_01','a_m_m_armtownfolk_01','a_m_m_armtownfolk_02','a_m_m_asbboatcrew_01','a_m_m_asbminer_01',
  'a_m_m_asbminer_02','a_m_m_asbminer_03','a_m_m_asbminer_04','a_m_m_asbtownfolk_01','a_m_m_asbtownfolk_01_laborer',
  'a_m_m_bivfancydrivers_01','a_m_m_bivfancytravellers_01','a_m_m_bivroughtravellers_01','a_m_m_bivworker_01','a_m_m_blwforeman_01',
  'a_m_m_blwlaborer_01','a_m_m_blwlaborer_02','a_m_m_blwobesemen_01','a_m_m_blwtownfolk_01','a_m_m_blwupperclass_01',
  'a_m_m_btchillbilly_01','a_m_m_btcobesemen_01','a_m_m_bynfancydrivers_01','a_m_m_bynfancytravellers_01','a_m_m_bynroughtravellers_01',
  'a_m_m_bynsurvivalist_01','a_m_m_cardgameplayers_01','a_m_m_chelonian_01','a_m_m_deliverytravelers_cool_01','a_m_m_deliverytravelers_warm_01',
  'a_m_m_dominoesplayers_01','a_m_m_emrfarmhand_01','a_m_m_familytravelers_cool_01','a_m_m_familytravelers_warm_01','a_m_m_farmtravelers_cool_01',
  'a_m_m_farmtravelers_warm_01','a_m_m_fivefingerfilletplayers_01','a_m_m_foreman','a_m_m_gamhighsociety_01','a_m_m_grifancydrivers_01',
  'a_m_m_grifancytravellers_01','a_m_m_griroughtravellers_01','a_m_m_grisurvivalist_01','a_m_m_guatownfolk_01','a_m_m_htlfancydrivers_01',
  'a_m_m_htlfancytravellers_01','a_m_m_htlroughtravellers_01','a_m_m_htlsurvivalist_01','a_m_m_huntertravelers_cool_01','a_m_m_huntertravelers_warm_01',
  'a_m_m_lagtownfolk_01','a_m_m_lowersdtownfolk_01','a_m_m_lowersdtownfolk_02','a_m_m_lowertrainpassengers_01','a_m_m_middlesdtownfolk_01',
  'a_m_m_middlesdtownfolk_02','a_m_m_middlesdtownfolk_03','a_m_m_middletrainpassengers_01','a_m_m_moonshiners_01','a_m_m_nbxdockworkers_01',
  'a_m_m_nbxlaborers_01','a_m_m_nbxslums_01','a_m_m_nbxupperclass_01','a_m_m_nearoughtravellers_01','a_m_m_rancher_01',
  'a_m_m_ranchertravelers_cool_01','a_m_m_ranchertravelers_warm_01','a_m_m_rhdforeman_01','a_m_m_rhdobesemen_01','a_m_m_rhdtownfolk_01',
  'a_m_m_rhdtownfolk_01_laborer','a_m_m_rhdtownfolk_02','a_m_m_rhdupperclass_01','a_m_m_rkrfancydrivers_01','a_m_m_rkrfancytravellers_01',
  'a_m_m_rkrroughtravellers_01','a_m_m_rkrsurvivalist_01','a_m_m_sclfancydrivers_01','a_m_m_sclfancytravellers_01','a_m_m_sclroughtravellers_01',
  'a_m_m_sdchinatown_01','a_m_m_sddockforeman_01','a_m_m_sddockworkers_02','a_m_m_sdfancytravellers_01','a_m_m_sdlaborers_02',
  'a_m_m_sdobesemen_01','a_m_m_sdroughtravellers_01','a_m_m_sdserversformal_01','a_m_m_sdslums_02','a_m_m_strfancytourist_01',
  'a_m_m_strlaborer_01','a_m_m_strtownfolk_01','a_m_m_tumtownfolk_01','a_m_m_tumtownfolk_02','a_m_m_uniboatcrew_01',
  'a_m_m_uppertrainpassengers_01','a_m_m_valfarmer_01','a_m_m_vallaborer_01','a_m_m_valtownfolk_01','a_m_m_valtownfolk_02',
  'a_m_m_vhtboatcrew_01','a_m_m_vhttownfolk_01','a_m_o_blwupperclass_01','a_m_o_btchillbilly_01','a_m_o_guatownfolk_01',
  'a_m_o_lagtownfolk_01','a_m_o_sdchinatown_01','a_m_o_sdupperclass_01','a_m_o_waptownfolk_01',
 }
}
