local api,packets,accounts={}, {},{[1]='char1',[2]='char2'}
local calls={}
local core={GetPlayerCharacterId=function(_,src)return accounts[src]end,GetPlayer=function(_,src)return {frontierCharacterId=accounts[src],name='Test',age=25}end}
local function adapter(key)
 return {LedgerPayInvoice=function(_,src,invoice,who)
  calls[#calls+1]={key,src,invoice,who}
  if who~='char1' or invoice~='own' then return false,'unpaid'end
  return true,'paid'
 end}
end
exports={frontier_core=core,frontier_economy={GetLedgerBalances=function()return true,{characterId='char1',cash=100,bank=200}end},frontier_medical=adapter('medical'),frontier_sheriff=adapter('fine'),frontier_business=adapter('commercial')}
function GetResourceState()return 'started'end
local tick=0
function GetGameTimer()tick=tick+300;return tick end
function RegisterNetEvent(key,fn)api[key]=fn end
function AddEventHandler()end
function TriggerClientEvent(...)packets[#packets+1]={...}end
FrontierLiving={journal=function()end,mail=function()end,social=function()end}
FrontierQuests={page=function()end}
FrontierGazette={}
MySQL={query={await=function(sql,args)
 if sql:find('personal_bills',1,true)then assert(#args==3 and args[1]=='char1' and sql:find("payer_type='character'",1,true));return {{n=3}}end
 assert(args[1]==accounts[source])
 if sql:find('frontier_employment_shifts',1,true)then return {{n=1}}end
 assert(sql:find('patient=?',1,true) or sql:find('suspect=?',1,true) or sql:find("payer_type='character' AND payer_id=?",1,true) or sql:find("owner_type='character' AND owner_id=?",1,true))
 return {{id='own',status='pending',amount=100}}
end}}
dofile('resources/[Frontier]/frontier_character/server.lua')
source=1;api['frontier_character:request'](1,'billing')
local packet=packets[#packets];assert(packet[5]==true and #packet[6].groups==4)
for _,group in ipairs(packet[6].groups)do assert(group.rows[1].id=='own')end
api['frontier_character:request'](2,'character')
packet=packets[#packets];assert(packet[5]==true and packet[6].summary.bills==3 and packet[6].summary.shifts==1)
for _,kind in ipairs({'medical','fine','commercial'})do
 api['frontier_character:billPay'](3,kind,'own')
 packet=packets[#packets];assert(packet[4]==true and packet[5]=='paid');assert(calls[#calls][1]==kind)
end
api['frontier_character:billPay'](4,'loan','own');assert(#calls==3 and packets[#packets][4]==false)
source=2;api['frontier_character:billPay'](5,'medical','own');assert(calls[#calls][4]=='char2' and packets[#packets][4]==false)
api['frontier_character:billPay'](6,'medical','bad;drop');assert(#calls==4)
print('PASS billing: personal-only records, bank balances, per-service adapter, denied unsupported kind and foreign character, invalid id rejected.')
