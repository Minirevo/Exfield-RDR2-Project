SheriffCrimeConfig={
 thresholds={10,25,60,120,200},bounties={0,350,1200,3000,7500},
 offences={
 pickpocket={label='Pickpocketing',points=10},theft={label='Repeated theft',points=15},assault={label='Assault',points=20},horse_theft={label='Horse theft',points=25},wagon_theft={label='Wagon theft',points=30},
 store_robbery={label='Store robbery',points=40},major_robbery={label='Major robbery',points=60},escape={label='Escape from custody',points=40},bank_robbery={label='Bank robbery',points=75},murder={label='Murder',points=80},officer_attack={label='Killing a law officer',points=100}},
 minorExpiry=1800,pickCooldown=90,reach=2.2,witnessRange=12,roundMs=1800,rounds=2,baseWidth=230,leadMs=1000,latencyMs=180,
 loot={{item='outlaw_tobacco',weight=55},{item='outlaw_letters',weight=26},{item='outlaw_jewels',weight=16},{item='outlaw_bonds',weight=3}},
 -- Fallback only if the server does not expose IsPedHuman. Keep script NPCs excluded by population type.
 humanModels={'A_M_M_VALTOWNFOLK_01','A_F_M_VALTOWNFOLK_01','A_M_M_RHDTOWNFOLK_01','A_F_M_RHDTOWNFOLK_01','A_M_M_BLWTOWNFOLK_01','A_F_M_BLWTOWNFOLK_01','A_M_M_STRTOWNFOLK_01','A_F_M_STRTOWNFOLK_01','A_M_M_ASBTOWNFOLK_01','A_M_M_ASBMINER_01','A_M_M_VALFARMER_01','A_M_M_SDCHINATOWN_01','A_M_M_SDUPPERCLASS_01','A_F_M_SDUPPERCLASS_01','A_M_M_SDDOCKWORKERS_02','A_M_M_SDLOWERCLASS_01','A_F_M_SDLOWERCLASS_01','A_M_M_RANCHER_01','A_M_M_TUMTOWNFOLK_01','A_M_M_ARMTOWNFOLK_01'}
}
