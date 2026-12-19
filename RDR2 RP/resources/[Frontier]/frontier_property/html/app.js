'use strict';
const $=id=>document.getElementById(id);
let state=null;const lastTabs=new Map();
const entries=x=>Object.entries(x||{}), vals=x=>Object.values(x||{});
const money=n=>'$'+(Number(n||0)/100).toFixed(2);
const materials=x=>entries(x).map(([k,n])=>n+' '+k.replace(/_/g,' ')).join(' · ');
function node(tag,text,parent){const el=document.createElement(tag);if(text!==undefined)el.textContent=text;if(parent)parent.append(el);return el}
function button(parent,label,fn){const el=node('button',label,parent);el.type='button';el.onclick=fn;return el}
function input(parent,type,value,placeholder){const el=node('input',undefined,parent);el.type=type;el.value=value??'';el.placeholder=placeholder||'';return el}
function select(parent,options){const el=node('select',undefined,parent);for(const [key,label] of options){const o=node('option',label,el);o.value=key}return el}
function section(parent,title){const el=node('section',undefined,parent);node('h2',title,el);return el}
async function post(route,data){const r=await fetch('https://'+GetParentResourceName()+'/'+route,{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(data||{})});return r.json()}
function act(action,data={}){post('action',{action,data}).then(r=>{if(!r.ok)$('status').textContent='Menu not active. Reopen and try again.'}).catch(()=>{$('status').textContent='Request failed.'})}
function args(data={}){return {sid:state.settlement?.id,bid:state.building?.id,...data}}
function refresh(){if(!state)return;act(state.kind,args(state.kind==='furnitureEdit'?{fid:state.target.id}:{}))}
function confirmInline(parent,label,fn){const b=button(parent,label,()=>{b.textContent='Confirm '+label; b.onclick=()=>{b.disabled=true;fn()}})}
function sketch(parent,d,kind){const art=node('div',undefined,parent);art.className='catalogue-sketch';const type=kind==='building'?(d.farm?'FIELD':d.transport?'STABLE':d.interior?'HOUSE':'SHELTER'):(d.station?'WORKSHOP':(d.role==='seat'||d.name?.match(/chair|bench/i))?'SEATING':(['dining','counter','card'].includes(d.role)||d.name?.match(/table|counter/i))?'TABLE':'OBJECT');art.dataset.shape=type;node('span',type,art);node('small','Schematic · inspect actual model in world',art);return art}
function propertyTabs(root,s){
 const nav=$('sections'),labels=['Overview','Construction','Buildings','Furniture','Facilities','Members','Finances','Settings'],panels={},buttons={};
 let active=state.kind==='furnitureMenu'?'Furniture':lastTabs.get(s.id)||'Overview';if(!labels.includes(active))active='Overview';
 function show(label){lastTabs.set(s.id,label);for(const l of labels){panels[l].hidden=l!==label;buttons[l].setAttribute('aria-pressed',String(l===label))}root.scrollTop=0}
 nav.hidden=false;for(const label of labels){buttons[label]=button(nav,label,()=>show(label));buttons[label].dataset.fwKey=label;panels[label]=node('div',undefined,root);panels[label].className='page'}show(active);return panels
}
function contractCard(parent,s,b){
 const c=b.contract,a={sid:s.id,bid:b.id};const box=section(parent,'Construction contract');
 if(c){node('p',c.companyName+' · '+money(c.amount)+' · '+c.state,box);if(c.canAccept)confirmInline(box,'Accept funded contract',()=>act('contractAccept',a));if(c.canCancel)confirmInline(box,'Cancel and refund escrow',()=>act('contractCancel',a));if(['offered','active','settling','refunding'].includes(c.state))return;}
 if(s.owner&&!b.complete){const company=select(box,vals(state.contractCompanies).map(x=>[x.id,x.name])),amount=input(box,'number',25);amount.min=.01;amount.step=.01;node('p','Fixed company payment in dollars, held in escrow. Contractor uses the existing blueprint; materials already delivered stay with the site.',box);if(company.options.length)confirmInline(box,'Fund offer',()=>act('contractOffer',{...a,company:company.value,amount:Math.round(Number(amount.value)*100)}));else node('p','No active companies.',box)}
}
function render(){
 const root=$('content');root.replaceChildren();$('sections').replaceChildren();$('sections').hidden=true;const s=state.settlement,b=state.building;
 $('title').textContent=s?.name||({shop:'General store',market:'Global settlement market'}[state.kind]||'Frontier Property');
 button(root,'Refresh',refresh);
 if(state.kind==='shop'){node('p','Purchases are paid from your bank and delivered to your inventory.',root);for(const item of vals(state.shop)){const r=node('article',item.name+' · '+money(item.price)+' · '+item.grams/1000+' kg',root);const b=button(r,'Buy',()=>{b.disabled=true;$('status').textContent='Submitting purchase…';act('buyItem',{item:item.id});setTimeout(()=>{b.disabled=false},2500)})}return}
 if(state.kind==='market'){
  const offers=vals(state.market);node('h2','Available settlements',root);
  const search=input(root,'search','','Find a settlement…');const cards=node('div',undefined,root);cards.className='property-cards';
  const renderOffers=()=>{cards.replaceChildren();const visible=offers.filter(o=>(window.FrontierLocale?.matches(o.name,search.value.trim())??String(o.name).toLowerCase().includes(search.value.trim().toLowerCase())));for(const offer of visible){const r=node('article',undefined,cards);node('h3',offer.name,r);node('p',offer.radius+'m territory · '+offer.buildings+' buildings',r);node('strong',money(offer.price),r);confirmInline(r,'Buy entire settlement',()=>act('buySettlement',{sid:offer.id,price:offer.price}))}if(!visible.length)node('p','No matching settlements.',cards)};
  search.oninput=renderOffers;renderOffers();return
 }
 if(!s)return;
 if(state.kind==='furnitureEdit'){
  const f=state.target;if(!f)return;
  $('title').textContent=f.name;const box=section(root,'Manage furniture');
  if(f.blocked){node('p',f.blocked,box);return}
  node('p','Move this item without paying again, or return it to your inventory.',box);
  button(box,'Move furniture',()=>act('moveFurniture',args({fid:f.id})));
  confirmInline(box,'Pick up furniture',()=>act('removeFurniture',args({fid:f.id})));
  return;
 }
 if(state.kind==='site'&&b){
  const stage=Array.isArray(b.stages)?b.stages[b.stage-1]:b.stages[b.stage];if(!stage||b.complete){node('p','Construction finished.',root);return}
  contractCard(root,s,b);
  node('h2',stage.label,root);node('p','Tools: '+vals(stage.tools).join(', '),root);
  const progress=node('progress',undefined,root);progress.max=stage.seconds;progress.value=b.progress;
  const perStrike=Math.max(4,Math.ceil(stage.seconds/Math.max(2,Math.min(18,Math.ceil(stage.seconds/24)))));node('p',Math.round(100*b.progress/stage.seconds)+'% completed · '+Math.ceil((stage.seconds-b.progress)/perStrike)+' successful strikes remaining',root);
  for(const [k,n] of entries(stage.materials)){const left=n-(b.delivered?.[k]||0);const r=node('article',k+' · '+(n-left)+' / '+n,root);if(left>0&&s.rights.deliver){const q=input(r,'number',Math.min(left,5));q.min=1;q.max=left;button(r,'Deliver',()=>act('deliver',args({item:k,quantity:Number(q.value)})))}}
  if(s.rights.work)button(root,'Start construction QTE',()=>act('work',args()));button(root,'Stop work',()=>act('stopWork',args()));return
 }
 if(state.kind==='interior'&&b){
  button(root,'Leave building',()=>act('exit'));node('p','Furnishing capacity: '+b.capacity+' slots',root);
  node('p','Use a furniture item from Frontier Inventory to place it.',root);
  for(const [id,f] of entries(b.furniture)){const r=node('article',f.item,root);if(s.rights.furnish){button(r,'Move',()=>act('moveFurniture',args({fid:id})));button(r,'Pick up',()=>act('removeFurniture',args({fid:id})))}}return
 }
 const p=propertyTabs(root,s);
 const prep=section(p.Overview,'Land preparation');node('p','Close this menu, look at a tree trunk and use /propertyclear to permanently hide supported trees on your own plot. /propertyrestore restores the nearest cleared tree. No resources are gained.',prep);node('p','For a saloon or restaurant, register a counter, open its Establishment tab, choose a type and link the furniture. In link mode, use /propertyentrance at the customer entrance and /propertyfinish when done.',prep);
 const guide=section(p.Overview,'Build your settlement');const completed=vals(state.buildings).filter(b=>b.complete);const furnished=vals(state.furniture);const steps=[['Claim land',true,'Your settlement is ready.'],['Choose a building',vals(state.buildings).length>0,'Open Construction to inspect a real model before confirming.'],['Finish construction',completed.length>0,'Deliver stage materials, then work with tools.'],['Furnish your venue',furnished.length>0,'Open Furniture to buy or place objects directly.'],['Open for business',furnished.some(f=>(state.furnitureCatalogue?.[f.item]?.role==='counter'||f.item==='property_counter')),'Place a functional sales counter, then register it with a company.']];for(const [title,done,sub]of steps){const a=node('article',undefined,guide);a.className='setup-step';node('strong',(done?'✓ ':'○ ')+title,a);node('p',sub,a)}
 const shortcut=node('div',undefined,p.Overview);shortcut.className='property-cards';
 for(const [label,sub] of [['Construction','Plan projects and funded contracts'],['Buildings','Existing structures and construction stages'],['Furniture','Place kits and decorate'],['Facilities','Register or transfer farm and production assets']]){const r=node('article',undefined,shortcut);node('h3',label,r);node('p',sub,r);button(r,'Open '+label.toLowerCase(),()=>[...$('sections').querySelectorAll('button')].find(x=>x.dataset.fwKey===label)?.click())}
 const catalogue=section(p.Furniture,'Furnish your property');node('p','Buy and place directly from your bank balance, or use a kit you already own. Preview is free; payment happens only on confirmation.',catalogue);
 const defs=entries(state.furnitureCatalogue).sort((a,b)=>a[1].name.localeCompare(b[1].name)),cat=select(catalogue,[['all','All categories'],...[...new Set(defs.map(([,d])=>d.category||'Furniture'))].sort().map(x=>[x,x])]),roles={decor:'Decoration',seat:'Seating',dining:'Dining table',storage:'Storage',counter:'Sales counter',card:'Gaming table',door:'Door or gate',station:'Production station',wagon:'Wagon construction',piano:'Piano'},role=select(catalogue,[['all','All functions'],...entries(roles)]),search=input(catalogue,'search','','Search furniture'),pageBar=node('div',undefined,catalogue);
 pageBar.className='catalogue-pagination';let page=0;
 const prev=button(pageBar,'Previous',()=>{page--;showFurniture()}),pageLabel=node('span','',pageBar),next=button(pageBar,'Next',()=>{page++;showFurniture()}),cards=node('div',undefined,catalogue);cards.className='property-cards visual-catalogue';
 function showFurniture(){const matches=defs.filter(([,d])=>(cat.value==='all'||d.category===cat.value)&&(role.value==='all'||(d.role||'decor')===role.value)&&(window.FrontierLocale?.matches(d.name,search.value.trim())??d.name.toLowerCase().includes(search.value.toLowerCase().trim())));const pages=Math.max(1,Math.ceil(matches.length/24));page=Math.max(0,Math.min(page,pages-1));pageLabel.textContent=matches.length+' · '+(page+1)+' / '+pages;prev.disabled=page===0;next.disabled=page>=pages-1;cards.replaceChildren();if(!matches.length)node('p','No matching furniture.',cards);for(const [id,d]of matches.slice(page*24,page*24+24)){const r=node('article',undefined,cards);sketch(r,d,'furniture');node('h3',d.name,r);node('p',(roles[d.role]||d.category||'Furniture')+' · '+money(d.price),r);if(d.description)node('p',d.description,r);if(d.snapLength)node('small','Repeat and snap placement',r);if(s.owner){button(r,'Buy & preview · '+money(d.price),()=>act('furniturePlace',args({item:id,purchase:true})));button(r,'Use owned kit',()=>act('furniturePlace',args({item:id})))}}}
 const resetFurniture=()=>{page=0;showFurniture()};cat.onchange=resetFurniture;role.onchange=resetFurniture;search.oninput=resetFurniture;showFurniture();
 if(s.rights.furnish){const placed=section(p.Furniture,'Placed furniture');
  node('p','Use G at any placed item to manage it. Scroll through interactions for functional furniture. Mark distant furniture to find it.',placed);
  const find=input(placed,'search','','Search placed furniture'),list=node('div',undefined,placed);
  function showPlaced(){list.replaceChildren();const pieces=entries(state.furniture).filter(([,f])=>window.FrontierLocale?.matches(f.name||f.item,find.value.trim())??String(f.name||f.item).toLowerCase().includes(find.value.trim().toLowerCase())).sort((a,b)=>(a[1].distance??Infinity)-(b[1].distance??Infinity)||a[0].localeCompare(b[0]));
   if(!pieces.length)node('p','No matching furniture.',list);
   for(const [id,f]of pieces){const r=node('article',undefined,list);node('strong',f.name||f.item,r);if(Number.isFinite(f.distance))node('small',' · '+Math.round(f.distance)+'m',r);if(f.nearby)button(r,'Manage furniture',()=>act('furnitureEdit',args({fid:id})));else button(r,'Mark on map',()=>act('furnitureMark',args({fid:id})))}
  }find.oninput=showPlaced;showPlaced();
 }
 const facilities=section(p.Facilities,'Operational ownership');node('p','Assign completed fields and placed workshops from camp. Ownership changes preserve physical assets and crops; relink storage and configure staff rights afterwards. Chests retain their existing safe inventory-linking workflow.',facilities);
 if(!s.owner)node('p','Only settlement owners can assign facility ownership.',facilities);
 else {
  for(const [kind,title] of [['farm','Farms & wells'],['production','Production stations'],['storage','Storage & retail']]){
   const area=section(facilities,title),list=vals(state.facilities).filter(f=>f.kind===kind);if(!list.length){node('p','No facilities of this type.',area);continue}
   const chosen=new Set();
   if(kind!=='storage'){const ownerSelect=select(area,[['','Private operation'],...vals(state.facilityCompanies?.[kind]).map(c=>[c.id,c.name])]);const assign=button(area,'Assign selected facilities',()=>{if(!chosen.size)return;const confirm=node('div',undefined,area);node('p','Assign '+chosen.size+' facilities? Linked storage and employee assignments will be reset for changed owners.',confirm);button(confirm,'Confirm assignment',()=>act('facilityAssign',args({ids:[...chosen],company:ownerSelect.value,confirm:'ASSIGN'})));button(confirm,'Cancel',()=>confirm.remove());});assign.disabled=true;area._assign=assign;}
   for(const f of list){const r=node('article',undefined,area);const l=node('label',undefined,r);if(kind!=='storage'){const cb=input(l,'checkbox');cb.disabled=!f.canAssign;cb.onchange=()=>{if(cb.checked)chosen.add(f.id);else chosen.delete(f.id);area._assign.disabled=!chosen.size||chosen.size>32;}}node('strong',f.name,l);node('p',f.ownerName+(f.linked?' · Storage linked':kind==='storage'?'':' · No linked storage'),r);button(r,'Mark on map',()=>act('facilityMark',args({id:f.id})));button(r,'Open nearby',()=>act('facilityOpen',args({id:f.id})));}
  }
 }

 const summary=node('div',undefined,p.Overview);summary.className='metrics';
 for(const [label,value] of [['Territory',s.radius+'m'],['Buildings',String(vals(state.buildings).length)],['Weekly tax',money(s.tax)],['Outstanding',money(s.debt)]]){const m=node('article',undefined,summary);node('small',label,m);node('strong',value,m)}
 if(s.rights.expand)confirmInline(p.Construction,'Expand +25m · '+money(s.expansion),()=>act('expand',args()));
 if(s.rights.finance&&s.debt>0)button(p.Finances,'Pay tax',()=>act('tax',args()));
 if(s.rights.furnish){button(p.Buildings,'Manage plot furniture',()=>act('furnitureMenu',args()));for(const [id,f] of entries(state.legacyFurniture)){const r=node('article','Legacy interior item: '+f.item,p.Buildings);button(r,'Recover to inventory',()=>act('removeFurniture',args({bid:f.bid,fid:id})))}}
 if(s.rights.storage)button(p.Overview,'Camp chest',()=>act('chest',args()));
 if(s.rights.members){const sec=section(p.Members,'Settlement management');const name=input(p.Settings,'text',s.name);name.maxLength=60;button(p.Settings,'Rename',()=>act('rename',args({name:name.value})));if(s.owner)button(p.Settings,s.map?'Hide map marker':'Show map marker',()=>act('map',args()));
  const target=input(sec,'number','','Online player ID');const rights={};const list=node('div',undefined,sec);for(const k of vals(state.permissions)){const label=node('label',undefined,list);rights[k]=input(label,'checkbox');label.append(document.createTextNode(k))}
  button(sec,'Set member permissions',()=>act('member',args({target:Number(target.value),rights:Object.fromEntries(entries(rights).map(([k,v])=>[k,v.checked]))})));
  button(sec,'Remove member',()=>act('member',args({target:Number(target.value),remove:true})));
  if(s.owner){confirmInline(sec,'Add co-owner',()=>act('coowner',args({target:Number(target.value)})));confirmInline(sec,'Relinquish own co-ownership',()=>act('relinquish',args({confirm:'RELINQUISH'})))}
  for(const [id,r] of entries(s.members)){const row=node('article',id+' · '+entries(r).filter(([,v])=>v).map(([k])=>k).join(', '),sec);button(row,'Edit permissions',()=>{for(const [k,v] of entries(rights))v.checked=r[k]===true;button(row,'Save selected permissions',()=>act('member',args({character:id,rights:Object.fromEntries(entries(rights).map(([k,v])=>[k,v.checked]))})));});button(row,'Remove',()=>act('member',args({character:id,remove:true})))};
 }
 if(s.rights.build){const sec=section(p.Construction,'Choose a building');node('p','Inspect the actual streamed model at your chosen position before confirming. Materials are delivered at the construction site. Avoid slopes.',sec);
 const cats=[...new Set(vals(state.catalogue).filter(e=>e.available!==false).map(e=>e.category))].sort(),cat=select(sec,[['all','All buildings'],...cats.map(c=>[c,c])]),search=input(sec,'search','','Find a building…'),grid=node('div',undefined,sec);grid.className='property-cards visual-catalogue';
 function populate(){grid.replaceChildren();for(const [key,e]of entries(state.catalogue).filter(([,e])=>e.available!==false&&(cat.value==='all'||e.category===cat.value)&&(window.FrontierLocale?.matches(e.label,search.value.trim())??String(e.label).toLowerCase().includes(search.value.trim().toLowerCase())))){const r=node('article',undefined,grid);sketch(r,e,'building');node('h3',e.label,r);node('small',e.category+' · '+e.radius+'m clearance radius',r);node('p',e.description||(e.interior?'Usable interior shell':'Open structure'),r);node('p',materials(e.materials),r);node('small',e.slots+' furnishing reference slots · '+Math.max(3,Math.ceil(e.seconds/24))+' successful work rounds (approx.)',r);button(r,'Inspect & place',()=>act('plan',args({exterior:key})))}}cat.onchange=populate;search.oninput=populate;populate();
 }
  node('p','Place door kits through the Furniture tab. Press G beside a door to open or close it. Use /propertydoorlock beside an unlinked door to lock or unlock it. Linked venue doors follow opening hours.',p.Settings);
 const sec=section(p.Buildings,'Buildings');
 for(const v of vals(state.buildings)){const e=state.catalogue[v.exterior];const r=node('article',e.label+' · '+(v.complete?'Complete':'Stage '+v.stage)+' · '+v.capacity+' slots',sec);const a={sid:s.id,bid:v.id};
  if(v.complete&&s.rights.move)button(r,'Relocate',()=>act('move',a));
  if(v.complete&&s.rights.build){const choices=entries(state.catalogue).filter(([,n])=>n.available!==false&&n.category===e.category&&n.interior===e.interior&&n.slots>e.slots);if(choices.length){const up=select(r,choices.map(([k,n])=>[k,n.label]));confirmInline(r,'Upgrade',()=>act('upgrade',{...a,exterior:up.value}))}}
  if(!v.complete||v.contract)contractCard(r,s,v);
  if(s.rights.demolish)confirmInline(r,'Demolish without refund',()=>act('demolish',{...a,confirm:'DEMOLISH'}));
 }
 if(s.owner){const sec=section(p.Finances,'Global market');const price=input(sec,'number',s.listing?.price||50000);node('span',' price in cents',sec);button(sec,'List settlement',()=>act('list',args({price:Number(price.value)})));if(s.listing){button(sec,'Approve sale',()=>act('approve',args()));button(sec,'Cancel listing',()=>act('unlist',args()))}confirmInline(p.Settings,'Abandon settlement',()=>act('abandon',args({confirm:'ABANDON'})))}
}
let menuToken=null;
function hide(){document.body.hidden=true;state=null;menuToken=null}
function closeMenu(){hide();post('close').catch(console.error)}
window.addEventListener('message',function(event){
 const d=event.data;if(!d||typeof d!=='object')return;
 if(d.type==='menu'){
  menuToken=d.token;
  try{
   state=d.data;
   if(document.body.dataset)document.body.dataset.menu=state?.kind||'';
   if(!state||typeof state.kind!=='string')throw new Error('Invalid menu data');
   render();
   document.body.hidden=false;
   post('menuReady',{token:d.token}).then(function(result){if(!result.ok&&menuToken===d.token)hide()}).catch(function(error){console.error(error);if(menuToken===d.token)hide()});
  }catch(error){
   console.error('Property menu render failed',error);
   hide();post('menuError',{token:d.token,message:String(error)}).catch(console.error);
  }
 }else if(d.type==='close'){hide()}
 else if(d.type==='notice'){$('status').textContent=d.message}
 else if(d.type==='refresh'){refresh()}
});
$('close').onclick=closeMenu;
document.addEventListener('keydown',function(e){if(e.key==='Escape'){e.preventDefault();closeMenu()}});
