local R=SkillsRules
local core=exports.frontier_core
local allowed={frontier_jobs=true,frontier_gathering=true,frontier_farming=true,frontier_production=true,frontier_property=true,frontier_logistics=true,frontier_medical=true,frontier_outlaw=true,frontier_sheriff=true}
local function character(src) return core:GetPlayerCharacterId(src) end
local function valid(id) return type(id)=='string' and #id<=64 and id:match('^f_[a-f0-9]+$') end
-- Routine XP is session-first. Durable operation keys make batch retries safe.
local totals,known,pending,loaded,loading={}, {}, {}, {}, {}
local function load(id)
 if loaded[id] then return totals[id] end
 if loading[id] then return nil end
 loading[id]=true
 local ok,rows=pcall(MySQL.query.await,'SELECT operation,skill,xp FROM frontier_skill_events WHERE character_id=?',{id})
 loading[id]=nil
 if not ok or type(rows)~='table' then return nil end
 local xp={}
 for _,r in ipairs(rows)do
  local n=tonumber(r.xp) or 0
  known[r.operation]={id=id,skill=r.skill,xp=n}
  xp[r.skill]=(xp[r.skill] or 0)+n
 end
 totals[id]=xp;loaded[id]=true;return xp
end
local flushing=false
local function flush(id)
 if flushing then return false end
 flushing=true
 local ok,err=pcall(function()
  while true do
   local batch,params,values={}, {}, {}
   for key,r in pairs(pending)do
    if not id or r.id==id then
     batch[#batch+1]=key;values[#values+1]='(?,?,?,?)'
     params[#params+1]=key;params[#params+1]=r.id;params[#params+1]=r.skill;params[#params+1]=r.xp
     if #batch>=100 then break end
    end
   end
   if #batch==0 then break end
   local n=MySQL.update.await('INSERT IGNORE INTO frontier_skill_events(operation,character_id,skill,xp) VALUES '..table.concat(values,','),params)
   if n==nil then error('XP batch not acknowledged')end
   if tonumber(n)~=#batch then
    local q={};for i=1,#batch do q[i]='?' end
    local rows=MySQL.query.await('SELECT operation,character_id,skill,xp FROM frontier_skill_events WHERE operation IN ('..table.concat(q,',')..')',batch)
    local found={};for _,r in ipairs(rows or {})do found[r.operation]=r end
    for _,k in ipairs(batch)do
     local r,p=found[k],pending[k]
     if not r or r.character_id~=p.id or r.skill~=p.skill or tonumber(r.xp)~=p.xp then error('XP operation conflict: '..k)end
    end
   end
   for _,k in ipairs(batch)do pending[k]=nil end
  end
 end)
 flushing=false
 if not ok then print('[frontier_skills] checkpoint failed: '..tostring(err))end
 return ok
end
local requested={}
AddEventHandler('frontier:playerUnloaded',function(p)
 if type(p)=='table' and p.frontierCharacterId then requested[p.frontierCharacterId]=true end
end)
AddEventHandler('frontier:state:flush',function()
 CreateThread(function() if flush() then print('[frontier_skills] XP checkpoint complete')end end)
end)
CreateThread(function()
 local nextSave=os.time()+300
 while true do
  Wait(5000)
  if os.time()>=nextSave then
   if flush() then nextSave=os.time()+300 end
  else
   for id in pairs(requested)do if flush(id) then requested[id]=nil end end
  end
 end
end)
local function stats(id,skill)
 if not valid(id) or not R.names[skill] then return false,'invalid_skill' end
 local xp=load(id);if not xp then return false,'database_error' end
 return true,R.stats(xp[skill])
end
exports('GetSkill',function(src,skill)
 if not allowed[GetInvokingResource()] then return false,'forbidden' end
 return stats(character(src),skill)
end)
exports('GetCharacterSkill',function(id,skill)
 if GetInvokingResource()~='frontier_production' then return false,'forbidden' end
 return stats(id,skill)
end)
exports('GrantXP',function(id,skill,xp,key)
 local owner=GetInvokingResource()
 if not allowed[owner] or not valid(id) or not R.names[skill] or type(xp)~='number' or xp%1~=0 or xp<1 or xp>1000 or type(key)~='string' or #key>48 or not key:match('^[a-zA-Z0-9_:%-]+$') then return false,'invalid_request' end
 key=owner..':'..key
 local xpTable=load(id);if not xpTable then return false,'database_error' end
 local prev=known[key]
 if prev then
  if prev.id~=id or prev.skill~=skill or prev.xp~=xp then return false,'request_conflict' end
  return true
 end
 local r={id=id,skill=skill,xp=xp}
 known[key]=r;pending[key]=r;xpTable[skill]=(xpTable[skill] or 0)+xp
 return true
end)
local last={}
RegisterNetEvent('frontier_skills:open',function()
 local src=source;local id=character(src);if not valid(id) then return end
 local now=GetGameTimer();if last[src] and now-last[src]<1000 then return end;last[src]=now
 local xp=load(id)
 if not xp or character(src)~=id then return end
 local out={};for k,label in pairs(R.names) do out[#out+1]=R.describe(k,xp[k]) end
 table.sort(out,function(a,b)return a.name<b.name end)
 TriggerClientEvent('frontier_skills:view',src,out)
end)
AddEventHandler('playerDropped',function()last[source]=nil end)

exports('LedgerSkills',function(src)
 if GetInvokingResource()~='frontier_character' then error('Forbidden') end
 local id=character(src);if not valid(id) then error('Character unavailable') end
 local xp=load(id)
 assert(xp and character(src)==id,'Skills unavailable')
 local out={};for k,label in pairs(R.names)do out[#out+1]=R.describe(k,xp[k]) end
 table.sort(out,function(a,b)return a.name<b.name end);return out
end)
