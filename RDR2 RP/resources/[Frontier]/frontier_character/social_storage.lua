-- Durable state contains money, immutable exchange intents and refundable
-- escrow only. Cards, dice, target clicks and leaderboards are runtime data.
-- One atomic SQL transaction updates just the changed records.
FrontierSocialStorage={}
local P=FrontierSocialStorage
local function integer(v)
 return type(v)=='number' and v==v and v>=0 and v<=9000000000000 and v%1==0
end
local function amount(v)assert(integer(v),'Invalid social amount');return v end
local function identity(v)assert(type(v)=='string' and #v>0 and #v<=100,'Invalid social identity');return v end
local function sortedStakes(players,stake)
 local out={}
 for id,p in pairs(players or {})do out[#out+1]={id=identity(id),amount=amount(stake or p.amount)}end
 table.sort(out,function(a,b)return a.id<b.id end)
 return out
end
function P.project(s)
 local parts={version=1,house=amount(s.house)}
 for id,v in pairs(s.npcTableRounds or {})do parts['npctable:'..identity(id)]={at=amount(v.at)}end
 for id,v in pairs(s.npcRounds or {})do parts['npcround:'..identity(id)]={day=amount(v.day),slot=amount(v.slot),paid=amount(v.paid),vipAt=amount(v.vipAt or 0),vipPaid=amount(v.vipPaid or 0)}end
 for id,v in pairs(s.gamePayouts or {})do parts['gamepay:'..identity(id)]={company=identity(v.company),amount=amount(v.amount)}end
 for k,v in pairs(s.gamingLedger or {})do
  parts['gaming:'..identity(k)]={tableId=identity(v.tableId),owner=identity(v.owner),npcChips=amount(v.npcChips),playerChips=amount(v.playerChips),npcRounds=amount(v.npcRounds),npcGuests=amount(v.npcGuests or 0),vipVisits=amount(v.vipVisits or 0),playerRounds=amount(v.playerRounds),day=amount(v.day),today=amount(v.today)}
 end
 for id,n in pairs(s.chips or {})do if n~=0 then parts['wallet:'..identity(id)]=amount(n)end end
 for id,p in pairs(s.pending or {})do
  assert(p.owner==id and (p.kind=='buy'or p.kind=='sell'),'Invalid exchange intent')
  parts['exchange:'..identity(p.key)]={key=p.key,owner=identity(id),amount=amount(p.amount),kind=p.kind}
 end
 for id,v in pairs(s.solo or {})do
  if not v.done then parts['escrow:solo:'..identity(id)]={reserve=amount(v.stake),stakes={{id=id,amount=v.stake}}}end
 end
 for site,v in pairs(s.tables or {})do
  if v.state~='done'then parts['escrow:table:'..identity(site)]={reserve=0,stakes=sortedStakes(v.players,v.stake)}end
 end
 for site,v in pairs(s.races or {})do
  if not v.state and next(v.bets or {})then parts['escrow:race:'..identity(site)]={reserve=0,stakes=sortedStakes(v.bets)}end
 end
 for site,v in pairs(s.tournaments or {})do
  if not v.done then parts['escrow:tournament:'..identity(site)]={reserve=0,stakes=sortedStakes(v.players,v.entry)}end
 end
 return parts
end
local function equal(a,b)
 if type(a)~=type(b)then return false end
 if type(a)~='table'then return a==b end
 for k,v in pairs(a)do if not equal(v,b[k])then return false end end
 for k in pairs(b)do if a[k]==nil then return false end end
 return true
end
function P.delta(before,after)
 local out={}
 for key,value in pairs(after)do if not equal(value,before[key])then out[#out+1]={key=key,value=value}end end
 for key in pairs(before)do if after[key]==nil then out[#out+1]={key=key,delete=true}end end
 table.sort(out,function(a,b)return a.key<b.key end)
 return out
end
function P.recover(parts)
 assert(parts.version==1,'Unknown social storage version')
 local out={house=amount(parts.house),chips={},pending={},npcRounds={},npcTableRounds={},gamingLedger={},gamePayouts={}}
 for key,value in pairs(parts)do
  local id=key:match('^wallet:(.+)$')
  if id then out.chips[identity(id)]=amount(value)
  elseif key:match('^npctable:')then
   local tableId=identity(key:sub(10));assert(type(value)=='table','Invalid NPC table cooldown');out.npcTableRounds[tableId]={at=amount(value.at)}
  elseif key:match('^npcround:')then
   local owner=identity(key:sub(10));assert(type(value)=='table' and amount(value.paid)<=1000000,'Invalid NPC budget');out.npcRounds[owner]={day=amount(value.day),slot=amount(value.slot),paid=value.paid,vipAt=amount(value.vipAt or 0),vipPaid=amount(value.vipPaid or 0)}
  elseif key:match('^gamepay:')then
   local id=identity(key:sub(9));assert(type(value)=='table' and amount(value.amount)>0,'Invalid game settlement');out.gamePayouts[id]={company=identity(value.company),amount=value.amount}
  elseif key:match('^gaming:')then
   assert(type(value)=='table' and key=='gaming:'..identity(value.tableId..':'..value.owner),'Invalid gaming ledger')
   identity(value.tableId);identity(value.owner);for _,k in ipairs({'npcChips','playerChips','npcRounds','playerRounds','day','today'})do amount(value[k])end
   -- Never share mutable receipt rows with the persisted snapshot.
   local row={};for k,v in pairs(value)do row[k]=v end;row.npcGuests=amount(row.npcGuests or 0);row.vipVisits=amount(row.vipVisits or 0);out.gamingLedger[key:sub(8)]=row
  elseif key:match('^exchange:')then
   assert(type(value)=='table' and key=='exchange:'..identity(value.key) and (value.kind=='buy'or value.kind=='sell'),'Invalid stored exchange')
   local owner=identity(value.owner);assert(not out.pending[owner] and amount(value.amount)>0,'Duplicate or empty exchange')
   out.pending[owner]=value
  elseif key~='version' and key~='house' and not key:match('^escrow:')then error('Unknown social storage record')end
 end
 -- Refund once, in the same transaction that removes escrow records.
 for key,value in pairs(parts)do
  if key:match('^escrow:')then
   assert(type(value)=='table' and type(value.stakes)=='table','Invalid escrow')
   out.house=amount(out.house+amount(value.reserve))
   local seen={}
   for _,s in ipairs(value.stakes)do
    local id=identity(s.id);assert(not seen[id],'Duplicate escrow stake');seen[id]=true
    out.chips[id]=amount((out.chips[id] or 0)+amount(s.amount))
   end
  end
 end
 return out
end
