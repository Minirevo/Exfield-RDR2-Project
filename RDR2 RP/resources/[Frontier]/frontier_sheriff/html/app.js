'use strict';
const $=id=>document.getElementById(id), rows=x=>Array.isArray(x)?x:Object.values(x||{}), money=n=>'$'+(Number(n||0)/100).toFixed(2), date=n=>new Date(Number(n)*1000).toLocaleString();
let data,tab='desk',busy=false,timer,selectedCase=null,searchData=null,fieldTarget='',registryResult=null;
function el(tag,t,p,c){const n=document.createElement(tag);if(t!==undefined&&t!==null)n.textContent=String(t);if(c)n.className=c;if(p)p.append(n);return n}
function button(p,t,fn,off=false,c=''){const b=el('button',t,p,c);b.type='button';b.disabled=busy||off;b.onclick=fn;return b}
function post(route,d={}){return fetch('https://'+GetParentResourceName()+'/'+route,{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(d)}).then(r=>r.json())}
function send(op,detail={}){if(busy)return;busy=true;$('status').textContent='Processing…';render();clearTimeout(timer);timer=setTimeout(()=>{busy=false;$('status').textContent='No confirmation. Refresh before retrying.';render()},12000);post('action',{op,...detail}).then(r=>{if(!r.ok){busy=false;render()}}).catch(()=>{busy=false;render()})}
function heading(p,t,d){el('div','FRONTIER LAW',p,'eyebrow');el('h2',t,p);if(d)el('p',d,p,'muted')}
function card(p,t,d){const a=el('article',undefined,p,'card');if(t)el('h3',t,a);if(d)el('p',d,a,'muted');return a}
function field(p,t,v='',type='text'){const l=el('label',t,p),n=el(type==='textarea'?'textarea':'input',undefined,l);if(type!=='textarea')n.type=type;n.value=v;return n}
function select(p,t,opts,v){const l=el('label',t,p),n=el('select',undefined,l);for(const [id,label] of opts)el('option',label,n).value=String(id);if(opts.some(x=>String(x[0])===String(v)))n.value=String(v);return n}
function metric(p,label,v){const a=el('div',undefined,p,'metric');el('small',label,a);el('strong',v,a)}
function table(p,headers,records){const t=el('table',undefined,p,'table'),head=el('tr',undefined,t);for(const h of headers)el('th',h,head);for(const record of records){const r=el('tr',undefined,t);for(const value of record){const c=el('td',undefined,r);if(typeof value==='function')value(c);else c.textContent=value??''}}return t}
function rank(){return Number(data.duty?.rank||0)}
function rankName(n){return data.ranks?.[n]?.name||'Civilian'}
function caseOptions(){return [['','Select case'],...rows(data.cases).filter(c=>c.status==='open').map(c=>[c.id,c.title+' · '+(c.suspect_name||'Unidentified')])]}
function nearOptions(){return [['','Select nearby character'],...rows(data.nearby).map(p=>[p.source,p.name+' (#'+p.source+')'])]}
function empty(p,t){el('div',t,p,'empty')}
function patrolMount(p){
 if(data.mode!=='office'||!data.duty||data.site!==data.duty.department)return;
 const a=card(p,'Department patrol mounts','Shared service horses. Stand near the office on clear ground; bring your stopped horse beside you to return it.');
 const g=el('div',undefined,a,'row');button(g,'Retrieve patrol horse',()=>send('retrieveHorse'),false,'primary');button(g,'Return patrol horse',()=>send('returnHorse'));
}
function desk(p){
 heading(p,data.mode==='field'?'Field operations':'Department desk','Duty, pay, public services and operational status.');
 const m=el('div',undefined,p,'metrics');metric(m,'Rank',rankName(data.duty?.rank||data.member?.rank_no));metric(m,'Duty status',data.duty?'On duty':'Off duty');
 if(data.department){metric(m,'Department treasury',money(data.balance));metric(m,'Salary / 10 min',money(data.ranks?.[data.duty?.rank||data.member?.rank_no]?.salary))}
 if(data.mode==='office'&&data.former)button(p,'Surrender former service gear',()=>send('surrenderGear'),false,'quiet');
 if(data.mode==='office'&&data.member){const a=card(p,'Duty counter','Personal satchel, equipment, toolbelt and ammunition are stored while on duty. Clocking out restores them exactly and saves the separate duty loadout. Holster your weapons first.');
 button(a,data.duty?'End duty & return gear':'Enter duty',()=>send('duty'),!data.duty&&(data.member.department!==data.site||data.loadoutPending),'primary');if(!data.duty&&data.member.department!==data.site)el('p','Assigned department: '+(data.stations?.[data.member.department]?.name||data.member.department)+'. Visit that office or request a department transfer.',a,'muted');if(data.loadoutPending){el('p','Inventory recovery: '+(data.loadoutError||data.loadoutPhase||'pending'),a,'muted');button(a,'Retry inventory recovery',()=>send('recoverLoadout'),false,'quiet')}if(!data.duty&&!data.loadoutPending&&data.member.department===data.site)button(a,'Return issued gear',()=>send('surrenderGear'),false,'quiet')}
 if(data.duty){const a=card(p,'Active operations','All sheriff offices share criminal records.');const g=el('div',undefined,a,'row');button(g,'Case registry',()=>choose('cases'));button(g,'Custody register',()=>choose('field'));button(g,'Dispatch',()=>choose('dispatch'))}
 patrolMount(p);
 if(data.mode==='office'&&data.personalWanted&&!data.duty){const w=data.personalWanted,a=card(p,'Resolve your wanted record','Wanted level: '+w.stars+' / 5 · reduced sentence '+Math.ceil(w.surrender/60)+' min');if(w.stars<=2)button(a,'Pay '+money(Math.max(100,w.bounty))+' in cash',()=>send('payWanted'),false,'primary');button(a,'Voluntarily surrender',()=>send('surrenderWanted'),false,'quiet')}
 const c=card(p,'Report a crime','An on-duty officer receives your location and report.');const reason=field(c,'Description','','textarea');button(c,'Submit report',()=>{if(reason.value.trim().length<3)return;post('report',{description:reason.value}).catch(()=>{});reason.value=''},false,'primary');
}
function armoury(p){heading(p,'Department armoury','Purchases use department funds. Returned equipment retains its existing instances.');
 const m=el('div',undefined,p,'metrics');metric(m,'Treasury',money(data.balance));metric(m,'Hourly spending limit',money(data.ranks?.[rank()]?.limit));
 const r=el('div',undefined,p,'row');button(r,'Retrieve stored service gear',()=>send('retrieveGear'),!data.duty,'primary');button(r,'Collect paid order',()=>send('collect'),!data.duty);
 const fleet=card(p,'Department prisoner transport','Use /prisonwagon on clear ground outside the office (within 25 m). Return it empty before going off duty.');el('p',data.fleet?'Wagon deployed · /prisonwagon return':'No wagon assigned · /prisonwagon',fleet,'muted');patrolMount(p);el('p','Lasso: TAB → Tools → Duty lasso, or /lawlasso. Holster to return the rope.',fleet,'muted');
 el('h3','Prepared loadouts',p);const kits=el('div',undefined,p,'grid');
 for(const [id,k] of Object.entries(data.kits||{})){const a=card(kits,k.label);let cost=0;for(const [item,count] of Object.entries(k.items)){const def=data.supplies[item];if(!def)continue;const q=Math.max(0,Math.min(count,def.max)-(data.owned?.[item]||0));cost+=q*def.price;el('p',def.label+' × '+count,a,'muted')}el('div',money(cost)+' · missing equipment',a,'price');button(a,'Purchase loadout',()=>send('supply',{kind:'kit',id}),rank()<k.rank||Object.keys(k.items).some(i=>data.access?.[i]===false)||cost<=0,'primary')}
 el('h3','Individual supplies',p);const grid=el('div',undefined,p,'grid');for(const [id,s] of Object.entries(data.supplies||{})){const a=card(grid,s.label,money(s.price)+' each · '+(data.owned?.[id]||0)+' issued / '+s.max);const n=field(a,'Quantity',Math.min(1,Math.max(0,s.max-(data.owned?.[id]||0))),'number');n.min='1';n.max=String(s.max);button(a,'Purchase',()=>send('supply',{kind:'item',id,count:Number(n.value)}),data.access?.[id]===false||(data.owned?.[id]||0)>=s.max)}
 if(rows(data.ledger).length){el('h3','Department treasury journal',p);table(p,['Date','Type','Amount','State','Receipt'],rows(data.ledger).map(o=>[date(o.created),o.kind,money(o.amount),o.state,o.receipt||'—']))}
 if(rows(data.orders).length){el('h3','Supply order history',p);table(p,['Date','Amount','Status','Receipt'],rows(data.orders).map(o=>[date(o.created),money(o.amount),o.state,o.id.slice(0,8)]))}
}
function cases(p){heading(p,'Criminal case registry','Record reports and evidence; unidentified suspects may be assigned later.');
 const create=card(p,'Open case');const l=el('div',undefined,create,'inline'),title=field(l,'Case title'),t=select(l,'Suspect (optional)',nearOptions());const desc=field(create,'Description','','textarea');button(create,'Create case',()=>send('case',{title:title.value,description:desc.value,target:t.value?Number(t.value):undefined}),false,'primary');
 const all=rows(data.cases);if(!all.length)return empty(p,'No criminal cases recorded.');
 if(!all.some(c=>c.id===selectedCase))selectedCase=all[0].id;
 const layout=el('div',undefined,p,'split'),list=el('aside',undefined,layout,'list');for(const c of all){const b=button(list,c.title,()=>{selectedCase=c.id;render()},false,c.id===selectedCase?'selected':'');el('small',(c.suspect_name||'Unidentified')+' · '+c.status,b)}
 const c=all.find(c=>c.id===selectedCase),a=card(layout,c.title);el('div',c.status,a,'pill');el('p',(c.suspect_name||'Unidentified')+' · '+c.department+' · '+date(c.created),a,'muted');el('p',c.description,a);el('small','Case '+c.id,a);
 if(c.status==='open'){
  if(!c.suspect){const who=select(a,'Identify nearby suspect',nearOptions());button(a,'Assign suspect',()=>send('assignSuspect',{case:c.id,target:Number(who.value)}),!rows(data.nearby).length)}
  const note=field(a,'Add investigation note','','textarea');button(a,'Save note',()=>send('note',{case:c.id,description:note.value}));
  if(c.suspect&&rank()>=2){el('hr',undefined,a);el('h3','Issue fine',a);const rr=el('div',undefined,a,'inline'),amount=field(rr,'Amount ($)','5','number'),why=field(rr,'Reason');button(a,'Issue payment request',()=>send('fine',{case:c.id,amount:Math.round(Number(amount.value)*100),reason:why.value}),false,'primary')}
  if(c.suspect&&rank()===4&&!rows(data.crimeBoard).some(o=>o.case_id===c.id)){const offenceKind=select(a,'Confirmed offence',Object.entries(data.crimeOffences||{}).map(([id,v])=>[id,v.label]));button(a,'Record offence for wanted system',()=>send('recordOffence',{case:c.id,offence:offenceKind.value}),false,'primary');el('hr',undefined,a);el('h3','Warrant',a);const rr=el('div',undefined,a,'inline'),kind=select(rr,'Type',[['arrest','Arrest'],['search','Search']]),reason=field(rr,'Reason'),bounty=field(rr,'Advertised bounty ($)','0','number');button(a,'Issue warrant',()=>send('warrant',{case:c.id,kind:kind.value,reason:reason.value,bounty:Math.round(Number(bounty.value)*100)}),false,'primary')}
  if(rank()===4)button(a,'Close case',()=>send('closeCase',{case:c.id}),false,'quiet');
 }
 el('hr',undefined,a);el('h3','Investigation notes',a);for(const n of rows(data.notes).filter(n=>n.case_id===c.id)){const r=el('div',undefined,a,'record');el('small',date(n.created),r);el('p',n.body,r)}
 el('h3','Evidence',a);const evidence=rows(data.evidence).filter(x=>x.case_id===c.id);if(evidence.length)table(a,['Item','Qty','Reason','Status'],evidence.map(e=>[e.item_id,e.quantity,e.reason,e.state]));else el('p','No evidence registered.',a,'muted');
}
function fieldOps(p){
 heading(p,'Custody register','Use H while looking at a suspect for immediate detention, escort and search. Bring detained suspects to an office before sentencing.');
 if(data.mode!=='office'){empty(p,'Use the contextual field interaction (H) for suspect actions.');return}
 const a=card(p,'Detention & escort');const who=select(a,'Nearby character',nearOptions(),fieldTarget);who.onchange=()=>fieldTarget=who.value;const c=select(a,'Case',caseOptions(),selectedCase);
 const act=(op,extra={})=>{fieldTarget=who.value;selectedCase=c.value||selectedCase;send(op,{target:Number(who.value),case:c.value,...extra})};
 el('p','Immediate custody and search actions are in the contextual field menu (H).',a,'muted');
 const ar=field(a,'Formal arrest reason');button(a,'Place under arrest',()=>act('arrest',{reason:ar.value}));
 if(rank()>=2){const g=el('div',undefined,a,'inline'),mins=field(g,'Sentence (real online minutes)','10','number'),why=field(g,'Sentencing reason');mins.min='1';mins.max='90';button(a,'Commit to prison',()=>act('jail',{minutes:Number(mins.value),reason:why.value}),false,'danger')}
 if(searchData){const x=card(p,'Search results · #'+searchData.target,'Select an item, quantity and reason. Evidence is moved, not deleted. Refresh search after a change.');
 const reason=field(x,'Reason for confiscation');table(x,['Item','Location','Qty','Action'],rows(searchData.rows).map(e=>[e.name,e.container==='p'?'Satchel':e.container==='e'?'Equipment':'Toolbelt',e.quantity,td=>{const q=field(td,'Amount',1,'number');q.min='1';q.max=String(e.quantity);button(td,'Confiscate',()=>send('seize',{target:searchData.target,container:e.container,slot:e.slot,item:e.item,instance:e.instance,revision:e.revision,quantity:Number(q.value),reason:reason.value}),!!e.department||rank()<2,'danger')}]))}
 el('h3','Custody register',p);const cs=rows(data.custody);if(cs.length)table(p,['Case','Status','Remaining','Action'],cs.map(c=>[rows(data.cases).find(x=>x.id===c.case_id)?.suspect_name||c.suspect,c.status,c.status==='jailed'?Math.ceil(c.remaining/60)+' min':c.status==='arrested'?'Formal arrest':'Temporary detention',td=>{if(rank()===4)button(td,'Release',()=>send('pardon',{id:c.suspect}),false,'quiet')} ]));else empty(p,'No active custody records.')
}
function registry(p){heading(p,'Transport & weapon registry','Look up a serial or certificate, and review reported stolen wagons.');const a=card(p,'Registration search');const g=el('div',undefined,a,'inline'),kind=select(g,'Kind',[['wagon','Wagon'],['horse','Horse'],['weapon','Weapon instance']]),id=field(g,'Registration ID');button(a,'Search',()=>send('registry',{kind:kind.value,id:id.value}),false,'primary');if(registryResult!==null){const r=card(p,'Lookup result');if(!registryResult)el('p','No registration found.',r);else for(const [k,v] of Object.entries(registryResult))el('p',k.replaceAll('_',' ')+' · '+v,r)}el('h3','Stolen wagon reports',p);if(rows(data.stolen).length)table(p,['Name','Model','Registration','Owner','Home'],rows(data.stolen).map(w=>[w.name,w.model,w.id,w.owner_id,w.stable_id]));else empty(p,'No active reports.')}
function warrants(p){heading(p,'Wanted board','Regional witness reports, escalating bounties and verified arrest warrants. Stars 4–5 are shared across departments.');
 for(const o of rows(data.crimeBoard)){const n=Number(o.stars),a=card(p,'★'.repeat(n)+'☆'.repeat(5-n)+' · '+(Number(o.identified)||o.identified===true?o.suspect_name:'Unidentified suspect'),o.department);el('p',o.description,a);el('div',n>=2?'Live delivery bounty '+money(o.bounty):'Investigation · no bounty',a,'price');if(data.duty)button(a,'Open investigation',()=>{selectedCase=o.case_id;choose('cases')});}
 el('h3','Other warrants',p);
 const w=rows(data.warrants||data.wanted);if(!w.length)return empty(p,'No warrants recorded.');
 for(const o of w){const a=card(p,o.suspect_name,o.department+' · '+o.kind+' · '+(o.status||'active'));el('p',o.reason,a);if(Number(o.bounty)>0)el('div','Advertised bounty '+money(o.bounty),a,'price');if(rank()===4&&o.status==='active')button(a,'Cancel warrant',()=>send('cancelWarrant',{id:o.id}),false,'quiet')}
}
function fines(p){heading(p,'Fines & receipts','Fines are paid from your bank into the issuing department treasury. Outstanding fines remain on record.');
 const own=rows(data.fines);if(!own.length)empty(p,'No personal fines.');for(const f of own){const a=card(p,money(f.amount)+' · '+f.reason,f.department+' · Issued by '+f.officer_name+' · '+date(f.created));el('div',f.status==='pending'&&f.due_at<data.now?'Overdue':f.status,a,'pill');if(f.status==='pending')button(a,'Pay from bank',()=>send('pay',{id:f.id}),false,'primary');if(f.paid_at)el('p','Paid '+date(f.paid_at)+' · '+f.id,a,'muted')}
 if(data.issuedFines){el('h3','Department fine register',p);table(p,['Suspect','Reason','Amount','Status','Action'],rows(data.issuedFines).map(f=>[f.suspect_name,f.reason,money(f.amount),f.status,td=>{if(rank()===4&&f.status==='pending')button(td,'Cancel',()=>send('cancelFine',{id:f.id}),false,'quiet')}]))}
}
function staff(p){if(data.rankAccess)rankAccess(p);heading(p,'Personnel registry','Sheriffs recruit and promote staff at their own office. An officer must be off duty before dismissal.');
 const a=card(p,'Appoint officer');const who=select(a,'Nearby character',nearOptions()),r=select(a,'Rank',[[1,'Recruit'],[2,'Deputy'],[3,'Senior Deputy']]);button(a,'Appoint / change rank',()=>send('hire',{target:Number(who.value),rank:Number(r.value)}),rank()!==4||!rows(data.nearby).length,'primary');
 table(p,['Name','Rank','Status','Action'],rows(data.staff).map(m=>[m.name,rankName(m.rank_no),Number(m.active)?'Active':'Dismissed',td=>{if(rank()===4&&Number(m.rank_no)<4&&Number(m.active))button(td,'Dismiss',()=>send('dismiss',{id:m.character_id}),false,'danger')}]))
}
function rankAccess(p){const a=card(p,'Rank equipment permissions','Changes apply to new issues and future weapon draws. Already drawn weapons must be holstered.');for(const r of [1,2,3]){el('h3',rankName(r),a);const grid=el('div',undefined,a,'grid');for(const [id,def] of Object.entries(data.supplies||{})){const enabled=data.rankAccess?.[r]?.[id]===true;button(grid,def.label+' · '+(enabled?'Allowed':'Denied'),()=>send('rankAccess',{rank:r,item:id,allow:!enabled}),false,enabled?'quiet':'danger')}}}
function dispatch(p){heading(p,'Dispatch board','Reports contain the reported location and description, not a magically identified perpetrator.');
 const calls=rows(data.dispatch);if(!calls.length)return empty(p,'No current calls.');for(const c of calls){const a=card(p,c.category+' · '+c.status,date(c.created));el('p',c.description,a);if(c.status==='open')button(a,'Accept & mark location',()=>send('dispatchAccept',{id:c.id}),false,'primary');else if(c.responder===data.duty?.id){button(a,'Mark location',()=>send('dispatchMark',{id:c.id}),false,'primary');if(c.reporter==='world_event')el('small','Complete the event on site to close this call.',a);else button(a,'Close call',()=>send('dispatchClose',{id:c.id}),false,'quiet')}}
}
function properties(p){
 heading(p,'Property investigations','Witness evidence creates suspicion. Find the reported workstation, inspect active work, and issue or execute a warrant.');
 if(data.propertyCases===false||data.propertyCases===undefined)return empty(p,'Underworld registry unavailable.');
 button(p,'Record nearby illegal workshop',()=>send('propertyObserve'),false,'primary');
 const records=rows(data.propertyCases);if(!records.length)return empty(p,'No recent property evidence. Normal production and unobserved illegal work do not create suspicion.');
 for(const c of records){
  const a=card(p,c.plot_name||'Reported property',c.town?(data.stations?.[c.town]?.name||c.town):'Reported location');
  const g=el('div',undefined,a,'row');metric(g,'Suspicion',c.suspicion+'/100');metric(g,'Independent witnesses',c.witnesses);
  if(Number.isFinite(c.distance))metric(g,'Distance',c.distance+' m');
  el('p',c.inspected?'Inspected by sheriff':'Inspection pending',a);
  const active=Number(c.warrant_until)>data.now;el('p',active?'Warrant active':'No active warrant',a);
  if(c.unavailable){el('p','Property unavailable',a,'muted');continue}
  button(a,'Mark reported workstation',()=>send('propertyMark',{id:c.plot}),false,'primary');
  button(a,'Inspect observed activity',()=>send('propertyInspect',{id:c.plot}),!c.near);
  button(a,'Issue warrant',()=>send('propertyWarrant',{id:c.plot}),!c.canWarrant||active||rank()<4);
  button(a,'Execute warrant',()=>send('propertySearch',{id:c.plot}),!active||!c.near||rank()<2,'danger');
  el('p',c.near?'Approach the active workstation within four metres to inspect it.':'Track the reported workstation, travel there, then reopen Sheriff > Property investigations.',a,'muted');
 }
}
function pages(){let a=[['desk','Desk'],['fines','Fines'],['warrants','Wanted board']];if(data.mode==='bills')return a;if(data.duty){if(data.mode==='office'&&data.site===data.department)a.splice(1,0,['armoury','Armoury']);a.splice(1,0,['cases','Cases'],['properties','Property investigations'],['field','Custody'],['dispatch','Dispatch'],['registry','Registry']);if(data.mode==='office'&&data.site===data.department&&rank()===4)a.push(['staff','Personnel'])}return a}
function choose(next){if(!busy){tab=next;render()}}
function render(){if(!data)return;$('title').textContent=data.name;$('duty').textContent=data.duty?'ON DUTY · '+rankName(data.duty.rank):data.member?'OFF DUTY':'CIVILIAN';$('balance').replaceChildren();if(data.department){el('small','TREASURY',$('balance'));el('strong',money(data.balance),$('balance'))}const nav=$('tabs');nav.replaceChildren();const a=pages();if(!a.some(x=>x[0]===tab))tab=a[0][0];for(const [heading,items] of window.FrontierWorkspace.group(a,[['Duty & field work',['desk','dispatch','field','armoury']],['Investigations',['cases','properties','warrants','registry']],['Administration',['fines','staff']]])){const block=el('div',undefined,nav,'fw-top-group');el('div',heading,block,'fw-nav-label');const buttons=el('div',undefined,block,'fw-top-buttons');for(const [id,label] of items)button(buttons,label,()=>choose(id),false,id===tab?'active':'').dataset.fwKey=id;}const p=$('content');p.replaceChildren();({desk,armoury,cases,properties,field:fieldOps,warrants,fines,staff,dispatch,registry})[tab](p)}
function close(){$('law').hidden=true;data=null;busy=false;searchData=null;clearTimeout(timer);post('close').catch(()=>{})}
$('close').onclick=close;$('refresh').onclick=()=>send('refresh');document.addEventListener('keydown',e=>{if(e.key==='Escape'&&data)close()});
window.addEventListener('message',e=>{const m=e.data;if(m.type==='view'){if(!data){tab=m.data.initialTab||(m.data.mode==='bills'?'fines':m.data.mode==='field'?'field':'desk');selectedCase=null;searchData=null}data=m.data;busy=false;clearTimeout(timer);$('law').hidden=false;render()}else if(m.type==='notice'){$('status').textContent=m.message;busy=false;clearTimeout(timer);render()}else if(m.type==='registry'){registryResult=m.row||false;tab='registry';busy=false;clearTimeout(timer);render()}else if(m.type==='search'){searchData=m;tab='field';busy=false;clearTimeout(timer);render()}else if(m.type==='close'){$('law').hidden=true;data=null;busy=false;clearTimeout(timer)}});

// Standalone, unfocused pickpocket overlay; does not open the sheriff desk.
(()=>{const $=id=>document.getElementById(id);const root=$('pocketGame');if(!root)return;
const show=(id,v)=>{$(id).hidden=!v};const txt=(id,v)=>{$(id).textContent=v};const clamp=n=>Math.max(0,Math.min(1,Number(n)||0));
function steps(rows){const host=$('pocketSteps');if(host.children.length!==rows.length){host.replaceChildren(...rows.map(()=>document.createElement('span')))}rows.forEach((v,i)=>{const el=host.children[i];el.dataset.state=v;el.textContent=(i+1)+' · '+({hit:'HIT ✓',miss:'MISS ×',checking:'CHECKING',pending:'READY'}[v]||'READY')})}
window.addEventListener('message',({data:d})=>{
 if(d?.type==='pocketHide'){root.hidden=true;return}
 if(d?.type==='pocketStart'){root.hidden=false;root.dataset.state='playing';txt('pocketTitle','Light fingers');txt('pocketRound','GET READY');txt('pocketInstruction','Press SPACE when the needle enters the green zone.');txt('pocketFeedback','Prepare to steal…');show('pocketTrack',true);show('pocketKeys',true);steps(Array(d.total||2).fill('pending'));return}
 if(d?.type==='pocketFrame'){root.hidden=false;root.dataset.state='playing';txt('pocketRound','ROUND '+d.round+' / '+d.total);steps(d.results||[]);const left=clamp(d.target-d.width),right=clamp(d.target+d.width);$('pocketZone').style.left=left*100+'%';$('pocketZone').style.width=(right-left)*100+'%';$('pocketNeedle').style.left=clamp(d.marker)*100+'%';const state=d.results?.[d.round-1];txt('pocketFeedback',!d.ready?'Get ready…':state==='hit'?'Clean move!':state==='miss'?'Missed the timing':d.pressed?'Checking timing…':'Press SPACE in the green zone');return}
 if(d?.type==='pocketWaiting'){txt('pocketRound','ATTEMPT COMPLETE');txt('pocketFeedback','Checking loot and witnesses…');show('pocketTrack',false);show('pocketKeys',false);return}
 if(d?.type==='pocketResult'){const r=d.data||{};root.hidden=false;root.dataset.state=r.reported?'reported':r.success?'success':'failed';txt('pocketTitle',r.success?'Pickpocket successful':'Pickpocket failed');txt('pocketRound',r.hits+' / '+r.total+' HITS'+(r.success?(r.clean?' · CLEAN':' · CLOSE CALL'):''));txt('pocketInstruction',r.message||'');txt('pocketFeedback',r.reported?'WITNESSED · Report sent to law':r.pending?'Checking for witnesses…':'No immediate report');show('pocketTrack',false);show('pocketKeys',false);return}
 if(d?.type==='pocketReported'&&!root.hidden){root.dataset.state='reported';txt('pocketFeedback','WITNESSED · Report sent to law')}
});
})();
