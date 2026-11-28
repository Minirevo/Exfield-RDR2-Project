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
function post(name){return fetch('https://'+GetParentResourceName()+'/'+name,{method:'POST',headers:{'Content-Type':'application/json'},body:'{}'}).catch(()=>{})}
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
  row(journal,[profile?.name||r.owner_id,money(r.amount_minor),r.state,r.receipt||'—',time(Number(r.created))])
 }
 for(const [parent,n,msg] of [[pop,6,'Population funding unavailable.'],[journal,5,v?'No funding entries yet.':'Funding journal unavailable.']]){
  if(!parent.children.length){const tr=el('tr'),td=el('td','empty',msg);td.colSpan=n;tr.append(td);parent.append(tr)}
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
function render(){
 const issue=[data.marketIssue,data.ledgerIssue,data.funding?.issue].filter(Boolean).join(' · ');$('issue').hidden=!issue;$('issue').textContent=issue;
 ledger();funding();markets();
}
window.addEventListener('message',e=>{
 if(e.data?.type==='overview'){
  try{data=e.data.data||{};render();setVisible(true)}
  catch(err){console.error('[frontier_admin] Render failed:',err);setVisible(false);data=null;post('close')}
 }
 if(e.data?.type==='close'){setVisible(false);data=null}
 if(e.data?.type==='issue'&&visible){$('issue').hidden=false;$('issue').textContent=e.data.message}
});
$('region').addEventListener('change',e=>{selected=e.target.value;if(data)markets()});
$('close').onclick=()=>post('close');$('refresh').onclick=()=>post('refresh');
document.addEventListener('keydown',e=>{if(visible&&e.key==='Escape'){e.preventDefault();post('close')}});
setInterval(()=>{if(visible)post('refresh')},30000);
