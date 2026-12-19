'use strict';

const el = (id) => document.getElementById(id);
const labels = ['player', 'storage', 'belt', 'equipment'];
let drag=null, suppressClick=false;
const buttons = [...document.querySelectorAll('[data-action]')];
const kg = new Intl.NumberFormat('de-DE', { maximumFractionDigits: 3 });
const weight = (grams) => kg.format(grams / 1000) + ' kg';
let data, selection, waiting, retry;
let canonical,layoutMap,layoutKey;
const Layout=FrontierSatchelLayout;
function saveLayout(){if(layoutKey)try{localStorage.setItem(layoutKey,JSON.stringify(layoutMap))}catch{}}
function projectLayout(){if(canonical)data={...canonical,player:Layout.project(canonical.player,layoutMap)}}
function installSnapshot(snapshot,opening=false){
    const header=canonical?.chestHeader;
    if(snapshot.storage&&snapshot.chestHeader===undefined)snapshot.chestHeader=header;
    canonical=snapshot;
    const key=snapshot.characterId?'frontier.satchel.v1.'+snapshot.characterId:null;
    if(opening||key!==layoutKey||layoutMap?.length!==snapshot.player.capacity){
        let saved=null;try{if(key)saved=JSON.parse(localStorage.getItem(key))}catch{}
        layoutMap=Layout.make(snapshot.player.capacity,saved);layoutKey=key;
    }
    projectLayout();syncConsumption(data.consumptionCooldown);
}
function arrange(from,to){
    if(!Layout.swap(layoutMap,from,to))return;
    saveLayout();projectLayout();selection=null;hideContext();el('message').textContent='';render();
}
function sortLayout(){
    if(waiting||retry||!canonical)return;
    layoutMap=Layout.sort(canonical.player,layoutMap);saveLayout();projectLayout();selection=null;hideContext();el('message').textContent='';render();
}
let counter = 0;
let consumeUntil=0,consumeDuration=3000,consumeTimer=null;
const consumable=item=>item?.usable&&['food','drink'].includes(item.classification);
const consuming=item=>consumable(item)&&performance.now()<consumeUntil;
function syncConsumption(cd){
 if(!cd||!Number.isFinite(Number(cd.remaining))||!Number.isFinite(Number(cd.duration)))return;
 consumeDuration=Math.max(1,Number(cd.duration));consumeUntil=performance.now()+Math.max(0,Math.min(consumeDuration,Number(cd.remaining)));
 clearTimeout(consumeTimer);consumeTimer=null;
 if(consumeUntil>performance.now())consumeTimer=setTimeout(()=>{consumeUntil=0;consumeTimer=null;document.querySelectorAll('.consume-overlay').forEach(n=>n.remove());document.querySelectorAll('.slot.consuming').forEach(n=>n.classList.remove('consuming'));if(data){hideContext();renderSelection()}},Math.ceil(consumeUntil-performance.now())+10);
}
function showConsumeOverlay(button){
 const remaining=Math.max(0,consumeUntil-performance.now());if(!remaining)return;
 button.classList.add('consuming');const overlay=document.createElement('span');overlay.className='consume-overlay';
 const fill=document.createElement('span');fill.className='consume-fill';fill.style.setProperty('--consume-fraction',String(Math.min(1,remaining/consumeDuration)));fill.style.animationDuration=remaining+'ms';overlay.append(fill);button.append(overlay);
}

const slotPages={player:0,storage:0};
let pageHover=null;
function cancelPageHover(){if(pageHover!==null){clearTimeout(pageHover);pageHover=null}}
function pageShape(side){const w=window.innerWidth,h=window.innerHeight;const cols=w<900?4:w<1200?5:6;const rows=h<650?4:h<800?5:side==='storage'?7:5;return {cols,size:cols*rows}}
function pageNav(side,total,size){const nav=el(side+'-pages');const count=Math.max(1,Math.ceil(total/size));slotPages[side]=Math.max(0,Math.min(slotPages[side],count-1));const page=slotPages[side];const go=n=>{if(waiting||retry)return;slotPages[side]=n;hideContext();render()};const prev=makeButton('‹ Prev',()=>go(page-1),page===0||Boolean(waiting||retry)),next=makeButton('Next ›',()=>go(page+1),page===count-1||Boolean(waiting||retry));const info=document.createElement('span');info.textContent='Page '+(page+1)+' / '+count;for(const [button,destination] of [[prev,page-1],[next,page+1]]){button.addEventListener('mouseenter',()=>{if(!drag?.active||button.disabled)return;cancelPageHover();pageHover=setTimeout(()=>{pageHover=null;if(drag?.active)go(destination)},500)});button.addEventListener('mouseleave',cancelPageHover)}
nav.replaceChildren(prev,info,next);nav.hidden=count<=1;return page}
function weaponIcon(item){const type=item?.classification;return ['longgun','sidearm','ammo'].includes(type)?'https://cfx-nui-frontier_ui/icons/'+type+'.svg':null}
function itemIcon(item){const src=weaponIcon(item);const n=document.createElement(src?'img':'span');n.className='item-icon'+(src?' weapon-icon':'');if(src){n.src=src;n.alt='';n.draggable=false}else n.textContent=glyph(item);return n}

const text = {
    empty: 'Leer',
    invalidQuantity: 'Gib eine ganze, positive Menge ein.',
    invalidTarget: 'Gib einen gültigen Zielplatz ein.',
    unavailable: 'Die Oberfläche konnte den Auftrag nicht bestätigen.',
    pending: 'Inventar wird aktualisiert …',
};

async function nuicall(action, body = {}) {
    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), 5000);
    try {
        const response = await fetch('https://' + GetParentResourceName() + '/' + action, {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify(body),
            signal: controller.signal,
        });
        if (!response.ok) throw new Error('NUI unavailable');
        return await response.json();
    } finally {
        clearTimeout(timer);
    }
}

const rows = (list) => Object.values(list || {});
const itemAt = (box, slot) => rows(box?.slots).find((entry) => Number(entry.slot) === Number(slot));

function makeButton(text, fn, disabled = false) {
    const button = document.createElement('button');
    button.type = 'button';
    button.textContent = text;
    button.disabled = disabled;
    button.addEventListener('click', fn);
    return button;
}

function meta(item){try{return typeof item.metadata==='string'?JSON.parse(item.metadata):item.metadata||{}}catch{return {}}}
function canEquip(item){return Boolean(item?.instance&&/^gather_(axe|pickaxe|shovel|pan|knife|rod)_/.test(item.item)&&Number(meta(item).uses)>0)}
function isEquipped(item){return !!item?.instance&&data?.equipped?.instance===item.instance}
function glyph(item){if(item.classification==='longgun')return '╾━';if(item.classification==='sidearm')return '⌐';if(item.classification==='ammo')return '▮▮';const id=item.item||'',s=(item.category||'').toLowerCase();const freightIcons={logistics_frame:'▤',logistics_wheel:'☸',logistics_axle:'↔',logistics_fittings:'⚙',logistics_harness:'♧',logistics_lockpick:'⚿',property_wagon_bench:'▥'};if(freightIcons[id])return freightIcons[id];if(item.beltEligible)return /pickaxe/.test(id)?'⛏':/axe/.test(id)?'🪓':/knife/.test(id)?'🔪':'⚒';if(/wood|plank/.test(id))return '🪵';if(/ore|coal|stone|clay|sand/.test(id))return '◆';if(/gold/.test(id))return '◈';if(/bread|meat|food|nahrung/.test(id+' '+s))return '🍞';if(/water|getränke/.test(id+' '+s))return '💧';if(/seed|herb|crop/.test(id))return '🌿';return '◉'}
function stackCompatible(a,b){
 return Boolean(a&&b&&!a.instance&&!b.instance&&a.item===b.item&&a.metadata===b.metadata&&Number(a.maxStack)>1);
}
function stackLimit(box,item){return box?.commercial&&item?.bulkEligible?100000000:Number(item?.maxStack||1)}
function targetFor(side,item,qty,skip,emptyOnly=false){
 const box=data[side];if(!box)return null;
 const entries=rows(box.slots);
 if(side==='equipment'){
  const allowed=item.classification==='longgun'?[1]:item.classification==='sidearm'?[2]:item.classification==='ammo'?[3,4]:[];
  return allowed.find(i=>i!==skip&&(!itemAt(box,i)||(!emptyOnly&&stackCompatible(item,itemAt(box,i))&&itemAt(box,i).quantity<(box.ammoCapacity||30))))||null;
 }
 if(!emptyOnly){
  const same=entries.find(e=>Number(e.slot)!==skip&&stackCompatible(item,e)&&e.quantity<stackLimit(box,item));
  if(same)return Number(same.slot);
 }
 for(let i=1;i<=box.capacity;i++)if(i!==skip&&!itemAt(box,i))return i;
 return null;
}
function transfer(from,to,target,qty,split=false){
 if(waiting||retry||!data)return;
 const item=itemAt(data[from.side],from.slot);if(!item)return;
 if(from.side===to&&from.slot===target)return;
 const actions={'player:player':split?'split':'move','storage:storage':split?'storageSplit':'storageMove','belt:belt':'beltMove','player:storage':'store','storage:player':'retrieve','player:belt':'beltStore','belt:player':'beltRetrieve','player:equipment':'equipmentStore','equipment:player':'equipmentRetrieve','equipment:equipment':'equipmentMove'};
 const action=actions[from.side+':'+to];
 if(!action){el('message').textContent='Move items through your satchel first.';return}
 if(to==='belt'&&!item.beltEligible){el('message').textContent='Only tools can be placed on the belt.';return}
 if(action==='store'&&!item.store){el('message').textContent='This item cannot be stored.';return}
 if(!Number.isInteger(qty)||qty<1||qty>item.quantity){el('message').textContent=text.invalidQuantity;return}
 if(from.side===to&&data[to]?.commercial&&item.bulkEligible&&(split||qty<item.quantity)){el('message').textContent='Commercial commodities remain consolidated.';return}
 const dest=target||targetFor(to,item,qty,from.side===to?from.slot:null,split);
 if(to==='equipment'&&dest){
  const cls=item.classification,expected=dest===1?'longgun':dest===2?'sidearm':'ammo';
  if(cls!==expected){el('message').textContent='Wrong equipment slot.';return}
  if(expected==='ammo')qty=Math.min(qty,(data.equipment.ammoCapacity||30)-(itemAt(data.equipment,dest)?.quantity||0));
  if(qty<1){el('message').textContent='Quick slot full.';return}
 }
 if(!dest){el('message').textContent='No compatible destination slot available.';return}
 const existing=itemAt(data[to],dest);
 if(action==='move'&&!existing&&qty===item.quantity){arrange(from.slot,dest);return}
 if(existing){
  if(split||!stackCompatible(item,existing)){el('message').textContent='These items cannot be stacked.';return}
  qty=Math.min(qty,stackLimit(data[to],item)-existing.quantity);
  if(qty<=0){el('message').textContent='Destination stack is already full.';return}
 }
 if(!existing&&to!=='equipment'&&!item.instance)qty=Math.min(qty,stackLimit(data[to],item));
 submit(action,{slot:from.slot,target:dest,quantity:qty});
}
function choose(side,slot){
 selection={side,slot};el('quantity').value=String(itemAt(data[side],slot)?.quantity||1);el('target').value='';
 el('message').textContent='';
 for(const node of document.querySelectorAll('.slot'))node.setAttribute('aria-pressed',String(node.dataset.side===side&&Number(node.dataset.slot)===slot));
 renderSelection();
}
function slotClick(ev,side,slot,item){
 if(suppressClick||waiting||retry)return;
 hideContext();
 if(item&&(ev.shiftKey||ev.ctrlKey)){quick(side,slot,ev.ctrlKey?1:item.quantity);return}
 const from=selection&&itemAt(data[selection.side],selection.slot);
 if(from&&(selection.side!==side||selection.slot!==slot)&&(!item||stackCompatible(from,item))){
  transfer(selection,side,slot,Number(el('quantity').value));return;
 }
 if(item)choose(side,slot);
 else {selection=null;render();}
}
function clearDrag(){
 cancelPageHover();
 if(drag?.ghost)drag.ghost.remove();
 drag=null;
 document.querySelectorAll('.over,.drag-source').forEach(e=>e.classList.remove('over','drag-source'));
}
function slotUnder(x,y){
 const node=document.elementFromPoint(x,y)?.closest('.slot');
 return node&&!node.disabled?node:null;
}
function beginDrag(ev,side,slot,item,node){
 if(ev.button!==0||waiting||retry||ev.ctrlKey||ev.shiftKey)return;
 clearDrag();suppressClick=false;
 drag={side,slot,quantity:item.quantity,x:ev.clientX,y:ev.clientY,node,item,active:false};
}
document.addEventListener('mousemove',ev=>{
 if(!drag)return;
 if(!drag.active&&Math.hypot(ev.clientX-drag.x,ev.clientY-drag.y)<5)return;
 if(!drag.active){
  drag.active=true;drag.node.classList.add('drag-source');const ghost=document.createElement('div');ghost.className='drag-ghost';
  ghost.append(itemIcon(drag.item),document.createTextNode(' '+drag.item.name+' ×'+drag.quantity));document.body.append(ghost);drag.ghost=ghost;
 }
 drag.ghost.style.left=(ev.clientX+12)+'px';drag.ghost.style.top=(ev.clientY+12)+'px';
 document.querySelectorAll('.over').forEach(e=>e.classList.remove('over'));slotUnder(ev.clientX,ev.clientY)?.classList.add('over');
});
document.addEventListener('mouseup',ev=>{
 if(!drag||ev.button!==0)return;
 const d=drag,target=slotUnder(ev.clientX,ev.clientY);clearDrag();
 if(!d.active)return;
 suppressClick=true;setTimeout(()=>{suppressClick=false},250);
 if(target)transfer(d,target.dataset.side,Number(target.dataset.slot),d.quantity);
});
window.addEventListener('blur',clearDrag);
function quick(side,slot,qty){const item=itemAt(data[side],slot);const to=side==='player'?(data.storage?'storage':(['longgun','sidearm','ammo'].includes(item?.classification)&&data.equipment?'equipment':'belt')):'player';transfer({side,slot},to,null,qty)}
function hideContext(){el('contextMenu').hidden=true}
function showContext(ev,side,slot,item){
 choose(side,slot);const menu=el('contextMenu');menu.replaceChildren();menu.hidden=false;
 menu.style.left=Math.min(ev.clientX,window.innerWidth-220)+'px';menu.style.top=Math.min(ev.clientY,window.innerHeight-190)+'px';
 if(side==='player'&&item.usable||side==='belt'&&item.usable)menu.append(makeButton(consuming(item)?'Consuming…':'Use',()=>{hideContext();itemAction('use')},consuming(item)));
 if(['player','equipment'].includes(side)&&['longgun','sidearm'].includes(item.classification)&&Number(meta(item).dirt)>0)menu.append(makeButton('Clean weapon (1 care supply)',()=>{hideContext();submit('weaponClean',{side,slot,instance:item.instance})}));
 if(side==='player'&&data.storage&&item.store)menu.append(makeButton('Store full stack',()=>{hideContext();transfer({side,slot},'storage',null,item.quantity)}));
 if(side!=='storage'&&canEquip(item))menu.append(makeButton(isEquipped(item)?'Put away':'Equip tool',()=>{hideContext();submit('equip',{side,slot})}));
 if(side==='player'&&item.beltEligible&&data.belt)menu.append(makeButton('Move to toolbelt',()=>{hideContext();transfer({side,slot},'belt',null,1)}));
 if(side==='player'&&data.equipment&&['longgun','sidearm','ammo'].includes(item.classification))menu.append(makeButton('Move to equipment',()=>{hideContext();transfer({side,slot},'equipment',null,item.quantity)}));
 if(side!=='player')menu.append(makeButton('Return to satchel',()=>{hideContext();transfer({side,slot},'player',null,item.quantity)}));
 if(item.quantity>1&&side!=='belt')menu.append(makeButton('Split stack',()=>{hideContext();el('quantity').value=String(Math.floor(item.quantity/2));itemAction('split')}));
 if(side==='player'&&item.drop)menu.append(makeButton('Drop selected quantity',()=>{hideContext();itemAction('drop')}));
 menu.style.left=Math.max(4,Math.min(ev.clientX,window.innerWidth-menu.offsetWidth-4))+'px';menu.style.top=Math.max(4,Math.min(ev.clientY,window.innerHeight-menu.offsetHeight-4))+'px';
}
function showSlots(side, box) {
    const list = el(side + '-slots');
    el(side + '-count').textContent = weight(box.weight) + ' / ' + weight(box.weightLimit)
        + ' · ' + box.available + ' / ' + box.capacity + ' free';
    list.replaceChildren();
    const filter=el('search').value.toLowerCase().trim(),cat=el('category').value;
    const paged=side==='player'||side==='storage';
    const bySlot=new Map(rows(box.slots).map(item=>[Number(item.slot),item]));
    let slots=Array.from({length:box.capacity},(_,i)=>i+1);
    if(paged){
        if(filter||cat)slots=slots.filter(slot=>{const item=bySlot.get(slot);return item&&(!filter||(window.FrontierLocale?.matches(item.name,filter)||window.FrontierLocale?.matches(item.item,filter)||((item.name||'')+' '+(item.item||'')).toLowerCase().includes(filter)))&&(!cat||item.category===cat)});
        const shape=pageShape(side),page=pageNav(side,slots.length,shape.size);
        list.style.gridTemplateColumns='repeat('+shape.cols+',minmax(0,1fr))';
        slots=slots.slice(page*shape.size,(page+1)*shape.size);
    }
    for(const slot of slots){
        const item=bySlot.get(slot);
        const heading=item?item.name+' × '+item.quantity:text.empty;
        const button=makeButton('',()=>{},Boolean(waiting||retry));
        button.setAttribute('aria-label',slot+' · '+heading);
        button.setAttribute('aria-pressed',String(selection?.side===side&&selection.slot===slot));
        button.className='slot '+(item?'filled':'empty');button.dataset.side=side;button.dataset.slot=String(slot);
        const number=document.createElement('small');number.className='slot-number';number.textContent=side==='equipment'?['Long gun','Sidearm','Quick ammo 1','Quick ammo 2'][slot-1]:slot;button.append(number);
        if(item){
            if(['player','belt'].includes(side)&&item.usable&&['food','drink'].includes(item.classification))button.dataset.questTarget='item-'+item.classification;
            if(isEquipped(item)){button.classList.add('equipped');const active=document.createElement('small');active.className='equipped-label';active.textContent='Equipped';button.append(active)}
            const icon=itemIcon(item);
            const name=document.createElement('span');name.className='item-name';name.textContent=item.name;
            const count=document.createElement('span');count.className='item-count';count.textContent='×'+item.quantity;
            button.append(icon,name,count);if(side==='player'&&consuming(item))showConsumeOverlay(button);const m=meta(item);
            if(Number.isFinite(m.condition)){const bar=document.createElement('progress');bar.max=100;bar.value=m.condition;button.append(bar)}
            button.title=item.name+' · '+weight(item.grams*item.quantity)+(m.quality!=null?' · Quality '+m.quality+'/100':'')+(m.condition!=null?' · Condition '+m.condition+'%':'');
            button.addEventListener('mousedown',ev=>beginDrag(ev,side,slot,item,button));
            button.addEventListener('dblclick',()=>{if(!suppressClick&&(side==='player'||side==='belt')){if(canEquip(item))submit('equip',{side,slot});else if(item.usable){selection={side,slot};itemAction('use')}}});
            button.addEventListener('contextmenu',ev=>{ev.preventDefault();clearDrag();if(!waiting&&!retry)showContext(ev,side,slot,item)});
        }
        if(!item&&side==='equipment'){const icon=itemIcon({classification:slot===1?'longgun':slot===2?'sidearm':'ammo'});icon.classList.add('empty-weapon');button.append(icon)}
        button.addEventListener('click',ev=>slotClick(ev,side,slot,item));
        list.append(button);
    }
}

let chestConfirm=null;
function renderChest(disabled){
    const h=data.chestHeader,show=Boolean(data.storage&&h);
    el('chest-header').hidden=!show;
    const options=show?rows(h.options):[];
    const canLink=show&&!h.linked&&options.length>0;
    if(!show){el('chest-confirm').hidden=true;chestConfirm=null;return}
    el('storage-label').textContent=h.name||'Storage chest';
    el('chest-owner').textContent=h.linked?'Company: '+h.owner:'Personal storage';
    el('chest-link').hidden=!canLink;
    const select=el('chest-company'),previous=select.value;
    select.replaceChildren(...options.map(c=>new Option(c.name,c.id)));
    if(options.some(c=>c.id===previous))select.value=previous;
    const empty=rows(data.storage.slots).length===0;
    el('chest-link-button').disabled=disabled||!empty||!canLink;
    el('chest-link-button').title=empty?'Link this chest to a company':'Empty the chest first';
    select.disabled=disabled||!canLink;
    if(!canLink||!empty||disabled)chestConfirm=null;
    el('chest-confirm').hidden=!chestConfirm;
}
function render() {
    if (!data) return;
    const disabled = Boolean(waiting || retry);
    document.querySelector('main').classList.toggle('has-storage',Boolean(data.storage));
    el('title').textContent=data.storage?'Storage inventory':'Inventory';
    el('mode-note').textContent=data.storage?(data.chestHeader?.name||data.storage.label||'Nearby storage'):'Personal satchel';
    el('storage').hidden = !data.storage;
    el('belt').hidden = !data.belt;
    el('equipment').hidden = !data.equipment;
    el('pending-ammo').hidden=!data.pendingAmmo;
    el('pending-ammo').textContent=data.pendingAmmo?data.pendingAmmo+' returned rounds waiting for space · /frontierclaimammo':'';
    const previous=el('category').value;const cats=[...new Set(labels.flatMap(side=>rows(data[side]?.slots).map(i=>i.category).filter(Boolean)))].sort();el('category').replaceChildren(new Option('All categories',''),...cats.map(c=>new Option(c,c)));if(cats.includes(previous))el('category').value=previous;
    if (data.storage) el('storage-label').textContent = data.storage.label || 'Storage';
    renderChest(disabled);
    for (const side of labels) if (data[side]) showSlots(side, data[side]);

    renderSelection();
    const drops = rows(data.drops);
    el('ground').hidden = !drops.length;
    el('drops').replaceChildren(...drops.map((item) => makeButton(item.name + ' × ' + item.quantity + ' aufheben', () => submit('pickup', { drop: item.id }), disabled)));
    el('retry').hidden = !retry;el('retry').disabled = Boolean(waiting);el('refresh').disabled = disabled;el('sort').disabled = disabled;
}
function weaponDetails(item,m){
 const root=el('details'),extra=el('weapon-extra');root.replaceChildren();extra.replaceChildren();extra.hidden=false;const make=(tag,text,parent,cls)=>{const n=document.createElement(tag);if(text!=null)n.textContent=String(text);if(cls)n.className=cls;if(parent)parent.append(n);return n};
 const nice=k=>String(k).replaceAll('_',' ').replaceAll(':',' · ').replace(/^./,x=>x.toUpperCase());
 const panel=make('div',null,root,'weapon-inspection'),portrait=make('div',null,panel,'weapon-portrait');portrait.append(itemIcon(item));
 make('small',(m.crafted?'Handcrafted':'Standard weapon')+' · '+weight(item.grams*item.quantity),panel);
 const metrics=make('div',null,panel,'weapon-metrics');
 for(const [label,value] of [['Quality',m.quality!=null?m.quality+'/100':'—'],['Condition',m.condition!=null?m.condition+'%':'—'],['Stored rounds',m.loaded??0],['Dirt',(m.dirt??0)+'%']]){
  const c=make('div',null,metrics,'weapon-metric');make('small',label,c);make('strong',value,c);
 }
 const section=(title)=>{const c=make('section',null,extra,'weapon-group');make('h3',title,c);return c};
 const pairs=(c,entries)=>{const dl=make('dl',null,c);for(const [k,v] of entries){if(v===undefined||v===null||v==='')continue;const row=make('div',null,dl,'stat-row');make('dt',k,row);make('dd',v,row)}};
 if(m.craftStats&&typeof m.craftStats==='object'){
  const c=section('Craft attributes');
  for(const [k,label,live] of [['durability','Durability',true],['reload','Ammo retrieval',true],['handling','Handling',false],['service','Serviceability',false],['weight','Weight index',false]]){
   if(m.craftStats[k]==null||!Number.isFinite(Number(m.craftStats[k])))continue;
   const v=Number(m.craftStats[k]),r=make('div',null,c,'weapon-stat'),line=make('div',null,r,'stat-row');make('span',label+(live?'':' · planned'),line);make('strong',v+'%',line,live?(v>100?'positive':v<100?'negative':''):'');const bar=make('div',null,r,'weapon-track');make('i',null,bar,live?'':'planned').style.width=Math.max(0,Math.min(100,v/180*100))+'%';
  }
  make('small','100% = standard. Only durability and ammunition retrieval currently affect gameplay. Weight index does not change inventory weight.',c,'planned-note');
 }
 if(m.materials&&Object.keys(m.materials).length)pairs(section('Workshop materials'),Object.entries(m.materials).map(([k,v])=>[nice(k),nice(v)]));
 if(m.cosmetics&&Object.keys(m.cosmetics).length){const c=section('Appearance'),details=make('details',null,c);make('summary','View finishes & engravings',details);pairs(details,Object.entries(m.cosmetics).map(([k,v])=>[nice(k),v]))}
 if(m.stageQuality&&Object.keys(m.stageQuality).length){const c=section('Workmanship'),details=make('details',null,c);make('summary','Crafting stage results',details);pairs(details,Object.entries(m.stageQuality).map(([k,v])=>[k,v+'/100']))}
 const history=section('Service & provenance');pairs(history,[['Manufacturer',m.manufacturer],['Shots fired',m.shotsFired??0],['Services',m.serviceCount??0]]);if(item.instance)make('small','Serial: '+item.instance,history,'serial');
}
function renderSelection(){
    const disabled=Boolean(waiting||retry);
    const box = selection && data[selection.side];
    const item = box && itemAt(box, selection.slot);
    el('selection').hidden = !item;
    el('no-selection').hidden=Boolean(item);
    el('weapon-extra').hidden=true;el('weapon-extra').replaceChildren();
    if (item) {
        const personal = selection.side === 'player';
        el('item').textContent = item.name;
        el('description').textContent = item.description;
        const m=meta(item),weapon=['longgun','sidearm'].includes(item.classification);if(weapon)weaponDetails(item,m);else el('details').textContent=[weight(item.grams*item.quantity),item.category,m.material,m.species,m.quality!=null?'Quality '+m.quality+'/100':null,m.condition!=null?'Condition '+m.condition+'%':null,m.uses!=null?'Durability '+m.uses+'/'+m.maxUses:null,m.manufacturer?'Made by '+m.manufacturer:null,m.customName?'Name: '+m.customName:null,m.crafted?'Handcrafted':null,m.cosmetics&&Object.keys(m.cosmetics).length?'Appearance: '+Object.entries(m.cosmetics).map(([k,v])=>k.replace(':',' ')+': '+v).join(', '):null,m.shotsFired!=null?'Lifetime shots '+m.shotsFired:null,['longgun','sidearm'].includes(item.classification)?'Dirt '+(m.dirt||0)+'%':null,m.serviceCount?'Services '+m.serviceCount:null,m.craftStats?'Craft attributes '+Object.entries(m.craftStats).map(([k,v])=>k+' '+v+'%').join(', '):null,['longgun','sidearm'].includes(item.classification)&&item.instance?'Serial '+item.instance:null,['longgun','sidearm'].includes(item.classification)?'Stored rounds '+(m.loaded||0):null].filter(Boolean).join(' · ');
        el('quantity').value=Math.min(Number(el('quantity').value)||1,item.quantity);
        el('quantity').max = item.quantity;
        el('recipient-field').hidden = !personal;
        el('recipient').replaceChildren();
        for (const player of rows(data.nearby)) el('recipient').append(new Option(player.name + ' (' + player.source + ')', player.source));
        const allowed = {
            equip: selection.side!=='storage'&&canEquip(item), move: selection.side!=='equipment', split: item.quantity > 1 && selection.side!=='belt'&&selection.side!=='equipment', use: (personal||selection.side==='belt') && item.usable,
            give: personal && item.transfer && el('recipient').options.length > 0,
            drop: personal && item.drop, store: personal && Boolean(data.storage) && item.store,
            retrieve: selection.side==='storage', beltStore: personal&&item.beltEligible&&Boolean(data.belt), beltRetrieve: selection.side==='belt',
            equipmentStore: personal&&Boolean(data.equipment)&&['longgun','sidearm','ammo'].includes(item.classification), equipmentRetrieve: selection.side==='equipment', weaponClean: weapon&&['player','equipment'].includes(selection.side)&&Number(m.dirt)>0,
        };
        for (const button of buttons) {
            button.hidden = !allowed[button.dataset.action];
            button.disabled = disabled||(button.dataset.action==='use'&&consuming(item));
            if(button.dataset.action==='use'){button.dataset.questTarget=['food','drink'].includes(item.classification)?'use-'+item.classification:'';button.dataset.originalLabel??=button.textContent;button.textContent=consuming(item)?'Consuming…':button.dataset.originalLabel;}
            if(button.dataset.action==='equip')button.textContent=isEquipped(item)?'Put away':'Equip tool';
        }
    }

}

async function send(order) {
    if (waiting || !data) return;
    waiting = order;
    el('message').textContent = text.pending;
    render();
    try {
        const ack = await nuicall('action', order);
        if (!ack.ok && waiting === order) {
            waiting = null;
            el('message').textContent = text.unavailable;
            render();
        }
    } catch {
        if (waiting !== order) return;
        waiting = null;
        retry = order;
        el('message').textContent = text.unavailable;
        render();
    }
}

function submit(action, payload) {
    if (retry || waiting) return;
    send({ sequence: ++counter, action, data: {
        ...Layout.translate(action,payload,layoutMap),
        revision: data.player.revision,
        storageRevision: data.storage?.revision,
        beltRevision: data.belt?.revision,
        equipmentRevision: data.equipment?.revision,
    } });
}

function itemAction(action) {
    if (!selection || waiting || retry) return;
    const item = itemAt(data[selection.side], selection.slot);
    if (!item) return;
    if(action==='use'&&consuming(item)){el('message').textContent='Finish consuming before using another food or drink.';return;}
    if(action==='weaponClean'){submit('weaponClean',{side:selection.side,slot:selection.slot,instance:item.instance});return}
    if(action==='equipmentStore'||action==='equipmentRetrieve'){transfer(selection,action==='equipmentStore'?'equipment':'player',null,Number(el('quantity').value));return}
    if(action==='equip'){submit('equip',{side:selection.side,slot:selection.slot});return}
    const payload = { slot: selection.slot };
    if (action !== 'use') {
        payload.quantity = Number(el('quantity').value);
        if (!Number.isInteger(payload.quantity) || payload.quantity < 1 || payload.quantity > item.quantity) {
            el('message').textContent = text.invalidQuantity;
            return;
        }
    }
    if (['move', 'split', 'store', 'retrieve','beltStore','beltRetrieve'].includes(action)) {
        payload.target = Number(el('target').value);
        const side = action === 'store' ? 'storage' : action === 'retrieve'||action==='beltRetrieve' ? 'player' : action==='beltStore'?'belt':selection.side;
        if(action==='split'&&payload.quantity>=item.quantity){payload.quantity=Math.floor(item.quantity/2);el('quantity').value=String(payload.quantity)}
        if(!payload.target)payload.target=targetFor(side,item,payload.quantity,side===selection.side?selection.slot:null,action==='split');
        if (!Number.isInteger(payload.target) || payload.target < 1 || payload.target > data[side].capacity) {
            el('message').textContent = text.invalidTarget;
            return;
        }
    }
    if (['move','split','store','retrieve','beltStore','beltRetrieve'].includes(action)){
        const side=action==='store'?'storage':action==='retrieve'||action==='beltRetrieve'?'player':action==='beltStore'?'belt':selection.side;
        transfer(selection,side,payload.target,payload.quantity,action==='split');return;
    }
    if (action === 'give') payload.recipient = Number(el('recipient').value);
    if (selection.side === 'storage' && action === 'move') action = 'storageMove';
    if (selection.side === 'storage' && action === 'split') action = 'storageSplit';
    if(selection.side==='belt'&&action==='move')action='beltMove';
    if(selection.side==='belt'&&action==='use')action='beltUse';
    submit(action, payload);
}

function close() {
    nuicall('close').catch(() => { el('message').textContent = text.unavailable; });
}

window.addEventListener('message', ({ data: event }) => {
    if(event?.type==='consumptionCooldown'){
        syncConsumption(event.data);if(data&&!document.body.hidden){hideContext();document.querySelectorAll('.consume-overlay').forEach(n=>n.remove());document.querySelectorAll('.slot.consuming').forEach(n=>n.classList.remove('consuming'));for(const node of document.querySelectorAll('.slot[data-side="player"]')){if(consuming(itemAt(data.player,Number(node.dataset.slot))))showConsumeOverlay(node)}renderSelection()}return;
    }
    if (event?.type === 'open') {
        installSnapshot(event.data,true);
        chestConfirm=null;
        clearDrag();suppressClick=false;selection = waiting = retry = null;hideContext();el('search').value='';el('category').value='';
        el('message').textContent = '';
        document.body.hidden = false;
        slotPages.player=slotPages.storage=0;
        render();
        el('close').focus();
    } else if (event?.type === 'close') {
        document.body.hidden = true;
        chestConfirm=null;
        clearDrag();suppressClick=false;data = canonical = selection = waiting = retry = null;hideContext();
        for (const side of labels) el(side + '-slots').replaceChildren();
    } else if(event?.type==='sync'&&canonical&&!document.body.hidden){
        // External changes can arrive while a drag or action is in flight.
        // Never replace newer local revisions or interrupt a transfer.
        if(waiting||retry||drag?.active)return;
        if(event.kind==='storage'&&canonical.storage&&event.data&&Number(event.data.revision)>=Number(canonical.storage.revision)){
            canonical={...canonical,storage:event.data};projectLayout();
        }else if(event.kind==='snapshot'&&event.data?.characterId===canonical.characterId){
            if(['player','belt','equipment','storage'].some(k=>canonical[k]&&(!event.data[k]||Number(event.data[k].revision)<Number(canonical[k].revision))))return;
            installSnapshot(event.data);
        }else return;
        selection=null;hideContext();render();
    } else if(event?.type==='slow'&&waiting?.sequence===event.sequence){
        el('message').textContent=event.message;
    } else if (event?.type === 'result' && data && (waiting?.sequence===event.sequence||retry?.sequence===event.sequence)) {
        const order=waiting||retry;
        retry=event.retry?order:null;waiting=null;
        if(event.snapshot)installSnapshot(event.snapshot);
        else if(event.playerPatch&&canonical){canonical={...canonical,player:event.playerPatch};projectLayout()}
        if(event.ok)selection=null;
        el('message').textContent=event.message||'';
        render();
        // A confirmed transaction without a view is never left showing stale
        // slots. Read-only refresh follows automatically, not a second move.
        if(event.ok&&!event.snapshot&&!event.playerPatch&&order.action!=='refresh')submit('refresh',{});
    }
});

el('chest-link-button').onclick=()=>{if(waiting||retry||!data?.storage||rows(data.storage.slots).length)return;chestConfirm=el('chest-company').value||null;el('chest-confirm').hidden=!chestConfirm};
el('chest-confirm-no').onclick=()=>{chestConfirm=null;el('chest-confirm').hidden=true};
el('chest-confirm-yes').onclick=()=>{const company=chestConfirm;chestConfirm=null;el('chest-confirm').hidden=true;if(company)submit('linkChest',{company})};
el('chest-company').onchange=()=>{chestConfirm=null;el('chest-confirm').hidden=true};
el('close').addEventListener('click', close);
function resetPages(){clearDrag();slotPages.player=slotPages.storage=0;render()}
el('search').addEventListener('input',resetPages);el('category').addEventListener('change',resetPages);
window.addEventListener('resize',()=>{if(data&&!document.body.hidden&&!drag)render()});
for(const [id,fn] of [['one',()=>1],['half',n=>Math.max(1,Math.floor(n/2))],['all',n=>n]])el(id).onclick=()=>{const item=selection&&itemAt(data[selection.side],selection.slot);if(item)el('quantity').value=fn(item.quantity)};
document.addEventListener('pointerdown',ev=>{if(!el('contextMenu').contains(ev.target))hideContext()});
el('sort').addEventListener('click', sortLayout);
el('refresh').addEventListener('click', () => submit('refresh', {}));
el('retry').addEventListener('click', () => { if (retry) send(retry); });
for (const button of buttons) button.addEventListener('click', () => itemAction(button.dataset.action));
document.addEventListener('keydown', (event) => {
    if (event.key === 'Escape' && !document.body.hidden) {
        if(drag?.active){clearDrag();return}
        if(!el('contextMenu').hidden){hideContext();return}
        event.preventDefault();
        close();
    }
});
nuicall('ready').catch(() => {});
