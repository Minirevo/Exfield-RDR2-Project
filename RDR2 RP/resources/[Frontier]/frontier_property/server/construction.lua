local _ENV=PropertyRuntime
function buildingStages(e,i)
    if e.farm=='field' then return {{label='Prepare soil',materials={},tools={'farm_hoe'},seconds=e.seconds}} end
    local a,b={},{}
    for k,n in pairs(e.materials) do local first=math.max(1,math.floor(n*0.4)); a[k]=first; if n>first then b[k]=n-first end end
    local stages={{label='Foundation',materials=a,tools={'property_hammer'},seconds=math.max(10,math.floor(e.seconds*0.4))},
        {label='Structure',materials=b,tools={'property_hammer','property_saw'},seconds=math.max(10,math.floor(e.seconds*0.6))}}
    if i then stages[#stages+1]={label='Interior',materials=i.materials,tools={'property_hammer','property_saw'},seconds=i.seconds} end
    return stages
end
function buildingInfo(b)
    return {id=b.id,exterior=b.exterior,interior=b.interior,x=b.x,y=b.y,z=b.z,heading=b.heading,radius=b.radius,
        stage=b.stage,stages=b.stages,delivered=b.delivered,progress=b.progress,complete=b.complete,capacity=C.Exteriors[b.exterior].slots,furniture=b.furniture,locked=b.locked}
end

function contractLocked(b)
 local c=b and b.contract
 return c and (c.state=='offered' or c.state=='active' or c.state=='settling' or c.state=='refunding') or false
end
function plotHasContracts(s)
 for _,b in pairs(s.buildings)do if contractLocked(b) then return true end end
 return false
end
function contractor(id,b,manage)
 local c=b and b.contract
 return id and c and GetResourceState('frontier_business')=='started' and exports.frontier_business:ConstructionAccess(c.company,id,manage==true)==true or false
end
function siteRight(s,b,id,perm)
 if not s or s.status~='active' or not b or b.complete or (s.listing and s.listing.active) then return false end
 local c=b.contract
 if c and c.state=='active' then
  if perm=='deliver' and allowed(s,id,'deliver') then return true end
  return os.time()<c.expires and contractor(id,b,false)
 end
 if c and (c.state=='settling' or c.state=='refunding') then return false end
 return allowed(s,id,perm)==true
end
function contractInfo(s,b,id)
 local c=b.contract
 if not c then return nil end
 local own=owner(s,id)==true;local manage=contractor(id,b,true)
 if not own and not manage and not contractor(id,b,false) then return nil end
 return {id=c.id,company=c.company,companyName=c.companyName,amount=c.amount,state=c.state,expires=c.expires,
  canAccept=c.state=='offered' and manage and os.time()<c.expires and not b.complete,
  canCancel=(c.state=='offered' and (own or manage)) or (c.state=='active' and (manage or (own and os.time()>=c.expires)))}
end
function contractAction(src,s,b,id,a,d)
 if not b or s.status~='active' or (s.listing and s.listing.active) then return notice(src,'Construction site unavailable') end
 local c=b.contract
 if a=='contractOffer' then
  if not owner(s,id) or not (nearCamp(src,s) or close(src,b)) or b.complete or contractLocked(b) then return notice(src,'Select an unfinished uncontracted blueprint as the plot owner') end
  local amount=tonumber(d.amount)
  if not amount or amount%1~=0 or amount<1 or amount>1000000 or type(d.company)~='string' then return notice(src,'Invalid construction price or company') end
  local info=GetResourceState('frontier_business')=='started' and exports.frontier_business:ConstructionCompany(d.company)
  if not info then return notice(src,'Company unavailable') end
  local from=account(src,id);if not from then return notice(src,'Bank account unavailable') end
  queue({kind='constructionFund',actor=id,src=src,sid=s.id,bid=b.id,account=from,amount=amount,
   contract={id=uuid(),company=info.id,companyName=info.name,amount=amount,source=from,state='offered',expires=os.time()+172800}})
  return notice(src,'Funding construction offer...')
 end
 if not c or not contractLocked(b) then return notice(src,'No outstanding construction contract') end
 if a=='contractAccept' then
  if b.complete or c.state~='offered' or os.time()>=c.expires or not close(src,b) or not contractor(id,b,true) then return notice(src,'Approach the site as an authorized company shareholder') end
  local info=exports.frontier_business:ConstructionCompany(c.company)
  if not info or not info.bank then return notice(src,'Company bank unavailable') end
  c.bank=info.bank;c.state='active';c.expires=os.time()+604800;save()
  view(src,'site',s,b);return notice(src,'Contract accepted. Assigned workers may deliver materials and construct this blueprint.')
 elseif a=='contractCancel' then
  local info=contractInfo(s,b,id)
  if not info or not info.canCancel or not (nearCamp(src,s) or close(src,b)) then return notice(src,'Cancellation not permitted') end
  c.state='refunding';queue({kind='constructionRefund',actor=id,src=src,sid=s.id,bid=b.id,account=c.source,amount=c.amount})
  return notice(src,'Refund queued. Materials already built into the site remain there.')
 end
end
exports('CompanyConstructionSites',function(company)
 if GetInvokingResource()~='frontier_business' or not ready then return {} end
 local out={}
 for _,s in pairs(S.settlements)do if s.status=='active' then
  for _,b in pairs(s.buildings)do local c=b.contract
   if c and c.company==company and (c.state=='offered' or c.state=='active') and not b.complete and c.expires>os.time() then
    local stage=b.stages[b.stage]
    out[#out+1]={id=b.id,plot=s.id,kind='construction',name=s.name..' · '..C.Exteriors[b.exterior].label,
     point={x=b.x,y=b.y,z=b.z,heading=b.heading,width=2,length=2},contract={state=c.state,amount=c.amount,expires=c.expires},
     stage=stage and stage.label or '',progress=b.progress,seconds=stage and stage.seconds or 0,storage=true,
     entry={mode='manual',task='construct',actions={deliver=true,work=true}}}
   end
  end
 end end
 return out
end)

function stopConstruction(src,msg)
 workers[src]=nil;TriggerClientEvent(E..'constructionEnd',src,msg)
end
RegisterNetEvent(E..'constructionStrike',function(seq,elapsed)
 local src=tonumber(source);local w=workers[src]
 if not w or not w.challenge or w.hit or type(seq)~='number' or seq~=w.challenge.seq or type(elapsed)~='number' or elapsed%1~=0 then return end
 local q=w.challenge;local observed=GetGameTimer()-q.started
 if elapsed<0 or elapsed>1600 or observed-elapsed< -25 or observed-elapsed>math.max(100,math.min(350,GetPlayerPing(src)+120)) then return end
 if q.attempted then return end;q.attempted=true
 if math.abs(elapsed/1600-q.target)<=.18 then w.hit=true;w.lastHit=GetGameTimer();TriggerClientEvent(E..'constructionResult',src,seq,true)
 else TriggerClientEvent(E..'constructionResult',src,seq,false) end
end)
