local E='frontier_character:'
local opened,ready=false,false
local page='character'
local seq,token=0,0
local pending,handoff
local markerCategories={bank='frontier_bank',shops='frontier_shops',stables='frontier_horses',jobs='frontier_jobs',medical='frontier_medical',sheriff='frontier_sheriff',wholesale='frontier_market'}
local function markerPrefs()
 local out={};for k in pairs(markerCategories)do out[k]=GetResourceKvpInt('hideMarker_'..k)~=1 end;return out
end
local function applyMarkers()
 for k,on in pairs(markerPrefs())do TriggerEvent('frontier_character:markerPreference',k,on)end
end
AddEventHandler('onClientResourceStart',function(r)
 if r==GetCurrentResourceName() then SetTimeout(1500,applyMarkers);return end
 for _,res in pairs(markerCategories)do if r==res then SetTimeout(500,applyMarkers);return end end
end)
local function services()
 local out={};for k,v in pairs(FrontierServiceDirectory or {})do out[k]=v end
 for k,v in pairs(FrontierLiving.desks)do out['post_'..k]={name=v.name,category='Post',x=v.x,y=v.y,z=v.z}end
 for k,v in pairs(FrontierLiving.saloons)do out['saloon_'..k]={name=v.name,category='Saloon',x=v.x,y=v.y,z=v.z}end
 if GetResourceState('frontier_market')=='started' then
  local ok,more=pcall(function()return exports.frontier_market:ServiceLocations()end)
  if ok and type(more)=='table' then for k,v in pairs(more)do out[k]=v end end
 end
 return out
end
local actions={
 inventory={resource='frontier_inventory',command='inventar'},
 trade={resource='frontier_trade',command='handel'},
 business={resource='frontier_business',command='business'},
 freight={resource='frontier_logistics',command='freight'},
 employment={resource='frontier_jobs',command='myjobs'},
 property={resource='frontier_property',command='propertymenu'},
 propertyMarket={resource='frontier_property',command='propertymarket'},
 stable={resource='frontier_horses',command='stable'},
 horsecall={resource='frontier_horses',command='horsecall',instant=true},
 logistics={resource='frontier_logistics',command='logistics'},
 documents={resource='frontier_wheel',event='frontier_wheel:ledgerDocuments',closeRoute='docsClose'},
 medical={resource='frontier_medical',command='medical'},
 medicalbills={resource='frontier_medical',command='medicalbills',closeRoute='hospitalClose'},
 lawbills={resource='frontier_sheriff',command='lawbills'},
 sheriff={resource='frontier_sheriff',command='sheriff'},
 outlaw={resource='frontier_outlaw',command='outlaw'},
 bank={resource='frontier_bank',command='bank'},
 bankLicenses={resource='frontier_bank',command='licenses'},
 events={resource='frontier_events',command='events'},
}
local pages={billing=true,social=true,activities=true,quests=true,post=true,character=true,trade=true,business=true,contracts=true,employment=true,properties=true,transport=true,licenses=true,professions=true,news=true,wiki=true,settings=true}
local function send(d)SendNUIMessage(d)end
local guide,tracked,hints,animations,questHudEnabled=nil,nil,true,true,true
local questReady=false
local menuHints=true
local function activeQuest()
 if not guide or not guide.ready or not tracked or tracked=='' then return nil end
 local g=FrontierQuests.byId[tracked];if not g then return nil end
 local done,nextStep=0,nil
 for _,s in ipairs(g.steps)do if guide.completed[s.id] then done=done+1 elseif not nextStep then nextStep=s end end
 if not nextStep then
  return {title=g.title,step=guide.claimed[g.id] and {'Questline complete','Questreihe abgeschlossen'} or {'Reward ready in journal','Belohnung im Journal abholen'},current=done,total=#g.steps,icon=g.icon}
 end
 return {title=g.title,step=nextStep.title,hint={nextStep.frames[1].caption[1]..' → '..nextStep.frames[2].caption[1],nextStep.frames[1].caption[2]..' → '..nextStep.frames[2].caption[2]},current=done,total=#g.steps,icon=nextStep.frames[1].icon}
end
local function menuGuide()
 if not questReady or not menuHints or not guide or not tracked then return end
 local g=FrontierQuests.byId[tracked];if not g then return end
 for _,s in ipairs(g.steps)do if not guide.completed[s.id] then return {group=g.id,step=s.id,action=s.action,route=s.route,title=s.title}end end
 if not guide.claimed[g.id] then return {group=g.id,step='claim_reward',title={'Claim reward','Belohnung abholen'}}end
end
exports('QuestMenuGuide',menuGuide)
local function publishGuide()
 TriggerEvent('frontier_ui:questGuideChanged',menuGuide(),activeQuest())
end
exports('QuestHud' ,function()if questReady and questHudEnabled then return activeQuest()end end)
local function questPrefs()
 return {tracked=tracked or '',hints=hints,animations=animations,hud=questHudEnabled,menu=menuHints}
end
local function questPage()
 local d=guide or {ready=false,completed={},claimed={}}
 return {ready=d.ready,completed=d.completed,claimed=d.claimed,groups=FrontierQuests.groups,prefs=questPrefs()}
end
local function setGuide(d)
 if type(d)~='table' or type(d.character)~='string' then return end
 if not guide or guide.character~=d.character then
  local saved=GetResourceKvpString('quest_track_'..d.character)
  tracked=saved==nil and 'start' or saved
  if tracked~='' and not FrontierQuests.byId[tracked] then tracked='' end
  hints=GetResourceKvpInt('quest_hints_off_'..d.character)~=1
  animations=GetResourceKvpInt('quest_animation_off_'..d.character)~=1
  questHudEnabled=GetResourceKvpInt('quest_hud_off_'..d.character)~=1
  menuHints=GetResourceKvpInt('quest_menu_off_'..d.character)~=1
 end
 if guide and guide.character==d.character and guide.ready then
  d.completed=d.completed or {};d.claimed=d.claimed or {}
  for k,v in pairs(guide.completed or {})do if v then d.completed[k]=true end end
  for k,v in pairs(guide.claimed or {})do if v then d.claimed[k]=true end end
  d.ready=true
 end
 guide=d
 questReady=d.ready==true;publishGuide()
end

local function playing()
 local p=PlayerPedId()
 return LocalPlayer.state.IsInSession==true and p~=0 and IsEntityDead(p)~=true and IsEntityDead(p)~=1 and not IsPauseMenuActive()
end
local function cancelHandoff()
 if handoff then TriggerEvent('frontier_ui:cancelHandoff',handoff.token);handoff=nil end
end
local function close()
 pending=nil
 if opened then opened=false;SetNuiFocus(false,false);SetNuiFocusKeepInput(false);send({type='close'}) end
end
local function available()
 local t={activities=true}
 for k,a in pairs(actions)do t[k]=GetResourceState(a.resource)=='started' end
 return t
end
local function localState()
 local p=PlayerPedId();local max=GetEntityMaxHealth(p)
 local out={}
 if GetResourceState('frontier_medical')=='started' then
  local ok,m=pcall(function()return exports.frontier_medical:LedgerCondition()end)
  if ok and m then out.condition=m.dead and 'Deceased' or m.down and 'Unconscious' or m.injured and 'Symptoms present' or 'No reported symptoms' end
 elseif max and max>0 then out.health=math.max(0,math.min(100,100*GetEntityHealth(p)/max)) end
 if GetResourceState('frontier_needs')=='started' then
  local ok,n=pcall(function()return exports.frontier_needs:GetState()end)
  if ok and n then for _,k in ipairs({'hunger','thirst','energy','stamina'})do if type(n[k])=='number' then out[k]=n[k]/10 end end end
 end
 return out
end
local function request(target)
 if not opened or not pages[target] then return end
 page=target;pending=nil
 send({type='loading',page=page,available=available()})
 if target=='settings' or target=='wiki' then send({type='page',page=page,data={services=services(),markers=markerPrefs(),hud=GetResourceState('frontier_hud')=='started' and exports.frontier_hud:Preferences() or {}}});return end
 seq=seq%2147483646+1;local s=seq
 pending={seq=s,page=page}
 TriggerServerEvent(E..'request',s,page)
 SetTimeout(10000,function()if opened and pending and pending.seq==s then pending=nil;send({type='error',page=target,message='The registry did not respond. Refresh to retry.'}) end end)
end
local function open(target,socialTab)
 if not ready or opened or not playing() or IsNuiFocused() then return false end
 cancelHandoff()
 opened=true;SetNuiFocus(true,true);SetNuiFocusKeepInput(false)
 send({type='open',available=available(),page=pages[target] and target or 'character',socialTab=socialTab})
 request(pages[target] and target or 'character')
 return true
end
AddEventHandler('frontier_ui:forceClose',function()close();cancelHandoff()end)
RegisterCommand('frontier_character',function()if opened then close()else open('character')end end,false)
AddEventHandler(E..'open',function()open('character')end)
RegisterCommand('frontier_journal',function()open('quests')end,false)
RegisterCommand('quests',function()open('quests')end,false)
RegisterCommand('post',function()open('post')end,false)
RegisterCommand('saloon',function()open('social')end,false)
AddEventHandler(E..'socialDesk',function(d)open('social',type(d)=='table' and d.kind or nil)end)
RegisterNUICallback('ready',function(_,cb)ready=true;cb({ok=true})end)
RegisterNUICallback('close',function(_,cb)close();cancelHandoff();cb({ok=true})end)
RegisterNUICallback('page',function(d,cb)if opened and type(d)=='table' and pages[d.page] then request(d.page);cb({ok=true})else cb({ok=false})end end)
RegisterNetEvent(E..'response',function(s,target,ok,data)
 if source~=65535 or not opened or not pending or pending.seq~=s or pending.page~=target then return end
 pending=nil
 if ok and type(data)=='table' then
  if target=='character' then data.needs=localState();data.quest=activeQuest() elseif target=='quests' then setGuide(data);data=questPage() end
  send({type='page',page=target,data=data})
 else send({type='error',page=target,message=type(data)=='string' and data or 'Section unavailable.'}) end
end)
RegisterNUICallback('launch',function(d,cb)
 if opened and type(d)=='table' and d.action=='activities' then request('activities');cb({ok=true});return end
 local a=opened and type(d)=='table' and actions[d.action]
 if not a or not playing() or GetResourceState(a.resource)~='started' then cb({ok=false});return end
 local from=page
 close();cancelHandoff()
 if not a.instant then
  token=token%2147483646+1
  handoff={resource=a.resource,token=token,page=from}
  TriggerEvent('frontier_ui:handoff',a.resource,token,a.closeRoute or 'close')
 end
 SetTimeout(100,function()
  if not playing() or IsNuiFocused() then cancelHandoff();return end
  if a.event then TriggerEvent(a.event)else ExecuteCommand(a.command)end
 end)
 if handoff then
  local t=handoff.token
  SetTimeout(12000,function()
   if handoff and handoff.token==t and not IsNuiFocused() then cancelHandoff()end
  end)
 end
 cb({ok=true})
end)
AddEventHandler(E..'dismiss',function(resource,t)
 if handoff and handoff.resource==resource and handoff.token==t then cancelHandoff() end
end)
AddEventHandler(E..'return',function(resource,t)
 if not handoff or handoff.resource~=resource or handoff.token~=t then return end
 local target=handoff.page;handoff=nil
 SetTimeout(100,function()open(target)end)
end)
RegisterNetEvent('vorp:SelectedCharacter',function()close();cancelHandoff()end)
AddEventHandler('onClientResourceStop',function(r)
 if r==GetCurrentResourceName() then close();cancelHandoff()
 elseif handoff and handoff.resource==r then cancelHandoff()end
end)
CreateThread(function()
 while true do
  if opened and not playing() then close();cancelHandoff()end
  Wait(250)
 end
end)

local function markRoute(p)
 if not p or not playing() then return false end
 local ok=pcall(function()
  Citizen.InvokeNative(0x9E0AB9AAEE87CE28)
  Citizen.InvokeNative(0x3D3D15AF7BCAAF83,joaat('COLOR_RED'),true,true)
  Citizen.InvokeNative(0x64C59DD6834FA942,p.x+0.0,p.y+0.0,p.z+0.0,false)
  Citizen.InvokeNative(0x4426D65E029A4DC0,true)
 end)
 return ok
end
RegisterNUICallback('serviceRoute',function(d,cb)
 local p=opened and type(d)=='table' and type(d.id)=='string' and services()[d.id]
 cb({ok=markRoute(p)})
end)
RegisterNUICallback('hudPreference',function(d,cb)
 if not opened or type(d)~='table' or type(d.value)~='boolean' or (d.key~='hud' and d.key~='notifications') or GetResourceState('frontier_hud')~='started' then cb({ok=false});return end
 TriggerEvent('frontier_hud:preference',d.key,d.value);cb({ok=true})
end)

RegisterNUICallback('markerPreference',function(d,cb)
 if not opened or type(d)~='table' or not markerCategories[d.key] or type(d.value)~='boolean' then cb({ok=false});return end
 SetResourceKvpInt('hideMarker_'..d.key,d.value and 0 or 1)
 TriggerEvent('frontier_character:markerPreference',d.key,d.value)
 cb({ok=true})
end)

local livingSeq,livingPending=0,nil
RegisterNUICallback('postAction',function(d,cb)
 if not opened or page~='post' or type(d)~='table' or livingPending then cb({ok=false});return end
 livingSeq=livingSeq%2147483646+1;local n=livingSeq
 livingPending={n=n,cb=cb};TriggerServerEvent(E..'postAction',n,d)
 SetTimeout(15000,function()if livingPending and livingPending.n==n then local p=livingPending;livingPending=nil;p.cb({ok=false,result='No confirmation. Refresh sent mail before retrying.'})end end)
end)
RegisterNetEvent(E..'livingResult',function(n,ok,result)
 if source~=65535 or not livingPending or livingPending.n~=n then return end
 local p=livingPending;livingPending=nil;p.cb({ok=ok,result=result})
end)
RegisterNetEvent(E..'livingNotice',function(message)
 if source~=65535 or type(message)~='string' then return end
 if opened then send({type='notice',message=message})end
 TriggerEvent('frontier_hud:notify','Post',message)
end)
CreateThread(function()
 while true do
  Wait(1500)
  if GetResourceState('frontier_interaction')=='started' and playing()then
   local targets={}
   for id,p in pairs(FrontierLiving.desks)do targets[#targets+1]={id='post_'..id,label=p.name,detail='Bank clerk · letters & telegrams',event=E..'postalDesk',x=p.x,y=p.y,z=p.z,range=4,icon='document'}end
   for id,p in pairs(FrontierLiving.tables)do targets[#targets+1]={id='saloon_'..id,label=p.name,detail='Social games',event=E..'socialDesk',data={kind=p.kind},x=p.x,y=p.y,z=p.z,range=1.5,icon='shop'}end
   exports.frontier_interaction:Publish(targets)
  end
 end
end)
AddEventHandler(E..'postalDesk',function()open('post')end)

local socialSeq,socialPending=0,nil
RegisterNUICallback('socialAction',function(d,cb)
 if not opened or page~='social' or type(d)~='table' or socialPending then cb({ok=false});return end
 socialSeq=socialSeq%2147483646+1;local n=socialSeq;socialPending={n=n,cb=cb}
 TriggerServerEvent(E..'socialAction',n,d)
 SetTimeout(8000,function()if socialPending and socialPending.n==n then local p=socialPending;socialPending=nil;p.cb({ok=false,result='No confirmation. Refresh the table.'})end end)
end)
RegisterNetEvent(E..'socialResult',function(n,ok,result)
 if source~=65535 or not socialPending or socialPending.n~=n then return end
 local p=socialPending;socialPending=nil
 p.cb({ok=ok,result=result})
end)


-- Journal navigation and tracking are local preferences, separate from rewards.
local function sendQuest()
 if opened and page=='quests' then send({type='questData',data=questPage()}) end
end
local function nearestQuestRoute(category)
 local pos=GetEntityCoords(PlayerPedId())
 if category=='underworld' and GetResourceState('frontier_outlaw')=='started' then
  local ok,p=pcall(function()return exports.frontier_outlaw:NearestContact()end)
  if ok then return p end
 end
 local closest,best
 for id,p in pairs(services())do
  local c=p.category
  local n=tonumber(id:match('^site(%d+)$') or '')
  local match=c==category
  if category=='general' then match=n and n>=12 and n<=19
  elseif category=='board' then match=n and n>=30 and n<=35
  elseif category=='foreman' then match=n and n>=36 and n<=44
  elseif category=='freight' then match=n==43 or n==44
  elseif category=='wholesale' then match=c=='Grosshandel'
  elseif category=='registry' then match=c=='Registry' end
  if match then local dist=(pos.x-p.x)^2+(pos.y-p.y)^2+(pos.z-p.z)^2
   if not best or dist<best then best=dist;closest=p end
  end
 end
 return closest
end
RegisterNUICallback('questRoute',function(d,cb)
 local s=opened and page=='quests' and type(d)=='table' and FrontierQuests.steps[d.step]
 cb({ok=s and s.route and markRoute(nearestQuestRoute(s.route)) or false})
end)
RegisterNUICallback('questTrack',function(d,cb)
 if not opened or page~='quests' or not guide or type(d)~='table' or type(d.group)~='string' or (d.group~='' and not FrontierQuests.byId[d.group]) then cb({ok=false});return end
 tracked=d.group;SetResourceKvp('quest_track_'..guide.character,tracked)
 cb({ok=true,prefs=questPrefs()});sendQuest();publishGuide()
end)
RegisterNUICallback('questPreference',function(d,cb)
 if not opened or page~='quests' or not guide or type(d)~='table' or type(d.value)~='boolean' or (d.key~='hints' and d.key~='animations' and d.key~='hud' and d.key~='menu') then cb({ok=false});return end
 if d.key=='hints' then hints=d.value elseif d.key=='hud' then questHudEnabled=d.value elseif d.key=='menu' then menuHints=d.value else animations=d.value end
 local keys={hints='quest_hints_off_',animations='quest_animation_off_',hud='quest_hud_off_',menu='quest_menu_off_'}
 SetResourceKvpInt(keys[d.key]..guide.character,d.value and 0 or 1)
 cb({ok=true,prefs=questPrefs()});sendQuest();publishGuide()
end)
local billSeq,billPending=0,nil
RegisterNUICallback('billPay',function(d,cb)
 if not opened or page~='billing' or not playing() or billPending or type(d)~='table' or not ({medical=true,fine=true,commercial=true})[d.kind] or type(d.id)~='string' or #d.id>64 then cb({ok=false,code='unavailable'});return end
 billSeq=billSeq%2147483646+1
 local n=billSeq;billPending={seq=n,cb=cb}
 TriggerServerEvent(E..'billPay',n,d.kind,d.id)
 SetTimeout(15000,function()if billPending and billPending.seq==n then local p=billPending;billPending=nil;p.cb({ok=false,code='unavailable'})end end)
end)
RegisterNetEvent(E..'billResult',function(n,ok,code)
 if source~=65535 or not billPending or billPending.seq~=n then return end
 local p=billPending;billPending=nil;p.cb({ok=ok,code=code})
end)
local claimSeq,claimPending=0,nil
RegisterNUICallback('questClaim',function(d,cb)
 if not opened or page~='quests' or not questReady or type(d)~='table' or not FrontierQuests.byId[d.group] or claimPending then cb({ok=false,code='busy'});return end
 claimSeq=claimSeq%2147483646+1
 local n=claimSeq;claimPending={seq=n,cb=cb}
 TriggerServerEvent(E..'questClaim',n,d.group)
 SetTimeout(15000,function()if claimPending and claimPending.seq==n then local p=claimPending;claimPending=nil;p.cb({ok=false,code='unavailable'})end end)
end)
RegisterNetEvent(E..'questClaimResult',function(n,ok,code)
 if source~=65535 or not claimPending or claimPending.seq~=n then return end
 local p=claimPending;claimPending=nil;p.cb({ok=ok,code=code})
end)
RegisterNetEvent(E..'questSnapshot',function(d,step)
 if source~=65535 or type(d)~='table' or LocalPlayer.state.IsInSession~=true then return end
 local was=guide and guide.character==d.character and guide.completed or {}
 setGuide(d);sendQuest()
 if step and hints and not was[step] and questReady then
  local entryPoints={shop_visit=true,bank_visit=true,job_board=true,station_visit=true,stable_visit=true,freight_visit=true,company_view=true,saloon_visit=true,hospital_visit=true,sheriff_visit=true,outlaw_contact=true,outlaw_workshop_visit=true}
  for _,g in ipairs(FrontierQuests.groups)do
   for _,s in ipairs(g.steps)do if s.id==step then
    if tracked==g.id then TriggerEvent('frontier_hud:questCompleted',s.title)
    elseif entryPoints[step] then TriggerEvent('frontier_hud:questCompleted',{'Explore '..g.title[1]..' in /quests',g.title[2]..' in /quests entdecken'},true)end
    return
   end end
  end
 end
end)
RegisterNetEvent('vorp:SelectedCharacter',function()guide=nil;tracked=nil;questReady=false;publishGuide() end)
CreateThread(function()
 local inSession=false;local retry=0
 while true do
  Wait(1500)
  local session=LocalPlayer.state.IsInSession==true
  if not session then
   local had=guide~=nil;inSession=false;guide=nil;tracked=nil;questReady=false;retry=0;if had then publishGuide()end
  elseif not inSession or (not questReady and GetGameTimer()>=retry) then
   inSession=true;retry=GetGameTimer()+10000
   TriggerServerEvent(E..'questRequest')
  end
 end
end)
