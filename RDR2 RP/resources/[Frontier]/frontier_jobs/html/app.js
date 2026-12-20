'use strict';
// Display-only grouping. Never merge IDs, prices, or settlement permissions.
const MarketWorkFilters=(()=>{
 const sort=(a,b)=>String(a).localeCompare(String(b));
 function list(value){
  if(Array.isArray(value))return value.filter(r=>r&&typeof r==='object');
  if(value&&typeof value==='object')return Object.keys(value).filter(k=>/^\d+$/.test(k)).sort((a,b)=>Number(a)-Number(b)).map(k=>value[k]).filter(r=>r&&typeof r==='object');
  return [];
 }
 function matching(rows,f){
  return list(rows).filter(r=>(!f.region||r.region===f.region)&&(!f.town||r.town===f.town)&&(!f.merchant||r.merchant===f.merchant));
 }
 function options(rows,key,label){
  return [...new Map(list(rows).filter(r=>typeof r[key]==='string'&&r[key]).map(r=>[r[key],r[label]||r[key]])).entries()].sort((a,b)=>sort(a[1],b[1]));
 }
 function groups(rows){
  const employers=new Map();
  for(const r of list(rows)){
   if(typeof r.merchant!=='string'||typeof r.item_id!=='string'||!r.id)continue;
   if(!employers.has(r.merchant))employers.set(r.merchant,{merchant:r.merchant,employer:r.employer,town:r.townName,region:r.region,depot:r.depot,depotName:r.depotName,near:r.near,items:new Map(),orders:0});
   const g=employers.get(r.merchant),key=JSON.stringify([r.item_id,Number(r.quote)]);
   if(!g.items.has(key))g.items.set(key,{item:r.item_id,quote:Number(r.quote),total:0,rows:[],owned:Number(r.owned)||0});
   const i=g.items.get(key);i.total+=Number(r.remaining)||0;i.rows.push(r);g.orders++;
  }
  return [...employers.values()].sort((a,b)=>Number(b.near)-Number(a.near)||sort(a.town,b.town)||sort(a.employer,b.employer)).map(g=>({...g,items:[...g.items.values()].sort((a,b)=>sort(a.item,b.item)||b.quote-a.quote)}));
 }
 function maxBatch(item){return Math.max(0,...item.rows.map(r=>Math.min(Number(r.maxBatch)||0,Number(r.owned)||0)));}
 function choose(item,quantity){
  if(!Number.isInteger(quantity)||quantity<1)return null;
  return item.rows.find(r=>r.near&&quantity<=Math.min(Number(r.maxBatch)||0,Number(r.owned)||0))||null;
 }
 return {list,matching,options,groups,maxBatch,choose};
})();
if(typeof module!=='undefined'&&module.exports)module.exports=MarketWorkFilters;

if(typeof document!=='undefined'){
const $=id=>document.getElementById(id),cash=n=>'$'+(Number(n||0)/100).toFixed(2);
let data=null,tab='',pending=false,timeout;
let marketFilter={region:'',town:'',merchant:''},marketLabels={},marketHistoryOpen=false;
let selectedEmployer='',openMarketEmployer='',openDemand=new Set(),employerType='all';
function el(t,s,p){const n=document.createElement(t);if(s!==undefined)n.textContent=s;if(p)p.append(n);return n}
function post(route,payload={}){return fetch('https://'+GetParentResourceName()+'/'+route,{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(payload)}).then(r=>r.json())}
function unlock(){pending=false;clearTimeout(timeout)}
function send(op,payload={}){if(pending)return;pending=true;$('status').textContent='Submitting…';timeout=setTimeout(()=>{unlock();$('status').textContent='No reply. Refresh before retrying.';render()},10000);render();post('action',{op,data:payload}).then(r=>{if(!r.ok){unlock();$('status').textContent='Session closed.';render()}}).catch(()=>{unlock();$('status').textContent='Request failed.';render()})}
function btn(p,t,fn,disabled=false){const b=el('button',t,p);b.disabled=disabled||pending;b.onclick=fn;return b}
function field(p,title,type='text'){const l=el('label',title,p),i=el(type==='textarea'?'textarea':type==='select'?'select':'input',undefined,l);if(type!=='textarea'&&type!=='select')i.type=type;return i}
function select(p,title,opts){const i=field(p,title,'select');for(const [v,t] of opts){const o=el('option',t,i);o.value=v}return i}
function article(p,title,desc,meta){const a=el('article',undefined,p);el('h3',title,a);if(desc)el('p',desc,a);if(meta){const m=el('p',meta,a);m.className='meta'}return a}
function actions(a){const n=el('div',undefined,a);n.className='actions';return n}
function waypoint(p,id){btn(p,'Mark on map',()=>post('waypoint',{id}).then(r=>{$('status').textContent=r.ok?'GPS route set. Close the menu to follow it.':'Waypoint unavailable.'}))}
let confirmation=null;
function confirmDo(text,op,payload,anchor){
 if(confirmation)confirmation.remove();
 const a=el('article',undefined,anchor||$('content'));confirmation=a;el('h3','Confirm action',a);el('p',text,a);
 const b=actions(a);btn(b,op==='cancelJob'?'Confirm cancellation':'Confirm',()=>{confirmation=null;send(op,payload)});btn(b,'Keep contract',()=>{a.remove();confirmation=null});a.scrollIntoView({block:'nearest'});
}
const stateLabel={active:'In progress',loaning:'Equipment pickup pending',submitted:'Awaiting employer approval',delivering:'Delivery processing',paying:'Payment processing',returning:'Returning equipment',refunding:'Refund processing',paid:'Completed',cancelled:'Cancelled'};
function cancelJob(p,j){
 btn(p,'Cancel job',()=>confirmDo(j.kind==='npc'?'Cancel this contract? You keep your gathered goods. Borrowed tools are returned and no wages are paid.':'Cancel this task? The reserved payment is returned to the employer and you receive no wages.','cancelJob',{id:j.id},p.parentElement)).className='danger';
}
function delivery(p,j){
 const complete=Number(j.collected)>=Number(j.quantity)&&j.collected!==false;
 const a=article(p,j.title,j.description,(j.employerName||j.employer)+' · '+cash(j.reward)+' cash'),b=actions(a);
 if(j.state==='active'){
  el('p',j.collected===false||j.collected===undefined?'Inventory count unavailable — refresh to check.':Math.min(Number(j.collected),Number(j.quantity))+' / '+j.quantity+' '+j.item+' collected',a);
  el('p',complete?'Ready for delivery. Return to '+(j.employerName||j.employer)+'.':'Collect the required items, then return to '+(j.employerName||j.employer)+'.',a);
  btn(b,'Deliver '+j.quantity+' × '+j.item,()=>send('deliver',{id:j.id}));
  if(!j.nearEmployer)el('p','You must be near the employer to deliver. Use the GPS route.',a);
 }else if(j.state==='loaning'){el('p','Equipment pickup pending. Visit the employer.',a);btn(b,'Collect equipment',()=>send('retry',{id:j.id}))}
 waypoint(b,j.employer);cancelJob(b,j);return a;
}
function companyWork(p){
 const c=data.companyWork;
 el('h2','My workplace assignments',p);
 if(!c){el('p','You are not employed by a player-owned company.',p);return}
 const a=article(p,c.company+' — '+c.rank,c.scoped?(c.onDuty?'On company duty':'Off duty'): 'Legacy company rank',cash(c.wage)+' per 10 paid minutes'),b=actions(a);
 if(!c.scoped){el('p','Your employer has not enabled workplace-specific permissions for this rank.',p);return}
 if(data.mode==='personal')btn(b,c.onDuty?'End company duty':'Enter company duty',()=>send(c.onDuty?'companyDutyEnd':'companyDutyStart'),!c.onDuty&&!!data.employment?.active);
 for(const f of MarketWorkFilters.list(c.facilities)){
  const state=f.kind==='construction'?(f.stage+' · '+f.progress+' / '+f.seconds+' work units · '+cash(f.contract.amount)+' contract'):f.kind==='production'?(f.order?f.order.recipe_name+' · '+f.order.completed+' / '+f.order.target_units+' produced':'No open production order'):f.kind==='field'?(f.dead?'Crop lost':!f.crop?'Empty field':f.growth>=1?'Ready to harvest':Math.round(Number(f.growth||0)*100)+'% grown · '+(Number(f.water||0)/3600).toFixed(1)+'h water'):f.kind==='well'?'Water source':(f.animals||0)+' animals · '+(f.species||'Empty')+' · '+Math.floor(f.products||0)+' products';
  const x=article(p,f.name,state,f.entry.mode==='manual'?'Owner instruction: '+f.entry.task:f.entry.mode==='auto'?'Suggested next task: '+(f.suggested||'No urgent task'):'Free work');
  el('p','Allowed: '+Object.keys(f.entry.actions||{}).join(', ')+(f.entry.crop?' · Plant '+f.entry.crop:'')+(f.storage?'':' · No linked storage'),x).className='meta';
  const r=actions(x);btn(r,'Mark workplace',()=>send('workplaceMark',{id:f.id}));btn(r,'Open nearby workplace',()=>send('workplaceOpen',{id:f.id}),(f.kind==='production'||f.kind==='construction')&&!c.onDuty);
 }
 if(!MarketWorkFilters.list(c.facilities).length)el('p','No workplaces assigned. Ask the owner to configure your rank.',p);
}
function employment(p){
 const e=data.employment||{};
 el('h2','My employment',p);
 if(e.unavailable){el('p','Employment unavailable; check the server migration.',p);return}
 const a=e.active;
 if(data.companyWork){const c=article(p,data.companyWork.company+' — '+data.companyWork.rank,data.companyWork.onDuty?'On company duty':'Company employment');btn(actions(c),'My workplace assignments',()=>{tab='companyWork';render()});}
 if(a){
  const pay=Math.floor(Number(a.work_seconds||0)*Number(a.hourly||0)/3600)+Number(a.bonus||0);
  const x=article(p,a.name||a.employer,a.state==='active'?'On duty':'Settlement in progress',a.kind==='temporary'?(a.contract_units+' / '+a.quota+(a.freight?' deliveries · ':a.farm?' tasks · ':' units · ')+cash(a.reward)+' on completion'):(cash(pay)+' earned this shift · '+a.units+(a.freight?' deliveries completed':a.farm?' tasks completed':' units delivered')));
  x.className='duty-card';
  const b=actions(x);
  if(a.state==='active')btn(b,'End duty & collect pay',()=>send('v2End')).dataset.questTarget='duty-end';
  else btn(b,'Refresh settlement',()=>send('refresh'));
  if(a.site)waypoint(b,a.site);
  if(a.industrial&&a.state==='active'){btn(b,'Start continuous production',()=>post('industryStart').catch(()=>{$('status').textContent='Unable to start production.'}));el('p','Produce '+a.quantity+' × '+(window.FrontierLocale?.item(String(a.output||'goods'))??String(a.output||'goods'))+' per batch at the workplace. Company stock supplies materials.',x).className='meta';}
  if(a.farm&&a.state==='active'){btn(b,'Start farm work',()=>post('farmStart').catch(()=>{$('status').textContent='Unable to start farm work.'})).dataset.questTarget='farm-start';el('p','The foreman assigns changing field and livestock chores. Work at the farm location.',x).className='meta';}
  if(a.freight&&a.state==='active'){btn(b,'Company freight work',()=>post('freightStart').catch(()=>{$('status').textContent='Unable to open freight work.'}));el('p','Your employer provides the wagon and draft horses. No personal transport licence required.',x).className='meta';}
  if(a.kind==='permanent')el('p','Base wages '+cash(pay-Number(a.bonus||0))+' · Completion / demand bonuses '+cash(a.bonus)+' · Paid when you end duty',x).className='meta';
  else el('p','Fixed assignment reward; no separate per-batch bonus.',x).className='meta';
  el('p',Math.floor(Number(a.work_seconds||0)/60)+' verified work minutes',x).className='meta';
 }
 const contracts=MarketWorkFilters.list(e.contracts);
 if(contracts.length)el('h3','Your contracts',p);
 for(const c of contracts){
  const temporary=c.kind==='temporary',x=article(p,c.name+' — '+c.title,temporary?c.units+' / '+c.quota+(c.freight?' deliveries · ':c.farm?' tasks · ':' units · ')+cash(c.reward)+' on completion':cash(c.hourly)+'/h + '+(c.freight?'delivery':c.farm?'task':'demand')+' bonuses',c.state==='hired'?(temporary?'Temporary assignment':'Permanent employment'):c.state),b=actions(x);
  if(!a&&c.state==='hired')btn(b,'Enter duty',()=>send('v2Start',{id:c.id})).dataset.questTarget='duty-start';
  if(c.site)waypoint(b,c.site);
  if(c.state==='hired'){
   const quit=btn(b,temporary?'Cancel assignment':'Resign ('+cash(c.fee)+' fee)',()=>confirmDo(temporary?'Cancel this assignment? Delivered resources remain with the employer; incomplete assignments receive no payment.':'End this employment contract? Current early termination fee: '+cash(c.fee)+'.','v2Quit',{id:c.id},x),Boolean(a));quit.className='danger';
   if(a)quit.title='End duty and finish settlement before resigning.';
   if(!temporary)el('p','Resignation fee: '+cash(c.fee)+(Number(c.fee)>0?' · decreases with verified work time; zero after 2 hours':' · no early termination charge')+(a?' · end duty first':''),x).className='meta';
   if(temporary&&a)el('p','End duty before cancelling this assignment.',x).className='meta';
  }else if(c.state==='resigning')el('p','Resignation payment pending. Refresh to check settlement.',x).className='meta';
  if(c.industrial&&!temporary)el('p','Guaranteed completion pay plus timing/demand: up to '+cash(c.batchBonus)+' (at least 80% for a completed batch; subject to remaining shift budget).',x).className='meta';
  const more=el('details',undefined,x);more.open=openDemand.has(c.id);more.ontoggle=()=>{if(more.open)openDemand.add(c.id);else openDemand.delete(c.id)};
  el('summary',(c.farm||c.freight)?'Contract details':'Contract details & current demand',more);
  el('p','Reputation '+c.reputation+'/100'+(c.farm?' · Work grade ':' · Tool quality ')+c.quality+' · Lifetime cash '+cash(c.earned),more).className='meta';
  el('p',Math.floor(Number(c.work_seconds||0)/60)+' verified minutes',more).className='meta';
  const list=el('div',undefined,more);list.className='demand-list';
  for(const [item,g] of Object.entries(c.demand||{}))el('p',(window.FrontierLocale?.item(item)??item.replace(/_/g,' '))+' · stock '+g.stock+'/'+g.target+' · '+cash(g.bonus)+'/unit',list);
 }
 if(!contracts.length&&!a){el('p','You are not employed yet. Visit an employer to sign a contract, then return here to enter duty from anywhere.',p);btn(actions(p),'Find an employer',()=>{tab='employers';render()})}
}
function employers(p){
 const e=data.employment||{},vacancies=MarketWorkFilters.list(e.vacancies),directory=MarketWorkFilters.list(e.employers);
 el('h2','Find an employer',p);
 if(e.unavailable){el('p','Employment unavailable; check the server migration.',p);return}
 const at=data.mode==='employer';
 el('p',at?'Choose a position at this employer.':'Choose an employer and mark the hiring location. Contracts must be signed at the foreman.',p);
 if(!at){const filter=select(p,'Work type',[['all','All employers'],['gathering','Gathering'],['industrial','Industrial production'],['farm','Agriculture'],['freight','Logistics']]);filter.value=employerType;filter.onchange=()=>{employerType=filter.value;selectedEmployer='';render()}}
 const list=el('div',undefined,p);list.className='job-directory';
 for(const v of directory.filter(v=>at?v.site===data.place:employerType==='all'||(employerType==='freight'?v.freight:employerType==='farm'?v.farm:employerType==='industrial'?v.industrial:!v.industrial&&!v.farm&&!v.freight))){
  const x=article(list,v.name,v.location,(v.freight?'Logistics · ':v.farm?'Agriculture · ':v.industrial?'Production · ':'')+(v.profession==='clay'?'Clay and sand':v.profession.replace(/_/g,' '))),controls=actions(x);
  waypoint(controls,v.site);
  if(!at&&vacancies.some(r=>r.site===v.site))btn(controls,selectedEmployer===v.site?'Hide positions':'View positions',()=>{selectedEmployer=selectedEmployer===v.site?'':v.site;render();if(selectedEmployer)document.querySelector('.directory-selected')?.scrollIntoView({block:'nearest'})});
 }
 const site=at?data.place:selectedEmployer;
 const offered=vacancies.filter(v=>v.site===site);
 if(offered.length){
  const group=el('div',undefined,p);group.className='directory-selected';
  el('h2',offered[0].employer+' — positions',group);
  const grid=el('div',undefined,group);grid.className='vacancy-list';
  for(const v of offered){
   const x=article(grid,v.title,v.quota?v.quota+(v.freight?' deliveries · ':v.farm?' tasks · ':' units · ')+cash(v.reward)+' on completion':cash(v.hourly)+'/h + bonuses',v.available+' positions · '+(v.eligible?'Eligible':'Requirements not met')),controls=actions(x);
   if(at)btn(controls,'Sign contract / apply',()=>send('v2Hire',{position:v.id}),!v.eligible||v.available<1).dataset.questTarget='hire';
   const more=el('details',undefined,x);el('summary','Requirements & equipment',more);el('p','Skill '+v.level+' · Reputation '+v.reputation+' · Tool quality '+v.quality,more);
  }
 }
 if(!directory.length)el('p','No employers currently available.',p);
}
function employmentHistory(p){
 const e=data.employment||{};
 el('h2','Employment history',p);
 const rows=MarketWorkFilters.list(e.history);
 for(const c of rows)article(p,(MarketWorkFilters.list(e.employers).find(v=>v.site===c.employer)?.name||c.employer).replace(/_/g,' ')+' · '+c.kind,c.state+' · '+c.units+(c.profession==='transportation'?' deliveries · ':c.profession==='farming'?' tasks · ':' units · ')+cash(c.earned)+' earned','Termination fee '+cash(c.penalty));
 if(!rows.length)el('p','No finished employment contracts yet.',p);
}
function board(p){
 if(data.mode==='employer'){
  const active=data.mine.filter(j=>j.kind==='npc'&&j.employer===data.place&&['active','loaning'].includes(j.state));
  if(active.length){el('h2','Your current contracts',p);for(const j of active)delivery(p,j);el('h2','Available work',p)}
 }
 for(const j of data.jobs){
  const emp=data.employers[j.employer],available=Number(j.available)>0,working=data.mine.some(x=>x.kind==='npc'&&x.template===j.id&&['loaning','active','delivering','paying','returning'].includes(x.state));
  const a=article(p,j.title,j.description,emp.name+' · '+j.quantity+' × '+j.item+' · '+cash(j.reward)+' cash'),b=actions(a);waypoint(b,j.employer);
  el('p',working?'You already have a contract. Finish it to take another.':available?'Work available · Repeat this job as often as demand allows.':'Employer orders temporarily filled. Demand replenishes throughout the hour; refresh to check.',a);
  if(data.mode==='board'&&j.onsite)el('p','Visit the foreman to accept work and borrow tools.',a);
  else if(!working){btn(b,'Accept with own tools',()=>send('acceptNpc',{id:j.id,loan:false}),!available);if(j.loan)btn(b,'Accept & borrow tool',()=>send('acceptNpc',{id:j.id,loan:true}),!available)}
 }
 if(data.mode==='board')for(const j of data.postings){const a=article(p,j.title,j.description,j.employer+' · '+data.boards[j.town]?.name+' · '+(j.kind==='task'?cash(j.reward)+' reserved':'Recruitment')),b=actions(a);waypoint(b,j.town);
 if(j.kind==='task')btn(b,'Accept task',()=>confirmDo('Accept this one-time task?', 'acceptTask',{id:j.id}));else{const msg=field(a,'Application message','textarea');btn(a,'Apply',()=>send('apply',{id:j.id,message:msg.value}))}}
}
function marketWork(p){
 const F=MarketWorkFilters,rows=F.list(data.marketWork);
 el('h2','Market delivery work',p);
 el('p','Funded orders · Deliver 1–10 items at a time. Payment is issued in cash after verification. Agricultural goods require a license.',p);
 if(data.marketCash!==undefined&&data.marketCash!==null)el('p','Current cash balance: '+cash(data.marketCash),p).className='meta';
 const recent=F.list(data.marketHistory)[0];
 if(recent){
  const error=data.marketErrors?.[recent.delivery_id];
  const paid=recent.receipt&&Number(recent.paid_minor)>0;
  const status=paid?(recent.paid_to==='bank'?'Bank credit confirmed: ':'Cash payment confirmed: ')+cash(recent.paid_minor)+' · Receipt '+recent.receipt:recent.state==='rejected'?'Rejected — no payment':recent.state==='complete'?'Completed but payment not verified':'Awaiting '+(recent.state==='stock'?'stock verification':'payment');
  const detail=el('details',undefined,p);el('summary','Latest delivery — '+status,detail);
  const latest=article(detail,'Latest market delivery',recent.quantity+' × '+(window.FrontierLocale?.item(recent.item_id)??recent.item_id)+' — '+recent.employer,status);
  if(paid)el('p',(recent.paid_to==='bank'?'Bank':'Cash')+' balance after payment: '+cash(recent.balance_after),latest);
  if(error)el('p',error.stage+': '+error.reason,latest);
  if(!paid&&Number(recent.retry_seconds)>0&&['stock','payment'].includes(recent.state))el('p','Next retry in '+recent.retry_seconds+' seconds',latest);
  btn(actions(latest),'Refresh payment status',()=>send('refresh'));
 }
 if(data.marketIssue)el('p',data.marketIssue,p);
 const filters=el('div',undefined,p);filters.className='market-filters';
 function addFilter(key,title,opts){
  const values=[...opts];
  if(marketFilter[key]&&!values.some(x=>x[0]===marketFilter[key]))values.push([marketFilter[key],marketLabels[key]||marketFilter[key]]);
  const input=select(filters,title,[['','All '+title.toLowerCase()+'s'],...values]);
  input.value=marketFilter[key];input.onchange=()=>{
   marketFilter[key]=input.value;marketLabels[key]=input.options[input.selectedIndex].text;
   if(key==='region'){marketFilter.town='';marketFilter.merchant=''}
   if(key==='town')marketFilter.merchant='';
   render();
  };
 }
 addFilter('region','Region',F.options(rows,'region','region'));
 addFilter('town','Town',F.options(F.matching(rows,{region:marketFilter.region}),'town','townName'));
 addFilter('merchant','Employer',F.options(F.matching(rows,{region:marketFilter.region,town:marketFilter.town}),'merchant','employer'));
 const filterActions=actions(p);btn(filterActions,'Clear filters',()=>{marketFilter={region:'',town:'',merchant:''};marketLabels={};render()});
 const filtered=F.matching(rows,marketFilter),groups=F.groups(filtered);
 el('p',groups.length+' employers · '+filtered.length+' open orders'+(filtered.length<rows.length?' ('+rows.length+' total)':''),p).className='meta';
 for(const g of groups){
  const a=article(p,g.employer,g.region+' · '+g.town,g.depotName+' · '+g.orders+' open '+(g.orders===1?'order':'orders'));
  a.className='market-employer';
  const top=actions(a);waypoint(top,g.depot);
  if(!g.near)el('p','Travel to the marked depot to submit.',a).className='meta';
  const details=el('details',undefined,a);details.open=openMarketEmployer===g.merchant;details.ontoggle=()=>{if(details.open)openMarketEmployer=g.merchant;else if(openMarketEmployer===g.merchant)openMarketEmployer=''};
  el('summary','View '+g.items.length+' product '+(g.items.length===1?'order':'orders'),details);
  for(const item of g.items){
   const section=el('div',undefined,details);section.className='market-product';
   const name=window.FrontierLocale?.item(item.item)??item.item.replace(/^farm_/,'').replace(/_/g,' ');
   el('h3',name.charAt(0).toUpperCase()+name.slice(1),section);
   el('p',item.total+' units requested across '+item.rows.length+' '+(item.rows.length===1?'order':'orders')+' · '+cash(item.quote)+' per unit · '+item.owned+' in satchel',section).className='meta';
   const max=F.maxBatch(item),controls=el('div',undefined,section);controls.className='market-delivery';
   const n=field(controls,'Delivery quantity','number');n.min='1';n.max=String(Math.max(1,max));n.value=String(Math.max(1,max));n.disabled=max<1||!g.near||pending;
   const submit=btn(controls,'Submit delivery',()=>{
    const quantity=Number(n.value),r=F.choose(item,quantity);
    if(!r){$('status').textContent='Choose a valid quantity within one open order.';return}
    send('marketDeliver',{id:r.id,quantity,quote:Number(r.quote)})
   },!g.near||max<1);
   const payout=el('span',max>0?cash(Math.max(1,max)*item.quote)+' total':'No goods in satchel',controls);payout.className='meta';
   n.oninput=()=>{const q=Number(n.value),valid=Number.isInteger(q)&&q>=1&&q<=max;submit.disabled=pending||!g.near||!valid;payout.textContent=valid?cash(q*item.quote)+' total':'Choose 1–'+max};
  }
 }
 if(!filtered.length)el('p',rows.length?'No orders match your filters. Clear filters to see all work.':'No currently available market delivery work. Refresh to check.',p);
 const history=el('details',undefined,p);history.className='market-history';history.open=marketHistoryOpen;history.ontoggle=()=>{marketHistoryOpen=history.open};
 el('summary','Recent market deliveries ('+(data.marketHistory||[]).length+')',history);
 for(const j of data.marketHistory||[]){
  const paid=j.receipt&&Number(j.paid_minor)>0,error=data.marketErrors?.[j.delivery_id];
  const state=paid?(j.paid_to==='bank'?'Bank credit confirmed':'Cash payment confirmed')+(j.claimed_at?' · Received':''):j.state==='complete'?'Completed · payment unverified':j.state==='stock'?'Stock verification':j.state==='payment'?'Payment pending':j.state;
  const a=article(history,j.employer+' — '+j.quantity+' × '+(window.FrontierLocale?.item(j.item_id)??j.item_id),state+' · '+(paid?cash(j.paid_minor)+(j.paid_to==='bank'?' credited to bank':' paid in cash'):cash(Number(j.quantity)*Number(j.unit_minor))+' expected')+(j.receipt?' · Receipt '+j.receipt:''),'Delivery '+j.delivery_id);
  if(error)el('p',error.stage+': '+error.reason,a);
 }
}
function mine(p){for(const j of data.mine){const isDelivery=j.kind==='npc'&&['active','loaning'].includes(j.state);const a=isDelivery?delivery(p,j):article(p,j.title,j.description,(stateLabel[j.state]||j.state)+' · '+cash(j.reward)+' cash'+(j.receipt?' · Receipt '+j.receipt:'')),b=actions(a);
 if(j.kind==='npc'){if(!isDelivery)waypoint(b,j.employer);}
 else if(j.town)waypoint(b,j.town);
 if(j.kind==='task'&&j.state==='active')btn(b,'Submit completed task',()=>confirmDo('Submit for employer review?','submitTask',{id:j.id}));
 if(!isDelivery&&['active','loaning'].includes(j.state))cancelJob(b,j);
 }}
function history(p){
 el('h2','Contract history',p);
 el('p','Completed and cancelled contracts. Previously issued bank payments remain unchanged.',p);
 for(const j of data.history||[]){
  const paid=j.state==='paid';
  const amount=paid?'Paid '+cash(j.reward)+(j.paid_to==='cash'?' in cash':j.paid_to==='bank'?' to bank':''):'No payment';
  const a=article(p,j.title,j.description,(stateLabel[j.state]||j.state)+' · '+(j.employerName||j.employer)+' · '+amount);
  if(j.created)el('p','Contract opened '+new Date(Number(j.created)*1000).toLocaleDateString(),a);
  if(j.receipt)el('p','Receipt '+j.receipt,a);
 }
 if(!data.historyCount)el('p','No finished or cancelled contracts yet.',p);
 if(data.historyPages>1){
  const b=actions(p);btn(b,'Previous',()=>send('historyPage',{page:data.historyPage-1}),data.historyPage<=1);
  el('span','Page '+data.historyPage+' / '+data.historyPages,b);
  btn(b,'Next',()=>send('historyPage',{page:data.historyPage+1}),data.historyPage>=data.historyPages);
 }
}
function manage(p){const a=article(p,'Create advertisement','Recruitment or a funded, one-time task. The employer reviews submitted tasks; no automatic facility permissions are granted.');
 const type=select(a,'Type',[['recruitment','Recruitment'],['task','One-time task']]),title=field(a,'Title'),desc=field(a,'Description / work location and requirements','textarea'),town=select(a,'Nearest town',Object.entries(data.boards).map(([k,v])=>[k,v.name])),reward=field(a,'Reward in dollars (tasks only)','number');
 btn(a,'Publish',()=>{const cents=Math.round(Number(reward.value)*100);if(type.value==='task'&&!data.canFund){$('status').textContent='Company withdraw permission required.';return}send('post',{kind:type.value,title:title.value,description:desc.value,town:town.value,reward:cents})});
 for(const j of data.companyJobs){const c=article(p,j.title,j.description,j.kind+' · '+j.state+' · '+cash(j.reward)+(j.worker_name?' · '+j.worker_name:'')),b=actions(c);if(j.state==='open')btn(b,'Cancel posting',()=>confirmDo('Cancel unaccepted posting?','cancel',{id:j.id}));if(j.state==='submitted')btn(b,'Approve & pay',()=>confirmDo('Confirm completed work and release reserved pay?','approve',{id:j.id}));}
}
function applications(p){for(const a of data.applications){const x=article(p,a.name+' — '+a.title,a.message,a.state+(a.online?' · Player ID '+a.online:' · Offline')),b=actions(x);if(a.state==='pending'){btn(b,'Mark contacted',()=>send('application',{id:a.posting,character:a.character_id,decision:'contacted'}));btn(b,'Decline',()=>send('application',{id:a.posting,character:a.character_id,decision:'declined'}))}}el('p','Use the existing Business employee invitation workflow to hire applicants.',p)}
function render(){if(!data)return;
 try {const p=$('content'),n=$('tabs');p.replaceChildren();n.replaceChildren();$('title').textContent=data.mode==='manage'?data.company.name+' employment':data.mode==='board'?data.boards[data.place].name:data.mode==='employer'?data.employers[data.place].name:'My work contracts';
 const personal=[['employment','My employment'],['companyWork','My workplace assignments'],['employers','Find an employer'],['mine','Other active jobs ('+data.mine.length+')'],['marketWork','Market deliveries'],['employmentHistory','Employment history'],['history','Other job history']];
 const tabs=data.mode==='manage'?[['manage','Advertisements'],['applications','Applications'],...personal]:data.mode==='personal'?personal:[['employers',data.mode==='employer'?'Available positions':'Find an employer'],['board','Other available work'],...personal.filter(t=>t[0]!=='employers')];
 if(!tabs.some(t=>t[0]===tab))tab=tabs[0][0];for(const [heading,items] of window.FrontierWorkspace.group(tabs,[['Your current work',['employment','companyWork','mine','marketWork']],['Find work',['employers','board']],['Recruitment',['manage','applications']],['Past work',['employmentHistory','history']]])){const block=el('div',undefined,n);block.className='fw-nav-section';el('div',heading,block).className='fw-nav-label';for(const [id,t] of items){const b=btn(block,t,()=>{tab=id;render()});b.dataset.fwKey=id;if(id===tab)b.className='active'}}
 ({employment,companyWork,employers,employmentHistory,board,mine,marketWork,history,manage,applications})[tab](p);if(!p.children.length)el('p',tab==='mine'?'You have no active jobs.':'No entries yet.',p)
 }catch(e){console.error('[frontier_jobs] Render failed',e);const p=$('content');p.replaceChildren();el('p','Unable to display this tab. Refresh or clear filters below.',p);btn(p,'Reset filters and reload view',()=>{marketFilter={region:'',town:'',merchant:''};marketLabels={};tab='';send('refresh')});$('status').textContent='Employment display error: '+String(e.message||e)}
}
function close(){unlock();document.body.hidden=true;post('close').catch(()=>{})}
$('close').onclick=close;$('refresh').onclick=()=>send('refresh');
$('clearRoute').onclick=()=>post('clearRoute').then(r=>{$('status').textContent=r.ok?'Employment route cleared.':'Unable to clear route.'});
document.addEventListener('keydown',e=>{if(e.key==='Escape')close()});
window.addEventListener('message',e=>{const d=e.data;if(d.type==='view'){if(!data||data.ticket!==d.data.ticket){tab='';selectedEmployer='';openMarketEmployer='';openDemand.clear();employerType='all'}data=d.data;for(const k of ['jobs','postings','mine','history','companyJobs','applications','marketWork','marketHistory'])data[k]=MarketWorkFilters.list(data[k]);unlock();document.body.hidden=false;render()}else if(d.type==='notice'){unlock();$('status').textContent=d.message;render()}else if(d.type==='close'){unlock();document.body.hidden=true;data=null}});

}
