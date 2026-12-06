local L,C,R=LogisticsRuntime,LogisticsConfig,LogisticsRules
local H=exports.frontier_horses
L.transportActions={}
function L.transportListed(id)
 return L.V("SELECT id FROM fl_transport_offers WHERE active_asset=? AND state IN ('open','payment')",{id})
end
local function account(src,typ,id)
 return L.check(L.account(src,typ,id,'finance'),'Authorized bank account required')
end
local function here(src)
 return L.check(L.storageYard(src),'Approach a transport stable')
end
local function owns(src,w)
 L.check(w and not w.rental and L.right(src,w,'trade') and L.account(src,w.owner_type,w.owner_id,'finance'),'Asset owner or authorized finance manager required')
 return w
end
local function noFreight(w)
 return #L.freight(w.id)==0 and not L.V("SELECT id FROM fl_contracts WHERE wagon_id=? AND state NOT IN ('complete','cancelled','failed') LIMIT 1",{w.id})
end
local function localWagon(src,w,yard)
 owns(src,w);L.check(w.state=='stored' and w.stable_id==yard.id and not L.wagonBusy(w.id) and tonumber(w.stolen)==0,'Store your available wagon here first')
 local ok,b=L.I:LogisticsRead(L.route(w.id))
 L.check(ok and #b.slots==0 and noFreight(w),'Unload wagon and finish freight first')
end
local function eligibleRenter(src,typ,id)
 L.check(not L.V("SELECT id FROM fl_transport_rentals WHERE renter_type=? AND renter_id=? AND state IN ('debt','returning') LIMIT 1",{typ,id}),'Settle outstanding rental debt first')
 L.check(not L.V("SELECT id FROM fl_jobs WHERE kind IN ('rent','privateRent') AND state='purchase' AND JSON_UNQUOTE(JSON_EXTRACT(payload,'$.ownerType'))=? AND JSON_UNQUOTE(JSON_EXTRACT(payload,'$.ownerId'))=? LIMIT 1",{typ,id}),'Rental payment already pending')
end
function L.rentalInsert(tx,j,d,provider,initial)
 tx[#tx+1]={query=[[INSERT INTO fl_transport_rentals(id,wagon_id,renter_type,renter_id,renter_bank,provider_bank,home,rate,deposit,fee,initial_condition,value_minor,expires,state,created)
 VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,'active',?)]],values={j.id,j.wagon_id,d.ownerType,d.ownerId,d.bank,provider,d.stable,d.rate,d.deposit,d.fee,initial,d.value,L.now()+d.hours*3600,L.now()}}
end
function L.transportActions.rent(src,w,d,typ,id)
 local yard=here(src);L.check(not yard.private and L.dealer(src),'Public rental counter required')
 local model=d.model;local offer=L.check(C.EnabledModels[model] and C.Rental[model],'Wagon unavailable')
 local price,fee=R.rentalQuote(offer.rate,offer.deposit,d.hours);L.check(price,'Invalid rental duration')
 eligibleRenter(src,typ,id)
 local team={};for i=1,C.Wagons[model].horses do team[i]=L.uuid() end
 L.newJob('rent',L.cid(src),L.uuid(),{ownerType=typ,ownerId=id,model=model,name='Rental '..C.Wagons[model].name,bank=account(src,typ,id),price=price,quality=50,stable=yard.id,team=team,rental=true,rate=offer.rate,deposit=offer.deposit,fee=fee,hours=d.hours,value=C.PriceMinor[model]},'purchase')
 return 'Rental queued. Refresh the registry to deploy your wagon.'
end
function L.transportActions.returnRental(src,w,d)
 L.check(w and w.rental and L.right(src,w,'trade') and w.state=='stored' and not L.wagonBusy(w.id),'Stored rental unavailable')
 local yard=here(src);L.check(yard.id==w.stable_id,'Visit rental home stable first')
 local ok,box=L.I:LogisticsRead(L.route(w.id));L.check(ok,'Cargo unavailable')
 L.rentalReturn(src,w,yard,box);return 'Rental returned; settlement queued'
end
function L.transportActions.extendRental(src,w,d)
 L.check(w and w.rental and L.right(src,w,'trade') and not L.wagonBusy(w.id),'Rental unavailable')
 local r=L.S("SELECT * FROM fl_transport_rentals WHERE id=? AND state='active'",{w.rental.id})
 L.check(r and tonumber(r.expires)>L.now(),'Overdue rentals must be returned')
 local price=R.rentalQuote(tonumber(r.rate),0,d.hours);L.check(price,'Invalid duration')
 local bank=account(src,w.owner_type,w.owner_id);L.check(bank==tonumber(r.renter_bank),'Rental account mismatch')
 L.newJob('rentExtend',L.cid(src),w.id,{ownerType=w.owner_type,ownerId=w.owner_id,bank=bank,price=price,hours=d.hours,rental=r.id},'rent_extend')
 return 'Extension queued'
end
function L.transportActions.settleRental(src,w,d,typ,id)
 local r=L.S("SELECT * FROM fl_transport_rentals WHERE id=? AND state='debt'",{d.id})
 L.check(r and r.renter_type==typ and r.renter_id==id and account(src,typ,id)==tonumber(r.renter_bank),'Outstanding rental not found')
 L.U("UPDATE fl_transport_rentals SET state='returning' WHERE id=? AND state='debt'",{r.id})
 return 'Settlement queued'
end
function L.rentalReturn(src,w,yard,box)
 local r=L.check(L.S("SELECT * FROM fl_transport_rentals WHERE id=? AND state='active'",{w.rental.id}),'Rental unavailable')
 local private=tonumber(r.provider_bank)>0
 L.check((private and yard.id==r.home) or (not private and not yard.private and not yard.horseOnly),'Return to issuing dealership or public yard for NPC rentals')
 L.check(#box.slots==0 and noFreight(w),'Unload all cargo and finish freight before return')
 local refund,debt,revenue=R.rentalSettlement(r,L.now(),tonumber(w.condition_value))
 local tx={{query="UPDATE fl_transport_rentals SET state='returning',returned=?,refund=?,debt=?,provider_due=? WHERE id=? AND state='active'",values={L.now(),refund,debt,private and revenue or 0,r.id}}}
 if private then
  tx[#tx+1]={query="UPDATE fl_wagons SET state='stored',rental_id='',locked=0,stable_id=?,updated_at=? WHERE id=? AND rental_id=?",values={r.home,L.now(),w.id,r.id}}
 else
  tx[#tx+1]={query="DELETE h FROM frontier_horses h JOIN fl_harnesses a ON a.horse_id=h.id WHERE a.wagon_id=? AND h.owner_type='rental' AND h.owner_id=?",values={w.id,r.id}}
  tx[#tx+1]={query='DELETE FROM fl_harnesses WHERE wagon_id=?',values={w.id}}
  tx[#tx+1]={query="UPDATE fl_wagons SET state='destroyed',rental_id='',updated_at=? WHERE id=? AND rental_id=?",values={L.now(),w.id,r.id}}
 end
 L.check(MySQL.transaction.await(tx),'Rental return pending')
 return true
end
local function saleDetails(src,w,kind,id,yard,includeTeam)
 if kind=='horse' then
  local ok,h=H:TransportSaleDetails(src,id,yard.id);L.check(ok,h);return h
 end
 L.check(not yard.horseOnly,'Wagon services require a freight yard');localWagon(src,w,yard)
 local team=L.assignments(w.id,w);L.check(#team==0 or includeTeam==true,'Clear draft assignment or include the entire team')
 local ids={};for _,a in ipairs(team)do ids[#ids+1]=tostring(a.horse_id)end
 if #ids>0 then local ok,why=H:TransportTeamSaleCheck(src,w.id,ids);L.check(ok,why) end
 return {name=w.name,model=w.model,quality=tonumber(w.quality),condition=tonumber(w.condition_value),ownerType=w.owner_type,ownerId=w.owner_id,team=ids}
end
function L.transportActions.listAsset(src,w,d)
 local yard=here(src);L.check(not yard.private or yard.manage and yard.public,'Enable your private dealership first')
 local kind=d.kind=='horse' and 'horse' or 'wagon'
 local asset=kind=='horse' and d.asset or w and w.id
 L.check(L.id(asset) and not L.transportListed(asset),'Asset already listed or unavailable')
 local mode=d.mode=='rent' and 'rent' or 'sale'
 L.check(mode~='rent' or kind=='wagon' and yard.private and yard.manage and yard.public,'Only private dealership wagons can be rented out')
 L.check(R.integer(d.price,1,100000),'Invalid price in cents')
 local details=saleDetails(src,w,kind,asset,yard,d.team==true or mode=='rent')
 if mode=='rent' then L.check(#details.team==C.Wagons[w.model].horses and details.condition>0 and R.integer(d.deposit,0,1000000),'A complete healthy draft team and valid deposit are required') end
 local target=''
 if d.target and d.target~='' then
  L.check(mode=='sale' and R.integer(tonumber(d.target),1,2147483647),'Invalid recipient server ID')
  target=L.check(L.cid(tonumber(d.target)),'Buyer is not online');L.check(target~=L.cid(src),'Cannot sell to yourself')
 end
 local seller=account(src,details.ownerType,details.ownerId);local id=L.uuid()
 local row={id=id,asset=asset,kind=kind,mode=mode,stable=yard.id,ownerType=details.ownerType,ownerId=details.ownerId,seller=seller,target=target,price=d.price,deposit=mode=='rent' and d.deposit or 0,details=details,created=L.now()}
 if kind=='horse' then local ok,why=H:TransportListHorse(src,row);L.check(ok,why)
 else
  L.check(L.U([[INSERT INTO fl_transport_offers(id,asset_id,active_asset,kind,mode,stable,seller_type,seller_id,seller_bank,target_id,price,deposit,state,details,created)
 VALUES(?,?,?,?,?,?,?,?,?,?,?,?,'open',?,?)]],{id,asset,asset,kind,mode,yard.id,details.ownerType,details.ownerId,seller,target,d.price,row.deposit,json.encode(details),row.created})==1,'Listing unavailable')
 end
 return 'Listing published'
end
function L.transportActions.cancelOffer(src,w,d)
 local o=L.check(L.S("SELECT * FROM fl_transport_offers WHERE id=? AND state='open'",{d.id}),'Listing unavailable')
 L.check(not (o.kind=='horse' and o.mode=='rent'),'Cancel horse hire in the stable rental showroom')
 L.check(account(src,o.seller_type,o.seller_id)==tonumber(o.seller_bank),'Seller permission required')
 L.U("UPDATE fl_transport_offers SET state='cancelled',active_asset=NULL WHERE id=? AND state='open'",{o.id})
 return 'Listing cancelled'
end
function L.transportActions.buyOffer(src,w,d,typ,id)
 local yard=here(src)
 local o=L.check(L.S("SELECT * FROM fl_transport_offers WHERE id=? AND state='open' AND stable=?",{d.id,yard.id}),'Listing unavailable')
 L.check((o.target_id=='' or o.target_id==L.cid(src)) and (o.seller_type~=typ or o.seller_id~=id),'Offer not available to this buyer')
 local bank=account(src,typ,id);L.check(bank~=tonumber(o.seller_bank),'Cannot buy your own offer')
 if o.mode=='rent' then
  L.check(o.kind=='wagon','Hire horses in the stable rental showroom')
  eligibleRenter(src,typ,id)
  local price,fee=R.rentalQuote(tonumber(o.price),tonumber(o.deposit),d.hours);L.check(price,'Invalid duration')
  local asset=L.check(L.wagon(o.asset_id),'Wagon missing')
  L.check(asset.state=='stored' and not asset.rental and not L.wagonBusy(asset.id) and asset.stable_id==o.stable,'Wagon unavailable')
  local j=L.uuid()
  L.check(MySQL.transaction.await({
   {query="UPDATE fl_transport_offers SET state='payment',buyer_type=?,buyer_id=?,buyer_bank=? WHERE id=? AND state='open'",values={typ,id,bank,o.id}},
   {query="INSERT INTO fl_jobs(id,kind,actor,wagon_id,state,payload,created_at) VALUES(?,'privateRent',?,?,'purchase',?,?)",values={j,L.cid(src),asset.id,json.encode({ownerType=typ,ownerId=id,bank=bank,price=price,fee=fee,rate=tonumber(o.price),deposit=tonumber(o.deposit),hours=d.hours,value=C.PriceMinor[asset.model],stable=o.stable,provider=tonumber(o.seller_bank),offer=o.id,initial=tonumber(asset.condition_value)}),L.now()}}
  }),'Rental reservation pending')
 else
  local dest=yard.id
  if yard.private then local best=math.huge;for _,v in ipairs(C.Depots) do local distance=L.dist(yard,v);if distance<best then best=distance;dest=v.id end end end
  local details=json.decode(o.details);details.destination=dest
  L.check(L.U("UPDATE fl_transport_offers SET state='payment',buyer_type=?,buyer_id=?,buyer_bank=?,details=? WHERE id=? AND state='open'",{typ,id,bank,json.encode(details),o.id})==1,'Listing changed')
 end
 return 'Purchase reserved. Refresh for settlement.'
end
function L.transportActions.publicRepair(src,w,d)
 local yard=here(src);L.check(not yard.private and not yard.horseOnly,'Public repair counter required');owns(src,w)
 L.check(w.state=='stored' and w.stable_id==yard.id and not L.wagonBusy(w.id) and not L.transportListed(w.id),'Store unlisted wagon here first')
 local price=math.max(25,math.floor(C.PriceMinor[w.model]*(100-tonumber(w.condition_value))/200))
 L.check(tonumber(w.condition_value)<100,'Wagon already repaired')
 L.newJob('publicRepair',L.cid(src),w.id,{ownerType=w.owner_type,ownerId=w.owner_id,bank=account(src,w.owner_type,w.owner_id),price=price},'transport_service')
 return 'Repair queued'
end
function L.transportActions.transferWagon(src,w,d)
 local yard=here(src);owns(src,w);L.check(not yard.horseOnly,'Wagon services require a freight yard')
 L.check(w.state=='stored' and w.stable_id~=yard.id and not L.transportListed(w.id) and not L.wagonBusy(w.id) and noFreight(w) and tonumber(w.stolen)==0,'Store an unlisted wagon and finish freight first')
 L.check(not yard.private or yard.work,'Stable access required')
 L.check(L.stableSpace(yard,w.id),'No wagon space')
 local ok,why=H:TransportQueueTransfer(src,w.id,yard.id,L.uuid(),C.TransferMinor,account(src,w.owner_type,w.owner_id));L.check(ok,why)
 return 'Transfer queued'
end
function L.transportActions.stableSetting(src,w,d)
 local ok,why=L.P:ConfigureTransportStable(src,d.id,d.mode,d.value);L.check(ok,why);return why
end
function L.transportJob(j,d)
 local paid,why=L.ECO:TransportPayment(j.id,'job')
 if not paid then
  if why=='insufficient_funds' then
   local tx={{query="UPDATE fl_jobs SET state='failed',issue=? WHERE id=?",values={why,j.id}}}
   if j.kind=='privateRent' then tx[#tx+1]={query="UPDATE fl_transport_offers SET state='open',buyer_type='',buyer_id='',buyer_bank=0 WHERE id=? AND state='payment'",values={d.offer}} end
   L.check(MySQL.transaction.await(tx),'Payment rejection pending')
  else L.check(false,why) end
  return
 end
 local tx={}
 if j.kind=='privateRent' then
  L.rentalInsert(tx,j,d,d.provider,d.initial)
  tx[#tx+1]={query="UPDATE fl_wagons SET rental_id=? WHERE id=? AND state='stored' AND rental_id=''",values={j.id,j.wagon_id}}
  tx[#tx+1]={query="UPDATE fl_transport_offers SET state='done',active_asset=NULL WHERE id=? AND state='payment'",values={d.offer}}
 elseif j.kind=='rentExtend' then
  tx[#tx+1]={query="UPDATE fl_transport_rentals SET expires=expires+?,fee=fee+? WHERE id=? AND state='active'",values={d.hours*3600,d.price,d.rental}}
 elseif j.kind=='publicRepair' then
  tx[#tx+1]={query='UPDATE fl_wagons SET condition_value=100 WHERE id=?',values={j.wagon_id}}
 elseif j.kind=='transfer' then
  local ok,e=H:TransportFinishTransfer(j.id);L.check(ok,e);return
 end
 tx[#tx+1]={query="UPDATE fl_jobs SET state='complete',issue='' WHERE id=? AND state=?",values={j.id,j.state}}
 L.check(MySQL.transaction.await(tx),'Transport transaction pending')
 if j.kind=='rentExtend' and L.entities[j.wagon_id] then L.entities[j.wagon_id].publishPending=true end
end
local nextTick=0
function L.transportTick()
 if L.now()<nextTick then return end;nextTick=L.now()+5
 for _,r in ipairs(L.Scan("SELECT * FROM fl_transport_rentals WHERE state='returning' ORDER BY returned,id LIMIT 10")) do
  local ok,why=true,nil
  if tonumber(r.debt)>0 then ok,why=L.ECO:TransportPayment(r.id,'debt') end
  if not ok and why=='insufficient_funds' then L.U("UPDATE fl_transport_rentals SET state='debt' WHERE id=? AND state='returning'",{r.id})
  elseif ok then
   if tonumber(r.refund)>0 then ok=L.ECO:TransportPayment(r.id,'refund') end
   if ok and tonumber(r.provider_due)>0 then ok=L.ECO:TransportPayment(r.id,'provider') end
   if ok then L.U("UPDATE fl_transport_rentals SET state='done' WHERE id=? AND state='returning'",{r.id}) end
  end
 end
 for _,o in ipairs(L.Scan("SELECT * FROM fl_transport_offers WHERE state='payment' AND mode='sale' ORDER BY created,id LIMIT 10")) do
  local paid,why=L.ECO:TransportPayment(o.id,'sale')
  if paid then local ok,e=H:TransportFinishSale(o.id);if not ok then L.tell(nil,e) end
  elseif why=='insufficient_funds' then L.U("UPDATE fl_transport_offers SET state='open',buyer_type='',buyer_id='',buyer_bank=0 WHERE id=? AND state='payment'",{o.id}) end
 end
end
function L.transportView(src,yard)
 local who=L.cid(src);local out={offers={},horses={},debts={},now=L.now(),transferPrice=C.TransferMinor}
 for _,o in ipairs(L.Q("SELECT * FROM fl_transport_offers WHERE stable=? AND state IN ('open','payment') ORDER BY created DESC LIMIT 100",{yard.id})) do
  local own=o.seller_type=='character' and o.seller_id==who or o.seller_type=='company' and L.right(src,{owner_type='company',owner_id=o.seller_id},'trade')
  if not (o.kind=='horse' and o.mode=='rent') and (own or (o.state=='open' and (o.target_id=='' or o.target_id==who))) then
   out.offers[#out.offers+1]={id=o.id,kind=o.kind,mode=o.mode,price=tonumber(o.price),deposit=tonumber(o.deposit),state=o.state,details=json.decode(o.details),own=own==true}
  end
 end
 if not yard.private or yard.manage and yard.public then out.horses=H:TransportSaleCandidates(src,yard.id) end
 for _,r in ipairs(L.Q("SELECT id,renter_type,renter_id,debt,state FROM fl_transport_rentals WHERE state='debt' AND (renter_id=? OR renter_type='company')",{who})) do
  if r.renter_type=='character' and r.renter_id==who or r.renter_type=='company' and L.right(src,{owner_type='company',owner_id=r.renter_id},'finance') then out.debts[#out.debts+1]={id=r.id,debt=tonumber(r.debt),company=r.renter_type=='company' and r.renter_id or ''} end
 end
 return out
end
