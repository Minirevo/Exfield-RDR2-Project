'use strict';
const $=id=>document.getElementById(id);
let state=null;const lastTabs=new Map();
const entries=x=>Object.entries(x||{}), vals=x=>Object.values(x||{});
const venueL=(en,de)=>window.FrontierLocale?.language==='en'?en:de;
function venuePotential(role){return ({
 seat:venueL('Dining: +3 rating, +2.5 demand pts when linked and seated (12/16 caps). Gaming: adds a gaming seat.','Gastronomie: +3 Bewertung, +2,5 Nachfragepunkte bei gültigem Essplatz (Limits 12/16). Spiel: zusätzlicher Sitzplatz.'),
 dining:venueL('Enables up to 4 linked dining seats.','Ermöglicht bis zu 4 verknüpfte Essplätze.'),
 card:venueL('Enables gaming; +6 demand pts once, +6 rating with gambling enabled and 2 gaming seats.','Ermöglicht Glücksspiel; einmal +6 Nachfragepunkte, +6 Bewertung bei aktivem Glücksspiel und 2 Spielplätzen.'),
 piano:venueL('+6 rating and +6 demand pts once per venue.','Einmal +6 Bewertung und +6 Nachfragepunkte pro Betrieb.'),
 kitchen:venueL('+7 rating and +5.5 demand pts per station (first 2).','+7 Bewertung und +5,5 Nachfragepunkte pro Station (erste 2).'),
 decor:venueL('+3 rating and +2.5 demand pts per distinct decor type (first 6).','+3 Bewertung und +2,5 Nachfragepunkte pro unterschiedlichem Dekotyp (erste 6).'),
 storage:venueL('Pantry or pickup storage; no rating bonus.','Vorrats- oder Ausgabelager; kein Bewertungsbonus.'),
 counter:venueL('Registers the business; no rating bonus.','Registriert den Betrieb; kein Bewertungsbonus.'),
 none:venueL('No hospitality rating bonus.','Kein Gastronomie-Bewertungsbonus.')
 })[role]||''}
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
 nav.hidden=false;for(const [heading,group] of [['Your property',['Overview','Construction','Buildings','Furniture','Facilities']],['Management',['Members','Finances','Settings']]]){const block=node('div',undefined,nav);block.className='fw-nav-section';const title=node('div',heading,block);title.className='fw-nav-label';for(const label of group){buttons[label]=button(block,label,()=>show(label));buttons[label].dataset.fwKey=label;panels[label]=node('div',undefined,root);panels[label].className='page'}}show(active);return panels
}
function contractCard(parent,s,b){
 const c=b.contract,a={sid:s.id,bid:b.id};const box=section(parent,'Construction contract');
 if(c){node('p',c.companyName+' · '+money(c.amount)+' · '+c.state,box);if(c.canAccept)confirmInline(box,'Accept funded contract',()=>act('contractAccept',a));if(c.canCancel)confirmInline(box,'Cancel and refund escrow',()=>act('contractCancel',a));if(['offered','active','settling','refunding'].includes(c.state))return;}
 if(s.owner&&!b.complete){const company=select(box,vals(state.contractCompanies).map(x=>[x.id,x.name])),amount=input(box,'number',25);amount.min=.01;amount.step=.01;node('p','Fixed company payment in dollars, held in escrow. Contractor uses the existing blueprint; materials already delivered stay with the site.',box);if(company.options.length)confirmInline(box,'Fund offer',()=>act('contractOffer',{...a,company:company.value,amount:Math.round(Number(amount.value)*100)}));else node('p','No active companies.',box)}
}
const memberPermissions={
 enter:['Enter property','Access','Enter the settlement and its buildings.'],
 storage:['Access storage','Access','Use settlement storage.'],
 deliver:['Deliver materials','Work & construction','Deliver construction materials.'],
 work:['Work on projects','Work & construction','Perform construction work.'],
 build:['Plan construction','Work & construction','Plan new buildings.'],
 furnish:['Place and manage furniture','Work & construction','Place, move and recover furniture.'],
 move:['Relocate buildings','Work & construction','Move existing buildings.'],
 demolish:['Demolish buildings','Sensitive permissions','Destroy buildings without a refund.'],
 expand:['Expand land','Sensitive permissions','Expand the settlement at a cost.'],
 members:['Manage members','Sensitive permissions','Manage other members and their rights.'],
 finance:['Manage finances','Sensitive permissions','Manage property tax and finances.'],
 sale:['Manage sale','Sensitive permissions','Manage sale permissions.']
};
const memberPresets={guest:['enter'],worker:['enter','deliver','work'],builder:['enter','deliver','work','build','furnish','move']};
function validPlayer(i){return Number.isSafeInteger(Number(i.value))&&Number(i.value)>0}
function playerField(parent,title){const l=node('label',undefined,parent);l.className='member-field';node('span',title,l);const i=input(l,'number','','');i.min=1;i.step=1;return i}
function confirmUI(parent,question,run){parent.querySelector('.member-confirm')?.remove();const box=node('div',undefined,parent);box.className='member-confirm';node('p',question,box);button(box,'Confirm',()=>{box.remove();run()});button(box,'Cancel',()=>box.remove())}
function renderMembers(parent,s){
 const current=section(parent,'Current members');node('p','Members have selected access rights. Owners always retain their own ownership rights.',current);
 const owners=entries(s.owners).filter(([,v])=>v===true);if(owners.length){const count=node('div',undefined,current);count.className='member-owner-count';node('strong',owners.length+' '+(window.FrontierLocale?.t('Owners')||'Owners'),count)}
 const list=node('div',undefined,current);list.className='member-list';let selected=null;
 const editor=section(parent,'Give someone access');const title=editor.querySelector('h2');const id=playerField(editor,'Online player ID');const text=node('p','Enter the server ID of an online player. Choose a role, then save access.',editor);
 const presets=node('div',undefined,editor);presets.className='member-presets';
 const permissions=vals(state.permissions).filter(k=>typeof k==='string'&&memberPermissions[k]),fields={};
 const custom=node('details',undefined,editor);custom.className='fw-action-fold';node('summary','Review or customize permissions',custom);
 for(const group of ['Access','Work & construction','Sensitive permissions']){const part=node('div',undefined,custom);part.className='member-permission-group';node('h3',group,part);for(const k of permissions.filter(k=>memberPermissions[k][1]===group)){const l=node('label',undefined,part);l.className='member-permission';const c=input(l,'checkbox');c.disabled=!s.owner&&!s.rights[k];const desc=node('span',undefined,l);node('strong',memberPermissions[k][0],desc);node('small',memberPermissions[k][2],desc);fields[k]=c}}
 const choices=[['guest','Guest','Enter only.'],['worker','Worker','Enter, deliver materials and work on projects.'],['builder','Builder','Also plan buildings and manage furniture.'],['custom','Custom','Choose individual permissions.']];
 let role='guest';const roleButtons={};
 const read=()=>Object.fromEntries(entries(fields).map(([k,c])=>[k,c.checked&&!c.disabled]));
 const setRole=(key,values)=>{role=key;for(const [k,c] of entries(fields))c.checked=!c.disabled&&!!values[k];for(const [k,b] of entries(roleButtons))b.setAttribute('aria-pressed',String(k===key));if(key==='custom')custom.open=true;update()};
 for(const [key,name,detail] of choices){const b=button(presets,'',()=>setRole(key,key==='custom'?read():Object.fromEntries(memberPresets[key].map(k=>[k,true]))));b.className='member-preset';node('strong',name,b);node('small',detail,b);roleButtons[key]=b}
 const summary=node('p','',editor);summary.className='member-summary';const bar=node('div',undefined,editor);bar.className='member-actions';
 const save=button(bar,'Save access',()=>{if(selected===null&&!validPlayer(id))return;act('member',args({...(selected!==null?{character:selected}:{target:Number(id.value)}),rights:read()}))});
 const cancel=button(bar,'Cancel editing',()=>choose(null));cancel.hidden=true;
 function update(){const selectedRights=entries(read()).filter(([,v])=>v).map(([k])=>window.FrontierLocale?.t(memberPermissions[k][0])||memberPermissions[k][0]);summary.textContent=(window.FrontierLocale?.t('Selected permissions')||'Selected permissions')+': '+(selectedRights.join(' · ')||(window.FrontierLocale?.t('None')||'None'));save.disabled=selected===null&&!validPlayer(id)}
 function choose(character){selected=character;const editing=character!==null;title.textContent=editing?'Edit member access':'Give someone access';id.parentElement.hidden=editing;text.textContent=editing?'Choose the permissions this member should have.':'Enter the server ID of an online player. Choose a role, then save access.';cancel.hidden=!editing;for(const child of list.children)child.classList.toggle('selected',child.dataset.character===character);if(editing){setRole('custom',s.members[character]);editor.scrollIntoView({block:'nearest'})}else{ id.value='';custom.open=false;setRole('guest',{enter:true})}}
 for(const c of Object.values(fields))c.onchange=()=>setRole('custom',read());
 id.oninput=update;
 const members=entries(s.members);if(!members.length)node('p','No members yet. Give someone access below.',list);
 for(const [character,r] of members){const card=node('article',undefined,list);card.dataset.character=character;card.className='member-record';const info=node('div',undefined,card);node('strong','Member · '+character,info);const rights=permissions.filter(k=>r[k]===true);node('p',rights.map(k=>window.FrontierLocale?.t(memberPermissions[k][0])||memberPermissions[k][0]).join(' · ')||'None',info);const action=node('div',undefined,card);const higher=!s.owner&&rights.some(k=>!s.rights[k]);const modify=button(action,'Edit access',()=>choose(character));modify.disabled=higher;const remove=button(action,'Remove member',()=>confirmUI(card,'Remove this member and all their access?',()=>act('member',args({character,remove:true}))));remove.disabled=higher;if(higher)node('p','This member has permissions you cannot manage.',card)}
 setRole('guest',{enter:true});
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
 const completed=vals(state.buildings).filter(b=>b.complete),unfinished=vals(state.buildings).filter(b=>!b.complete),furnished=vals(state.furniture);
 const summary=node('div',undefined,p.Overview);summary.className='metrics';
 for(const [label,value] of [['Territory',s.radius+'m'],['Buildings',String(vals(state.buildings).length)],['Weekly tax',money(s.tax)],['Outstanding',money(s.debt)]]){const m=node('article',undefined,summary);node('small',label,m);node('strong',value,m)}
 const taskArea=section(p.Overview,'Manage your settlement');const shortcut=node('div',undefined,taskArea);shortcut.className='fw-work-grid';
 for(const [label,title,sub,allowed] of [['Construction','Build something new','Browse buildings, inspect models and start construction.',s.rights.build],['Buildings','Manage existing buildings','Check progress, relocate, upgrade or demolish.',true],['Furniture','Place or move furniture','Browse furniture or manage objects already on your plot.',s.rights.furnish||s.owner],['Facilities','Manage operations','Link farms and workshops to companies.',s.owner],['Members','Manage access','Invite members and choose their permissions.',s.rights.members],['Finances','Manage finances','Review tax and settlement sale options.',s.rights.finance||s.owner]]){if(!allowed)continue;const r=node('article',undefined,shortcut);r.className='fw-work-card';node('h3',title,r);node('p',sub,r);button(r,'Open',()=>[...$('sections').querySelectorAll('button')].find(x=>x.dataset.fwKey===label)?.click())}
 const nextSteps=section(p.Overview,'Next steps');if(!vals(state.buildings).length&&s.rights.build){node('p','Your land is ready. Choose a building in Construction to begin.',nextSteps);button(nextSteps,'Choose a building',()=>$('sections').querySelector('[data-fw-key="Construction"]').click()).dataset.questTarget='choose-building'}else if(unfinished.length){node('p','You have unfinished construction. Deliver materials and work at the building site.',nextSteps);button(nextSteps,'View buildings',()=>$('sections').querySelector('[data-fw-key="Buildings"]').click())}else if(completed.length&&!furnished.length&&s.rights.furnish){node('p','Your buildings are ready. Place furniture to make them useful.',nextSteps);button(nextSteps,'Furniture',()=>$('sections').querySelector('[data-fw-key="Furniture"]').click())}else node('p','Your settlement is ready to use. Continue building or manage your existing assets.',nextSteps);
 const help=node('details',undefined,p.Overview);help.className='fw-action-fold';node('summary','Land preparation & venue setup',help);node('p','Close this menu, look at a tree trunk and use /propertyclear to permanently hide supported trees on your own plot. /propertyrestore restores the nearest cleared tree. No resources are gained.',help);node('p','For a saloon or restaurant, register a counter, open its Establishment tab, choose a type and link the furniture. In link mode, use /propertyentrance at the customer entrance and /propertyfinish when done.',help);
 const furnitureNav=node('div',undefined,p.Furniture);furnitureNav.className='furniture-subnav';const cataloguePage=node('div',undefined,p.Furniture),placedPage=node('div',undefined,p.Furniture);
 const showFurniturePage=placed=>{cataloguePage.hidden=placed;placedPage.hidden=!placed;catalogueTab.setAttribute('aria-pressed',String(!placed));placedTab.setAttribute('aria-pressed',String(placed))};
 if(s.rights.furnish)button(furnitureNav,'Enter furniture editing mode',()=>act('furnitureMode',args()));
 const placedTab=button(furnitureNav,'Manage placed furniture',()=>showFurniturePage(true)),catalogueTab=button(furnitureNav,'Browse furniture catalogue',()=>showFurniturePage(false));
 catalogueTab.dataset.questTarget='furniture-catalogue';placedTab.hidden=!s.rights.furnish;showFurniturePage(!!s.rights.furnish&&vals(state.furniture).length>0);
 const catalogue=section(cataloguePage,'Furnish your property');node('p','Buy and place directly from your bank balance, or use a kit you already own. Preview is free; payment happens only on confirmation.',catalogue);
 const defs=entries(state.furnitureCatalogue).sort((a,b)=>a[1].name.localeCompare(b[1].name)),cat=select(catalogue,[['all','All categories'],...[...new Set(defs.map(([,d])=>d.category||'Furniture'))].sort().map(x=>[x,x])]),roles={decor:'Decoration',seat:'Seating',dining:'Dining table',storage:'Storage',counter:'Sales counter',card:'Gaming table',door:'Door or gate',station:'Production station',wagon:'Wagon construction',piano:'Piano'},role=select(catalogue,[['all','All functions'],...entries(roles)]),search=input(catalogue,'search','','Search furniture'),pageBar=node('div',undefined,catalogue);
 pageBar.className='catalogue-pagination';let page=0;
 const prev=button(pageBar,'Previous',()=>{page--;showFurniture()}),pageLabel=node('span','',pageBar),next=button(pageBar,'Next',()=>{page++;showFurniture()}),cards=node('div',undefined,catalogue);cards.className='property-cards visual-catalogue';
 function showFurniture(){const matches=defs.filter(([,d])=>(cat.value==='all'||d.category===cat.value)&&(role.value==='all'||(d.role||'decor')===role.value)&&(window.FrontierLocale?.matches(d.name,search.value.trim())??d.name.toLowerCase().includes(search.value.toLowerCase().trim())));const pages=Math.max(1,Math.ceil(matches.length/24));page=Math.max(0,Math.min(page,pages-1));pageLabel.textContent=matches.length+' · '+(page+1)+' / '+pages;prev.disabled=page===0;next.disabled=page>=pages-1;cards.replaceChildren();if(!matches.length)node('p','No matching furniture.',cards);for(const [id,d]of matches.slice(page*24,page*24+24)){const r=node('article',undefined,cards);sketch(r,d,'furniture');node('h3',d.name,r);node('p',(roles[d.role]||d.category||'Furniture')+' · '+money(d.price),r);if(d.description)node('p',d.description,r);if(d.venuePotential)node('small',venuePotential(d.venuePotential),r);if(d.snapLength)node('small','Repeat and snap placement',r);if(s.owner){button(r,'Buy & preview · '+money(d.price),()=>act('furniturePlace',args({item:id,purchase:true})));button(r,'Use owned kit',()=>act('furniturePlace',args({item:id})))}}}
 const resetFurniture=()=>{page=0;showFurniture()};cat.onchange=resetFurniture;role.onchange=resetFurniture;search.oninput=resetFurniture;showFurniture();
 if(s.rights.furnish){const placed=section(placedPage,'Placed furniture');
  node('p','Enable furniture editing mode to manage nearby items with G. Use Finish editing to return to normal interactions.',placed);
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

 if(s.rights.expand)confirmInline(p.Construction,'Expand +25m · '+money(s.expansion),()=>act('expand',args()));
 if(s.rights.finance){const taxes=section(p.Finances,'Property taxes');node('p',money(s.tax)+' · '+money(s.debt),taxes);if(s.debt>0)button(taxes,'Pay tax',()=>act('tax',args()));else node('p','No outstanding property tax.',taxes)}
 if(s.rights.furnish){button(p.Buildings,'Manage plot furniture',()=>act('furnitureMenu',args()));for(const [id,f] of entries(state.legacyFurniture)){const r=node('article','Legacy interior item: '+f.item,p.Buildings);button(r,'Recover to inventory',()=>act('removeFurniture',args({bid:f.bid,fid:id})))}}
 if(s.rights.storage)button(p.Overview,'Camp chest',()=>act('chest',args()));
 if(s.rights.members){
  renderMembers(p.Members,s);
  const settings=section(p.Settings,'Settlement settings');const name=input(settings,'text',s.name);name.maxLength=60;button(settings,'Rename',()=>act('rename',args({name:name.value})));if(s.owner)button(settings,s.map?'Hide map marker':'Show map marker',()=>act('map',args()));
  if(s.owner){const own=section(p.Settings,'Ownership');node('p',s.primaryOwner?'You are the primary owner.':'You are a co-owner.',own);node('p','Co-owners have economic and full property rights. Membership is recommended for ordinary access.',own);if(s.listing){node('p','Cancel the settlement listing before changing ownership.',own)}else if(s.primaryOwner){const target=playerField(own,'Online player ID');const b=button(own,'Add co-owner',()=>confirmUI(own,'Give this player permanent co-ownership?',()=>act('coowner',args({target:Number(target.value)}))));target.oninput=()=>b.disabled=!validPlayer(target);b.disabled=true}else{const danger=node('details',undefined,own);danger.className='fw-danger-zone';node('summary','Relinquish own co-ownership',danger);node('p','This permanently gives up your share and property access.',danger);button(danger,'Relinquish own co-ownership',()=>confirmUI(danger,'Permanently give up your share?',()=>act('relinquish',args({confirm:'RELINQUISH'}))))}}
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
 if(s.owner){const sec=section(p.Finances,'Global market');const price=input(sec,'number',s.listing?.price||50000);node('span',' price in cents',sec);button(sec,'List settlement',()=>act('list',args({price:Number(price.value)})));if(s.listing){button(sec,'Approve sale',()=>act('approve',args()));button(sec,'Cancel listing',()=>act('unlist',args()))}const danger=node('details',undefined,p.Settings);danger.className='fw-danger-zone';node('summary','Abandon settlement',danger);node('p','Only abandon if you no longer want this settlement.',danger);button(danger,'Abandon settlement',()=>confirmUI(danger,'Permanently abandon this settlement?',()=>act('abandon',args({confirm:'ABANDON'}))))}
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
