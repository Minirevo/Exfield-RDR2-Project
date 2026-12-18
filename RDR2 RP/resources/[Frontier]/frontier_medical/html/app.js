'use strict';
const chart=document.querySelector('#chart'),labels={unknown:'Unklare Trefferregion',head:'Kopf',chest:'Chest',abdomen:'Abdomen',left_arm:'Left arm',right_arm:'Right arm',left_leg:'Left leg',right_leg:'Right leg'};
const regions=[...document.querySelectorAll('svg [data-region]')];
const hit=document.querySelector('#hit'),symptoms=document.querySelector('#symptoms'),vignette=document.querySelector('#injury-vignette');
let data=null,region='chest',tab='assessment',hitTimer=null,operation=null,animation=null,billing=null;
const post=(route,payload={})=>fetch('https://'+GetParentResourceName()+'/'+route,{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(payload)}).catch(()=>{});
function select(r){if(!labels[r]||operation||data?.busy)return;region=r;render();}
document.querySelector('#unknown-region').onclick=()=>select('unknown');
const tabs=[...document.querySelectorAll('[data-tab]')],panels=[...document.querySelectorAll('[data-panel]')];
function renderTabs(){
 if((tab==='procedures'&&!data?.medic)||(tab==='billing'&&!data?.billing))tab='assessment';
 tabs.forEach(b=>{b.hidden=(b.dataset.tab==='procedures'&&!data?.medic)||(b.dataset.tab==='billing'&&!data?.billing);b.setAttribute('aria-pressed',String(b.dataset.tab===tab));b.disabled=!!operation;});
 panels.forEach(p=>p.hidden=p.dataset.panel!==tab);
 document.querySelectorAll('[data-medic-only]').forEach(n=>n.hidden=n.dataset.tab==='billing'?!data?.billing:!data?.medic);
}
tabs.forEach(b=>b.onclick=()=>{if(operation||b.hidden)return;tab=b.dataset.tab;renderTabs();if(tab==='billing')post('action',{action:'billing',region});});
regions.forEach(n=>{
 const label=labels[n.dataset.region];
 n.setAttribute('role','button');n.setAttribute('tabindex','0');n.setAttribute('aria-label',label);
 const title=document.createElementNS('http://www.w3.org/2000/svg','title');title.textContent=label;n.append(title);
 n.addEventListener('click',()=>select(n.dataset.region));
 n.addEventListener('keydown',e=>{if(e.key==='Enter'||e.key===' '){e.preventDefault();select(n.dataset.region);}});
});
function render(){if(!data)return;
 document.querySelector('#switch-chart').textContent=data.self?'Nearby patient':'My chart';document.querySelector('#switch-chart').disabled=data.busy||(typeof operation!=='undefined'&&!!operation);
 document.querySelector('#patient').textContent=(data.self?'Self examination':data.npc?(data.patientName||'Incident patient'):'Patient #'+data.target)+' · '+data.status;
 document.querySelector('#region').textContent=labels[region];
 const visible=data.visible?.[region],w=data.wounds?.[region];
 document.querySelector('#visible-detail').textContent=visible?[visible.description,visible.bleeding?'Visible bleeding':null].filter(Boolean).join(' · '):'No observation available';
 document.querySelector('#visible-detail').className=visible?.bleeding?'active-bleeding':'';
 document.querySelector('#details').textContent=w?[w.severity&&'Severity: '+w.severity,w.bleeding&&'Bleeding: '+w.bleeding,w.fracture].filter(Boolean).join('\n')||'No obvious wound on examination.':'Not examined closely. Assess severity or check for fractures.';
 regions.forEach(n=>{
  const r=n.dataset.region,v=data.visible?.[r],selected=r===region;
  n.classList.toggle('selected',selected);n.classList.toggle('bleeding',!!v?.bleeding);n.classList.toggle('wounded',!!v?.wounded&&!v?.bleeding);
  const label=labels[r]+(v?' — '+v.description+(v.bleeding?', bleeding':''):'');
  n.setAttribute('aria-label',label);n.setAttribute('aria-pressed',String(selected));const title=n.querySelector('title');if(title)title.textContent=label;
 });
 document.querySelectorAll('[data-action]').forEach(b=>b.disabled=!!data.busy);
 document.querySelectorAll('[data-item]').forEach(b=>{
  const item=b.dataset.item;
  b.disabled=!!data.busy||data.actions?.[region]?.[item]!==true;
  b.title=b.disabled&&!data.busy?(item==='splint'&&!w?'Examine closely first.':item==='tonic'&&!data.self&&!w?'Examine closely first.':'No eligible injury for this treatment.'):'';
 });
 const mode=document.querySelector('#access-mode');
 mode.textContent=data.medic?(data.selfTest?'PROFESSIONAL MEDIC · SELF-TEST ENABLED':'PROFESSIONAL MEDIC'):'BASIC FIRST AID';
 mode.classList.toggle('licensed',data.medic===true);
 if(data.billing&&Number(data.debt?.count)>0)mode.textContent+=' · '+data.debt.count+' outstanding invoice(s)';
 document.querySelector('#basic-pulse').textContent=data.pulse||'Not checked';
 document.querySelector('#basic-breathing').textContent=data.breathing||'Not checked';
 if(data.medic){
  const values=data.vitals||{};
  document.querySelector('#vital-bpm').textContent=values.pulse!==undefined?values.pulse+' bpm':'Not checked';
  document.querySelector('#vital-respiration').textContent=values.respiration!==undefined?values.respiration+' / min':'Not checked';
  document.querySelector('#vital-circulation').textContent=values.circulation||'Not checked';
  document.querySelector('#vital-temperature').textContent=values.temperature||'Not checked';
  document.querySelector('#findings').textContent=(data.findings?.[region]||['Perform a clinical assessment.']).join('\n');
  document.querySelector('#professional-hint').textContent=data.self&&!data.selfTest?'Professional procedures require another medic.':'Procedures consume supplies. Some require a surgical instrument kit.';
  const assessed=!!data.findings?.[region];
  document.querySelector('#procedure-help').textContent=Object.values(data.procedures?.[region]||{}).some(Boolean)?'Choose your treatment. Incorrect sequencing can cause complications.':'No applicable professional procedure for this region.';
  document.querySelectorAll('[data-procedure]').forEach(b=>b.disabled=!!data.busy||!!operation||data.procedures?.[region]?.[b.dataset.procedure]!==true);
 }
 renderTabs();
 if(data.billing)renderBilling();
 document.querySelector('#progress').textContent=data.busy?'Treatment in progress — remain nearby.':'';
}
function renderBilling(){
 const box=document.querySelector('#billing-lines'),debt=document.querySelector('#billing-debt');
 box.replaceChildren();debt.textContent='';
 const rows=Array.isArray(billing?.lines)?billing.lines:[];
 let total=0;
 for(const line of rows){
  const n=document.createElement('div');n.className='record-line';
  const a=document.createElement('span');a.textContent=line.label+' · '+line.region.replaceAll('_',' ');
  const b=document.createElement('strong');b.textContent='$'+(Number(line.price_minor)/100).toFixed(2);n.append(a,b);box.append(n);total+=Number(line.price_minor);
 }
 if(rows.length){
  const n=document.createElement('p');n.textContent='Unbilled total: $'+(total/100).toFixed(2);box.append(n);
 }else box.textContent='No unbilled treatments loaded. Refresh after treatment.';
 if(Number(billing?.debt?.count)>0)debt.textContent='Outstanding invoices: '+billing.debt.count+' · $'+(Number(billing.debt.total)/100).toFixed(2)+' · Overdue: '+billing.debt.overdue;
 document.querySelector('#issue-bill').disabled=!!data?.busy||!rows.length;
 document.querySelector('#waive-charges').disabled=!!data?.busy||!rows.length;
}
function clearHit(){clearTimeout(hitTimer);hitTimer=null;hit.hidden=true;vignette.classList.remove('hit');}
function showHit(message){
 clearHit();hit.textContent=message;hit.hidden=false;vignette.classList.add('hit');
 hitTimer=setTimeout(clearHit,2600);
}
function showSymptoms(values){
 symptoms.replaceChildren();
 let severe=false;
 for(const symptom of (Array.isArray(values)?values:[])){
  if(!symptom||typeof symptom.text!=='string')continue;
  const n=document.createElement('div');n.className=symptom.level==='severe'?'severe':'warning';n.textContent=symptom.text;symptoms.append(n);
  if(symptom.level==='severe'&&['weakness','breathing','bleeding'].includes(symptom.kind))severe=true;
 }
 symptoms.hidden=!symptoms.children.length;
 vignette.classList.toggle('distress',severe);
}
const operationPanel=document.querySelector('#operation'),needle=document.querySelector('#operation-needle'),orange=document.querySelector('#operation-acceptable'),green=document.querySelector('#operation-perfect'),press=document.querySelector('#operation-press');
function endOperation(key){
 if(key&&operation?.key!==key)return;
 if(animation!==null)cancelAnimationFrame(animation);
 animation=null;operation=null;operationPanel.hidden=true;renderTabs();
}
function startOperation(d){
 endOperation();operation={...d,start:performance.now(),pressed:false,ready:false};
 tab='procedures';renderTabs();
 operationPanel.hidden=false;press.disabled=true;needle.style.left='0%';
 operationPanel.scrollIntoView({block:'nearest'});
 document.querySelector('#operation-title').textContent=d.label;
 document.querySelector('#operation-stage').textContent='Precision stage '+d.stage+' of '+d.total;
 const feedback=document.querySelector('#operation-feedback');
 feedback.textContent=d.previous==='perfect'?'Previous stage: Perfect':d.previous==='acceptable'?'Previous stage: Acceptable':'Prepare for the moving indicator.';
 feedback.className=d.previous||'';
 function setZone(el,width){
  el.style.left=((d.center-width)/d.duration*100)+'%';
  el.style.width=(2*width/d.duration*100)+'%';
 }
 setZone(orange,d.acceptable);setZone(green,d.perfect);
 press.textContent='Get ready…';
 const current=operation;
 function frame(t){
  if(operation!==current||current.pressed)return;
  const elapsed=t-current.start-d.lead;
  if(elapsed<0){animation=requestAnimationFrame(frame);return;}
  current.ready=true;press.disabled=false;press.textContent='Perform action (Space)';
  needle.style.left=Math.min(100,elapsed/d.duration*100)+'%';
  if(elapsed<d.duration)animation=requestAnimationFrame(frame);
  else {press.disabled=true;press.textContent='Time expired';}
 }
 animation=requestAnimationFrame(frame);
}
press.onclick=()=>{
 if(!operation||!operation.ready||operation.pressed||press.disabled)return;
 operation.pressed=true;press.disabled=true;press.textContent='Checking precision…';
 post('operationPress',{key:operation.key,stage:operation.stage});
};
document.querySelectorAll('[data-procedure]').forEach(b=>b.onclick=()=>post('action',{action:'procedure',region,item:b.dataset.procedure}));
document.querySelector('#close').onclick=()=>post('close');document.querySelector('#switch-chart').onclick=()=>post('switchChart');
document.addEventListener('keydown',e=>{if(e.key==='Escape'&&!chart.hidden)post('close');else if(e.key===' '&&operation&&!e.repeat){e.preventDefault();press.click();}});
document.querySelectorAll('[data-action]').forEach(b=>b.onclick=()=>post('action',{action:b.dataset.action,region}));
document.querySelectorAll('[data-item]').forEach(b=>b.onclick=()=>post('action',{action:'treat',region,item:b.dataset.item}));
window.addEventListener('message',({data:m})=>{
 if(m?.type==='close'){endOperation();chart.hidden=true;data=null;return}
 if(m?.type==='view'){
  if(!data||data.ticket!==m.data.ticket){
   tab='assessment';billing=null;
   region=Object.keys(labels).find(r=>m.data.visible?.[r]?.bleeding)||Object.keys(labels).find(r=>m.data.visible?.[r]?.wounded)||'chest';
   document.querySelector('#notice').textContent='';
  }
  data=m.data;chart.hidden=false;render();
 }
 if(m?.type==='operationStage'&&data)startOperation(m.data);
 if(m?.type==='operationEnd')endOperation(m.key);
 if(m?.type==='billingView'&&data?.billing){billing=m.data;renderBilling();}
 if(m?.type==='notice')document.querySelector('#notice').textContent=m.message;
 if(m?.type==='symptoms')showSymptoms(m.symptoms);
 if(m?.type==='injuryFeedback'&&typeof m.message==='string')showHit(m.message);
 if(m?.type==='clearFeedback'){clearHit();showSymptoms([]);}
 if(m?.type==='dispatchPatient'){
  const n=document.querySelector('#dispatch-patient');n.hidden=m.active!==true;
  n.textContent=m.active===true?m.message:'';
 }
});

(()=>{const el=id=>document.getElementById(id),root=el('down-screen');let info=null,dead=false,visible=false,received=0,lastAlert=0,confirmUntil=0;const action=(route)=>fetch('https://'+GetParentResourceName()+'/'+route,{method:'POST',headers:{'Content-Type':'application/json'},body:'{}'}).catch(()=>{});function render(){if(!visible)return;el('down-title').textContent=dead?'Deceased':'Unconscious';el('down-status').textContent=dead?'This life has ended. Use the existing respawn screen.':info?.status||'Waiting for emergency dispatch';el('down-distance').textContent=dead?'—':Number.isFinite(info?.distance)?Math.round(info.distance)+' m':'Not located';el('down-response').textContent=dead?'Unavailable':info?.accepted?'Accepted':info?.available?'Medics on duty':'Awaiting NPC';el('down-call').textContent=info&&!dead?'Emergency #'+info.number+' · '+info.available+' player medic(s) available':'';el('down-actions').hidden=dead;const left=Math.max(0,(info?.remaining??300)-Math.floor((Date.now()-received)/1000));el('down-alert').disabled=dead||Date.now()-lastAlert<15000;el('down-giveup').disabled=dead||!info?.canGiveUp;el('down-giveup').textContent=left>0?'Give up in '+Math.floor(left/60)+':'+String(left%60).padStart(2,'0'):info?.canGiveUp?(Date.now()<confirmUntil?'Confirm give up':'Give up'):'Treatment active';el('down-hint').textContent=dead?'Emergency rescue is only available before death.':info?.accepted?'A responder has accepted your call.':'Stay where you are. Help can be requested.'}el('down-alert').onclick=()=>{lastAlert=Date.now();action('downAlert');render()};el('down-giveup').onclick=()=>{if(Date.now()<confirmUntil){action('downGiveUp');confirmUntil=0}else confirmUntil=Date.now()+5000;render()};window.addEventListener('message',({data:m})=>{if(m?.type==='downScreen'){if(!visible&&m.active){info=null;received=Date.now();lastAlert=0;confirmUntil=0}visible=m.active===true;dead=m.dead===true;root.hidden=!visible;render()}if(m?.type==='downDetails'){info=m.data;received=Date.now();render()}});setInterval(render,500)})();
