'use strict';
(()=>{
const root=document.querySelector('#hospital'),content=document.querySelector('#hospital-content'),notice=document.querySelector('#hospital-notice');
let data=null,tab='service',search='',before=null,detail=null,confirmation=null,busy=false,timer=null;
const cash=n=>'$'+(Number(n||0)/100).toFixed(2), date=n=>n?new Date(Number(n)*1000).toLocaleString():'—';
const rows=x=>Array.isArray(x)?x:Object.values(x||{});
function el(tag,text,cls){const n=document.createElement(tag);if(text!==undefined&&text!==null)n.textContent=String(text);if(cls)n.className=cls;return n}
function button(text,fn,disabled=false,cls=''){const b=el('button',text,cls);b.type='button';b.disabled=busy||disabled;b.onclick=fn;return b}
function send(action,extra={}){if(busy)return;busy=true;notice.textContent='Processing request…';clearTimeout(timer);timer=setTimeout(()=>{busy=false;notice.textContent='No confirmation. Refresh before retrying.';render()},12000);post('hospitalAction',{action,search,before,...extra});render()}
function actions(...nodes){const n=el('div',null,'actions');n.append(...nodes);return n}
function line(label,value){const n=el('div',null,'record-line');n.append(el('span',label),el('strong',value));return n}
function heading(title,sub){const n=el('div',null,'md-heading');n.append(el('h2',title));if(sub)n.append(el('p',sub,'hint'));content.append(n)}
function card(title,sub){const n=el('article',null,'md-card');if(title)n.append(el('h3',title));if(sub)n.append(el('p',sub,'hint'));return n}
function stat(label,value,sub){const n=el('div',null,'md-stat');n.append(el('small',label),el('strong',value));if(sub)n.append(el('p',sub,'hint'));return n}
function grid(cls,...nodes){const n=el('div',null,cls);n.append(...nodes);return n}
function empty(text){return el('div',text,'md-empty')}
function choose(next){if(busy)return;tab=next;detail=null;confirmation=null;render()}
function confirmAction(label,fn){confirmation={label,fn};render()}
function renderConfirmation(){if(!confirmation)return;const n=card('Confirm action',confirmation.label);n.classList.add('md-confirm');n.append(actions(button('Confirm',()=>{const fn=confirmation.fn;confirmation=null;fn()},false,'md-primary'),button('Back',()=>{confirmation=null;render()})));content.prepend(n)}
function duration(){const n=Math.max(0,Number(data.now||0)-Number(data.dutySince||data.now||0));return Math.floor(n/3600)+'h '+Math.floor(n/60)%60+'m'}
function availability(){return rows(data.calls).filter(x=>!x.assigned).length}
function assignment(){return rows(data.calls).find(x=>x.mine)}
function dutyDesk(){
 heading('Duty registration','Register your shift at the hospital before responding to emergencies.');
 const n=card();n.classList.add('md-duty-card',data.duty?'on':'off');
 n.append(el('small',data.duty?'ACTIVE SHIFT':'SERVICE REGISTRATION'),el('h2',data.duty?'You are on duty':'Ready for service?'),el('p',data.duty?'Registered at '+data.dutyStation+'. You can respond to calls from anywhere using /medicdesk.':'Clock in to receive emergency dispatches and access department equipment.','hint'));
 if(data.duty)n.append(actions(button('View emergencies',()=>choose('dispatch'),false,'md-primary'),button('Clock out',()=>{if(assignment())confirmAction('Clocking out releases your assigned emergency. Continue?',()=>send('dutyOff'));else send('dutyOff')},false,'md-secondary')));
 else n.append(button('Clock in · Start shift',()=>send('dutyOn'),false,'md-primary'));
 content.append(n,grid('md-stats',stat('Shift duration',data.duty?duration():'—'),stat('Available medics',data.availableMedics||0),stat('Open calls',data.duty?availability():'Clock in'),stat('Department funds',data.balance===undefined?'Unavailable':cash(data.balance))));
 if(Array.isArray(data.recruitment)){
  const staff=card('Medical personnel','Chief physician / administrator · nearby characters. Membership is saved per character.');
  if(!data.recruitment.length)staff.append(empty('Ask the candidate to stand beside you at the hospital, then refresh.'));
  for(const candidate of data.recruitment){
   staff.append(line(candidate.name,candidate.member?(candidate.duty?'On duty':'Medical member'):'Not a member'),button(candidate.member?'Remove membership':'Appoint medic',()=>confirmAction((candidate.member?'Remove ':'Appoint ')+candidate.name+'?',()=>send(candidate.member?'dismissMedic':'recruitMedic',{id:candidate.id})),candidate.duty,candidate.member?'md-secondary':'md-primary'));
  }
  content.append(staff);
 }
 heading('Shift preparation','Collect missing supplies and review your current assignment.');
 const gear=card('Equipment counter',Number(data.pending)>0?'An earlier order is waiting for collection.':'Restock a standard medical kit, surgical kit or individual supplies.');
 gear.append(button('Open equipment counter',()=>choose('supplies'),false,'md-secondary'));
 const dispatch=card('Emergency board',assignment()?'Emergency #'+assignment().number+' assigned to you.':data.duty?'No emergency assigned.':'Available once you are on duty.');
 dispatch.append(button('Open emergency board',()=>choose('dispatch'),!data.duty,'md-secondary'));
 content.append(grid('md-grid',gear,dispatch));
}
function supplies(){
 heading('Equipment counter','Department-funded supplies. Kits replenish only missing items.');
 if(!data.duty)content.append(empty('You must clock in before collecting equipment.'));
 const blocked=!data.duty||Number(data.pending)>0;
 if(Number(data.pending)>0){const n=card('Pending supply order','An existing order must be collected before placing another.');n.append(button('Collect pending order',()=>send('collect'),!data.duty,'md-primary'));content.append(n)}
 const kits=grid('md-grid md-kits');
 for(const [id,k] of Object.entries(data.kits||{})){
  let total=0;const n=card(k.label),parts=el('div',null,'md-kit-items');
  for(const [item,target] of Object.entries(k.items)){const d=data.supplies[item],owned=Number(data.owned?.[item]||0),missing=Math.max(0,target-owned);total+=missing*d.price;parts.append(line(d.label,Math.min(owned,target)+' / '+target))}
  n.append(parts,el('div',total?cash(total)+' department cost':'Fully equipped','md-price'),button(total?'Restock kit':'Kit complete',()=>send('kit',{id}),blocked||!total,'md-primary'));kits.append(n);
 }
 content.append(kits);heading('Individual supplies','Select a quantity up to the permitted carrying limit.');
 const list=grid('md-grid md-supplies');
 for(const [id,d] of Object.entries(data.supplies||{})){
  const owned=Number(data.owned?.[id]||0),max=Math.max(0,d.max-owned),n=card(d.label,cash(d.price)+' each · '+owned+' / '+d.max+' carried');
  const track=el('div',null,'md-meter'),fill=el('i');fill.style.width=Math.min(100,100*owned/d.max)+'%';track.append(fill);
  const count=el('input');count.type='number';count.min='1';count.max=String(max);count.value='1';count.disabled=blocked||!max||busy;count.setAttribute('aria-label',d.label+' quantity');
  n.append(track,actions(count,button('Collect',()=>send('item',{id,count:Number(count.value)}),blocked||!max,'md-secondary')));list.append(n)
 }content.append(list);
}
function dispatch(){
 heading('Emergency dispatch','Accept an open call to mark the unconscious patient on your map.');
 if(!data.duty){content.append(empty('Clock in at a hospital to receive emergencies.'),button('Return to duty desk',()=>choose('service'),false,'md-primary'));return}
 const mine=assignment();
 content.append(grid('md-stats',stat('Open calls',availability()),stat('Your assignment',mine?'#'+mine.number:'None'),stat('Available medics',data.availableMedics||0)));
 if(mine){const n=card('Assigned emergency #'+mine.number,'Patient #'+mine.patient+(mine.distance!=null?' · '+mine.distance+' m away':''));n.classList.add('md-assigned');n.append(el('p','Patient marked on your map. Examine the patient when nearby.','hint'),actions(button('Return to field',()=>post('hospitalClose'),false,'md-primary'),button('Release call',()=>confirmAction('Release this emergency for another medic?',()=>send('releaseCall')),false,'md-secondary')));content.append(n)}
 for(const call of rows(data.calls).filter(x=>!x.mine)){const n=card('Emergency #'+call.number,'Unconscious patient #'+call.patient+(call.distance!=null?' · '+call.distance+' m away':''));n.append(button(call.assigned?'Assigned to another medic':'Accept emergency',()=>send('acceptCall',{id:call.number}),call.assigned||!!mine,'md-primary'));content.append(n)}
 if(!rows(data.calls).length)content.append(empty('No active emergencies in your area.'));
 content.append(actions(button('Refresh calls',()=>send('refresh'))));
}
function finance(){
 heading('Department treasury','Shared public funds · no personal withdrawals or transfers.');
 content.append(grid('md-stats',stat('Available funds',data.balance===undefined?'Unavailable':cash(data.balance)),stat('Pending supply orders',data.pending||0)));
 heading('Recent transactions');
 for(const row of rows(data.ledger)){const n=card();n.append(line(row.reason,(row.entry_type==='credit'?'+':'−')+cash(row.amount_minor)),el('p','Receipt '+row.operation_id+' · '+row.created_at,'hint'));content.append(n)}
 if(!rows(data.ledger).length)content.append(empty('No transactions available.'));
 heading('Supply issue archive');
 for(const row of rows(data.orders)){const n=card();n.append(line(row.doctor_name+' · '+row.hospital,cash(row.amount_minor)),el('p',row.status+' · '+date(row.created_at)+' · Ledger '+(row.debit_receipt||'pending'),'hint'));try{n.append(el('p',JSON.parse(row.items_json).map(x=>(data.supplies?.[x.item]?.label||x.item)+' ×'+x.count).join(', '),'hint'))}catch{}content.append(n)}
}
function archive(){
 heading(detail?'Invoice MED-'+detail.id:data.mode==='patient'?'My invoices':data.mode==='police'?'Referred medical debts':'Patient accounts & invoices','Persistent treatment and payment records.');
 if(detail){
  content.append(button('← Back to archive',()=>{detail=null;render()}));
  const n=card('Treatment receipt');n.append(line('Patient',detail.patient_name),line('Treating physician',detail.doctor_name),line('Hospital',detail.hospital),line('Issued',date(detail.created_at)),line('Due',date(detail.due_at)),line('Status',detail.status));
  for(const r of rows(detail.lines))n.append(line(r.label+' · '+r.region.replaceAll('_',' '),cash(r.price_minor)));
  n.append(line('Total',cash(detail.amount_minor)));
  if(detail.payment_receipt)n.append(line('Payment receipt',detail.payment_receipt),line('Paid at',date(detail.paid_at)));
  if(detail.reported_at)n.append(line('Police referral',date(detail.reported_at)));
  const buttons=[];const id=detail.id;
  const act=(action,label)=>confirmAction(label,()=>{detail=null;send(action,{id})});
  if(detail.canPay)buttons.push(button('Pay from bank',()=>act('pay','Pay '+cash(detail.amount_minor)+' from your bank account?'),false,'md-primary'));
  if(detail.canResolve){buttons.push(button('Waive invoice',()=>act('waive','Waive this invoice?')),button('Cancel invoice',()=>act('cancel','Cancel this invoice?')))}
  if(detail.canReport)buttons.push(button('Refer to police',()=>act('report','Refer this overdue invoice?')));
  n.append(actions(...buttons));content.append(n);return;
 }
 if(data.mode==='station'&&rows(data.unbilled).length){heading('Unbilled treatments');for(const r of rows(data.unbilled)){const n=card(r.patient_name,r.count+' completed treatment(s) · '+date(r.created_at));n.append(line('Outstanding charges',cash(r.amount_minor)),actions(button('Issue invoice',()=>confirmAction('Issue invoice for '+cash(r.amount_minor)+'?',()=>send('issueFromCharge',{id:r.charge_key})),!data.duty,'md-primary'),button('Waive charges',()=>confirmAction('Waive these charges?',()=>send('waiveFromCharge',{id:r.charge_key})),!data.duty)));content.append(n)}heading('Issued invoices')}
 const input=el('input');input.placeholder='Patient, doctor or MED-number';input.value=search;input.maxLength=80;input.disabled=busy;
 const submit=()=>{search=input.value;before=null;send('refresh')};input.onkeydown=e=>{if(e.key==='Enter')submit()};
 content.append(actions(input,button('Search',submit),button('Newest',()=>{before=null;search='';send('refresh')})));
 for(const r of rows(data.invoices)){const n=card();n.classList.add('md-invoice');const q=el('div');q.append(el('h3','MED-'+r.id+' · '+r.patient_name),el('p',r.status+' · '+r.doctor_name+' · '+date(r.created_at),'hint'));n.append(q,el('strong',cash(r.amount_minor),'md-price'),button('View receipt',()=>send('detail',{id:String(r.id)})));content.append(n)}
 if(!rows(data.invoices).length)content.append(empty('No matching invoices.'));
 if(data.more&&rows(data.invoices).length)content.append(button('Older invoices',()=>{before=String(rows(data.invoices).at(-1).id);send('refresh')}));
}
function render(){
 if(!data)return;
 const staff=data.mode==='station'||data.mode==='field';
 document.querySelector('#hospital-title').textContent=data.name;
 document.querySelector('#hospital-status').textContent=data.mode==='station'?'Hospital administration & duty registration':data.mode==='field'?'Emergency response desk':'Persistent medical records';
 const badge=document.querySelector('#hospital-duty-badge');badge.hidden=!staff;badge.textContent=data.duty?'● ON DUTY':'○ OFF DUTY';badge.className=data.duty?'on':'off';
 document.querySelector('#hospital-nav-note').textContent=data.mode==='field'?'Field service · return to hospital to clock out':data.mode==='station'?'Public medical service':'Medical records';
 if(data.mode==='clinic'){
  root.querySelectorAll('[data-hospital-tab]').forEach(b=>b.hidden=true);
  document.querySelector('#hospital-status').textContent='Examination and treatment';
  document.querySelector('#hospital-nav-note').textContent='Pay only for selected services';
  content.replaceChildren();const q=data.clinic;
  if(!q){content.append(el('p','Patient unavailable.'));return}
  if(!q.scanned){content.append(el('h2','Detailed examination'),el('p','An NPC clinician will assess your injuries and show individual treatment prices.'),button('Examination · '+cash(q.scanFee),()=>send('scan')));return}
  content.append(el('h2','Examination findings'));
  for(const w of rows(q.findings)){const c=el('div',null,'md-card');c.append(el('h3',w.region.replaceAll('_',' ')),el('p','Dressings required: '+w.bandages));if(w.details)c.append(el('p',typeof w.details==='string'?w.details:rows(w.details).join(' · ')));content.append(c)}
  content.append(el('h2','Choose treatment'));
  if(!(rows(q.lines)).length)content.append(el('p','No further treatment available.'));
  for(const x of rows(q.lines)){const c=el('div',null,'md-card'),n=el('input');n.type='number';n.min=1;n.max=x.max;n.value=1;const purchase=button('Treat · '+cash(x.price),()=>send('clinicTreat',{id:x.id,count:Number(n.value)}));n.oninput=()=>{purchase.textContent='Treat · '+cash(x.price*Number(n.value));purchase.disabled=busy||!n.checkValidity()};c.append(el('h3',x.region.replaceAll('_',' ')+' · '+x.item),el('p',cash(x.price)+' per treatment · up to '+x.max),n,purchase);content.append(c)}
  return
 }
 const tabs=[...root.querySelectorAll('[data-hospital-tab]')];tabs.forEach(b=>{const key=b.dataset.hospitalTab;b.hidden=data.mode==='field'?key!=='dispatch':data.mode!=='station'&&key!=='archive';b.disabled=busy;b.setAttribute('aria-pressed',String(key===tab))});
 document.querySelector('#hospital-refresh').disabled=busy;content.replaceChildren();({service:dutyDesk,supplies,dispatch,finance,archive})[tab]();renderConfirmation();
}
root.querySelectorAll('[data-hospital-tab]').forEach(b=>b.onclick=()=>choose(b.dataset.hospitalTab));
document.querySelector('#hospital-close').onclick=()=>post('hospitalClose');
document.querySelector('#hospital-refresh').onclick=()=>send('refresh');
document.addEventListener('keydown',e=>{if(e.key==='Escape'&&!root.hidden)post('hospitalClose')});
window.addEventListener('message',({data:m})=>{
 if(m?.type==='hospitalClose'){root.hidden=true;data=null;detail=null;confirmation=null;busy=false;clearTimeout(timer);return}
 if(m?.type==='hospitalView'){
  if(!data||data.ticket!==m.data.ticket){tab=m.data.mode==='station'?'service':m.data.mode==='field'?'dispatch':'archive';search='';before=null;detail=null;notice.textContent=''}
  data=m.data;confirmation=null;busy=false;clearTimeout(timer);if(notice.textContent==='Processing request…')notice.textContent='';root.hidden=false;render();
 }
 if(m?.type==='hospitalDetail'&&data){busy=false;clearTimeout(timer);if(notice.textContent==='Processing request…')notice.textContent='';detail=m.data;tab='archive';render()}
 if(m?.type==='notice'&&!root.hidden)notice.textContent=m.message;
});
})();
