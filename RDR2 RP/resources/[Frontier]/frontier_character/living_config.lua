FrontierLiving={
 -- Postal service shares the National Bank clerk instead of spawning a
 -- second NPC. These are the existing bank interaction coordinates.
 desks={
 valentine={name='Valentine Post Office',x=-308.02,y=773.82,z=116.7},
 blackwater={name='Blackwater Post Office',x=-813.18,y=-1277.60,z=43.68},
 saintdenis={name='Saint Denis Post Office',x=2644.08,y=-1292.21,z=52.29},
 rhodes={name='Rhodes Post Office',x=1294.14,y=-1303.06,z=77.04}},
 saloons={
 valentine={name='Valentine Saloon',x=-313.8,y=805.1,z=118.98},
 rhodes={name='Rhodes Saloon',x=1341.2,y=-1374.9,z=80.5},
 blackwater={name='Blackwater Saloon',x=-813.7,y=-1317.7,z=43.9},
 saintdenis={name='Saint Denis Saloon',x=2635.1,y=-1225.5,z=53.4}},
 reach=5,letterFee=10,telegramFee=35,letterDelay=300,maxLetter=2000,maxTelegram=160
}
-- Configured table offsets relative to the existing saloon service point.
-- Validate against streamed interior furniture in the live game before public use.
FrontierLiving.tables={}
for id,p in pairs(FrontierLiving.saloons)do
 for kind,v in pairs({poker={-2,1.5,'Poker table'},dice={2,1.5,'Dice table'},blackjack={-2,-1.5,'Blackjack table'},race={2,-1.5,'Betting counter'},target={0,3.8,'Target competition'},cashier={0,-3.8,'Chip cashier'}})do
  FrontierLiving.tables[id..'_'..kind]={town=id,kind=kind,name=v[3],x=p.x+v[1],y=p.y+v[2],z=p.z}
 end
end

-- Paid pool contests can be enabled by staff after live anti-cheat testing.
FrontierLiving.paidTargets=false

-- Simulated patron sessions pay a bounded service commission; actual player
-- stakes and winnings continue using their original separate house reserve.
FrontierLiving.npcGambling={interval=150,dailyCap=3500,stake=20,minHands=8,maxHands=12,feePercent=5}
