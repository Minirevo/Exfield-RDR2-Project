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
local pages={social=true,activities=true,post=true,character=true,trade=true,business=true,contracts=true,employment=true,properties=true,transport=true,licenses=true,professions=true,news=true,wiki=true,settings=true}
local function send(d)SendNUIMessage(d)end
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
  if ok and n then for _,k in ipairs({'hunger','thirst','energy','stamina'})do out[k]=n[k]/10 end end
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
local function open(target)
 if not ready or opened or not playing() or IsNuiFocused() then return false end
 cancelHandoff()
 opened=true;SetNuiFocus(true,true);SetNuiFocusKeepInput(false)
 send({type='open',available=available(),page=pages[target] and target or 'character'})
 request(pages[target] and target or 'character')
 return true
end
RegisterCommand('frontier_character',function()if opened then close()else open('character')end end,false)
AddEventHandler(E..'open',function()open('character')end)
RegisterCommand('frontier_journal',function()open('activities')end,false)
RegisterCommand('post',function()open('post')end,false)
RegisterCommand('saloon',function()open('social')end,false)
AddEventHandler(E..'socialDesk',function(d)open('social');if type(d)=='table' and type(d.kind)=='string'then SetTimeout(250,function()send({type='socialTab',tab=d.kind})end)end end)
RegisterNUICallback('ready',function(_,cb)ready=true;cb({ok=true})end)
RegisterNUICallback('close',function(_,cb)close();cancelHandoff();cb({ok=true})end)
RegisterNUICallback('page',function(d,cb)if opened and type(d)=='table' and pages[d.page] then request(d.page);cb({ok=true})else cb({ok=false})end end)
RegisterNetEvent(E..'response',function(s,target,ok,data)
 if source~=65535 or not opened or not pending or pending.seq~=s or pending.page~=target then return end
 pending=nil
 if ok and type(data)=='table' then
  if target=='character' then data.needs=localState() end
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

RegisterNUICallback('serviceRoute',function(d,cb)
 local p=opened and type(d)=='table' and type(d.id)=='string' and services()[d.id]
 if not p or not playing() then cb({ok=false});return end
 local ok=pcall(function()
  Citizen.InvokeNative(0x9E0AB9AAEE87CE28)
  Citizen.InvokeNative(0x3D3D15AF7BCAAF83,joaat('COLOR_RED'),true,true)
  Citizen.InvokeNative(0x64C59DD6834FA942,p.x+0.0,p.y+0.0,p.z+0.0,false)
  Citizen.InvokeNative(0x4426D65E029A4DC0,true)
 end)
 cb({ok=ok})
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
   for id,p in pairs(FrontierLiving.desks)do targets[#targets+1]={id='post_'..id,label=p.name,detail='Letters & telegrams',event=E..'postalDesk',x=p.x,y=p.y,z=p.z,range=4,icon='document'}end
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

-- Separate local postal clerks, streamed only near the bank, no server entities.
local clerks={}
local function removeClerk(id)
 local p=clerks[id];if p and DoesEntityExist(p)then DeleteEntity(p)end;clerks[id]=nil
end
CreateThread(function()
 while true do
  local pos=GetEntityCoords(PlayerPedId())
  for id,d in pairs(FrontierLiving.desks)do
   local dist=(pos.x-d.x)^2+(pos.y-d.y)^2+(pos.z-d.z)^2
   if clerks[id] and not DoesEntityExist(clerks[id])then clerks[id]=nil end
   if playing() and dist<900 and not clerks[id] then
    local h=joaat('S_M_M_BankClerk_01');RequestModel(h,false)
    local deadline=GetGameTimer()+2500
    while not HasModelLoaded(h)and GetGameTimer()<deadline do Wait(50)end
    if HasModelLoaded(h)then
     local ok,p=pcall(CreatePed,h,d.x,d.y,d.z,d.h,false,false,false,false)
     if ok and p and p~=0 and DoesEntityExist(p)then
      clerks[id]=p;SetEntityAsMissionEntity(p,true,true)
      pcall(Citizen.InvokeNative,0x283978A15512B2FE,p,true)
      SetEntityInvincible(p,true);SetBlockingOfNonTemporaryEvents(p,true)
      pcall(function()exports.frontier_lib:GroundStaticPed(p,d.x,d.y,d.z)end)
      FreezeEntityPosition(p,true)
     end
     SetModelAsNoLongerNeeded(h)
    end
   elseif (not playing() or dist>1600)and clerks[id]then removeClerk(id)end
  end
  Wait(2000)
 end
end)
AddEventHandler('onClientResourceStop',function(n)if n==GetCurrentResourceName()then for id in pairs(clerks)do removeClerk(id)end end end)
