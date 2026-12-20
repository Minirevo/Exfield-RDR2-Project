(()=>{'use strict';
const $=id=>document.getElementById(id), panel=$('panel'),content=$('content');
const rows=v=>Object.values(v||{}), money=v=>'$'+(Number(v)/100).toFixed(2),kg=g=>(Number(g)/1000).toFixed(1)+' kg';
let data=null,pending=false,retry=null,lastRequest=null,plan=[],selected=null,frame=0,drag=null;
function el(tag,text,cls){const n=document.createElement(tag);if(text!=null)n.textContent=text;if(cls)n.className=cls;return n}
function btn(text,fn,disabled=false){const b=el('button',text);b.type='button';b.disabled=pending||!!retry||disabled;b.onclick=fn;return b}
function select(options,value){const s=el('select');for(const x of options)s.add(new Option(x.name,x.id));if(options.some(x=>x.id===value))s.value=value;return s}
function label(parent,name,input){const l=el('label',name);l.append(input);parent.append(l);return input}
function number(value,min,max){const n=el('input');n.type='number';n.min=min;n.max=max;n.value=value;return n}
function heading(parent,t){parent.append(el('h2',t))}
function status(s){$('status').textContent=s||''}
async function post(path,d={}){const r=await fetch('https://'+GetParentResourceName()+'/'+path,{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(d)});return r.json()}
async function request(action,payload={},again=false){
 if(pending||!data)return;
 const order=again&&retry?retry:{action,data:payload};pending=true;retry=null;lastRequest=order;render();
 try{const r=await post('request',order);if(!r.ok){pending=false;status('Request not accepted');render()}else order.seq=r.seq}
 catch{pending=false;status('No acknowledgement; refresh before retrying');render()}
}
function box(id){return rows(data.inventories).find(x=>x.id===id)}
function outgoing(id,slot){return plan.filter(x=>x.from===id&&x.slot===slot).reduce((a,x)=>a+x.quantity,0)}
function add(from,to,slot,quantity){
 if(pending||retry||plan.length>=80)return;
 const a=box(from),b=box(to),s=rows(a?.box.slots).find(x=>x.slot===slot);
 if(!a||!b||!a.retrieve||!b.deposit||!s||from===to)return;
 const n=Math.min(s.quantity-outgoing(from,slot),Math.floor(Number(quantity)));
 if(!Number.isFinite(n)||n<=0)return;
 plan.push({from,to,slot,quantity:n});render();
}
function projected(id){
 const a=box(id);if(!a)return {weight:0,slots:0};
 const stacks=rows(a.box.slots).map(s=>({...s}));
 let weight=a.box.weight,overflow=0;
 for(const p of plan){
  const s=rows(box(p.from)?.box.slots).find(x=>x.slot===p.slot);if(!s)continue;
  if(p.from===id){weight-=s.grams*p.quantity;const x=stacks.find(x=>x.slot===s.slot);if(x)x.quantity-=p.quantity}
  if(p.to===id){weight+=s.grams*p.quantity;let left=p.quantity;
   if(!s.instance)for(const x of stacks){if(x.quantity>0&&x.item===s.item&&x.metadata===s.metadata&&!x.instance){const n=Math.max(0,Math.min(left,(a.box.commercial&&s.bulkEligible?100000000:x.maxStack)-x.quantity));x.quantity+=n;left-=n;if(!left)break}}
   const limit=a.box.commercial&&s.bulkEligible?100000000:s.maxStack||1;
   while(left>0&&stacks.length<=a.box.capacity){const n=Math.min(left,limit);stacks.push({...s,slot:-1,quantity:n,maxStack:limit});left-=n}
   if(left>0)overflow+=Math.ceil(left/limit);
  }
 }
 return {weight,slots:stacks.filter(x=>x.quantity>0).length+overflow};
}
let cargoTab='cargo',cargoSearch='',cargoChoice=null;
const cargoPages=new Map();
function cargoPageShape(){const w=window.innerWidth,h=window.innerHeight;const cols=w<900?4:w<1200?5:6;return {cols,size:cols*(h<650?4:h<800?5:7)}}
function cargoPage(parent,id,total,size){const count=Math.max(1,Math.ceil(total/size)),page=Math.max(0,Math.min(cargoPages.get(id)||0,count-1));cargoPages.set(id,page);const nav=el('nav',null,'slot-pages');const go=n=>{cargoPages.set(id,n);render()};nav.append(btn('‹ Prev',()=>go(page-1),page===0),el('span','Page '+(page+1)+' / '+count),btn('Next ›',()=>go(page+1),page===count-1));nav.hidden=count<=1;parent.append(nav);return page}
function cargoItemIcon(item){const type=item.classification;if(['longgun','sidearm','ammo'].includes(type)){const img=el('img',null,'cargo-icon weapon-icon');img.src='https://cfx-nui-frontier_ui/icons/'+type+'.svg';img.alt='';img.draggable=false;return img}return el('span',cargoIcon(item),'cargo-icon')}
function activeWagonContracts(){if(!data.wagon)return [];return rows(data.contracts).filter(c=>c.wagon===data.wagon?.id&&(c.carrier||c.canSteal))}
function availableWagonWork(){if(!data.wagon)return [];return rows(data.contracts).filter(c=>c.canAccept)}
function hasWagonDeliveries(){return activeWagonContracts().length>0||(data.wagon?.owner_type==='company'&&data.manage&&rows(data.tradeContracts).length>0)}
function cargoIcon(item){if(item.classification==='longgun')return '╾━';if(item.classification==='sidearm')return '⌐';if(item.classification==='ammo')return '▮▮';const id=item.item||'',s=(item.category||'').toLowerCase();const freightIcons={logistics_frame:'▤',logistics_wheel:'☸',logistics_axle:'↔',logistics_fittings:'⚙',logistics_harness:'♧',logistics_lockpick:'⚿',property_wagon_bench:'▥'};if(freightIcons[id])return freightIcons[id];if(item.beltEligible)return /pickaxe/.test(id)?'⛏':/axe/.test(id)?'🪓':/knife/.test(id)?'🔪':'⚒';if(/wood|plank/.test(id))return '🪵';if(/ore|coal|stone|clay|sand/.test(id))return '◆';if(/gold/.test(id))return '◈';if(/bread|meat|food|nahrung/.test(id+' '+s))return '🍞';if(/water|getränke/.test(id+' '+s))return '💧';if(/seed|herb|crop/.test(id))return '🌿';return '◉'}
function pane(parent,a,target){
 const p=el('section',null,'pane cargo-pane frontier-leather');parent.append(p);
 p.append(el('h3',a.name));
 const pr=projected(a.id),extra=a.id===data.route?Number(data.freightWeight||0):0,extraSlots=a.id===data.route?Number(data.freightSlots||0):0;
 const overloaded=pr.weight+extra>a.box.weightLimit||pr.slots+extraSlots>a.box.capacity;
 p.append(el('p',kg(pr.weight+extra)+' / '+kg(a.box.weightLimit)+' · '+(pr.slots+extraSlots)+' / '+a.box.capacity+' slots',overloaded?'danger':'muted'));
 const bar=el('div',null,'weight'),fill=el('span');fill.style.width=Math.min(100,(pr.weight+extra)/a.box.weightLimit*100)+'%';if(overloaded)fill.className='overweight';bar.append(fill);p.append(bar);
 if(extra||extraSlots)p.append(el('p','Sealed freight: '+kg(extra)+' · '+extraSlots+' slots','muted'));
 const grid=el('div',null,'cargo-grid drop');grid.dataset.inventory=a.id;p.append(grid);
 grid.ondragover=e=>{if(drag&&drag.from!==a.id&&a.deposit){e.preventDefault();grid.classList.add('dragover')}};
 grid.ondragleave=e=>{if(!grid.contains(e.relatedTarget))grid.classList.remove('dragover')};
 grid.ondrop=e=>{e.preventDefault();grid.classList.remove('dragover');if(drag)add(drag.from,a.id,drag.slot,drag.qty);drag=null};
 const q=cargoSearch.trim().toLowerCase(),items=rows(a.box.slots),bySlot=new Map(items.map(s=>[Number(s.slot),s]));
 let slots=Array.from({length:a.box.capacity},(_,i)=>i+1);
 if(q)slots=slots.filter(i=>{const s=bySlot.get(i);return s&&(window.FrontierLocale?.matches(s.name,q)||window.FrontierLocale?.matches(s.item,q)||(s.name+' '+s.item).toLowerCase().includes(q))});
 const shape=cargoPageShape(),page=cargoPage(p,a.id,slots.length,shape.size);
 grid.style.gridTemplateColumns='repeat('+shape.cols+',minmax(0,1fr))';
 for(const i of slots.slice(page*shape.size,(page+1)*shape.size)){
  const s=bySlot.get(i);
  const available=s?s.quantity-outgoing(a.id,s.slot):0;
  const tile=el('button',null,'cargo-slot '+(s?'filled':'empty'));tile.type='button';
  tile.append(el('small',String(i),'slot-number'));tile.disabled=pending||!!retry||!s||available<=0||!a.retrieve||!box(target)?.deposit;
  if(s){
   tile.append(cargoItemIcon(s),el('span',s.name,'cargo-name'),el('small','×'+available,'cargo-count'));
   tile.title=s.name+' · '+kg(s.grams*available);
   if(cargoChoice?.from===a.id&&cargoChoice.slot===s.slot)tile.classList.add('chosen');
   tile.onclick=e=>{if(e.shiftKey||e.ctrlKey){add(a.id,target,s.slot,e.ctrlKey?1:available);return}cargoChoice={from:a.id,to:target,slot:s.slot,qty:available};render()};
   tile.draggable=!tile.disabled;tile.ondragstart=e=>{drag={from:a.id,slot:s.slot,qty:cargoChoice?.from===a.id&&cargoChoice.slot===s.slot?cargoChoice.qty:available};e.dataTransfer.setData('text/plain',s.name);e.dataTransfer.effectAllowed='move'};tile.ondragend=()=>{drag=null};
  }
  grid.append(tile);
 }
 const incoming=plan.filter(x=>x.to===a.id);p.append(el('small',incoming.length?incoming.length+' staged incoming transfer(s)':'Drag stacks here or select an item to choose quantity.','muted'));
}
function stageAll(from,to){
 const a=box(from),b=box(to);if(!a?.retrieve||!b?.deposit||pending||retry)return;
 for(const x of rows(a.box.slots)){const n=x.quantity-outgoing(from,x.slot);if(n>0&&plan.length<80)plan.push({from,to,slot:x.slot,quantity:n})}cargoChoice=null;render();
}
function cargo(){
 const a=box(data.route),others=rows(data.inventories).filter(x=>x.id!==data.route);
 if(!a||!others.length)return content.append(el('p','No other inventory accessible.'));
 if(!others.some(x=>x.id===selected))selected=others[0].id;
 if(cargoTab==='delivery'&&!hasWagonDeliveries())cargoTab='cargo';
 if(cargoTab==='work'&&!data.manage)cargoTab='cargo';
 const tabs=el('nav',null,'cargo-tabs');
 for(const [id,name] of [['cargo','Cargo'],['registration','Wagon registration']]){
  if(id!=='cargo'&&!data.wagon)continue;
  const t=btn(name,()=>{cargoTab=id;render()},id!=='cargo'&&plan.length>0);t.setAttribute('aria-pressed',String(cargoTab===id));tabs.append(t);
 }
 if(hasWagonDeliveries()){const b=btn('Active deliveries',()=>{cargoTab='delivery';render()},plan.length>0);b.dataset.questTarget='freight-deliveries';tabs.append(b)}
 if(data.wagon&&data.manage)tabs.append(btn('Freight work',()=>{cargoTab='work';render()},plan.length>0));
 content.append(tabs);
 if(cargoTab==='registration'&&data.wagon){
  const card=el('section',null,'card frontier-paper registry-card');content.append(card);heading(card,'Wagon registration');
  card.append(el('p',data.wagon.id+' · condition '+data.wagon.condition_value+'% · quality '+data.wagon.quality+'%'+(Number(data.wagon.stolen)?' · REPORTED STOLEN':'')));
  if(data.manage)card.append(btn(Number(data.wagon.locked)?'Unlock cargo':'Lock cargo',()=>request('lock'),plan.length>0),btn(data.wagon.rental?'Return rental (unload first)':'Store wagon at stable',()=>request('store'),plan.length>0));
  if(data.manage)card.append(btn('Freight dispatcher',()=>{cargoTab='work';render()},plan.length>0));return;
 }
 if(cargoTab==='delivery'&&data.wagon){tradeContracts();contracts(activeWagonContracts());return}
 if(cargoTab==='work'&&data.wagon&&data.manage){
  heading(content,'Market dispatcher');
  const d=data.dispatch;
  const card=el('section',null,'card frontier-paper');content.append(card);
  card.append(el('p','Request an existing market shipment. This is independent carrier work, not an employment contract.','muted'));
  if(!d)card.append(el('p','Dispatcher status unavailable. Refresh or update the logistics resource.','muted'));
  else if(!d.licensed)card.append(el('p','Transport licence required for this wagon owner.','danger'));
  else if(d.active)card.append(el('p','Complete or return your current freight before requesting another assignment.','muted'),btn('Active deliveries',()=>{cargoTab='delivery';render()}));
  else if(d.open===0)card.append(el('p','No open market shipments right now. NPC deliveries continue automatically when needed.','muted'));
  else card.append(el('p',d.open+' open market shipments · wagon capacity checked on assignment.'));
  card.append(btn('Assign next market freight',()=>request('dispatchNext'),!d||!d.licensed||d.active||d.open===0),btn('Refresh freight availability',()=>request('refresh')));
  const offers=availableWagonWork();if(offers.length)contracts(offers);else content.append(el('p','No individual contracts available for this wagon.','muted'));return
 }
 const toolbar=el('div',null,'cargo-toolbar');content.append(toolbar);const sel=select(others,selected);label(toolbar,'Nearby inventory',sel);sel.disabled=pending||!!retry;sel.onchange=()=>{selected=sel.value;cargoChoice=null;render()};
 const search=el('input');search.type='search';search.placeholder='Find cargo…';search.value=cargoSearch;search.oninput=()=>{cargoSearch=search.value;cargoPages.clear();const pos=search.selectionStart;render();const n=document.getElementById('cargo-search');n?.focus();try{n?.setSelectionRange(pos,pos)}catch{}};search.id='cargo-search';toolbar.append(search);
 const cols=el('div',null,'cargo-workspace');content.append(cols);pane(cols,box(selected),data.route);pane(cols,a,selected);
 const dock=el('aside',null,'cargo-dock frontier-paper');cols.append(dock);heading(dock,'Transfer ledger');
 const picked=cargoChoice&&rows(box(cargoChoice.from)?.box.slots).find(x=>x.slot===cargoChoice.slot);
 if(picked){const available=picked.quantity-outgoing(cargoChoice.from,picked.slot);if(available>0){
  const c=el('div',null,'picked');c.append(el('strong',picked.name),el('p',box(cargoChoice.from).name+' → '+box(cargoChoice.to).name,'muted'));
  const qty=number(Math.min(cargoChoice.qty,available),1,available);qty.oninput=()=>{cargoChoice.qty=Number(qty.value)};label(c,'Quantity',qty);
  c.append(btn('Stage transfer',()=>{const chosen=cargoChoice;cargoChoice=null;add(chosen.from,chosen.to,chosen.slot,qty.value)}));dock.append(c);
 }}
 const controls=el('div',null,'buttons');controls.append(btn('Load all →',()=>stageAll(selected,data.route),!box(selected).retrieve||!a.deposit),btn('← Unload all',()=>stageAll(data.route,selected),!a.retrieve||!box(selected).deposit));dock.append(controls);
 const list=el('div',null,'transfer-list');dock.append(list);let grams=0,units=0;
 plan.forEach((p,i)=>{const s=rows(box(p.from)?.box.slots).find(x=>x.slot===p.slot);if(!s)return;grams+=s.grams*p.quantity;units+=p.quantity;const r=el('div',null,'plan');const desc=el('span',p.quantity+' × '+s.name);desc.append(el('small',box(p.from).name+' → '+box(p.to).name));r.append(desc,btn('Undo',()=>{plan.splice(i,1);cargoChoice=null;render()}));list.append(r)});
 if(!plan.length)list.append(el('p','No staged transfers.','muted'));
 const bad=rows(data.inventories).some(x=>{const p=projected(x.id);return p.weight+(x.id===data.route?Number(data.freightWeight||0):0)>x.box.weightLimit||p.slots+(x.id===data.route?Number(data.freightSlots||0):0)>x.box.capacity});
 dock.append(el('p',units+' items · '+kg(grams)+' · '+(units?Math.max(3,Math.min(120,Math.ceil(2+grams/1000*.06+units*.015))):0)+'s estimated handling',bad?'danger':'muted'));
 if(bad)dock.append(el('p','Capacity exceeded. Adjust your plan.','danger'));
 dock.append(btn('Confirm cargo transfers',()=>request('load',{lines:plan,revisions:Object.fromEntries(rows(data.inventories).map(x=>[x.id,x.box.revision]))}),!plan.length||plan.length>80||bad),btn('Clear plan',()=>{plan=[];cargoChoice=null;render()},!plan.length));
}
function tradeContracts(){
 if(data.wagon?.owner_type!=='company'||!data.manage||!rows(data.tradeContracts).length)return;
 heading(content,'Company trade deliveries');
 const list=rows(data.tradeContracts);if(!list.length)content.append(el('p','Accept a company purchase contract in the Business trade menu.','muted'));
 for(const c of list){const r=el('div',null,'card');content.append(r);r.append(el('h3',c.buyer_name+' · '+c.item_id),el('p',c.remaining+' remaining · '+c.onboard+' onboard · '+money(c.price)+' / unit'),el('p','Destination: '+c.destination+(c.point?' ('+Number(c.point.x).toFixed(1)+', '+Number(c.point.y).toFixed(1)+')':'')));
 const max=Math.min(1000,Number(c.remaining),Number(c.onboard));const qty=label(r,'Deliver quantity',number(Math.max(1,max),1,Math.max(1,max)));r.append(btn('Deliver to buyer',()=>request('tradeDeliver',{contract:c.id,quantity:Number(qty.value)}),!c.canDeliver||max<1||plan.length>0));if(!c.canDeliver)r.append(el('p','Load contracted goods and approach the destination with your stationary wagon.','muted'));
 }
}
function companies(parent){return label(parent,'Owner',select([{id:'',name:'Private character'},...rows(data.companies)]))}
let selectedRegistry=null,registryPage='fleet',registryOwner='';
function registrySection(title,start,key){
 const existing=[...content.children].slice(start),d=el('section',null,'fw-registry-page');
 d.dataset.registryPage=key;d.hidden=registryPage!==key;
 if(title)heading(d,title);for(const n of existing)d.append(n);content.append(d);return d
}
function registry(){
 heading(content,data.stable?.name||'Transport registry');
 const nav=el('nav',null,'fw-transport-tabs');nav.id='registry-tabs';content.append(nav);
 for(const [key,title] of [['fleet','My wagons'],['purchase','Buy or rent a wagon'],['market','Transport marketplace'],['work','Freight work and contracts']]){
  const b=btn(title,()=>{registryPage=key;render()});b.dataset.fwKey=key;b.classList.toggle('active',key===registryPage);nav.append(b);
 }
 if(data.stable){const h=btn('My horses',()=>post('horses').catch(()=>{}));h.dataset.fwKey='horses';nav.append(h);}
if(data.stable?.private)content.append(el('p',rows(data.wagons).filter(w=>w.stable_id===data.stable.id).length+' / '+data.stable.wagons+' wagon spaces reserved'));const owner=companies(content);if([...owner.options].some(o=>o.value===registryOwner))owner.value=registryOwner;owner.onchange=()=>{registryOwner=owner.value};owner.parentElement.hidden=!['purchase','market'].includes(registryPage);
 const purchaseStart=content.children.length;
 const models=Object.keys(data.models||{}).filter(k=>data.models[k]).map(k=>({id:k,name:data.definitions[k].name+' · '+money(data.prices[k])}));
 const m=label(content,'Wagon',select(models));if(data.publicDealer){const bundle=btn('Purchase with draft team',()=>request('buy',{model:m.value,company:owner.value,team:true}),!models.length);const update=()=>{bundle.textContent='Purchase with draft team · '+money(Number(data.prices[m.value]||0)+(data.definitions[m.value]?.horses||0)*data.teamPrice)};m.onchange=update;update();content.append(btn('Purchase wagon only',()=>request('buy',{model:m.value,company:owner.value}),!models.length),bundle)}
 if(data.publicDealer){const q=label(content,'Rental duration (real hours)',select(rows(data.rentalHours).map(h=>({id:String(h),name:h+' hours'}))));const rent=btn('Rent wagon',()=>request('rent',{model:m.value,company:owner.value,hours:Number(q.value)}),!models.length);const quote=()=>{const r=data.rentalPrices?.[m.value];rent.textContent=r?'Rent with team · '+money(r.rate*Number(q.value)+r.deposit)+' incl. deposit':'Rent wagon';};q.onchange=quote;const old=m.onchange;m.onchange=()=>{old?.();quote()};quote();content.append(rent)}
 const purchase=registrySection('Buy or rent a wagon',purchaseStart,'purchase');
 const fleetStart=content.children.length;heading(content,'Your wagons');
 const wagons=rows(data.wagons);
 if(!wagons.some(w=>w.id===selectedRegistry))selectedRegistry=wagons[0]?.id;
 const fleet=el('div',null,'registry-fleet'),list=el('div',null,'registry-list'),detail=el('div',null,'registry-detail');fleet.append(list,detail);content.append(fleet);
 for(const w of wagons){const choice=btn(w.name+' · '+(w.state==='world'?'Out in the world':w.state==='stored'?'Stored':w.state),()=>{selectedRegistry=w.id;render()});choice.classList.toggle('selected',w.id===selectedRegistry);list.append(choice)}
 if(!wagons.length){detail.append(el('p','You do not own any wagons.'));detail.append(btn('Buy or rent a wagon',()=>{registryPage='purchase';render()}))}
 for(const w of wagons.filter(w=>w.id===selectedRegistry)){
  const c=el('div',null,'card');detail.append(c);c.append(el('h3',w.name),el('p',(w.state==='stored'?'Stored at stable':w.state==='world'?'Deployed in world':w.state)+' · '+w.owner_type),el('p','Condition '+w.condition_value+'% · Quality '+w.quality+' · '+(w.stable_id?(w.stable_id===data.stable?.id?data.stable.name:w.stable_id):'No fixed home')));
  const info=el('details');info.append(el('summary','Registration details'),el('p',w.id));c.append(info);
  if(w.rental){c.append(el('p','Rental '+(Number(w.rental.expires)<=Number(data.transport?.now||0)?'OVERDUE':'expires '+new Date(w.rental.expires*1000).toLocaleString())));const ex=label(c,'Extend',select(rows(data.rentalHours).map(h=>({id:String(h),name:h+' hours'}))));c.append(btn('Extend rental',()=>request('extendRental',{wagon:w.id,hours:Number(ex.value)}),Number(w.rental.expires)<=Number(data.transport?.now||0)));if(w.state==='stored'&&w.stable_id===data.stable?.id)c.append(btn('Return unused rental',()=>request('returnRental',{wagon:w.id})));}
  if(w.state==='stored'&&data.dealer&&!data.stable?.horseOnly&&(!w.stable_id||w.stable_id===data.stable?.id)&&!w.listed&&(!data.stable?.private||data.stable.work||w.rental)){
   const count=w.rental?0:data.definitions[w.model]?.horses||2;const hs=[];const team=el('section',null,'wagon-task');c.append(team);heading(team,'Draft team');const assignedCount=Number(w.draftAssigned??rows(data.horses).filter(h=>h.wagon_id===w.id).length);if(!w.rental)team.append(el('p',(window.FrontierLocale?.t('Assigned horses')||'Assigned horses')+': '+assignedCount+' / '+count));else team.append(el('p','Rental includes its draft team.'));
   for(let i=0;i<count;i++){
    const choices=[{id:'',name:'Select horse'},...rows(data.horses).filter(h=>!h.wagon_id||h.wagon_id===w.id).map(h=>({id:String(h.id),name:h.name+' · '+h.modelname+(h.wagon_id?' (assigned)':'')}))];
    const assigned=rows(data.horses).find(h=>h.wagon_id===w.id&&Number(h.slot_no)===i);
    hs.push(label(team,(window.FrontierLocale?.t('Draft horse')||'Draft horse')+' '+(i+1),select(choices,assigned?String(assigned.id):'')));
   }
   if(!w.rental){const assign=btn('Save draft team',()=>request('assign',{wagon:w.id,horses:hs.map(h=>h.value)}),true);const validate=()=>{const values=hs.map(h=>h.value);assign.disabled=!!pending||values.some(v=>!v)||new Set(values).size!==values.length};for(const h of hs)h.onchange=validate;validate();team.append(assign,btn('Clear assignment',()=>request('assign',{wagon:w.id,horses:[]})));if(assignedCount!==count)team.append(el('p','Choose distinct horses for every harness and save the team first.','fw-reason'))}
   const trip=el('section',null,'wagon-task');c.append(trip);heading(trip,'Deploy wagon');const reason=Number(w.condition_value)<=0?'Repair wagon first':w.rental&&Number(w.rental.expires)<=Number(data.transport?.now||0)?'Rental has expired':!w.rental&&assignedCount!==count?'Assign the required draft horses before deploying the wagon.':'';
   trip.append(btn('Bring wagon out',()=>request('deploy',{wagon:w.id}),!!reason));if(reason)trip.append(el('p',reason,'fw-reason'));if(!w.rental&&data.publicDealer&&Number(w.condition_value)<100)trip.append(btn('Repair · '+money(Math.max(25,Math.floor(Number(data.prices[w.model])*(100-Number(w.condition_value))/200))),()=>request('publicRepair',{wagon:w.id})));
  }
  if(w.state==='world'){c.append(el('p',w.spawnStatus|| (w.spawned?'Registered in world':'Waiting for spawn') ,'muted'));if(!w.spawned)c.append(btn('Retry spawn at saved location',()=>request('retrySpawn',{wagon:w.id})));c.append(el('p','Saved location: '+Number(w.x).toFixed(1)+', '+Number(w.y).toFixed(1),'muted'))}
  if(w.listed)c.append(el('p','Listed · reserved from use','muted'));else if(w.state==='stored'&&w.stable_id&&w.stable_id!==data.stable?.id)c.append(el('p','This wagon is at another stable. Transfer it here or visit its home stable.','fw-reason'));
  if(!w.rental&&!w.listed&&w.state==='stored'&&data.dealer&&!data.stable?.horseOnly&&w.stable_id!==data.stable?.id&&(!data.stable?.private||data.stable.work))c.append(btn('Transfer here '+money(data.transport?.transferPrice||500),()=>request('transferWagon',{wagon:w.id})));
  const advanced=el('details',null,'registry-fold');advanced.append(el('summary','Sell, rent out or report stolen'));c.append(advanced);
  if(!w.rental&&!w.listed&&w.state==='stored'&&w.stable_id===data.stable?.id&&data.dealer&&!data.stable?.horseOnly&&(!data.stable?.private||data.stable.manage&&data.stable.public)){
   const price=label(advanced,'Sale price (USD)',number(100,.01,1000));const target=label(advanced,'Optional buyer server ID',el('input'));
   advanced.append(btn('List wagon with team if assigned',()=>request('listAsset',{wagon:w.id,kind:'wagon',mode:'sale',price:Math.round(Number(price.value)*100),target:target.value,team:true})));
   if(data.stable?.private){const rate=label(advanced,'Hourly rent (USD)',number(2.5,.01,1000)),deposit=label(advanced,'Deposit (USD)',number(15,0,10000));advanced.append(btn('Offer for rent',()=>request('listAsset',{wagon:w.id,kind:'wagon',mode:'rent',price:Math.round(Number(rate.value)*100),deposit:Math.round(Number(deposit.value)*100),team:true})))}
  }
  advanced.append(btn(Number(w.stolen)?'Clear stolen report':'Report stolen',()=>request('report',{wagon:w.id}),!!w.listed));
 }
 registrySection('',fleetStart,'fleet');content.append(purchase);const marketStart=content.children.length;transportMarket(owner);registrySection('Transport marketplace',marketStart,'market');
 const workStart=content.children.length;heading(content,'Create independent transport order');const origins=rows(data.origins),stock=rows(data.stock);
 if(!origins.length){content.append(el('p','Use /freight at an accessible warehouse to create an order.','muted'))}
 else{
  const o=label(content,'Pickup',select(origins));const destinations=()=>{const origin=origins.find(x=>x.id===o.value);return stock.filter(x=>x.deposit&&x.id!==o.value&&x.ownerType===origin?.ownerType&&x.ownerId===origin?.ownerId)};const dest=label(content,'Destination',select(destinations())),list=el('div');content.append(list);
  let quantities=[];
  const cargoList=()=>{list.replaceChildren();quantities=[];const origin=origins.find(x=>x.id===o.value);for(const s of rows(origin?.box.slots)){const n=number(0,0,s.quantity);label(list,s.name+' ('+s.quantity+' available)',n);quantities.push({slot:s.slot,input:n})}};
  o.onchange=()=>{dest.replaceChildren(...destinations().map(x=>new Option(x.name,x.id)));cargoList()};cargoList();
  const reward=label(content,'Reward (USD)',number(25,0.01,10000));reward.step='.01';
  const hours=label(content,'Pickup deadline (hours)',number(24,1,168));
  content.append(btn('Create funded contract',()=>request('createContract',{origin:o.value,destination:dest.value,revision:origins.find(x=>x.id===o.value)?.box.revision,reward:Math.round(Number(reward.value)*100),hours:Number(hours.value),lines:quantities.map(x=>({slot:x.slot,quantity:Number(x.input.value)})).filter(x=>x.quantity>0)})));
 }
 contracts();registrySection('Freight work and contracts',workStart,'work');
}
function transportMarket(owner){
 const t=data.transport;if(!t)return;
 heading(content,'Transport market & dealership');
 if(data.stable?.manage){const n=label(content,'Stable name',el('input'));n.value=data.stable.name;content.append(btn('Save name',()=>request('stableSetting',{id:data.stable.id,mode:'name',value:n.value})),btn(data.stable.public?'Close dealership':'Open dealership',()=>request('stableSetting',{id:data.stable.id,mode:'public',value:!data.stable.public})),btn('Choose spawn point',()=>post('stableSpawn',{id:data.stable.id}).catch(()=>{})))}
 for(const h of rows(t.horses)){const c=el('section',null,'card');content.append(c);c.append(el('h3','Sell '+h.name),el('p',h.model+' · Health '+Math.round(h.health)+'% · Training '+Math.round(h.training||0)));const price=label(c,'Sale price (USD)',number(65,.01,1000)),target=label(c,'Optional buyer server ID',el('input'));c.append(btn('List horse',()=>request('listAsset',{kind:'horse',asset:h.id,price:Math.round(Number(price.value)*100),target:target.value})))}
 for(const o of rows(t.offers)){const c=el('section',null,'card');content.append(c);const d=o.details||{};c.append(el('h3',d.name||o.kind),el('p',(o.mode==='rent'?'Rental '+money(o.price)+'/h · deposit '+money(o.deposit):'Sale '+money(o.price))+' · '+o.state),el('p',o.kind==='wagon'?'Quality '+d.quality+' · Condition '+d.condition+'% · Team '+rows(d.team).length:'Health '+Math.round(d.health||0)+'% · Training '+Math.round(d.training||0)+' · '+Object.keys(d.gear||{}).length+' equipment pieces'));
 if(o.own)c.append(btn('Cancel listing',()=>request('cancelOffer',{id:o.id}),o.state!=='open'));else if(o.mode==='rent'){const h=label(c,'Hours',select(rows(data.rentalHours).map(h=>({id:String(h),name:h+' hours'}))));c.append(btn('Rent',()=>request('buyOffer',{id:o.id,company:owner.value,hours:Number(h.value)})))}else c.append(btn('Purchase',()=>request('buyOffer',{id:o.id,company:owner.value})));
 }
 for(const d of rows(t.debts))content.append(btn('Settle rental debt '+money(d.debt),()=>request('settleRental',{id:d.id,company:d.company})));
}
function contracts(records=rows(data.contracts)){
 heading(content,'Independent transport orders');
 for(const c of records){
  const r=el('div',null,'card');content.append(r);
  r.append(el('h3',c.origin+' → '+c.destination),el('p',c.state+' · '+kg(c.grams)+' · '+money(c.reward)+(c.issue?' · '+c.issue:'')));
  if(c.canSteal)r.append(btn('Break freight seal / steal cargo',()=>request('stealFreight',{contract:c.id})));if(c.canAccept){const b=btn('Accept contract',()=>request('acceptContract',{contract:c.id}));b.dataset.questTarget='freight-accept';r.append(b)}
  if(c.customer&&c.state==='open'&&data.mode==='registry')r.append(btn('Cancel / refund',()=>request('cancelContract',{contract:c.id})));
  if(c.carrier&&c.wagon===data.wagon?.id){
   if(c.state==='pickup')r.append(btn('Collect at origin',()=>request('pickup',{contract:c.id})),btn('Abandon before loading',()=>request('abandonContract',{contract:c.id})));
   if(c.state==='in_transit'){const b=btn('Deliver at destination',()=>request('deliver',{contract:c.id}));b.dataset.questTarget='freight-deliver';r.append(b,btn('Return to origin',()=>request('returnFreight',{contract:c.id})))}
   const p=c.state==='pickup'?c.originPoint:c.destinationPoint;
   if(p)r.append(el('p','Location: '+Number(p.x).toFixed(1)+', '+Number(p.y).toFixed(1),'muted'),btn(c.state==='pickup'?'Mark pickup':'Mark destination',()=>post('freightRoute',{point:p}).then(v=>status(v.ok?'GPS route marked.':'Could not mark route.')).catch(()=>status('Could not mark route.'))));
   if(c.state==='in_transit'&&c.originPoint)r.append(btn('Mark return point',()=>post('freightRoute',{point:c.originPoint}).then(v=>status(v.ok?'GPS route marked.':'Could not mark route.')).catch(()=>status('Could not mark route.'))));
  }
 }
}
function bench(){
 heading(content,'Assemble supply wagon');const owner=companies(content),source=label(content,'Component source',select(rows(data.stocks)));const stable=label(content,'Finished wagon storage',select(rows(data.stables)));
 for(const [k,n] of Object.entries(data.assembly||{}))content.append(el('p',n+' × '+k.replaceAll('logistics_','').replaceAll('_',' ')));
 content.append(btn('Assemble wagon',()=>request('assemble',{model:'supplywagon',company:owner.value,route:source.value,stable:stable.value}),!source.value||!stable.value));
 heading(content,'Repair wagon');const wagons=rows(data.wagons).filter(x=>x.state==='world'&&x.repairQuote);
 const w=label(content,'Wagon',select(wagons.map(x=>({id:x.id,name:x.name+' · '+x.condition_value+'% · '+x.id.slice(0,8)}))));
 const quote=el('div');content.append(quote);
 const update=()=>{quote.replaceChildren();const selected=wagons.find(x=>x.id===w.value);if(!selected){quote.append(el('p','No deployed damaged wagon available.'));return}for(const [k,n] of Object.entries(selected.repairQuote))quote.append(el('p',n+' × '+k.replaceAll('logistics_','').replaceAll('_',' ')))};
 w.onchange=update;update();
 content.append(btn('Repair to full condition',()=>request('repair',{wagon:w.value,model:'supplywagon',route:source.value}),!w.value||!source.value));
}
function employment(){
 const s=data.shift||{},w=data.wagon,t=data.task;
 const mark=(name,point)=>btn(name,()=>post('freightRoute',{point}).then(v=>status(v.ok?'GPS route marked. Close menu to travel.':'Could not mark route.')).catch(()=>status('Could not mark route.')),!point);
 heading(content,data.name||'Company freight');
 const pay=Math.floor(Number(s.seconds||0)*Number(s.hourly||0)/3600)+Number(s.bonus||0);
 const summary=el('section',null,'card frontier-paper');content.append(summary);
 summary.append(el('h3','Active employment shift'),el('p',s.kind==='temporary'?s.contractUnits+' / '+s.quota+' deliveries completed':money(pay)+' accrued wages · '+money(s.bonus||0)+' bonuses'),el('p',(s.units||0)+' deliveries this shift · Paid through My Jobs when duty ends','muted'));
 const fleet=el('section',null,'card frontier-paper');content.append(fleet);heading(fleet,'Company wagon');
 fleet.append(el('p','A supply wagon and two draft horses are provided for this shift. No ownership or personal licence required.','muted'));
 if(!w||w.state==='stored'){
  fleet.append(el('p',data.yard.name),mark('Mark freight yard',data.yard),btn('Collect company wagon',()=>request('checkout'),!data.canCheckout));
 }else{
  fleet.append(el('p',data.spawned?'Registered and ready':(data.spawnStatus||'Registration pending — refresh after spawning')),mark('Mark company wagon',data.wagonPoint));
  if(!data.spawned)fleet.append(btn('Retry spawn',()=>request('retryCompany'),!data.canRetry),btn('Recover empty wagon at yard',()=>request('recoverCompany'),!data.canRecover));
 }
 const work=el('section',null,'card frontier-paper');content.append(work);heading(work,'Current assignment');
 if(!t){if(data.offers?.length){for(const [i,o] of data.offers.entries()){const box=el('section',null,'card');box.append(el('h3',o.kind),el('p',o.origin.name+' → '+o.stops.map(x=>x.name).join(' → ')),el('p',(o.cargo||'Company parcels')+' · '+(o.distance/1000).toFixed(1)+' km straight-line · '+money(o.bonus)+' bonus'),btn('Accept assignment',()=>request('chooseCourier',{index:i+1}),!data.canDispatch));work.append(box)}}work.append(el('p',data.budgetReached?'Shift pay limit or temporary quota reached. End duty in My Jobs.':'Dispatch prioritizes real market shipments. If none are available, transport sealed company paperwork instead.','muted'),btn('Request next assignment',()=>request('nextEmployment'),!data.canDispatch));if(!data.canDispatch&&!data.budgetReached)work.append(el('p','Collect and approach your stationary company wagon first. Refresh after arriving.','muted'));}
 else{
  work.append(el('h3',t.kind==='courier'?(t.label||'Company courier'):(t.units+' × '+String(t.item||'freight').replaceAll('_',' '))),el('p',(t.origin?.name||'Pickup')+' → '+(t.destination?.name||'Destination')),el('p',t.kind==='freight'?kg(t.grams)+' · Employer freight revenue '+money(t.reward):(t.cargo||'Company parcels')+' · '+money(t.bonus||150)+' bonus · stop '+(t.stop||1)+' / '+(t.stops||1),'muted'));
  if(t.phase==='pickup'){work.append(mark('Mark pickup',t.origin),btn('Collect shipment',()=>request('employmentPickup'),!data.canPickup));if(!data.canPickup)work.append(el('p','Park within 35 m of pickup and stand within 18 m of both the wagon and loading point. Refresh when ready.','muted'));}
  else if(['transit','in_transit'].includes(t.phase))work.append(mark('Mark destination',t.destination),btn('Deliver shipment',()=>request('employmentDeliver'),!data.canDeliver));
  else work.append(el('p','Delivery settlement pending. Refresh to confirm wages and the next assignment.','muted'));
  if(['pickup','transit','in_transit'].includes(t.phase))work.append(btn('Cancel assignment',()=>request('employmentCancel')));
 }
 content.append(btn('Refresh shift and wagon',()=>request('refresh')),el('p','End duty in /myjobs to return company equipment automatically. Unfinished freight is handled by the NPC fallback.','muted'));
}
function render(){
 if(!data)return;
 $('title').textContent=data.mode==='employment'?'Company freight work':data.mode==='cargo'?(data.wagon?.name||'Recovery crate'):data.mode==='bench'?'Wagon construction':data.mode==='locked'?'Locked wagon':'Freight registry';
 panel.classList.toggle('cargo-mode',data.mode==='cargo'&&cargoTab==='cargo');
 content.replaceChildren();
 if(data.mode==='employment')employment();else if(data.mode==='cargo')cargo();else if(data.mode==='bench')bench();else if(data.mode==='locked'){
  content.append(el('p','Cargo is locked. Legal registration: '+data.wagon.id));if(data.manage)content.append(btn('Unlock cargo',()=>request('lock')));else content.append(btn('Pick cargo lock',()=>request('pick')));
 }else registry();
 $('refresh').disabled=pending||!!retry;$('retry').hidden=!retry;$('retry').disabled=pending;
}
$('close').onclick=()=>post('close');$('refresh').onclick=()=>request('refresh');$('retry').onclick=()=>{if(retry)request(retry.action,retry.data,true)};
document.addEventListener('keydown',e=>{if(e.key==='Escape'&&data)post('close')});
function hide(){cargoPages.clear();cargoTab='cargo';cargoChoice=null;cargoSearch='';data=null;plan=[];pending=false;retry=null;panel.hidden=true;$('activity').hidden=true;document.body.hidden=true;cancelAnimationFrame(frame)}
function activity(d,lock){
 hide();document.body.hidden=false;$('activity').hidden=false;$('activity-title').textContent=lock?'Pick cargo lock':d.label;$('activity-note').textContent=lock?'Press SPACE in the green zone':'Backspace to cancel';
 $('target').hidden=!lock;$('marker').hidden=!lock;$('progress').hidden=lock;$('target').style.left=((d.target||0)-.1)*100+'%';$('target').style.width='20%';
 const start=performance.now();const tick=t=>{const e=t-start;if(lock)$('marker').style.left=(e%2000)/20+'%';else $('progress').style.width=Math.min(100,e/d.ms*100)+'%';if(e<d.ms)frame=requestAnimationFrame(tick);else $('activity-note').textContent='Waiting for confirmation…'};frame=requestAnimationFrame(tick);
}
window.addEventListener('resize',()=>{if(data&&!drag)render()});
window.addEventListener('message',({data:d})=>{
 if(d.type==='open'){registryPage='fleet';registryOwner='';content.replaceChildren();cargoPages.clear();cargoTab='cargo';cargoChoice=null;cargoSearch='';data=d.data;plan=[];pending=false;retry=null;document.body.hidden=false;panel.hidden=false;status('');render()}
 else if(d.type==='result'&&data){pending=false;retry=d.retry&&lastRequest?{...lastRequest,retry:true,seq:d.seq}:null;if(d.snapshot){data=d.snapshot;if(!d.retry){plan=[];cargoChoice=null}if(d.ok&&lastRequest?.action==='dispatchNext')cargoTab='delivery'}status(d.message);render()}
 else if(d.type==='notice'&&data)status(d.message);
 else if(d.type==='close'||d.type==='activityEnd')hide();
 else if(d.type==='activity')activity(d,false);else if(d.type==='lockpick')activity(d,true);
});
})();