local C,R,P=FrontierLiving,FrontierSocialRules,FrontierSocialStorage
local core=exports.frontier_core
local E='frontier_character:'
local chips,solo,tables,membership,races,range,leaders,last,results={},{},{},{},{},{},{},{},{}
local function cid(src)return core:GetPlayerCharacterId(src)end
local function check(ok,msg)if not ok then error(msg,0)end;return ok end
local function now()return os.time()end
local house,pending,ready,busy=5000,{},false,false
local persisted,exchanging,retryAt={},{},{}
local tournaments={}
local roundSerial=0
local function roundId()roundSerial=roundSerial+1;return tostring(now())..':'..tostring(GetGameTimer())..':'..tostring(roundSerial)..':'..tostring(math.random(100000,999999))end
local npcRounds,npcTableRounds={},{}
local gamingLedger,gamePayouts={},{}
local visitRecorded={}
local function balance(id)return chips[id] or 0 end
local function credit(id,n)chips[id]=balance(id)+n end
local function state()return {chips=chips,house=house,pending=pending,solo=solo,tables=tables,membership=membership,races=races,range=range,tournaments=tournaments,npcRounds=npcRounds,npcTableRounds=npcTableRounds,gamingLedger=gamingLedger,gamePayouts=gamePayouts}end
local function restore(s)chips=s.chips or {};house=s.house or 0;pending=s.pending or {};if pending.key then pending={[pending.owner]=pending}end;solo=s.solo or {};tables=s.tables or {};membership=s.membership or {};races=s.races or {};range=s.range or {};tournaments=s.tournaments or {};npcRounds=s.npcRounds or {};npcTableRounds=s.npcTableRounds or {};gamingLedger=s.gamingLedger or {};gamePayouts=s.gamePayouts or {} end
local function save()
 local nextParts=P.project(state())
 local delta=P.delta(persisted,nextParts)
 if #delta==0 then return end
 local stm={}
 for _,v in ipairs(delta)do
  if v.delete then stm[#stm+1]={query='DELETE FROM frontier_social_parts WHERE part_key=?',values={v.key}}
  else stm[#stm+1]={query='INSERT INTO frontier_social_parts(part_key,payload) VALUES(?,?) ON DUPLICATE KEY UPDATE payload=VALUES(payload)',values={v.key,json.encode(v.value)}}end
 end
 assert(MySQL.transaction.await(stm),'Social persistence unavailable')
 persisted=nextParts
end
local function transact(fn)
 if not ready or busy then return false,'Social desk busy or unavailable.'end
 busy=true;local before=json.encode(state());local ok,result=pcall(fn)
 if not ok then restore(json.decode(before));busy=false;return false,tostring(result)end
 local saved,err=pcall(save);busy=false
 if not saved then ready=false;print('[frontier_social] Persistence uncertain; restart resource: '..tostring(err));return false,'Storage unavailable. Do not retry until resource is restarted.'end
 return true,result
end
-- The economy debit/credit can yield without holding the game-state lock.
-- A pending receipt blocks another exchange by that owner only.
local function exchangeFinish(id)
 local p=pending[id]
 if not ready or not p or exchanging[id] then return false,'Exchange pending; retry later.'end
 exchanging[id]=true
 local ran,ok,why=pcall(function()return exports.frontier_economy:SocialExchange(p.key)end)
 exchanging[id]=nil
 if not ran then retryAt[id]=now()+10;return false,'Exchange pending; retry later.'end
 local definite=why=='insufficient_funds' or why=='insufficient_balance' or why=='balance_limit'
 if not ok and not definite then retryAt[id]=now()+10;return false,'Exchange pending; retry later.'end
 local saved,issue=transact(function()
  check(pending[id] and pending[id].key==p.key,'Exchange changed.')
  if ok and p.kind=='buy' or not ok and p.kind=='sell'then credit(id,p.amount)end
  pending[id]=nil
 end)
 if not saved then retryAt[id]=now()+3;return false,issue end
 retryAt[id]=nil
 if not ok then return false,'Not enough cash or balance limit.'end
 return true
end
local function gamingIncome(site,owner,fee,npc,guests)
 local tableId=type(site)=='string' and site:match('^plot_(.+)$')
 if not tableId or not owner or fee<=0 then return end
 local day=math.floor(now()/86400);local k=tableId..':'..owner
 local v=gamingLedger[k] or {tableId=tableId,owner=owner,npcChips=0,playerChips=0,npcRounds=0,playerRounds=0,day=day,today=0}
 if v.day~=day then v.day=day;v.today=0 end
 if npc then v.npcChips=v.npcChips+fee;v.npcRounds=v.npcRounds+1;v.npcGuests=(v.npcGuests or 0)+(guests or 0) else v.playerChips=v.playerChips+fee;v.playerRounds=v.playerRounds+1 end
 v.today=v.today+fee;gamingLedger[k]=v
end
local function gamingCredit(owner,fee)
 if fee<=0 then return end
 local company=owner and owner:match('^company:([a-f0-9]+)$')
 if company then gamePayouts[roundId()]={company=company,amount=fee}
 else credit(owner,fee)end
end
local function commission(pot,owner,site)
 local fee=math.floor(pot*.05);if fee>0 then if owner then gamingCredit(owner,fee);gamingIncome(site,owner,fee,false)else house=house+fee end end;return pot-fee
end
local function stake(id,n)check(R.validStake(n),'Stake must be 1–25 chips.');check(balance(id)>=n,'Not enough play chips.');chips[id]=balance(id)-n;return n end
local function venue(src,resolve)
 local member=membership[cid(src)]
 if GetResourceState('frontier_property')=='started'then
  local preferred=member and member:match('^plot_(.+)$')
  local ok,v=pcall(function()return exports.frontier_property:NearbySocialTable(src,preferred)end)
  if ok and v then
   local owner=v.owner
   if resolve and v.venue and GetResourceState('frontier_business')=='started'then
    local registered,recipient=exports.frontier_business:VenueGamingRecipient(v.sid,v.venue)
    if registered then owner=recipient else owner=nil end
   end
   return 'plot_'..v.id,v.name,owner
  end
 end
 local id,p=C.near(src,C.saloons);if id then return 'town_'..id,p.name end
 local _,tablePoint=C.near(src,C.tables,1.6);if tablePoint then return 'town_'..tablePoint.town,C.saloons[tablePoint.town].name end
end
local function playerName(src)local p=core:GetPlayer(src);return p and p.name or 'Player'end
local function live(src,id,site)local at=venue(src);return cid(src)==id and at==site end
local function blackjackFinish(id,s)
 local p=R.blackjack(s.hand);while R.blackjack(s.dealer)<17 and p<=21 do s.dealer[#s.dealer+1]=table.remove(s.deck)end
 local d=R.blackjack(s.dealer);local outcome='lose'
 if p<=21 and (d>21 or p>d)then credit(id,s.stake*2);outcome='win'
 elseif p<=21 and p==d then credit(id,s.stake);house=house+s.stake;outcome='draw'
 else house=house+s.stake*2;if s.owner then local fee=math.floor(s.stake*.10);house=house-fee;gamingCredit(s.owner,fee);gamingIncome(s.site,s.owner,fee,false)end end
 s.done=true;s.outcome=outcome;s.untilAt=now()+45
end
local function settleTable(t)
 local top,winners=nil,{}
 for id,p in pairs(t.players)do
  if not p.folded then
   local score=t.kind=='poker' and R.poker(p.hand) or {p.roll}
   local c=top and R.compare(score,top) or 1
   if c>0 then top=score;winners={id}elseif c==0 then winners[#winners+1]=id end
  end
 end
 t.payouts={}
 if #winners==0 then for id in pairs(t.players)do credit(id,t.stake);t.payouts[id]=t.stake end
 else
  t.payouts=R.split(commission(t.pot,t.owner,t.site),winners)
  for id,n in pairs(t.payouts)do credit(id,n)end
 end
 t.state='done';t.winners=winners;t.untilAt=now()+45
 for id,p in pairs(t.players)do
  local won=false;for _,w in ipairs(winners)do if w==id then won=true end end
  results[id]={kind=t.kind,mode='multiplayer',site=t.site,outcome=won and 'win' or #winners==0 and 'draw' or 'lose'}
 end
end
local function finishIfReady(t)
 if t.state~='draw'then return end
 for _,p in pairs(t.players)do if not p.folded and not p.drawn then return end end
 settleTable(t)
end
local function removeMember(id,t,refund,deferSettlement)
 local p=t.players[id];if not p then return end
 if refund then credit(id,t.stake);t.pot=t.pot-t.stake;t.players[id]=nil
 else p.folded=true;p.drawn=true end
 if membership[id]==t.site then membership[id]=nil end
 if t.state=='draw' and not deferSettlement then finishIfReady(t)end
 if t.host==id then for k,v in pairs(t.players)do if not v.folded then t.host=k;break end end end
 if t.state=='lobby' and not next(t.players)then tables[t.site]=nil end
end
local function startTable(t)
 local n=0;for _ in pairs(t.players)do n=n+1 end;check(n>=2,'At least two players required.')
 for id,p in pairs(t.players)do check(live(p.src,id,t.site),'A player left the table.')end
 if t.kind=='dice'then for _,p in pairs(t.players)do p.dice={math.random(1,6),math.random(1,6)};p.roll=p.dice[1]+p.dice[2]end;settleTable(t);return end
 t.deck=R.deck();t.state='draw';t.untilAt=now()+45
 for _,p in pairs(t.players)do p.hand=R.deal(t.deck,5);p.drawn=false end
end
local raceNames={'Dusty Trail','Silver Star','Black Thunder','Golden Dawn'}
local function raceFor(site)
 local t=races[site]
 if not t then t={site=site,ends=now()+30,bets={},pot=0};races[site]=t end
 return t
end
local function finishRace(t)
 t.winner=math.random(1,4);t.state='done';t.ends=now()+15
 local winning=0;for _,b in pairs(t.bets)do if b.horse==t.winner then winning=winning+b.amount end end
 -- Pool only, no money creation from multiplayer betting.
 if winning>0 then local pot=commission(t.pot,t.owner,t.site);local paid=0;for id,b in pairs(t.bets)do if b.horse==t.winner then local n=math.floor(pot*b.amount/winning);credit(id,n);paid=paid+n end end;house=house+pot-paid
 else for id,b in pairs(t.bets)do credit(id,b.amount)end end
end
function C.social(src,id)
 local site,name=venue(src);local out={venue=site,name=name,chips=balance(id),cashReady=ready and not pending[id],exchangePending=pending[id]~=nil,now=now(),result=results[id] and results[id].site==site and results[id] or nil,leaders=leaders[site]or {}}
 if not site then return out end
 if FrontierQuestRecord and (not visitRecorded[id] or now()-visitRecorded[id]>=60) then
  visitRecorded[id]=now();FrontierQuestRecord(id,'saloon_visit')
 end
 local s=solo[id];if s and s.site==site then
  out.blackjack={hand=s.hand,dealer=s.done and s.dealer or {s.dealer[1]},value=R.blackjack(s.hand),done=s.done,outcome=s.outcome,stake=s.stake}
 end
 local t=tables[site]
 if t then
  local me=t.players[id];local people={}
  for k,p in pairs(t.players)do people[#people+1]={slot=p.slot or 0,name=p.name,ready=p.drawn,host=k==t.host,me=k==id,folded=p.folded,roll=t.state=='done' and p.roll or nil,dice=t.state=='done' and p.dice or nil,rank=t.state=='done' and not p.folded and p.hand and R.poker(p.hand)[1] or nil,hand=t.state=='done' and not p.folded and p.hand or nil,winner=t.state=='done' and (function()for _,w in ipairs(t.winners or {})do if w==k then return true end end;return false end)()or nil}end
  table.sort(people,function(a,b)if a.host~=b.host then return a.host end;if a.name~=b.name then return a.name<b.name end;return a.slot<b.slot end)
  out.table={id=t.id,kind=t.kind,state=t.state,stake=t.stake,pot=t.pot,people=people,joined=me~=nil and not me.folded,host=t.host==id,payout=t.state=='done' and t.payouts and t.payouts[id] or nil,hand=me and not me.folded and me.hand or nil,drawn=me and me.drawn,rank=me and me.hand and R.poker(me.hand)[1] or nil,ends=t.untilAt}
 end
 local race=raceFor(site);out.race={names=raceNames,ends=race.ends,winner=race.winner,pot=race.pot,bet=race.bets[id]}
 local trial=range[id];if trial and trial.site==site then local c=({easy={5,.065},normal={7,.047},hard={10,.034},expert={10,.025}})[trial.difficulty] or {7,.047};out.range={round=trial.round,count=c[1],radius=c[2],x=trial.x,y=trial.y,token=trial.token,score=trial.score,hits=trial.hits,accuracy=trial.hits>0 and math.floor(100*trial.accuracy/trial.hits)or 0,misses=trial.misses,npcs=trial.npcs,wait=math.max(0,trial.start-GetGameTimer()),window=math.max(0,trial.ends-GetGameTimer()),done=trial.done,difficulty=trial.difficulty,paid=trial.tournament~=nil}end
 local v=tournaments[site];if v then local players={};for _,p in pairs(v.players)do players[#players+1]={name=p.name,score=p.score,completed=p.completed}end;out.tournament={entry=v.entry,pot=v.pot,ends=v.ends,difficulty=v.difficulty,done=v.done,refunded=v.refunded,players=players}end
 out.paidTargets=C.paidTargets==true
 if trial then out.leaders=leaders[site..':'..trial.difficulty] or {} end
 return out
end
local difficulties={easy={count=5,r=.065,ms=3000},normal={count=7,r=.047,ms=2300},hard={count=10,r=.034,ms=1700},expert={count=10,r=.025,ms=1300}}
local function nextTarget(t,delay)
 local c=difficulties[t.difficulty]
 t.x=math.random(90,910)/1000;t.y=math.random(120,880)/1000
 t.token=math.random(10000000,99999999)
 t.start=GetGameTimer()+delay;t.ends=t.start+c.ms
end
local function finishTarget(id,t)
 if t.done then return end
 t.done=true;t.finished=now()
 local boardKey=t.site..':'..t.difficulty
 local board=leaders[boardKey]or {};leaders[boardKey]=board
 board[#board+1]={name=t.name,score=t.score};table.sort(board,function(a,b)return a.score>b.score end)
 while #board>10 do table.remove(board)end
 if t.tournament then
  local v=tournaments[t.site];if v and v.id==t.tournament and v.players[id]then v.players[id].score=t.score;v.players[id].completed=true end
 end
end
local function advance(id,t)
 t.round=t.round+1
 if t.round>difficulties[t.difficulty].count then finishTarget(id,t)else nextTarget(t,250)end
end
local function finishTournament(v)
 local winners,high={},-1;local completed=0
 for id,p in pairs(v.players)do if p.completed then completed=completed+1;if p.score>high then high=p.score;winners={id}elseif p.score==high then winners[#winners+1]=id end end end
 if completed<2 then for id in pairs(v.players)do credit(id,v.entry)end;v.refunded=true
 else for id,n in pairs(R.split(commission(v.pot,v.owner,v.site),winners))do credit(id,n)end end
 v.done=true;v.high=high;v.winners=winners;v.ends=now()+30
end
local function action(src,id,d,site,owner)
 local op=d.op
 if op=='join' or op=='startTable' or op=='draw' or op=='leave' then
  local current=check(tables[site],'Table unavailable.')
  check(type(d.round)=='string' and d.round==current.id,'Round changed. Refresh the table.')
  if op~='leave' then check(now()<current.untilAt,'Round expired. Refresh the table.')end
 end
 local s=solo[id]
 if op=='buyChips' or op=='sellChips'then
  check(not pending[id],'An exchange is still pending.')
  local n=d.amount;check(type(n)=='number' and n%1==0 and n>=1 and n<=10000,'Exchange must be 1–10000 chips.')
  if op=='sellChips'then check(balance(id)>=n,'Not enough chips.');chips[id]=balance(id)-n end
  local key=FrontierState and FrontierState.uuid() or MySQL.scalar.await('SELECT UUID()')
  check(type(key)=='string','Exchange ID unavailable.')
  pending[id]={key=key,owner=id,amount=n,kind=op=='buyChips' and 'buy' or 'sell'}
  return
 elseif op=='blackjack'then
  check(not membership[id] and (not s or s.done),'Finish your current game first.')
  check(R.validStake(d.stake) and house>=d.stake,'House reserve too low.');local n=stake(id,d.stake);house=house-n;local deck=R.deck()
  s={site=site,owner=owner,deck=deck,hand=R.deal(deck,2),dealer=R.deal(deck,2),stake=n,untilAt=now()+60};solo[id]=s
  if R.blackjack(s.hand)==21 or R.blackjack(s.dealer)==21 then blackjackFinish(id,s)end
 elseif op=='hit' or op=='stand'then
  check(s and s.site==site and not s.done,'No active blackjack hand.')
  if op=='hit'then s.hand[#s.hand+1]=table.remove(s.deck);if R.blackjack(s.hand)>=21 then blackjackFinish(id,s)end
  else blackjackFinish(id,s)end
 elseif op=='diceNPC'then
  check(not membership[id] and (not s or s.done),'Finish your current game first.')
  check(R.validStake(d.stake) and house>=d.stake,'House reserve too low.');local n=stake(id,d.stake);local a,b,c,e=math.random(1,6),math.random(1,6),math.random(1,6),math.random(1,6);local you,npc=a+b,c+e
  if you>npc then house=house-n;credit(id,n*2)elseif you==npc then credit(id,n)else local fee=owner and math.floor(n*.10)or 0;house=house+n-fee;if fee>0 then gamingCredit(owner,fee);gamingIncome(site,owner,fee,false)end end;results[id]={kind='dice',mode='npc',site=site,outcome=you>npc and 'win' or you==npc and 'draw' or 'lose',you=you,npc=npc,yourDice={a,b},houseDice={c,e}}
 elseif op=='createTable'then
  check(not membership[id] and (not s or s.done),'Finish your current game first.')
  check(not tables[site] and (d.kind=='poker'or d.kind=='dice'),'Table unavailable.')
  local n=stake(id,d.stake);tables[site]={id=roundId(),site=site,owner=owner,kind=d.kind,state='lobby',stake=n,pot=n,host=id,players={[id]={name=playerName(src),src=src,slot=1}},nextSlot=1,untilAt=now()+120};membership[id]=site
 elseif op=='join'then
  local t=check(tables[site],'Table unavailable.')
  check(t.state=='lobby' and not membership[id] and (not s or s.done),'Table unavailable.')
  local n=0;for _ in pairs(t.players)do n=n+1 end;check(n<4,'Table is full.')
  stake(id,t.stake);t.pot=t.pot+t.stake;t.nextSlot=(t.nextSlot or 1)+1;t.players[id]={name=playerName(src),src=src,slot=t.nextSlot};membership[id]=site
 elseif op=='startTable'then local t=check(tables[site],'Table unavailable.');check(t.host==id and t.state=='lobby','Only the host can start.');startTable(t)
 elseif op=='draw'then
  local t=check(tables[site],'Table unavailable.');local p=t.players[id]
  check(membership[id]==site and t.state=='draw' and p and not p.drawn and not p.folded and R.validDraw(d.indices),'Invalid draw.')
  for _,i in ipairs(d.indices)do p.hand[i]=table.remove(t.deck)end;p.drawn=true;finishIfReady(t)
 elseif op=='leave'then
  local t=check(tables[site],'Table unavailable.');check(membership[id]==site and t.players[id] and not t.players[id].folded,'Not at this table.')
  if t.state=='done'then membership[id]=nil;t.players[id]=nil;if not next(t.players)then tables[site]=nil end
  else removeMember(id,t,t.state=='lobby')end
 elseif op=='bet'then
  local t=raceFor(site);t.owner=owner;check(not t.state and now()<t.ends and not t.bets[id],'Betting is closed or you already bet.')
  check(type(d.horse)=='number'and d.horse%1==0 and raceNames[d.horse],'Invalid entrant.')
  local n=stake(id,d.stake);t.bets[id]={horse=d.horse,amount=n};t.pot=t.pot+n
 elseif op=='rangeStart'then
  check(not range[id] or range[id].done,'Trial already active.')
  local difficulty=d.difficulty or 'normal';local c=check(difficulties[difficulty],'Invalid difficulty.')
  local tournament
  if d.paid==true then
   check(C.paidTargets==true,'Paid competitions are disabled.')
   local v=tournaments[site]
   if not v then v={site=site,id=tostring(now())..':'..site,ends=now()+120,entry=25,players={},pot=0,owner=owner,difficulty=difficulty};tournaments[site]=v end
   check(not v.done and now()+30<v.ends and v.difficulty==difficulty and not v.players[id],'Tournament unavailable. Check difficulty and remaining time.')
   stake(id,v.entry);v.pot=v.pot+v.entry;v.players[id]={name=playerName(src)};tournament=v.id
  end
  local t={site=site,round=1,score=0,hits=0,accuracy=0,misses=0,name=playerName(src),difficulty=difficulty,tournament=tournament}
  t.npcs={}
  for i,name in ipairs({'Amos Reed','Clara Finch','Silas Webb','Nell Harper'})do
   t.npcs[i]={name=name,score=math.floor(c.count*(math.random(42,75)+i*2)),npc=true}
  end
  range[id]=t;nextTarget(t,5000)
 elseif op=='rangeHit' or op=='rangeMiss'then
  local t=check(range[id],'No active trial.');check(t.site==site and not t.done and d.token==t.token,'Trial unavailable.')
  local ms=GetGameTimer();check(ms>=t.start and ms<=t.ends+100,'Target not active.')
  if op=='rangeHit'then
   check(type(d.x)=='number'and type(d.y)=='number'and d.x==d.x and d.y==d.y and d.x>=0 and d.x<=1 and d.y>=0 and d.y<=1,'Invalid target position.')
   local c=difficulties[t.difficulty];local dist=math.sqrt((d.x-t.x)^2+((d.y-t.y)*.6)^2)/c.r
   if dist<=1 then local accuracy=math.max(0,1-dist);local speed=math.max(0,1-(ms-t.start)/c.ms)
    t.score=t.score+math.floor(60*accuracy+40*speed);t.hits=t.hits+1;t.accuracy=t.accuracy+accuracy
   else t.misses=t.misses+1 end
  else t.misses=t.misses+1 end
  advance(id,t)
 else error('Unknown action.',0)end
end
RegisterNetEvent(E..'socialAction',function(seq,d)
 local src=source;local id=cid(src);if not id or type(seq)~='number'or type(d)~='table'then return end
 local t=GetGameTimer();if last[src] and t-last[src]<180 then TriggerClientEvent(E..'socialResult',src,seq,false,'Slow down.');return end;last[src]=t
 if d.op=='snapshot' then
  if ready and not busy then TriggerClientEvent(E..'socialResult',src,seq,true,C.social(src,id))else TriggerClientEvent(E..'socialResult',src,seq,false,'Social desk busy or unavailable.')end
  return
 end
 local ok,result=transact(function()
  local site,name,owner=venue(src,true);check(site,'Visit a saloon or card table.')
  action(src,id,d,site,owner)
  return C.social(src,id)
 end)
 if ok and (d.op=='buyChips' or d.op=='sellChips')then
  -- Persist the intent before touching cash; on uncertain outcome recovery replays the same key.
  local ex,why=exchangeFinish(id)
  if not ex then ok=false;result=why else result=C.social(src,id)end
 end
 if cid(src)==id then TriggerClientEvent(E..'socialResult',src,seq,ok,result)end
 if ok and d.op=='rangeStart' and d.paid~=true and FrontierQuestRecord then FrontierQuestRecord(id,'range_practice') end
end)
AddEventHandler('playerDropped',function()last[source]=nil;local id=cid(source);if id then visitRecorded[id]=nil end end)
MySQL.ready(function()
 local ok,err=pcall(function()
  MySQL.query.await([[CREATE TABLE IF NOT EXISTS frontier_social_state(id TINYINT PRIMARY KEY,payload LONGTEXT NOT NULL) ENGINE=InnoDB]])
  MySQL.query.await([[CREATE TABLE IF NOT EXISTS frontier_social_parts(
   part_key VARCHAR(190) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin PRIMARY KEY,
   payload LONGTEXT NOT NULL
  ) ENGINE=InnoDB]])
  local rows=assert(MySQL.query.await('SELECT part_key,payload FROM frontier_social_parts'))
  for _,row in ipairs(rows)do persisted[row.part_key]=assert(json.decode(row.payload),'Invalid social storage JSON')end
  if persisted.version then
   restore(P.recover(persisted))
  else
   assert(not next(persisted),'Incomplete social storage migration')
   local legacy=MySQL.scalar.await('SELECT payload FROM frontier_social_state WHERE id=1')
   if legacy then restore(assert(json.decode(legacy),'Invalid legacy social JSON'))end
   restore(P.recover(P.project(state())))
  end
  -- Migration/refunds and removal of escrow are committed together.
  -- The old row is retained only as a migration backup; never read it again.
  save();ready=true
 end)
 if not ok then print('[frontier_social] Init failed: '..tostring(err))end
end)
CreateThread(function()
 while true do
  Wait(1000)
  if ready and not busy then
  local dirty=false
  local t=now()
  for id,at in pairs(visitRecorded)do if t-at>=120 then visitRecorded[id]=nil end end
  -- Only persist when timers actually mutate a round.
  local due=false
  for _,v in pairs(solo)do if v.untilAt<=t then due=true;break end end
  for site,v in pairs(tables)do if v.untilAt<=t then due=true;break end;if v.state~='done'then for id,p in pairs(v.players)do if not p.folded and not live(p.src,id,site)then due=true;break end end end end
  for site,v in pairs(races)do if v.ends<=t then if not next(v.bets)then races[site]=nil else due=true end end end
  for _,v in pairs(range)do if not v.done and GetGameTimer()>v.ends then due=true;break end end
  for _,v in pairs(tournaments)do if v.ends<=t then due=true;break end end
  if due then transact(function()
  for id,s in pairs(solo)do if s.untilAt<=t then if s.done then solo[id]=nil else blackjackFinish(id,s)end end end
  for site,v in pairs(tables)do
   if v.state~='done'then
    local absent={};for id,p in pairs(v.players)do if not p.folded and not live(p.src,id,site)then absent[#absent+1]=id end end
    for _,id in ipairs(absent)do removeMember(id,v,v.state=='lobby',true)end
    if #absent>0 then finishIfReady(v)end
   end
   if tables[site]==v and v.untilAt<=t then
    if v.state=='lobby'then for id in pairs(v.players)do credit(id,v.stake);if membership[id]==site then membership[id]=nil end end;tables[site]=nil
    elseif v.state=='draw'then for _,p in pairs(v.players)do p.drawn=true end;settleTable(v)
    else for id in pairs(v.players)do if membership[id]==site then membership[id]=nil end end;tables[site]=nil end
   end
  end
  for site,v in pairs(races)do if v.ends<=t then if v.state=='done'then races[site]=nil else finishRace(v)end end end
  for id,v in pairs(range)do if not v.done and GetGameTimer()>v.ends then v.misses=v.misses+1;advance(id,v)end end
  for site,v in pairs(tournaments)do if v.ends<=t then if v.done then tournaments[site]=nil else finishTournament(v)end end end
  end)end
  end
 end
end)

-- Separate recovery lane: an unavailable cash account cannot freeze every
-- other venue. Bound the retries and never issue a second economic key.
CreateThread(function()
 while true do
  Wait(1500)
  if ready then
   local count=0
   for id in pairs(pending)do
    if not exchanging[id] and (retryAt[id] or 0)<=now()then
     count=count+1;local who=id
     CreateThread(function()exchangeFinish(who)end)
     if count>=2 then break end
    end
   end
  end
 end
end)

AddEventHandler('frontier:performance:collect',function(token)
 local function count(t)local n=0;for _ in pairs(t)do n=n+1 end;return n end
 TriggerEvent('frontier:state:work',token,GetCurrentResourceName(),{['Chip exchanges pending']=count(pending),['Exchange calls active']=count(exchanging),['Social durable commit active']=busy and 1 or 0,['Social storage ready']=ready,['Open social tables']=count(tables)})
end)

-- A group of 2–4 visual NPCs represents a session of several virtual games.
-- Only the property server can schedule it; neither player balance nor house
-- reserve funds these fees. Daily owner demand and table cooldown are durable.
local function activeHumanTable(tableId)
 local site='plot_'..tableId
 if tables[site] and tables[site].state~='done'then return true end
 for _,v in pairs(solo)do if v.site==site and not v.done then return true end end
 return false
end
exports('ActiveVenueTables',function()
 if GetInvokingResource()~='frontier_property' or not ready then return {}end
 local out={}
 for site,t in pairs(tables)do local id=site:match('^plot_(.+)$');if id and t.state~='done'then out[id]=true end end
 for _,v in pairs(solo)do local id=v.site and v.site:match('^plot_(.+)$');if id and not v.done then out[id]=true end end
 return out
end)
local function npcBudget(owner,t)
 local cfg=C.npcGambling;local day=math.floor(t/86400);local previous=npcRounds[owner]
 local used=previous and previous.day==day and previous.paid or 0
 return math.max(0,cfg.dailyCap-used),day,used
end
exports('NpcVenueBudget',function(owner)
 if GetInvokingResource()~='frontier_property' or not ready or type(owner)~='string' or not C.npcGambling then return nil end
 local remaining=npcBudget(owner,now())
 local v=npcRounds[owner];local day=math.floor(now()/86400)
 return {remaining=remaining,limit=C.npcGambling.dailyCap,premiumRemaining=2000-(v and v.day==day and (v.vipPaid or 0)or 0),premiumLimit=2000}
end)
exports('NpcVenueRound',function(owner,venueId,tableId,patrons,quality,reputation)
 if GetInvokingResource()~='frontier_property' or type(owner)~='string' or #owner<1 or #owner>60 or type(venueId)~='string' or #venueId>48 or type(tableId)~='string' or #tableId<1 or #tableId>38 or type(patrons)~='number' or patrons%1~=0 or patrons<2 or patrons>4 or type(quality)~='number' or quality~=quality or quality<0 or quality>100 then return false,'Denied' end
 local cfg=C.npcGambling;local t=now()
 return transact(function()
  check(not activeHumanTable(tableId),'Player table occupied')
  local previous=npcTableRounds[tableId]
  check(not previous or previous.at+cfg.interval<=t,'NPC table cooldown')
  local remaining,day,used=npcBudget(owner,t)
  local hands=cfg.minHands+math.floor((cfg.maxHands-cfg.minHands)*quality/100)
  local fee=math.floor(patrons*hands*cfg.stake*cfg.feePercent/100)
  check(fee>0 and remaining>=fee,'NPC daily budget reached')
  -- Virtual patron spending is generated only for a valid group. Unlimited
  -- client requests, restarting, and moving chairs cannot mint more fees.
  local prev=npcRounds[owner]or {}
  local vipAt, vipPaid=prev.vipAt or 0,prev.day==day and (prev.vipPaid or 0)or 0
  local profile,bonus='regular',0
  local rep=math.max(0,math.min(100,tonumber(reputation)or 0))
  if t>=vipAt and rep>=12 and quality>=35 and vipPaid<2000 then
   local roll=math.random(1,1000)
   if rep>=65 and quality>=80 and roll<=8 then profile,bonus='vip',math.random(1000,2000)
   elseif rep>=35 and quality>=65 and roll<=35 then profile,bonus='high_roller',math.random(500,1000)
   elseif roll<=120 then profile,bonus='wealthy',math.random(250,600)end
   bonus=math.min(bonus,2000-vipPaid)
   if bonus>0 then vipAt=t+(profile=='vip' and 10800 or profile=='high_roller' and 5400 or 2700)end
  end
  gamingCredit(owner,fee+bonus);gamingIncome('plot_'..tableId,owner,fee+bonus,true,patrons)
  if bonus>0 then local key=tableId..':'..owner;gamingLedger[key].vipVisits=(gamingLedger[key].vipVisits or 0)+1 end
  npcRounds[owner]={day=day,slot=t,paid=used+fee,vipAt=vipAt,vipPaid=vipPaid+bonus}
  npcTableRounds[tableId]={at=t}
  for id,v in pairs(npcRounds)do if v.day<day-2 then npcRounds[id]=nil end end
  for id,v in pairs(npcTableRounds)do if v.at<t-172800 then npcTableRounds[id]=nil end end
  return {slot=t,nextAt=t+cfg.interval,commission=fee+bonus,patrons=patrons,hands=hands,remaining=remaining-fee,profile=profile,bonus=bonus}
 end)
end)

exports('VenueGamingLedger',function(ids,recipient)
 if GetInvokingResource()~='frontier_business' or not ready or type(ids)~='table'then return {}end
 local wanted={};for i,id in ipairs(ids)do if i>128 then break end;if type(id)=='string'then wanted[id]=true end end
 local out={};local day=math.floor(now()/86400)
 for _,v in pairs(gamingLedger)do if wanted[v.tableId] and (not recipient or v.owner==recipient)then
  local t=out[v.tableId] or {tableId=v.tableId,npcChips=0,playerChips=0,npcRounds=0,npcGuests=0,playerRounds=0,today=0}
  for _,k in ipairs({'npcChips','playerChips','npcRounds','playerRounds'})do t[k]=t[k]+v[k]end
  t.npcGuests=t.npcGuests+(v.npcGuests or 0);t.vipVisits=(t.vipVisits or 0)+(v.vipVisits or 0);if v.day==day then t.today=t.today+v.today end;out[v.tableId]=t
 end end
 return out
end)

-- Retry immutable company credits; deletion and ledger are independent of
-- wallet settlement. The economy operation key makes crash recovery safe.
CreateThread(function()
 local retry={}
 while true do
  Wait(5000)
  if ready and GetResourceState('frontier_business')=='started'then
   local count=0
   for key in pairs(gamePayouts)do
    if count>=5 then break end
    if (retry[key]or 0)<=now()then
     count=count+1
     local ran,ok=pcall(function()return exports.frontier_business:PayVenueGaming(key)end)
     if ran and ok then
      local saved=transact(function()gamePayouts[key]=nil end)
      if saved then retry[key]=nil else retry[key]=now()+5 end
     else retry[key]=now()+60 end
    end
   end
  end
 end
end)
