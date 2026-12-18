-- All money is integer cents. Gameplay prices are configurable, not historical claims.
FrontierHospitalConfig={
 hourlyFunding=5000,initialFunding=10000,fundingInterval=3600,invoiceDueSeconds=86400,
 reach=3.0,spawnDistance=65.0,policeAce='frontier.medical.police',maxIssuePerHour=60,salarySeconds=600,salaryMinor=50,
 stations={
  valentine={name='Valentine Krankenhaus',x=-288.82,y=808.44,z=119.43,clerkZ=118.98,heading=90,model='U_M_M_VALDOCTOR_01'},
  strawberry={name='Strawberry Krankenhaus',x=-1807.87,y=-430.77,z=158.83,heading=90,model='U_M_M_VALDOCTOR_01'},
  saint_denis={name='Saint Denis Krankenhaus',x=2721.29,y=-1233.11,z=50.37,heading=90,model='U_M_M_NBXDOCTOR_01'}
 },
 supplies={
  bread={label='Brot',price=20,max=5},apple={label='Apfel',price=15,max=5},water={label='Trinkwasser',price=15,max=5},cooked_meat={label='Gekochtes Fleisch',price=40,max=3},
  medical_tourniquet={label='Tourniquet',price=65,max=6},
  bandage={label='Verband',price=25,max=30},splint={label='Einfache Schiene',price=50,max=10},tonic={label='Schmerzmittel',price=75,max=10},
  stethoscope={label='Stethoskop',price=250,max=1},thermometer={label='Thermometer',price=125,max=1},surgical_kit={label='Chirurgische Instrumente',price=500,max=1},
  surgical_supplies={label='Chirurgisches Material',price=100,max=25},suture_kit={label='Nahtset',price=75,max=15},antiseptic={label='Desinfektionsmittel',price=50,max=15},
  medical_splint={label='Medizinische Schiene',price=100,max=10},morphine={label='Morphin',price=150,max=15},saline_solution={label='Kochsalzlösung',price=125,max=15}
 },
 kits={
  rations={label='Dienstverpflegung',items={bread=3,water=3,apple=2,cooked_meat=1}},
  standard={label='Standard-Medizinkoffer',items={bandage=5,splint=2,tonic=2,stethoscope=1,thermometer=1}},
  surgical={label='Chirurgieset',items={surgical_kit=1,surgical_supplies=5,suture_kit=3,antiseptic=3,medical_splint=2}},
  medication={label='Medikamentenset',items={morphine=3,saline_solution=3}}
 },
 fees={
  tourniquet={label='Tourniquet applied',price=80},untourniquet={label='Tourniquet removed and dressed',price=75},
  resuscitate={label='Bewusstsein wiederhergestellt',price=300},
  bandage={label='Bandage applied',price=75},splint={label='Basic fracture stabilisation',price=100},tonic={label='Pain tonic administered',price=125},
  disinfect={label='Wound cleaning',price=100},extract={label='Foreign object removal',price=500},haemostasis={label='Internal bleeding control',price=400},
  repair={label='Organ injury treatment',price=600},suture={label='Deep wound closure',price=200},realign={label='Fracture realignment',price=300},
  morphine={label='Morphine administered',price=250},saline={label='Circulatory support',price=225}
 }
}
