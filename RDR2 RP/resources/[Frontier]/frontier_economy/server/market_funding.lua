-- Dedicated server-only interface. Do NOT add frontier_market to generic trusted resources.
local busy=false
local function caller() return GetInvokingResource()=='frontier_market' end
local function owner(value)
 return type(value)=='string' and #value<=48 and value:match('^[a-z0-9_]+$')
end
local function kind(value) return value=='market_population' or value=='market_merchant' end
exports('ProvisionMarketWallet',function(typ,id)
 if not caller() then return false,'forbidden' end
 if not kind(typ) or not owner(id) then return false,'invalid_request' end
 if typ=='market_merchant' then
  local ok,row=Economy.Db('scalar','SELECT id FROM frontier_market_merchants WHERE id=? AND enabled=1',{id})
  if not ok then return false,row end
  if row~=id then return false,'unknown_merchant' end
 end
 local ok,why=Economy.Db('query','CALL frontier_economy_provision_market_wallet(?,?)',{typ,id})
 if not ok then return false,why end
 local read,row=Economy.Db('single',[[SELECT id,balance_minor FROM frontier_economy_accounts
  WHERE owner_type=? AND owner_id=? AND account_type='bank' AND currency='USD']],{typ,id})
 if not read or not row then return false,'database_error' end
 return true,{id=tonumber(row.id),balance=tonumber(row.balance_minor)}
end)
local function fund(key)
 if type(key)~='string' or #key>96 or not key:match('^market:[a-z0-9_:]+$') then return false,'invalid_key' end
 local ok,j=Economy.Db('single',[[SELECT f.*,a.balance_minor,a.owner_type AS actual_type,a.owner_id AS actual_owner,
  a.account_type,a.currency FROM frontier_market_funding f JOIN frontier_economy_accounts a ON a.id=f.account_id WHERE f.request_key=?]],{key})
 if not ok then return false,j end
 if not j or not kind(j.owner_type) or not owner(j.owner_id) or j.actual_type~=j.owner_type or j.actual_owner~=j.owner_id
  or j.account_type~='bank' or j.currency~='USD' or (j.state~='pending' and j.state~='done') then return false,'invalid_intent' end
 local amount,cap,id=tonumber(j.amount_minor),tonumber(j.cap_minor),tonumber(j.account_id)
 if not Economy.PositiveInteger(amount,100000) or not Economy.PositiveInteger(cap,400000)
  or amount>cap or not Economy.PositiveInteger(id,Economy.MaxId) then return false,'funding_limit' end
 if j.owner_type=='market_population' then
  local hour=tonumber(j.hour_epoch)
  if not hour or hour%1~=0 or hour<0 then return false,'invalid_intent' end
  if key~= ('market:population:'..j.owner_id..':'..math.floor(hour)) then
   local token=key:match('^market:test:'..j.owner_id..':([a-f0-9]+):'..math.floor(hour)..'
 else
  if key~='market:seed:'..j.owner_id or tonumber(j.hour_epoch)~=0 then return false,'invalid_intent' end
 end
 -- If the ledger already committed, replay the identical request even when
 -- the resulting balance is now at cap. No second mint on lost acknowledgement.
 local checked,receipt=Economy.Db('scalar',[[SELECT id FROM frontier_economy_operations
  WHERE actor='market:funding' AND request_key=? AND completed=1]],{key})
 if not checked then return false,receipt end
 if not receipt then
  if j.state~='pending' then return false,'missing_receipt' end
  if tonumber(j.balance_minor)+amount>cap then return false,'funding_cap' end
 end
 return Economy.Apply('market:funding','credit',0,id,amount,{key=key,reason=key:match('^market:test:') and 'Market TEST population budget funding' or (j.owner_type=='market_population' and 'Market population budget funding' or 'Market NPC starter capital'),reference=j.owner_id})
end
exports('FundMarketIntent',function(key)
 if not caller() then return false,'forbidden' end
 if busy then return false,'busy' end
 busy=true
 local ran,ok,result=pcall(fund,key)
 busy=false
 if not ran then
  FrontierLib.Log('ERROR',Economy.Resource,'Market funding failed',{issue=tostring(ok)})
  return false,'database_error'
 end
 return ok,result
end)
)
   if hour<1 or not token or #token~=32 then return false,'invalid_intent' end
   -- A persisted test intent can recover after test mode is disabled; its
   -- original amount and reserve cap still apply. New intents are gated in Market.
  end
 else
  if key~='market:seed:'..j.owner_id or tonumber(j.hour_epoch)~=0 then return false,'invalid_intent' end
 end
 -- If the ledger already committed, replay the identical request even when
 -- the resulting balance is now at cap. No second mint on lost acknowledgement.
 local checked,receipt=Economy.Db('scalar',[[SELECT id FROM frontier_economy_operations
  WHERE actor='market:funding' AND request_key=? AND completed=1]],{key})
 if not checked then return false,receipt end
 if not receipt then
  if j.state~='pending' then return false,'missing_receipt' end
  if tonumber(j.balance_minor)+amount>cap then return false,'funding_cap' end
 end
 return Economy.Apply('market:funding','credit',0,id,amount,{key=key,reason=j.owner_type=='market_population' and 'Market population budget funding' or 'Market NPC starter capital',reference=j.owner_id})
end
exports('FundMarketIntent',function(key)
 if not caller() then return false,'forbidden' end
 if busy then return false,'busy' end
 busy=true
 local ran,ok,result=pcall(fund,key)
 busy=false
 if not ran then
  FrontierLib.Log('ERROR',Economy.Resource,'Market funding failed',{issue=tostring(ok)})
  return false,'database_error'
 end
 return ok,result
end)
