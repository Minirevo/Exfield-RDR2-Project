-- Only trusted server resources may record verified milestones. Client requests
-- can read progress or claim a predefined reward, never set progress or money.
local C=FrontierQuests
local core,eco=exports.frontier_core,exports.frontier_economy
local Q,U=MySQL.query.await,MySQL.update.await
local ready=false
local cache,pending,reading,claiming,last,used={}, {}, {}, {}, {}, {}
local function char(src)return core:GetPlayerCharacterId(src)end
local function validId(id)return type(id)=='string' and #id>=1 and #id<=64 and id:match('^[%w_%-]+$')~=nil end
local function data(id)
 if not ready then return nil end
 used[id]=os.time();if cache[id] then return cache[id] end
 while reading[id] do Wait(20);if cache[id] then return cache[id] end end
 reading[id]=true
 local ok,rows=pcall(Q,'SELECT milestone FROM frontier_quest_progress WHERE character_id=?',{id})
 reading[id]=nil
 if not ok or type(rows)~='table' then return nil end
 local marks={};for _,r in ipairs(rows)do marks[r.milestone]=true end
 cache[id]=marks;return marks
end
local function snapshot(id,marks)
 local out={character=id,completed={},claimed={},ready=marks~=nil}
 if marks then
  for k in pairs(C.steps)do if marks[k] then out.completed[k]=true end end
  for k in pairs(C.byId)do if marks['reward:'..k] then out.claimed[k]=true end end
 end
 return out
end
local function authority(src,id)
 return char(src)==id
end
local function sync(id,marks,step)
 for _,p in pairs(core:GetPlayers())do
  if p.frontierCharacterId==id and authority(p.source,id) then
   TriggerClientEvent('frontier_character:questSnapshot',p.source,snapshot(id,marks),step)
  end
 end
end
local function queue(id,key)
 if not validId(id) or not C.steps[key] then return false end
 if cache[id] and cache[id][key] then return true end
 local p=pending[id] or {};pending[id]=p;p[key]=true
 return true
end
-- Same-resource integrations use this local function, external hooks use the export.
FrontierQuestRecord=queue
exports('QuestProgress',function(id,key)
 local s=type(key)=='string' and C.steps[key]
 local caller=GetInvokingResource()
 local farmJob=caller=='frontier_jobs' and (key=='farm_plant' or key=='farm_water' or key=='farm_harvest')
 if not s or (caller~=s.resource and not farmJob) then return false end
 return queue(id,key)
end)
MySQL.ready(function()
 local ok,e=pcall(Q,[[CREATE TABLE IF NOT EXISTS frontier_quest_progress(
  character_id VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  milestone VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  completed_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY(character_id,milestone)
 ) ENGINE=InnoDB]])
 if ok then ready=true else print('[frontier_quests] initialization failed: '..tostring(e)) end
end)
-- No database work when idle; each milestone has at most one successful insert.
-- Record from gameplay without adding awaits to its transaction.
CreateThread(function()
 while true do
  Wait(750)
  if ready then
   local count=0
   for id,keys in pairs(pending)do
    if count>=8 then break end
    count=count+1
    local marks=data(id)
    if marks then
     for key in pairs(keys)do
      if count>=8 then break end
      if marks[key] then keys[key]=nil
      else
       count=count+1
       local ok,n=pcall(U,'INSERT IGNORE INTO frontier_quest_progress(character_id,milestone) VALUES(?,?)',{id,key})
       if ok and type(n)=='number' then marks[key]=true;keys[key]=nil;sync(id,marks,key) end
      end
     end
     if not next(keys) then pending[id]=nil end
    end
   end
  end
 end
end)
function FrontierQuests.page(src,id)
 local marks=data(id)
 return snapshot(id,marks)
end
RegisterNetEvent('frontier_character:questRequest',function()
 local src=source;local id=char(src);if not validId(id) then return end
 local now=GetGameTimer();if last[src] and now-last[src]<1000 then return end;last[src]=now
 local marks=data(id)
 if authority(src,id) then TriggerClientEvent('frontier_character:questSnapshot',src,snapshot(id,marks)) end
end)
RegisterNetEvent('frontier_character:questClaim',function(seq,groupId)
 local src=source;local id=char(src);local g=type(groupId)=='string' and C.byId[groupId]
 if not validId(id) or not g or type(seq)~='number' or seq%1~=0 or seq<1 or seq>2147483646 then return end
 local function result(ok,code)if authority(src,id) then TriggerClientEvent('frontier_character:questClaimResult',src,seq,ok,code)end end
 if claiming[id] then result(false,'busy');return end
 local now=GetGameTimer();if last[src] and now-last[src]<500 then result(false,'busy');return end;last[src]=now
 claiming[id]=true
 local worked,ok,code=pcall(function()
  local marks=data(id);if not marks then return false,'unavailable' end
  if marks['reward:'..g.id] then return false,'claimed' end
  for _,s in ipairs(g.steps)do if not marks[s.id] then return false,'incomplete' end end
  if not authority(src,id) or GetResourceState('frontier_economy')~='started' then return false,'unavailable' end
  -- Economy key is deterministic: reconnects, crashes and concurrent retries
  -- cannot pay twice, even if the credit succeeded before the quest insert.
  local paid=eco:QuestReward(src,id,g.id,g.reward)
  if not paid then return false,'unavailable' end
  local n=U('INSERT IGNORE INTO frontier_quest_progress(character_id,milestone) VALUES(?,?)',{id,'reward:'..g.id})
  if type(n)~='number' then return false,'unavailable' end
  marks['reward:'..g.id]=true;sync(id,marks)
  return true,'paid'
 end)
 claiming[id]=nil
 if not worked then print('[frontier_quests] claim: '..tostring(ok));result(false,'unavailable') else result(ok,code) end
end)
local function unload(src,id)
 last[src]=nil
 -- Do not discard pending or in-flight writes. Evict idle caches on logout.
 if id then SetTimeout(60000,function()
  if pending[id] or reading[id] or claiming[id] then return end
  for _,p in pairs(core:GetPlayers())do if p.frontierCharacterId==id then return end end
  cache[id]=nil
 end)end
end
AddEventHandler('frontier:playerUnloaded',function(p)if p then unload(p.source,p.frontierCharacterId)end end)
AddEventHandler('playerDropped',function()unload(source,char(source))end)

CreateThread(function()
 while true do
  Wait(60000)
  local online={};for _,p in pairs(core:GetPlayers())do online[p.frontierCharacterId]=true end
  for id,at in pairs(used)do if not online[id] and not pending[id] and not reading[id] and not claiming[id] and os.time()-at>=300 then cache[id]=nil;used[id]=nil end end
 end
end)
