local C,R=FrontierLiving,FrontierSocialRules
local core=exports.frontier_core
local E='frontier_character:'
local chips,solo,tables,membership,races,range,leaders,last,results={},{},{},{},{},{},{},{},{}
local function cid(src)return core:GetPlayerCharacterId(src)end
local function check(ok,msg)if not ok then error(msg,0)end;return ok end
local function now()return os.time()end
local function balance(id)if chips[id]==nil then chips[id]=100 end;return chips[id]end
local function credit(id,n)chips[id]=math.min(10000,balance(id)+n)end
local function stake(id,n)check(R.validStake(n),'Stake must be 1–25 chips.');check(balance(id)>=n,'Not enough play chips.');chips[id]=balance(id)-n;return n end
local function venue(src)
 local id,p=C.near(src,C.saloons);if id then return 'town_'..id,p.name end
 if GetResourceState('frontier_property')=='started'then
  local ok,v=pcall(function()return exports.frontier_property:NearbySocialTable(src)end)
  if ok and v then return 'plot_'..v.id,v.name end
 end
end
local function playerName(src)local p=core:GetPlayer(src);return p and p.name or 'Player'end
local function live(src,id,site)local at=venue(src);return cid(src)==id and at==site end
local function blackjackFinish(id,s)
 local p=R.blackjack(s.hand);while R.blackjack(s.dealer)<17 and p<=21 do s.dealer[#s.dealer+1]=table.remove(s.deck)end
 local d=R.blackjack(s.dealer);local outcome='lose'
 if p<=21 and (d>21 or p>d)then credit(id,s.stake*2);outcome='win'
 elseif p<=21 and p==d then credit(id,s.stake);outcome='draw'end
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
 if #winners==0 then for id in pairs(t.players)do credit(id,t.stake)end
 else
  for id,n in pairs(R.split(t.pot,winners))do credit(id,n)end
 end
 t.state='done';t.winners=winners;t.untilAt=now()+45
 for id,p in pairs(t.players)do
  local won=false;for _,w in ipairs(winners)do if w==id then won=true end end
  results[id]={kind=t.kind,outcome=won and 'win' or #winners==0 and 'draw' or 'lose'}
 end
end
local function finishIfReady(t)
 if t.state~='draw'then return end
 for _,p in pairs(t.players)do if not p.folded and not p.drawn then return end end
 settleTable(t)
end
local function removeMember(id,t,refund)
 local p=t.players[id];if not p then return end
 if refund then credit(id,t.stake);t.pot=t.pot-t.stake;t.players[id]=nil
 else p.folded=true;p.drawn=true end
 membership[id]=nil
 if t.state=='draw'then finishIfReady(t)end
 if t.host==id then for k,v in pairs(t.players)do if not v.folded then t.host=k;break end end end
 if t.state=='lobby' and not next(t.players)then tables[t.site]=nil end
end
local function startTable(t)
 local n=0;for _ in pairs(t.players)do n=n+1 end;check(n>=2,'At least two players required.')
 for id,p in pairs(t.players)do check(live(p.src,id,t.site),'A player left the table.')end
 if t.kind=='dice'then for _,p in pairs(t.players)do p.roll=math.random(1,6)+math.random(1,6)end;settleTable(t);return end
 t.deck=R.deck();t.state='draw';t.untilAt=now()+45
 for _,p in pairs(t.players)do p.hand=R.deal(t.deck,5);p.drawn=false end
end
local raceNames={'Dusty Trail','Silver Star','Black Thunder','Golden Dawn'}
local function raceFor(site)
 local t=races[site]
 if not t then t={ends=now()+30,bets={},pot=0};races[site]=t end
 return t
end
local function finishRace(t)
 t.winner=math.random(1,4);t.state='done';t.ends=now()+15
 local winning=0;for _,b in pairs(t.bets)do if b.horse==t.winner then winning=winning+b.amount end end
 -- Pool only, no money creation from multiplayer betting.
 if winning>0 then for id,b in pairs(t.bets)do if b.horse==t.winner then credit(id,math.floor(t.pot*b.amount/winning))end end
 else for id,b in pairs(t.bets)do credit(id,b.amount)end end
end
function C.social(src,id)
 local site,name=venue(src);local out={venue=site,name=name,chips=balance(id),now=now(),result=results[id],leaders=leaders[site]or {}}
 if not site then return out end
 local s=solo[id];if s and s.site==site then
  out.blackjack={hand=s.hand,dealer=s.done and s.dealer or {s.dealer[1]},value=R.blackjack(s.hand),done=s.done,outcome=s.outcome,stake=s.stake}
 end
 local t=tables[site]
 if t then
  local me=t.players[id];local people={}
  for k,p in pairs(t.players)do people[#people+1]={name=p.name,ready=p.drawn,host=k==t.host,me=k==id,folded=p.folded,roll=t.state=='done' and p.roll or nil,hand=t.state=='done' and not p.folded and p.hand or nil,winner=t.state=='done' and (function()for _,w in ipairs(t.winners or {})do if w==k then return true end end;return false end)()or nil}end
  out.table={kind=t.kind,state=t.state,stake=t.stake,pot=t.pot,people=people,joined=me~=nil and not me.folded,host=t.host==id,hand=me and not me.folded and me.hand or nil,drawn=me and me.drawn,ends=t.untilAt}
 end
 local race=raceFor(site);out.race={names=raceNames,ends=race.ends,winner=race.winner,pot=race.pot,bet=race.bets[id]}
 local trial=range[id];if trial and trial.site==site then out.range={round=trial.round,score=trial.score,wait=math.max(0,trial.start-GetGameTimer()),window=math.max(0,trial.ends-GetGameTimer()),done=trial.done}end
 return out
end
local function action(src,id,d,site)
 local op=d.op
 local s=solo[id]
 if op=='blackjack'then
  check(not membership[id] and (not s or s.done),'Finish your current game first.')
  local n=stake(id,d.stake);local deck=R.deck()
  s={site=site,deck=deck,hand=R.deal(deck,2),dealer=R.deal(deck,2),stake=n,untilAt=now()+60};solo[id]=s
  if R.blackjack(s.hand)==21 or R.blackjack(s.dealer)==21 then blackjackFinish(id,s)end
 elseif op=='hit' or op=='stand'then
  check(s and s.site==site and not s.done,'No active blackjack hand.')
  if op=='hit'then s.hand[#s.hand+1]=table.remove(s.deck);if R.blackjack(s.hand)>=21 then blackjackFinish(id,s)end
  else blackjackFinish(id,s)end
 elseif op=='diceNPC'then
  local n=stake(id,d.stake);local you=math.random(1,6)+math.random(1,6);local npc=math.random(1,6)+math.random(1,6)
  if you>=npc then credit(id,you==npc and n or n*2)end;results[id]={kind='dice',outcome=you>npc and 'win' or you==npc and 'draw' or 'lose',you=you,npc=npc}
 elseif op=='createTable'then
  check(not membership[id] and (not s or s.done),'Finish your current game first.')
  check(not tables[site] and (d.kind=='poker'or d.kind=='dice'),'Table unavailable.')
  local n=stake(id,d.stake);tables[site]={site=site,kind=d.kind,state='lobby',stake=n,pot=n,host=id,players={[id]={name=playerName(src),src=src}},untilAt=now()+120};membership[id]=site
 elseif op=='join'then
  local t=check(tables[site],'Table unavailable.')
  check(t.state=='lobby' and not membership[id] and (not s or s.done),'Table unavailable.')
  local n=0;for _ in pairs(t.players)do n=n+1 end;check(n<4,'Table is full.')
  stake(id,t.stake);t.pot=t.pot+t.stake;t.players[id]={name=playerName(src),src=src};membership[id]=site
 elseif op=='startTable'then local t=check(tables[site],'Table unavailable.');check(t.host==id and t.state=='lobby','Only the host can start.');startTable(t)
 elseif op=='draw'then
  local t=check(tables[site],'Table unavailable.');local p=t.players[id]
  check(t.state=='draw' and p and not p.drawn and not p.folded and R.validDraw(d.indices),'Invalid draw.')
  for _,i in ipairs(d.indices)do p.hand[i]=table.remove(t.deck)end;p.drawn=true;finishIfReady(t)
 elseif op=='leave'then
  local t=check(tables[site],'Table unavailable.');check(t.players[id],'Not at this table.')
  if t.state=='done'then membership[id]=nil;t.players[id]=nil;if not next(t.players)then tables[site]=nil end
  else removeMember(id,t,t.state=='lobby')end
 elseif op=='bet'then
  local t=raceFor(site);check(not t.state and now()<t.ends and not t.bets[id],'Betting is closed or you already bet.')
  check(type(d.horse)=='number'and d.horse%1==0 and raceNames[d.horse],'Invalid entrant.')
  local n=stake(id,d.stake);t.bets[id]={horse=d.horse,amount=n};t.pot=t.pot+n
 elseif op=='rangeStart'then
  check(not range[id] or range[id].done,'Trial already active.')
  -- A free reaction challenge, no client-reported score and no financial prize.
  local at=GetGameTimer()+math.random(1800,3500);range[id]={site=site,round=1,score=0,start=at,ends=at+1500}
 elseif op=='rangeHit'then
  local t=check(range[id],'No active trial.');check(t.site==site and not t.done,'Trial unavailable.')
  local ms=GetGameTimer();check(ms>=t.start and ms<=t.ends,'Target not active.')
  t.score=t.score+math.max(1,100-math.floor((ms-t.start)/15));t.round=t.round+1
  if t.round>5 then t.done=true;local board=leaders[site]or {};leaders[site]=board;board[#board+1]={name=playerName(src),score=t.score};table.sort(board,function(a,b)return a.score>b.score end);while #board>10 do table.remove(board)end
  else t.start=ms+math.random(1000,2500);t.ends=t.start+1500 end
 else error('Unknown action.',0)end
end
RegisterNetEvent(E..'socialAction',function(seq,d)
 local src=source;local id=cid(src);if not id or type(seq)~='number'or type(d)~='table'then return end
 local t=GetGameTimer();if last[src] and t-last[src]<180 then TriggerClientEvent(E..'socialResult',src,seq,false,'Slow down.');return end;last[src]=t
 local ok,result=pcall(function()
  local site=check(venue(src),'Visit a saloon or card table.')
  action(src,id,d,site)
  return C.social(src,id)
 end)
 if cid(src)==id then TriggerClientEvent(E..'socialResult',src,seq,ok,result)end
end)
AddEventHandler('playerDropped',function()last[source]=nil end)
CreateThread(function()
 while true do
  Wait(1000)
  local t=now()
  for id,s in pairs(solo)do if s.untilAt<=t then if s.done then solo[id]=nil else blackjackFinish(id,s)end end end
  for site,v in pairs(tables)do
   if v.state~='done'then
    local absent={};for id,p in pairs(v.players)do if not p.folded and not live(p.src,id,site)then absent[#absent+1]=id end end
    for _,id in ipairs(absent)do removeMember(id,v,v.state=='lobby')end
   end
   if tables[site]==v and v.untilAt<=t then
    if v.state=='lobby'then for id in pairs(v.players)do credit(id,v.stake);membership[id]=nil end;tables[site]=nil
    elseif v.state=='draw'then for _,p in pairs(v.players)do p.drawn=true end;settleTable(v)
    else for id in pairs(v.players)do if membership[id]==site then membership[id]=nil end end;tables[site]=nil end
   end
  end
  for site,v in pairs(races)do if v.ends<=t then if v.state=='done'then races[site]=nil else finishRace(v)end end end
  for id,v in pairs(range)do if not v.done and GetGameTimer()>v.ends then v.round=v.round+1;if v.round>5 then v.done=true else v.start=GetGameTimer()+math.random(1000,2500);v.ends=v.start+1500 end end end
 end
end)
