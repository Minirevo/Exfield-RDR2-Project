(()=>{'use strict';
const $=s=>document.getElementById(s), root=$('station-ui'), hud=$('station-hud'), old=document.querySelector('body > main');
let state,waiting=false,retry=null,frame=0,active=false,working=false,page='craft',category='All',design={},designRecipe=null,showroom=false,previewTimer;
const rows=x=>Object.values(x||{}), sec=n=>Math.floor(n/60)+'m '+n%60+'s';
const stationThemes={
 sawmill:['timber','TIMBER WORKS','▤'],carpentry:['timber','CARPENTER’S WORKSHOP','▤'],
 smeltery:['metal','SMELTERY','◆'],forge:['metal','BLACKSMITH’S FORGE','◆'],anvil:['metal','BLACKSMITH’S ANVIL','◆'],
 tanning:['hide','TANNERY','◇'],leatherwork:['hide','LEATHERWORK','◇'],stove:['hearth','KITCHEN','♨'],oven:['hearth','BAKERY','♨'],prep:['hearth','PREPARATION','▤'],grill:['hearth','GRILL','♨'],coffee:['hearth','COFFEE & TEA','☕'],bar:['hearth','BAR','♧'],brewery:['hearth','BREWERY','◉'],
 mill:['grain','GRAIN MILL','✳'],kiln:['clay','CERAMIC KILN','◈'],pottery:['clay','POTTERY','◈'],glass:['glass','GLASSWORKS','◇'],
 apothecary:['herbal','APOTHECARY','✿'],jewellery:['jewel','JEWELLER’S BENCH','◈'],gunsmith:['gun','GUNSMITH’S WORKSHOP','✦']
};
const money=n=>'$'+(Number(n)/100).toFixed(2);
function select(id,items,defaultValue){
 const e=$(id);e.replaceChildren(...items.map(x=>new Option(x.name,x.id)));if(items.some(x=>x.id===defaultValue))e.value=defaultValue;
}
function status(s){$('st-status').textContent=s||''}
async function post(route,data={}){
 const res=await fetch('https://'+GetParentResourceName()+'/'+route,{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(data)});return res.json();
}
async function request(action,data={},again=false){
 if(waiting||!active)return;
 const order=again&&retry?retry:{action,data};waiting=true;retry=null;render();
 try{const result=await post('stationRequest',order);if(!result.ok){waiting=false;status('Request not accepted');render();return}order.seq=result.seq;lastOrder=order}
 catch{waiting=false;status('No request acknowledgement. Refresh before resubmitting.');render()}
}
let lastOrder;
function button(label,fn){const b=document.createElement('button');b.type='button';b.textContent=label;b.onclick=fn;b.disabled=waiting||!!retry;return b}
function recipe(){return rows(state?.recipes).find(r=>r.id===$('st-recipe').value)}
function node(tag,text,parent){const e=document.createElement(tag);if(text!=null)e.textContent=text;if(parent)parent.append(e);return e}
function label(id){const localized=window.FrontierLocale?.item(String(id));return localized&&localized!==id?localized:String(id).replace(/^(prod_|gather_|farm_|property_|weapon_)/,'').replaceAll('_',' ')}
function catalog(){
 const all=rows(state.recipes),cats=['All',...new Set(all.map(r=>r.category||'General'))];
 if(!cats.includes(category))category='All';const c=$('st-categories');c.replaceChildren();
 for(const name of cats){const b=button(name,()=>{category=name;catalog()});b.classList.toggle('chosen',category===name);c.append(b)}
 const search=$('st-search').value.toLowerCase(),list=$('st-cards');list.replaceChildren();
 for(const r of all.filter(r=>(category==='All'||(r.category||'General')===category)&&(window.FrontierLocale?.matches(r.name,search)??r.name.toLowerCase().includes(search)))){
  const b=button('',()=>{$('st-recipe').value=r.id;designRecipe=null;catalog();preview()});b.className='recipeCard'+(recipe()?.id===r.id?' chosen':'');node('strong',r.name,b);node('small',(r.difficulty||'Basic')+' · '+r.rounds+' stages',b);node('small',r.quantity+' × '+label(r.output),b);if(r.manualOnly)b.dataset.design='weapon';list.append(b)
 }
 if(!list.children.length)node('p','No matching recipes.',list);
}
function stopGunPreview(){if(!showroom)return;showroom=false;clearTimeout(previewTimer);root.classList.remove('gunShowroom');post('gunPreviewStop').catch(()=>{})}
function refreshGunPreview(){if(!showroom)return;clearTimeout(previewTimer);previewTimer=setTimeout(()=>{const r=recipe();if(r?.manualOnly)post('gunPreview',{id:r.id,cosmetics:design.cosmetics}).then(x=>{if(!x.ok){stopGunPreview();status('Preview unavailable')}}).catch(()=>stopGunPreview())},120)}
const gunStats=[
 {key:'durability',name:'Durability',tip:'Condition retention during use. Higher is better.',live:true},
 {key:'reload',name:'Ammo retrieval',tip:'Speed of retrieving ammunition from the satchel, not the native reload animation.',live:true},
 {key:'handling',name:'Handling',tip:'Planned gameplay attribute; not active yet.'},
 {key:'service',name:'Serviceability',tip:'Planned maintenance attribute; not active yet.'},
 {key:'weight',name:'Weight index',tip:'Estimated weight relative to standard; actual inventory weight is unchanged.',lower:true}
];
const slotHelp={body:'A fictional material choice affecting the overall design ratings.',balance:'A fictional material choice affecting the same combined ratings.',finish:'A fictional material choice affecting the combined ratings. Visible finishes are chosen separately below.'};
const cosmeticNames={barrel:'Barrel finish',frame:'Frame finish',trigger:'Trigger finish',cylinder:'Cylinder finish',frontsight:'Front sight finish',scope:'Scope finish',gripbody:'Grip / stock material',grip:'Grip / stock carving',wrapcolor:'Wrap colour'};
function cosmeticLabel(key){
 const [type,part]=key.split(':');
 if(type==='decal')return 'Engraving · '+label(part||'body');
 if(type==='decalcolor')return 'Engraving colour · '+label(part||'body');
 return cosmeticNames[type]||label(key.replace(':',' '));
}
function cosmeticHelp(key){
 if(key.startsWith('decal:'))return 'Changes the decorative engraving pattern on this region.';
 if(key.startsWith('decalcolor:'))return 'Changes the engraving colour; select a pattern on this region to see it.';
 if(key==='gripbody')return 'Changes the visible grip or stock finish.';
 if(key==='grip')return 'Adds a decorative carving where supported.';
 if(key==='wrapcolor')return 'Changes the colour of a compatible wrap, if present.';
 return 'Changes the visible finish only; no gameplay bonus.';
}
function relative(v,base=100){const d=v-base;return d===0?'Standard':(d>0?'+':'')+d+'%'}
let previousRatings={},lastRatings={};
function updateGunStats(r){
 const materials=Object.values(design.materials).map(id=>r.designMaterials[id]).filter(Boolean);
 const grid=$('st-gun-stats-grid');if(!grid||!materials.length)return;grid.replaceChildren();const current={};
 for(const stat of gunStats){
  const v=Math.round(materials.reduce((a,m)=>a+Number(m[stat.key]),0)/materials.length);
  current[stat.key]=v;const item=node('div',null,grid);item.className='gunStat';item.title=stat.tip;
  const line=node('div',null,item);line.className='gunStatLine';node('span',stat.name,line);
  const delta=node('strong',relative(v),line);delta.className=v===100?'neutral':(stat.lower?v<100:v>100)?'available':'missing';
  const track=node('div',null,item);track.className='gunStatTrack';const bar=node('span',null,track);bar.style.width=Math.min(100,v/1.5)+'%';bar.className=delta.className;
  node('small',stat.live?'Active · '+v+'%':'Informational · '+v+'%',item);const prev=previousRatings[stat.key];if(prev!=null&&prev!==v){const change=v-prev;const diff=node('small',(change>0?'+':'')+change+' pts vs prior design',item);diff.className=(stat.lower?change<0:change>0)?'available':'missing'}
 }
 lastRatings=current;
 for(const [slot,id] of Object.entries(design.materials)){
  const m=r.designMaterials[id],detail=$('st-material-'+slot);if(!m||!detail)continue;detail.replaceChildren();
  for(const stat of gunStats){const val=m[stat.key];const chip=node('span',stat.name+': '+relative(val),detail);chip.className=val===100?'neutral':(stat.lower?val<100:val>100)?'available':'missing';chip.title=stat.tip}
 }
}
function buildDesign(r){
 const box=$('st-design');box.hidden=!r.manualOnly;
 if(!r.manualOnly){stopGunPreview();designRecipe=null;return}
 if(designRecipe===r.id)return;
 stopGunPreview();previousRatings={};lastRatings={};designRecipe=r.id;design={name:'',materials:{},cosmetics:{}};box.replaceChildren();node('h3','Custom design',box);const actions=node('div',null,box);actions.className='gunPreviewActions';actions.append(button('Live 3D preview',()=>{showroom=!showroom;root.classList.toggle('gunShowroom',showroom);if(showroom)refreshGunPreview();else post('gunPreviewStop').catch(()=>{})}),button('Rotate left',()=>{if(showroom)post('gunPreviewRotate',{direction:'left'}).catch(()=>{})}),button('Rotate right',()=>{if(showroom)post('gunPreviewRotate',{direction:'right'}).catch(()=>{})}));
 const summary=node('section',null,box);summary.id='st-gun-stats';node('h3','Combined design ratings',summary);const grid=node('div',null,summary);grid.id='st-gun-stats-grid';node('small','Standard = 100%. Before workmanship. Planned ratings are informational only.',summary);
 const name=node('input',null,box);name.maxLength=48;name.placeholder='Optional weapon name';name.oninput=()=>design.name=name.value;node('h3','Workshop materials',box);node('p','Each material contributes equally to the combined design ratings. Appearance is separate.',box);const materialGrid=node('div',null,box);materialGrid.className='gun-material-grid';
 for(const slot of r.designSlots){const group=node('div',null,materialGrid);group.className='gun-material-card';const l=node('label',r.designSlotLabels[slot],group);node('small',slotHelp[slot]||'Contributes to combined design ratings.',l);const s=node('select',null,l);for(const [id,m] of Object.entries(r.designMaterials))s.add(new Option(m.name,id));design.materials[slot]=s.value;s.onchange=()=>{previousRatings={...lastRatings};design.materials[slot]=s.value;preview()};const detail=node('div',null,group);detail.id='st-material-'+slot;detail.className='gunMaterialDetail'}
 const details=node('details',null,box);node('summary','Appearance, finishes & engravings',details);details.className='gun-appearance';const appearanceGrid=node('div',null,details);appearanceGrid.className='gun-appearance-grid';
 for(const [key,opts] of Object.entries(r.cosmetics||{}).sort(([a],[b])=>cosmeticLabel(a).localeCompare(cosmeticLabel(b)))){const l=node('label',cosmeticLabel(key),appearanceGrid);node('small',cosmeticHelp(key),l);const s=node('select',null,l);s.add(new Option('Default',''));for(const o of opts){const cost=o.label==='Gold'?' · + refined gold':o.label==='Copper'||o.label==='Brass'?' · + copper ingot':'';s.add(new Option(o.label+cost,String(o.hash)))}s.onchange=()=>{if(s.value)design.cosmetics[key]=Number(s.value);else delete design.cosmetics[key];preview();refreshGunPreview()}}
 node('p','Each choice is saved with the individual weapon. Cosmetic visibility and additional performance modifiers require in-game verification.',box);
}
function preview(){
 const r=recipe();if(!r){stopGunPreview();$('st-design').hidden=true;$('st-selected').textContent=(state.workplace?'No assigned production available':'No recipes available');$('st-preview').replaceChildren();if(state.workplace){node('p',state.workplace.order?'Order complete or all remaining units reserved.':'Wait for an owner production order.',$('st-preview'))}$('st-start').disabled=true;return}buildDesign(r);$('st-selected').textContent=r.name;
 if(r.manualOnly){$('st-mode').value='manual';$('st-batches').value=1}
 if(state.workplace){$('st-mode').value='manual';$('st-input').value='storage';$('st-output').value='storage'}
 const npc=$('st-mode').value==='npc', n=Number($('st-batches').value);
 $('st-batches').disabled=waiting||!!retry||!!r.manualOnly;$('st-mode').disabled=waiting||!!r.manualOnly||!!state.workplace;$('st-input').disabled=npc||waiting||!!state.workplace;$('st-output').disabled=npc||waiting||!!state.workplace;
 if(!r)return;
 const counts=npc||$('st-input').value==='storage'?state.inputCounts:state.bag;
 const inputs={...r.inputs};if(r.manualOnly){for(const id of Object.values(design.materials)){const item=r.designMaterials[id].item;inputs[item]=(inputs[item]||0)+1}for(const [k,v] of Object.entries(design.cosmetics)){const name=r.cosmetics[k]?.find(o=>o.hash===v)?.label;const item=name==='Gold'?'prod_gold':name==='Copper'||name==='Brass'?'prod_copper':null;if(item)inputs[item]=(inputs[item]||0)+1}}
 const p=$('st-preview');p.replaceChildren();if(state.workplace?.order){const o=state.workplace.order;node('p','Company order: '+o.completed+' / '+o.target_units+' completed · '+o.remaining+' units remaining',p)}node('h3','Materials required',p);const metrics=node('div',null,p);metrics.className='st-metrics';const metric=(title,value)=>{const c=node('div',null,metrics);c.className='st-metric';node('small',title,c);node('strong',value,c)};
 for(const [id,count] of Object.entries(inputs)){const have=Number(counts?.[id]||0),row=node('div',null,p);row.className='materialRow';node('span',label(id),row);const value=node('strong',have+' / '+count*n,row);value.className=have>=count*n?'available':'missing'}
 const timing=[3.6,3.3,3.1,2.6,2.2,2.05,1.9],duration=npc?r.npc:r.manualOnly?70:r.rounds*(timing[r.rounds-1]||3);
 metric('Output',r.quantity*n+' × '+label(r.output));metric('Est. duration',sec(Math.ceil(duration*n)));metric(npc?'Worker wage':'Difficulty',npc?money(Math.ceil(r.npc*n*state.wage/state.wageInterval)):(r.difficulty||'Basic'));if(!npc){metric('Work stages',r.rounds*n);metric('Technique',({precision:'Precision strike',hold:'Hold & release',rhythm:'Two-beat rhythm',sequence:'SPACE / E sequence'})[r.qteMode]+' / varied stages')}metric('Quality',r.quality?'Skill & workmanship':'Fixed recipe');
 if(r.manualOnly)updateGunStats(r);
 const valid=Object.entries(inputs).every(([id,count])=>Number(counts?.[id]||0)>=count*n)&&(!state.workplace||(state.inputReady&&state.outputReady));
 $('st-start').dataset.questTarget=npc?'':'craft-manual';$('st-mode').dataset.questTarget=npc?'craft-mode':'';
 $('st-start').textContent=!Number.isInteger(n)||n<1||n>state.maxBatches?'Choose valid batch count':!valid?'Materials missing':npc&&!state.canNpc?'Worker unavailable':'Begin craftsmanship';$('st-start').disabled=waiting||!!retry||!valid||!Number.isInteger(n)||n<1||n>state.maxBatches||(npc&&!state.canNpc);
}
function render(){
 if(!state)return;
 const s=state.station;const theme=stationThemes[s.kind]||['timber','WORKSHOP','✦'];root.dataset.station=theme[0];$('st-trade').textContent='FRONTIER · '+theme[1];$('st-emblem').textContent=theme[2];$('st-name').textContent=s.name;$('st-sub').textContent=s.plot+' · '+(s.ownerType==='company'?'Company':'Private')+' · profession level '+state.skill;
 const previous=$('st-recipe').value;select('st-recipe',rows(state.recipes),previous);catalog();
 $('st-batches').max=state.maxBatches;
 $('st-mode').querySelector('[value=npc]').disabled=!state.canNpc;
 if(!state.canNpc)$('st-mode').value='manual';
 const prevInput=$('st-input').value,prevOutput=$('st-output').value;
 select('st-input',[...(state.workplace?[]:[{id:'bag',name:'Personal inventory'}]),...(state.inputReady?[{id:'storage',name:'Linked input storage'}]:[])],state.workplace?'storage':prevInput);
 select('st-output',[...(state.workplace?[]:[{id:'bag',name:'Personal inventory'}]),...(state.outputReady?[{id:'storage',name:'Linked output storage'}]:[])],state.workplace?'storage':prevOutput);
 $('st-settings').hidden=!state.manage;
 select('st-link-input',[{id:'',name:'No input storage'},...rows(state.stocks)],s.input);
 select('st-link-output',[{id:'',name:'No output storage'},...rows(state.stocks)],s.output);
 select('st-company',[{id:'',name:'Private operation'},...rows(state.companies).map(c=>({id:c.id,name:c.name}))],s.ownerType==='company'?s.ownerId:'');
 $('st-hire').textContent=s.employee?'Dismiss NPC worker':'Hire NPC worker';
 $('st-worker').textContent=s.employee?'Worker hired · linked stock only':'No worker hired';
 $('st-retry').hidden=!retry;
 for(const e of root.querySelectorAll('button:not(#st-close)'))e.disabled=waiting||!!retry;
 $('st-retry').disabled=waiting;$('st-close').disabled=false;
 for(const b of $('st-tabs').querySelectorAll('button'))b.classList.toggle('chosen',b.dataset.page===page);
 $('st-maint-tab').hidden=!state.maintenance;if(page==='maintenance'&&!state.maintenance)page='craft';
 $('st-craft').hidden=page!=='craft';$('st-orders').hidden=page!=='orders';$('st-management').hidden=page!=='management';$('st-maintenance').hidden=page!=='maintenance';
 const service=$('st-service-items');service.replaceChildren();
 for(const r of rows(state.serviceItems)){
  const card=node('article',null,service);node('h3',r.name,card);
  node('p','Serial '+r.instance+' · '+r.side+' · Condition '+r.condition+'%'+(r.kind==='weapon'?' · Dirt '+r.dirt+'%':'')+' · Services '+r.serviceCount,card);
  const bar=node('progress',null,card);bar.max=100;bar.value=r.condition;
  if(!r.cost){node('p','Full condition — no repair required.',card);continue}
  const cost=Object.entries(r.cost);const enough=cost.every(([id,n])=>Number(state.bag?.[id]||0)>=n);
  for(const [id,n] of cost){const line=node('p',label(id)+': '+(state.bag?.[id]||0)+' / '+n,card);line.className=Number(state.bag?.[id]||0)>=n?'available':'missing'}
  const b=button(r.active?'Holster before servicing':'Restore to full condition',()=>request('service',{instance:r.instance}));b.disabled=b.disabled||r.active||!enough;card.append(b);
 }
 if(!service.children.length)node('p','No eligible items in your inventory, belt or equipment.',service);
 const jobs=$('st-jobs');jobs.replaceChildren();
 for(const j of rows(state.jobs)){
  const card=document.createElement('article'),title=document.createElement('strong'),sub=document.createElement('p');
  title.textContent=j.name+' × '+j.batches+' · '+j.mode;sub.textContent=j.state+(j.remaining?' · '+sec(j.remaining):'')+(j.issue?' · '+j.issue:'');
  card.append(title,sub);if(j.cancel)card.append(button('Cancel / return materials',()=>request('cancel',{job:j.id})));
  jobs.append(card);
 }
 if(!jobs.children.length)jobs.textContent='No orders yet.';
 preview();
}
$('st-tabs').onclick=e=>{if(e.target.dataset.page&&!waiting){stopGunPreview();page=e.target.dataset.page;render()}};$('st-search').oninput=catalog;
$('st-close').onclick=()=>post('stationClose');$('st-refresh').onclick=()=>request('refresh');
$('st-retry').onclick=()=>{if(retry)request(retry.action,retry.data,true)};
$('st-start').onclick=()=>{if(recipe())request('start',{recipe:recipe().id,mode:$('st-mode').value,batches:Number($('st-batches').value),input:$('st-input').value,output:$('st-output').value,design:recipe().manualOnly?design:undefined})};
$('st-link').onclick=()=>request('link',{input:$('st-link-input').value,output:$('st-link-output').value});
$('st-owner').onclick=()=>{request('setup',{company:$('st-company').value})};
$('st-hire').onclick=()=>request(state.station.employee?'dismiss':'hire');
$('st-release').onclick=()=>{request('release')};
for(const id of ['st-recipe','st-batches','st-mode','st-input','st-output'])$(id).addEventListener('change',preview);
$('st-batches').addEventListener('input',preview);
document.addEventListener('keydown',e=>{if((active||working)&&e.key==='Escape'){e.stopImmediatePropagation();e.preventDefault();if(active)post('stationClose')}},true);
let qte=null;
function hide(){stopGunPreview();qte=null;active=false;working=false;root.hidden=true;hud.hidden=true;old.hidden=false;document.body.hidden=true;cancelAnimationFrame(frame)}
window.addEventListener('message',({data:d})=>{
 if(d.type==='stationOpen'){
  active=true;working=false;page='craft';category='All';designRecipe=null;$('st-search').value='';state=d.snapshot;waiting=false;retry=null;old.hidden=true;hud.hidden=true;root.hidden=false;document.body.hidden=false;status('');render();
 }else if(d.type==='stationResult'&&active){
  waiting=false;retry=d.retry&&lastOrder?{...lastOrder,retry:true,seq:d.seq}:null;if(d.snapshot)state=d.snapshot;status(d.message);render();
 }else if(d.type==='gunPreviewStatus'&&active&&showroom){if(!d.ok){stopGunPreview();status(d.message)}}else if(d.type==='stationNotice'&&active){status(d.message)}
 else if(d.type==='stationClose'){hide()}
 else if(d.type==='stationWork'){
  stopGunPreview();active=false;working=true;root.hidden=true;old.hidden=true;hud.hidden=false;document.body.hidden=false;
  $('st-work-label').textContent=d.label;
   $('st-work-footer').textContent=d.industrial?'Continuous work · '+(d.completed||0)+' batches · $'+(Number(d.earnedBonus||0)/100).toFixed(2)+' bonuses'+(d.completed?' · Last +$'+(Number(d.lastBonus||0)/100).toFixed(2):'')+' · Backspace to stop':'Backspace to cancel · all reserved materials returned on cancellation';
  cancelAnimationFrame(frame);
  qte={round:0,hits:{},results:{},inputs:{},elapsed:Number(d.elapsed)||0,anchor:performance.now()};
  $('st-round-dots').replaceChildren(...Array.from({length:d.rounds},()=>{const dot=document.createElement('span');dot.className='st-dot';return dot}));
  const tick=t=>{
   if(!working||!qte)return;
   const clock=qte.elapsed+Math.max(0,t-qte.anchor),elapsed=Math.max(0,clock),round=Math.min(d.targets.length,Math.floor(elapsed/d.roundMs)+1);
   const relative=elapsed-(round-1)*d.roundMs, batch=Math.floor((round-1)/d.rounds)+1, localRound=(round-1)%d.rounds+1;
   const challenge=d.challenges?.[round-1]||{mode:'precision',target:d.targets[round-1],width:d.width,positions:[d.targets[round-1]],keys:['SPACE']};
   const input=qte.inputs[round]||{},steps=input.steps||0,idx=Math.min(steps,challenge.keys.length-1);
   const target=challenge.mode==='hold'?challenge.target:challenge.positions[idx];
   $('st-target').style.left=Math.max(0,target-challenge.width)*100+'%';$('st-target').style.width=(Math.min(1,target+challenge.width)-Math.max(0,target-challenge.width))*100+'%';
   if(qte.round!==round){
    qte.round=round;
    const mode=({prep:'Prepare ingredients',grill:'Turn and sear',coffee:'Control brewing time',bar:'Measure and pour',brewery:'Control fermentation',stove:'Control cooking heat',oven:'Control baking time'})[d.kind]||{precision:'Precision',hold:'Controlled pressure',rhythm:'Two-beat rhythm',sequence:'Key sequence'}[challenge.mode];
    $('st-round').textContent=(d.stages?.[localRound-1]||('Batch '+batch+' / '+d.batches))+' · Stage '+localRound+' / '+d.rounds+' · '+mode;
   }
   const keySignature=round+':'+steps;
   if(qte.keySignature!==keySignature){qte.keySignature=keySignature;$('st-keys').replaceChildren(...challenge.keys.map((key,i)=>{const n=document.createElement('span');n.textContent=key;n.className=i<steps?'done':i===steps?'next':'';return n}))}
   const hit=qte.hits[round],score=qte.results[round],expired=relative>d.sweepMs;
   const position=challenge.mode==='hold'?(input.down===undefined?0:Math.max(0,(relative-input.down)/d.sweepMs)):relative/d.sweepMs;
   $('st-marker').style.left=(hit===undefined?Math.min(1,position):hit)*100+'%';
   const instruction=challenge.mode==='hold'?(input.down===undefined?'Hold SPACE early, release in green':'Release SPACE in the green zone'):challenge.mode==='rhythm'?'Tap SPACE twice, once in each green zone':challenge.mode==='sequence'?'Press '+challenge.keys[idx]+' in the green zone':'Press SPACE in the green zone';
   $('st-instruction').textContent=score!==undefined?(score>=.75?'Excellent work':score>0?'Work recorded':'Missed'):(hit!==undefined?'Checking…':clock<0?'Get ready…':expired?'Next round shortly':instruction);
   $('st-instruction').dataset.result=score!==undefined?(score>=.75?'good':score>0?'partial':'miss'):(expired&&hit===undefined?'miss':'');
   [...$('st-round-dots').children].forEach((dot,i)=>{
    const k=(batch-1)*d.rounds+i+1,s=qte.results[k];
    dot.dataset.state=s!==undefined?(s>=.75?'good':s>0?'partial':'miss'):k<round?'miss':k===round?(expired&&hit===undefined?'miss':'active'):'pending';
   });
   $('st-progress').value=Math.min(1,elapsed/d.ms);
   if(elapsed<d.ms)frame=requestAnimationFrame(tick);else $('st-instruction').textContent='Finishing production…';
  };frame=requestAnimationFrame(tick);
 }else if(d.type==='stationClock'&&qte){qte.elapsed=Number(d.elapsed)||0;qte.anchor=performance.now()}
 else if(d.type==='stationStrike'&&qte){qte.hits[d.round]=d.position}
 else if(d.type==='stationInput'&&qte){qte.inputs[d.round]=d;if(d.position!==undefined)qte.hits[d.round]=d.position}
 else if(d.type==='stationStrikeResult'&&qte){if(d.done!==false)qte.results[d.round]=d.score}
 else if(d.type==='stationEnd'){hide()}
});
// Refresh is explicit so it never resets partially edited ownership or storage links.
})();
