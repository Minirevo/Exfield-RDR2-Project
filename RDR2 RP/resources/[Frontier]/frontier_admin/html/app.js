'use strict';
const $=id=>document.getElementById(id);
let data=null,selected='',visible=false;
function setVisible(show){
 visible=show;
 document.body.classList.toggle('menu-open',show);
 document.body.hidden=!show;
 document.body.style.display=show?'block':'none';
 $('app').hidden=!show;
}
setVisible(false);
const money=n=>Number.isFinite(Number(n))&&n!==null&&n!==undefined?new Intl.NumberFormat('en-US',{style:'currency',currency:'USD'}).format(Number(n)/100):'—';
const number=n=>Number.isFinite(Number(n))&&n!==null&&n!==undefined?Number(n).toLocaleString('en-US',{maximumFractionDigits:2}):'—';
const time=n=>n?new Date(n*1000).toLocaleString():'Unavailable';
const entries=o=>Object.entries(o||{}).sort((a,b)=>String(a[1].name||a[0]).localeCompare(String(b[1].name||b[0])));
function el(tag,cls,txt){const e=document.createElement(tag);if(cls)e.className=cls;if(txt!==undefined)e.textContent=txt;return e}
function post(name,payload={}){return fetch('https://'+GetParentResourceName()+'/'+name,{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(payload)}).catch(()=>{})}
function empty(parent,msg){parent.replaceChildren(el('div','empty',msg))}
function row(parent,values){const tr=el('tr');values.forEach(v=>tr.append(el('td','',v)));parent.append(tr)}
function metric(label,value,hint){const m=el('div','metric');m.append(el('div','label',label),el('div','value',value),el('div','hint',hint));return m}
function ledger(){
 const l=data.ledger,days=Array.isArray(l?.days)?l.days:[],today=days.find(d=>d.day===l?.today);
 $('ledgerTime').textContent=l?'Last read: '+time(l.asOf)+(data.ledgerIssue?' · stale':''):'Not available';
 $('metrics').replaceChildren(
  metric('Total recorded USD',money(l?.total),'All accounts, including escrow'),
  metric('Character + company balances',money(l?.private),'Private-sector accounts'),
  metric('Trade escrow',money(l?.escrow),'Reserved contract funds'),
  metric('Issued today',money(l?(today?.issued??0):null),'Gross credit operations · UTC'),
  metric('Removed today',money(l?(today?.removed??0):null),'Gross debit operations · UTC'),
  metric('Transferred today',money(l?(today?.transferred??0):null),'All transfers, counted once'));
 const chart=$('ledgerChart');chart.replaceChildren();
 if(!l||!days.length)empty(chart,l?'No recorded ledger activity in this period.':'Ledger data unavailable.');
 else{
  const max=Math.max(1,...days.flatMap(d=>[d.issued,d.removed,d.transferred]));
  const h=el('div','daily');['Date','Issued','Removed','Transferred'].forEach(x=>h.append(el('div','head',x)));chart.append(h);
  for(const d of days){const r=el('div','daily');r.append(el('span','',d.day));for(const [k,c] of [['issued',''],['removed','out'],['transferred','transfer']]){const box=el('div','cell '+c),i=el('i');i.style.width=Math.max(0,Math.min(100,d[k]/max*100))+'%';box.append(i,el('span','',money(d[k])));r.append(box)}chart.append(r)}
 }
 const a=$('accounts');a.replaceChildren();
 if(Array.isArray(l?.accounts)&&l.accounts.length){const table=el('table'),thead=el('thead'),tr=el('tr');['Account owner','Type','Accounts','Balance'].forEach(x=>tr.append(el('th','',x)));thead.append(tr);table.append(thead);const tb=el('tbody');for(const x of l.accounts)row(tb,[x.owner,x.kind,number(x.count),money(x.balance)]);table.append(tb);a.append(table)}
}
function funding(){
 const v=data.funding?.data,issue=data.funding?.issue;
 $('fundingTime').textContent=v?'Last read: '+time(v.asOf)+(issue?' · stale':v.enabled?' · grants enabled':' · new grants paused'):'Not available';
 $('fundingMetrics').replaceChildren(
  metric('Population reserves',money(v?.populationBalance),'Protected regional wallets'),
  metric('NPC capital balances',money(v?.merchantBalance),'Protected business wallets'),
  metric('Market funding today',money(v?.issuedToday),'Actual ledger credits · UTC'),
  metric('Lifetime market funding',money(v?.issued),'Actual funding since Phase 2'),
  metric('Hourly budget ceiling',money(v?.hourly),'Across configured regions'),
  metric('Population reserve cap',money(v?.cap),'Pending intents: '+number(v?.pending)));
 const pop=$('populationFunding'),journal=$('fundingJournal');pop.replaceChildren();journal.replaceChildren();
 for(const [,r] of entries(v?.regions))row(pop,[r.name,money(r.balance),money(r.hourly),money(r.cap),money(r.today),money(r.outflow)]);
 for(const r of Array.isArray(v?.recent)?v.recent:[]){
  const profile=(r.owner_type==='market_population'?v.regions:v.merchants)?.[r.owner_id];
  row(journal,[profile?.name||r.owner_id,money(r.amount_minor),r.state+(String(r.request_key||'').startsWith('market:test:')?' · TEST':''),r.receipt||'—',time(Number(r.created))])
 }
 for(const [parent,n,msg] of [[pop,6,'Population funding unavailable.'],[journal,5,v?'No funding entries yet.':'Funding journal unavailable.']]){
  if(!parent.children.length){const tr=el('tr'),td=el('td','empty',msg);td.colSpan=n;tr.append(td);parent.append(tr)}
 }
}
function procurementStatus(o){
 if(o.state==='open'&&o.active_contract){
  if(o.delivery_state==='stock')return 'Assigned · reserving stock';
  if(o.delivery_state==='payment')return 'Assigned · payment pending';
  return 'Assigned · awaiting delivery';
 }
 if(o.state==='refund')return 'Refund pending';
 if(o.state==='closed')return 'Closed';
 return o.state+(o.last_error?' · '+o.last_error:'');
}
function retail(){
 const v=data.retail?.data;
 $('retailTime').textContent=v?'Last read: '+time(v.asOf)+(data.retail?.issue?' · stale':''):'Unavailable';
 const stock=$('realStock'),orders=$('retailOrders'),req=$('procurement'),inputs=$('inputPrices');
 stock.replaceChildren();orders.replaceChildren();req.replaceChildren();inputs.replaceChildren();
 for(const r of Array.isArray(v?.inputPrices)?v.inputPrices:[])row(inputs,[r.merchant,r.item,money(r.base),money(r.quote),money(r.cap),r.ratio==null?'—':(Number(r.ratio)*100).toFixed(0)+'%']);
 if(!inputs.children.length){const tr=el('tr'),td=el('td','empty','Input prices unavailable.');td.colSpan=6;tr.append(td);inputs.append(tr)}
 const names={};
 for(const [,shop] of entries(v?.shops)){names[shop.merchant]=shop.name;for(const [,item] of entries(shop.items))row(stock,[shop.name,item.name,number(item.stock)+' / '+number(item.target),number(item.incoming)+' / '+number(item.committed),item.demand?((Number(item.stock)/Number(item.demand)/4).toFixed(1)+'h'+(item.urgent?' · CRITICAL':'')).replace('0.0h','0h'):'—',number(item.minimum),item.demandFactor==null?'—':Math.round(Number(item.demandFactor)*100)+'% · '+number(item.plannedDemand)+'/tick',money(item.price)+' (base '+money(item.priceBase)+')',money(item.wholesale)+' / '+money(item.importCap)])}
 for(const o of Array.isArray(v?.orders)?v.orders:[]){
  let lines=[];try{lines=typeof o.lines==='string'?JSON.parse(o.lines):o.lines||[]}catch{}
  row(orders,[names[o.merchant]||o.merchant,o.payer_type+(String(o.cycle_key||'').startsWith('t:')?' · TEST':''),lines.map(l=>l.quantity+' × '+l.id+(l.unitMinor!==undefined?' @ '+money(l.unitMinor):'')).join(', '),money(o.amount),o.state,o.receipt||'—'])
 }
 for(const o of Array.isArray(v?.requests)?v.requests:[])row(req,[names[o.merchant]||o.merchant,o.item_id,number(o.settled_quantity)+' / '+number(o.quantity),money(o.quote_minor??o.price_minor)+' / '+money(o.price_minor),procurementStatus(o),o.id]);
 for(const [p,msg] of [[stock,'Real stock unavailable.'],[orders,v?'No retail purchases yet.':'Retail unavailable.'],[req,v?'No procurement requests yet.':'Procurement unavailable.']]){
  if(!p.children.length){const tr=el('tr'),td=el('td','empty',msg);td.colSpan=p===stock?9:6;tr.append(td);p.append(tr)}
 }
}
function supply(){
 const v=data.supply?.data;
 $('supplyTime').textContent=v?'Last read: '+time(v.asOf)+(data.supply?.issue?' · stale':''):'Unavailable';
 const p=$('producerStock'),o=$('supplyOrders'),d=$('supplyDeliveries'),j=$('manufactureJournal'),w=$('marketJobs');
 for(const parent of [p,o,d,j,w])parent.replaceChildren();
 const name=id=>data.market?.merchants?.[id]?.name|| (id==='market_external'?'External imports':id);
 const goods=id=>data.market?.products?.[id]?.name||id;
 const counts=obj=>Object.entries(obj||{}).map(([id,n])=>goods(id)+' × '+number(n)).join(', ')||'Empty';
 for(const [,m] of entries(v?.producers))row(p,[m.name,m.recipe,goods(m.output),number(m.capacity)+' / h',number(m.reserve)+' / '+number(m.target),counts(m.stock)]);
 for(const r of Array.isArray(v?.orders)?v.orders:[]){
  const min=Number(r.ticks||0)*15,age=Math.floor(min/60)+'h '+(min%60)+'m';
  row(o,[name(r.buyer_id),goods(r.item_id),number(r.remaining),age,procurementStatus(r),r.id])
 }
 for(const r of Array.isArray(v?.deliveries)?v.deliveries:[]){
  const e=v?.claimErrors?.[r.delivery_id]||v?.worker?.deliveries?.[r.delivery_id];
  const state=r.claimed_at?'Received':r.state==='complete'?'Paid · awaiting collection':r.state==='stock'?'Reserving stock':r.state==='payment'?'Payment / settlement':r.state;
  const retry=(r.state==='stock'||r.state==='payment')&&Number(r.retry_seconds)>0?'Next retry in '+number(r.retry_seconds)+'s':'';
  row(d,[name(r.supplier),name(r.buyer_id),r.source_kind,goods(r.item_id)+' × '+number(r.quantity),money(Number(r.quantity)*Number(r.unit_minor)),state,[e?e.stage+': '+e.reason:'',retry].filter(Boolean).join(' · ')||'—',r.delivery_id])
 }
 $('deliveryWorker').textContent=v?.worker?(v.worker.issue?'Worker error: '+v.worker.issue:'Delivery worker last poll: '+time(v.worker.lastRun)+(Number.isFinite(v.databaseOffset)?' · DB offset '+number(v.databaseOffset/60)+' min':'')):'Delivery worker diagnostics unavailable';
 for(const r of Array.isArray(v?.jobs)?v.jobs:[])row(w,[r.worker,name(r.merchant),goods(r.item_id)+' × '+number(r.quantity),money(Number(r.quantity)*Number(r.unit_minor)),r.claimed_at?'Received':r.state==='complete'?'Paid · awaiting collection':r.state,r.delivery_id]);
 for(const r of Array.isArray(v?.manufacture)?v.manufacture:[]){
  let input={};try{input=typeof r.inputs_json==='string'?JSON.parse(r.inputs_json):r.inputs_json||{}}catch{}
  row(j,[name(r.merchant),r.recipe,counts(input),goods(r.item_id)+' × '+number(r.quantity),number(r.batches),r.state])
 }
 for(const [parent,n,msg] of [[p,6,'Manufacturers unavailable.'],[o,6,'No outstanding procurement.'],[d,8,'No NPC deliveries yet.'],[j,6,'No production batches yet.'],[w,6,'No market employment deliveries yet.']]){
  if(!parent.children.length){const tr=el('tr'),td=el('td','empty',v?msg:'Supply data unavailable.');td.colSpan=n;tr.append(td);parent.append(tr)}
 }
}
function markets(){
 const m=data.market,regions=entries(m?.regions);
 $('marketTime').textContent=m?'Snapshot: '+time(m.created)+(data.marketIssue?' · stale':''):'Not available';
 if(!regions.some(([id])=>id===selected))selected=regions[0]?.[0]||'';
 $('regions').replaceChildren();$('region').replaceChildren();
 for(const [id,r] of regions){
  const option=el('option','',r.name);option.value=id;option.selected=id===selected;$('region').append(option);
  const b=el('button','region'+(id===selected?' selected':''));b.type='button';b.onclick=()=>{selected=id;markets()};
  const top=el('div','top');top.append(el('span','',r.name),el('span','',number(r.availability)+'%'));const bar=el('div','bar'),i=el('i',r.availability<50?'low':'');i.style.width=Math.max(0,Math.min(100,r.availability))+'%';bar.append(i);b.append(top,el('small','',r.focus),el('small','',number(r.population)+' population weight'),bar);$('regions').append(b);
 }
 if(!regions.length)empty($('regions'),'Waiting for the first market snapshot.');
 const r=m?.regions?.[selected];$('regionTitle').textContent=r?r.name+' · commodity projections':'Commodity projections';
 const tb=$('commodities');tb.replaceChildren();
 if(r){for(const [id,p] of entries(m.products)){const x=r.items[id];if(x)row(tb,[p.name,number(x.shadowStock)+' / '+number(x.target),number(x.demand),number(x.offers),number(x.requests),money(x.price)])}}
 else{const tr=el('tr'),td=el('td','empty','No regional data available.');td.colSpan=6;tr.append(td);tb.append(tr)}
 const mt=$('merchants');mt.replaceChildren();
 for(const [id,v] of entries(m?.merchants)){const names=ids=>(ids||[]).map(id=>m.products[id]?.name||id).join(', ');const f=data.funding?.data?.merchants?.[id];row(mt,[v.name,m.regions[v.region]?.name||v.region,v.kind,(v.inputs?.length?names(v.inputs)+' → ':'')+names(v.products),money(f?.balance),money(f?.funding),money(f?.inflow),money(f?.outflow)])}
 if(!m){const tr=el('tr'),td=el('td','empty','Registry unavailable.');td.colSpan=8;tr.append(td);mt.append(tr)}
}
let speedPending=false,speedTimeout=null,refreshCycles=0;
function clock(){
 const c=data.clock||{},rate=c.rate||1,active=rate>1;
 $('clockState').textContent=active?'TEST MODE · '+rate+'×':'Normal time · 1×';
 $('clockElapsed').textContent=active?'Simulated: '+Math.floor((c.elapsed||0)/3600)+'h '+Math.floor(((c.elapsed||0)%3600)/60)+'m · '+number(c.ticks)+' ticks':'Normal market tick: 15 min';
 $('clockNext').textContent=active?'Next tick: ~'+number(c.nextTick)+'s · funding: ~'+number(c.nextFunding)+'s':'Funding: hourly UTC';
 $('clockHelp').textContent=active?'Test projections are temporary. Real pilot stock, purchases, contracts and wallet changes persist when normal time resumes.':c.enabled?'Test speeds are available. Real pilot transactions persist; use only on a disposable test server.':'Disabled. Set frontier_market_testmode 1 in server.cfg on a private test server.';
 for(const b of document.querySelectorAll('[data-speed]')){
  const r=Number(b.dataset.speed);b.classList.toggle('selected',r===rate);b.disabled=speedPending||(r!==1&&!c.enabled)||r===rate;
 }
}
function render(){
 const issue=[data.marketIssue,data.ledgerIssue,data.funding?.issue,data.retail?.issue,data.supply?.issue].filter(Boolean).join(' · ');$('issue').hidden=!issue;$('issue').textContent=issue;
 ledger();funding();retail();supply();markets();clock();
}
window.addEventListener('message',e=>{
 if(e.data?.type==='overview'){
  try{data=e.data.data||{};render();setVisible(true)}
  catch(err){console.error('[frontier_admin] Render failed:',err);setVisible(false);data=null;post('close')}
 }
 if(e.data?.type==='close'){setVisible(false);data=null;speedPending=false;clearTimeout(speedTimeout);$('clockMessage').textContent=''}
 if(e.data?.type==='speedResult'&&visible){speedPending=false;clearTimeout(speedTimeout);$('clockMessage').textContent=e.data.message;if(data)clock()}
 if(e.data?.type==='issue'&&visible){$('issue').hidden=false;$('issue').textContent=e.data.message}
});
$('region').addEventListener('change',e=>{selected=e.target.value;if(data)markets()});
$('close').onclick=()=>post('close');$('refresh').onclick=()=>post('refresh');
document.addEventListener('keydown',e=>{if(visible&&e.key==='Escape'){e.preventDefault();post('close')}});
for(const b of document.querySelectorAll('[data-speed]'))b.onclick=()=>{
 if(!visible||!data||speedPending)return;
 const rate=Number(b.dataset.speed);speedPending=true;$('clockMessage').textContent='Applying server clock…';clock();
 post('marketSpeed',{rate});speedTimeout=setTimeout(()=>{speedPending=false;if(visible&&data){$('clockMessage').textContent='No clock response. Refresh and retry.';clock()}},8000)
};
setInterval(()=>{if(visible&&(data?.clock?.rate>1||++refreshCycles>=6)){refreshCycles=0;post('refresh')}},5000);
