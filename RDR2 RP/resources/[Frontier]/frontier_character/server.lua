local core=exports.frontier_core
local Q=MySQL.query.await
local last,busy={},{}
local E='frontier_character:'
local function started(r)return GetResourceState(r)=='started' end
local function rows(sql,args)local r=Q(sql,args);assert(type(r)=='table','Database unavailable');return r end
local function profile(src,id)
 local p=core:GetPlayer(src);assert(p and p.frontierCharacterId==id,'Character unavailable')
 local d=p.characterData or {};local out={name=p.name or 'Character',age=p.age,gender=d.gender}
 if started('frontier_economy') then
  local ok,a=exports.frontier_economy:GetLedgerBalances(src)
  if ok and a.characterId==id then out.cash=a.cash;out.bank=a.bank end
 end
 return out
end
local pages={}
pages.character=profile
pages.activities=FrontierLiving.journal
pages.quests=FrontierQuests.page
pages.post=FrontierLiving.mail
pages.social=FrontierLiving.social
pages.news=function(src)return FrontierGazette.read(src)end
pages.trade=function(_,id)
 if not started('frontier_trade') then error('Trade unavailable') end
 return {requests=rows([[SELECT item_id,market_id,state,quantity-settled_quantity AS remaining,COALESCE(quote_minor,price_minor) AS price FROM frontier_trade_requests WHERE buyer_id=? AND state='open' ORDER BY expires_at DESC LIMIT 30]],{id}),offers=rows([[SELECT item_id,market_id,state,available,unit_minor AS price FROM frontier_trade_offers WHERE seller_id=? AND state='open' ORDER BY expires_at DESC LIMIT 30]],{id})}
end
pages.business=function(_,id)
 if not started('frontier_business') then error('Business unavailable') end
 return {companies=rows([[SELECT c.name,c.status,s.units,r.name AS rank_name FROM fb_companies c LEFT JOIN fb_shares s ON s.company_id=c.id AND s.character_id=? LEFT JOIN fb_employees e ON e.company_id=c.id AND e.character_id=? LEFT JOIN fb_ranks r ON r.id=e.rank_id WHERE s.character_id IS NOT NULL OR e.character_id IS NOT NULL ORDER BY c.name]],{id,id})}
end
pages.contracts=function(_,id)
 local out={}
 if started('frontier_trade') then out.trade=rows([[SELECT c.id,r.item_id,c.state,r.quantity-r.settled_quantity AS remaining,c.unit_minor AS price,c.due_at FROM frontier_trade_contracts c JOIN frontier_trade_requests r ON r.id=c.request_id WHERE (c.seller_id=? OR r.buyer_id=?) AND c.state='active' ORDER BY c.due_at LIMIT 50]],{id,id}) end
 if started('frontier_logistics') then out.freight=rows([[SELECT id,state,reward,deadline FROM fl_contracts WHERE ((customer_type='character' AND customer_id=?) OR (carrier_type='character' AND carrier_id=?)) AND state NOT IN ('complete','cancelled','failed') ORDER BY deadline LIMIT 50]],{id,id}) end
 return out
end
pages.employment=function(_,id)
 if not started('frontier_business') then return {} end
 return {employment=rows([[SELECT c.name AS company,r.name AS rank_name,r.wage,c.status FROM fb_employees e JOIN fb_companies c ON c.id=e.company_id JOIN fb_ranks r ON r.id=e.rank_id WHERE e.character_id=?]],{id})}
end
pages.properties=function(src)
 if not started('frontier_property') then error('Property unavailable') end
 return {plots=exports.frontier_property:LedgerOwnedPlots(src)}
end
pages.transport=function(_,id)
 local out={}
 if started('frontier_horses') then out.horses=rows([[SELECT name,model,stable,status FROM frontier_horses WHERE owner_type='character' AND owner_id=? AND status NOT IN ('dead','sold') ORDER BY name LIMIT 100]],{id}) end
 if started('frontier_logistics') then out.wagons=rows([[SELECT name,model,state,quality,condition_value FROM fl_wagons WHERE owner_type='character' AND owner_id=? AND state<>'destroyed' ORDER BY name LIMIT 100]],{id}) end
 return out
end
pages.licenses=function(_,id)
 if not started('frontier_business') then error('License registry unavailable') end
 local personal=rows([[SELECT category,active,next_tax,debt FROM fb_licenses WHERE owner_type='character' AND owner_id=? ORDER BY category]],{id})
 local company=rows([[SELECT l.owner_id,l.category,l.active,l.next_tax,l.debt,c.name AS company,c.status FROM fb_licenses l JOIN fb_companies c ON c.id=l.owner_id WHERE l.owner_type='company' AND (EXISTS(SELECT 1 FROM fb_shares s WHERE s.company_id=c.id AND s.character_id=?) OR EXISTS(SELECT 1 FROM fb_employees e WHERE e.company_id=c.id AND e.character_id=?)) ORDER BY c.name,l.category]],{id,id})
 local allowed={}
 for _,l in ipairs(company) do if allowed[l.owner_id]==nil then allowed[l.owner_id]=exports.frontier_business:HasCompanyPermission(l.owner_id,id,'licenses')==true end;if allowed[l.owner_id] then personal[#personal+1]=l end end
 return {licenses=personal}
end
pages.professions=function(src)
 if not started('frontier_skills') then error('Professions unavailable') end
 return {skills=exports.frontier_skills:LedgerSkills(src)}
end
RegisterNetEvent(E..'request',function(seq,page)
 local src=source
 if type(seq)~='number' or seq%1~=0 or seq<1 or seq>2147483646 or type(page)~='string' or not pages[page] then return end
 local id=core:GetPlayerCharacterId(src);if not id then return end
 local now=GetGameTimer()
 if busy[src] or (last[src] and now-last[src]<250) then TriggerClientEvent(E..'response',src,seq,page,false,'Ledger is busy; try again.');return end
 last[src]=now;local marker={};busy[src]=marker
 local ok,data=pcall(pages[page],src,id)
 if busy[src]~=marker then return end
 busy[src]=nil
 if core:GetPlayerCharacterId(src)~=id then return end
 if not ok then print('[frontier_character] '..page..': '..tostring(data):sub(1,250));data='This section is temporarily unavailable.' end
 TriggerClientEvent(E..'response',src,seq,page,ok,data)
end)
AddEventHandler('playerDropped',function()last[source]=nil;busy[source]=nil end)
AddEventHandler('frontier:playerUnloaded',function(p)if p and p.source then last[p.source]=nil;busy[p.source]=nil end end)
