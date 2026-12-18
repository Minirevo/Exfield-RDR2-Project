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
 const specialty=data.specialty?.data,st=$('specialtyOrders');st.replaceChildren();
 $('specialtyStatus').textContent=data.specialty?.issue|| (specialty?list(specialty.usage).map(r=>r.region+' '+r.category+': '+r.units+'/'+(specialty.caps?.[r.category]?.units||'?')+' purchases, '+money(r.spend)).join(' · ')||'No regional specialty demand used today.':'Specialty data unavailable');
 for(const r of list(specialty?.orders))row(st,[r.company,r.region,r.item_id+(Number(r.quantity)>1?' × '+r.quantity:''),money(r.amount),r.profile||'—',r.state,r.issue||'—']);
 if(!st.children.length){const tr=el('tr'),td=el('td','empty','No specialty listings yet.');td.colSpan=7;tr.append(td);st.append(tr)}
 const matching=$('companyMatching');matching.replaceChildren();
 for(const r of list(v?.companyMatching))row(matching,[name(r.buyer),goods(r.item),number(r.remaining),r.reason||'Unknown',time(r.at),r.id]);
 if(!matching.children.length){const tr=el('tr'),td=el('td','empty','No player matching attempts yet.');td.colSpan=6;tr.append(td);matching.append(tr)}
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

const pages={performance:['Performance monitor','Live instrumented database calls, scheduler delay and recovery queues.'],testing:['Player management','Select a loaded character and manage their state.'],overview:['Economic overview','Real money, stock and supply at a glance.'],shops:['Shops & prices','Physical inventory, current prices and procurement.'],supply:['Supply & employment','Manufacturing, delivery progress and player work.'],money:['Money & funding','Ledger movements and protected wallet balances.'],business:['NPC businesses','Registry, balances and lifetime cash flows.'],regions:['Regional projections','Indicative regional simulation, not physical stock or actual shop prices.']};
let page='testing',trendProduct='';
const list=v=>Array.isArray(v)?v:[];
const finite=v=>v!==null&&v!==undefined&&Number.isFinite(Number(v));
const delta=n=>Number(n)===0?'No change':(n>0?'+':'−')+money(Math.abs(n));
function showPage(next){
 if(!pages[next])return;
 page=next;document.querySelector('.clock-panel').hidden=page==='testing'||page==='performance';
 for(const n of document.querySelectorAll('[data-view]'))n.hidden=n.dataset.view!==page;
 for(const b of document.querySelectorAll('[data-page]')){const active=b.dataset.page===page;b.classList.toggle('active',active);b.setAttribute('aria-current',active?'page':'false')}
 $('pageTitle').textContent=pages[page][0];$('pageDescription').textContent=pages[page][1];
 document.querySelector('main').scrollTop=0;
 if(page==='performance'&&visible)post('refresh',{page});
}
function stockItems(v){return entries(v?.shops).flatMap(([,shop])=>entries(shop.items).map(([id,item])=>({...item,key:shop.merchant+':'+id,shop:shop.name})))}
function statusLine(parent,title,detail,tone,amount){
 const line=el('div','status-line'),text=el('div','status-text');text.append(el('strong','',title),el('small','',detail));line.append(text,el('span','signal '+tone,amount));parent.append(line);
}
function summary(){
 const l=data.ledger,f=data.funding?.data,r=data.retail?.data,s=data.supply?.data;
 const items=stockItems(r),history=list(data.retail?.history),last=history[history.length-1],prev=history[history.length-2],today=list(l?.days).find(d=>d.day===l?.today);
 const critical=items.filter(i=>i.urgent),low=items.filter(i=>!i.urgent&&Number(i.stock)<=Number(i.minimum)),pending=list(s?.orders);
 const errors=Object.entries({...s?.worker?.deliveries,...s?.claimErrors}).filter(([,e])=>e&&e.stage!=='rejected');
 $('overviewMetrics').replaceChildren(metric('Total recorded money',money(l?.total),'All accounts including escrow'),metric('Private-sector money',money(l?.private),'Characters and player companies'),metric('NPC wallet balances',money(f?.merchantBalance),'Available NPC capital'),metric('Reserved funds',money(l?.escrow),'Trade and retail escrow'),metric('Stock alerts',r?number(critical.length+low.length):'—',r?critical.length+' critical · '+low.length+' low':'Unavailable'),metric('Outstanding procurement',s?number(pending.length)+(pending.length>=50?'+':''):'—','Funding, open and refund requests in view'));
 const a=$('attention');a.replaceChildren();
 if(!r||!s)statusLine(a,'Market data incomplete','Check resources and refresh.','warn','Unavailable');
 if(data.retail?.issue||data.supply?.issue)statusLine(a,'Market update delayed','Check server diagnostics.','warn','Stale');
 for(const i of [...critical,...low])statusLine(a,i.shop+' · '+i.name,number(i.stock)+' / '+number(i.target)+' available · '+number(i.incoming)+' incoming',i.urgent?'bad':'warn',i.urgent?'Critical':'Low');
 if(errors.length||s?.worker?.issue)statusLine(a,'Delivery processing issue',errors.length+' recorded retry issues; see dispatch history.','bad','Check');
 if(f?.pending>0)statusLine(a,'Funding intents pending',number(f.pending)+' pending ledger intents.','warn','Pending');
 if(!a.children.length)statusLine(a,'No active stock or worker alerts','Based on the current snapshot.','good','Healthy');
 const m=$('movements');m.replaceChildren();
 if(!last||!prev)empty(m,'Waiting for two recorded market ticks.');
 else{
  const moves=items.map(i=>({i,a:last.items?.[i.key]?.price,b:prev.items?.[i.key]?.price})).filter(x=>finite(x.a)&&finite(x.b)).sort((a,b)=>Math.abs(b.a-b.b)-Math.abs(a.a-a.b));
  for(const x of moves){const d=x.a-x.b;statusLine(m,x.i.shop+' · '+x.i.name,money(x.b)+' → '+money(x.a),d>0?'warn':d<0?'good':'neutral',delta(d))}
  if(!moves.length)empty(m,'No comparable products.');
 }
 $('todayFlow').replaceChildren(metric('Issued',money(l?(today?.issued??0):null),'New ledger credits'),metric('Removed',money(l?(today?.removed??0):null),'Money sinks'),metric('Net creation',money(l?Number(today?.issued||0)-Number(today?.removed||0):null),'Issued minus removed'),metric('Transferred',money(l?(today?.transferred??0):null),'Movement of existing money'));
 $('liveStatus').textContent=data.ready?(data.clock?.rate>1?'Accelerated test · real transactions':'Live economy'):'Market unavailable';
 $('lastUpdate').textContent='Server snapshot: '+time(data.serverTime);
 trend(items,history);
}
function svgEl(tag,attrs,txt){const e=document.createElementNS('http://www.w3.org/2000/svg',tag);for(const [k,v] of Object.entries(attrs))e.setAttribute(k,String(v));if(txt!==undefined)e.textContent=txt;return e}
function plot(parent,points,key,format,target){
 parent.replaceChildren();const values=points.filter(p=>finite(p[key])).map(p=>Number(p[key]));
 if(!values.length){empty(parent,'Waiting for recorded ticks.');return}
 const min=key==='stock'?0:Math.max(0,Math.min(...values)-2),max=Math.max(min+1,...values,key==='stock'&&finite(target)?Number(target):0)+(key==='price'?2:0);
 const W=420,H=168,L=51,R=12,T=12,B=28,x=i=>L+(W-L-R)*(points.length===1?.5:i/(points.length-1)),y=n=>T+(H-T-B)*(max-n)/(max-min);
 const svg=svgEl('svg',{viewBox:'0 0 '+W+' '+H,role:'img','aria-label':key+' over recorded market ticks'});
 for(let i=0;i<=3;i++){const n=min+(max-min)*i/3;svg.append(svgEl('line',{x1:L,y1:y(n),x2:W-R,y2:y(n),class:'gridline'}),svgEl('text',{x:L-6,y:y(n)+4,'text-anchor':'end',class:'axislabel'},format(Math.round(n))))}
 if(key==='stock'&&finite(target))svg.append(svgEl('line',{x1:L,y1:y(Number(target)),x2:W-R,y2:y(Number(target)),class:'targetline'}));
 let seg=[];function flush(){if(seg.length>1)svg.append(svgEl('polyline',{points:seg.join(' '),class:key+'-line'}));seg=[]}
 points.forEach((p,i)=>{if(!finite(p[key])){flush();return}if(i>0&&p.mode!==points[i-1].mode)flush();seg.push(x(i)+','+y(Number(p[key])))});flush();
 points.forEach((p,i)=>{if(!finite(p[key]))return;const c=svgEl('circle',{cx:x(i),cy:y(Number(p[key])),r:i===points.length-1?3.5:1.6,class:key+'-dot'});c.append(svgEl('title',{},p.label+' · '+format(p[key])));svg.append(c)});
 svg.append(svgEl('text',{x:L,y:H-7,class:'axislabel'},points[0].label),svgEl('text',{x:W-R,y:H-7,'text-anchor':'end',class:'axislabel'},points.length>1?points[points.length-1].label:''));parent.append(svg);
}
function trend(items,history){
 const select=$('trendProduct');select.replaceChildren();
 if(!items.some(i=>i.key===trendProduct))trendProduct=items[0]?.key||'';
 for(const i of items){const o=el('option','',i.shop+' · '+i.name);o.value=i.key;o.selected=i.key===trendProduct;select.append(o)}
 const current=items.find(i=>i.key===trendProduct);
 const points=history.map(p=>{const cycle=String(p.cycle||''),test=cycle.startsWith('t:');return {...p.items?.[trendProduct],mode:test?cycle.split(':').slice(0,2).join(':'):'normal',label:test?'T'+cycle.split(':').pop():new Date(Number(p.at)*1000).toLocaleTimeString('en-GB',{hour:'2-digit',minute:'2-digit'})}});
 const prev=points[points.length-2],last=points[points.length-1];
 $('trendSummary').replaceChildren(metric('Current price',money(current?.price),last&&prev&&finite(last.price)&&finite(prev.price)?delta(last.price-prev.price)+' since last tick':'No previous tick'),metric('Physical inventory',current?number(current.stock)+' / '+number(current.target):'—',last&&prev&&finite(last.stock)&&finite(prev.stock)?(last.stock-prev.stock>0?'+':'')+number(last.stock-prev.stock)+' since last tick':'Dashed line = target'),metric('Current procurement bid',money(current?.wholesale),'New orders only'));
 plot($('priceTrend'),points,'price',money);plot($('stockTrend'),points,'stock',number,current?.target);
 $('trendNote').textContent=points.length+' recorded ticks (max 97). Equal spacing represents recorded ticks, not wall time. T = accelerated tick. Breaks separate clock sessions. History starts at Market startup, survives menu closing, and resets on Market restart.';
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
function perfTable(parent,headers,rows){
 const t=el('table'),head=el('thead'),tr=el('tr');headers.forEach(h=>tr.append(el('th','',h)));head.append(tr);t.append(head);
 const body=el('tbody');rows.forEach(r=>row(body,r));t.append(body);parent.replaceChildren(t);
 if(!rows.length)parent.append(el('p','footnote','No samples yet.'));
}
function performance(v){
 if(!v){$('perfTime').textContent='Unavailable';return}
 $('perfTime').textContent='Snapshot: '+time(v.at);
 const rows=Object.entries(v.resources||{}).sort((a,b)=>b[1].queries-a[1].queries);
 const sum=k=>rows.reduce((n,[,r])=>n+Number(r[k]||0),0);
 const entity=v.entities||{},drift=v.drift||{};
 $('perfMetrics').replaceChildren(
  metric('Online players',number(v.players),'Connected sessions'),
  metric('Database calls / 60 s',number(sum('queries')),'Instrumented resources'),
  metric('Database errors / 60 s',number(sum('errors')),'Await exceptions'),
  metric('Active database calls',number(sum('inFlight')),'Current driver waits'),
  metric('Scheduler delay p95',drift.p95==null?'—':drift.p95+' ms','500 ms sampling interval'),
  metric('Network entities',[entity.peds,entity.vehicles,entity.objects].map(x=>x??'—').join(' / '),'Peds / vehicles / objects · not local NPCs'));
 perfTable($('perfResources'),['Resource','Calls / 60 s','Avg ms','p95 ms (upper bound)','Max ms','Slow ≥500 ms','Errors','Active','Cache hits (total)','Lua memory MB'],rows.map(([name,r])=>[name,r.queries,r.average,r.p95,r.max,r.slow,r.errors,r.inFlight,r.cacheHits,r.memoryKB==null?'—':(r.memoryKB/1024).toFixed(1)]));
 const slow=rows.flatMap(([name,r])=>Object.values(r.slowOps||{}).map(x=>({...x,resource:name}))).sort((a,b)=>b.ms-a.ms).slice(0,20);
 perfTable($('perfSlow'),['Resource','Operation / table','Count','Total wait ms','Max ms'],slow.map(r=>[r.resource,r.shape,r.count,r.ms,r.max]));
 const work=Object.entries(v.work||{}).flatMap(([name,r])=>Object.entries(r).map(([k,val])=>[name,k,String(val)]));
 perfTable($('perfWork'),['Resource','Metric','Value'],work);
}
function render(){
 const issue=[data.marketIssue,data.ledgerIssue,data.funding?.issue,data.retail?.issue,data.supply?.issue].filter(Boolean).join(' · ');$('issue').hidden=!issue;$('issue').textContent=issue;
 renderTesting();
 try{ledger();funding();retail();supply();markets();clock();summary()}catch(err){console.error('[frontier_admin] Market rendering failed',err);$('issue').hidden=false;$('issue').textContent='Market display unavailable; testing tools remain accessible.'}
}
window.addEventListener('message',e=>{
 if(e.data?.type==='overview'){
  try{data=e.data.data||{};render();setVisible(true)}
  catch(err){console.error('[frontier_admin] Render failed:',err);setVisible(false);data=null;post('close')}
 }
 if(e.data?.type==='performance'&&visible)performance(e.data.data);
 if(e.data?.type==='close'){testPending=false;clearTimeout(testTimer);setVisible(false);data=null;speedPending=false;clearTimeout(speedTimeout);$('clockMessage').textContent=''}
 if(e.data?.type==='speedResult'&&visible){speedPending=false;clearTimeout(speedTimeout);$('clockMessage').textContent=e.data.message;if(data)clock()}
 if(e.data?.type==='testResult'&&visible){testPending=false;clearTimeout(testTimer);$('testingResult').textContent=e.data.message;renderTesting()}
 if(e.data?.type==='issue'&&visible){$('issue').hidden=false;$('issue').textContent=e.data.message}
});
for(const b of document.querySelectorAll('[data-page]'))b.onclick=()=>showPage(b.dataset.page);
for(const b of document.querySelectorAll('[data-go]'))b.onclick=()=>showPage(b.dataset.go);
$('trendProduct').onchange=e=>{trendProduct=e.target.value;if(data)trend(stockItems(data.retail?.data),list(data.retail?.history))};
$('region').addEventListener('change',e=>{selected=e.target.value;if(data)markets()});
$('close').onclick=()=>post('close');$('refresh').onclick=()=>post('refresh',{page});
document.addEventListener('keydown',e=>{if(visible&&e.key==='Escape'){e.preventDefault();post('close')}});
for(const b of document.querySelectorAll('[data-speed]'))b.onclick=()=>{
 if(!visible||!data||speedPending)return;
 const rate=Number(b.dataset.speed);speedPending=true;$('clockMessage').textContent='Applying server clock…';clock();
 post('marketSpeed',{rate});speedTimeout=setTimeout(()=>{speedPending=false;if(visible&&data){$('clockMessage').textContent='No clock response. Refresh and retry.';clock()}},8000)
};
setInterval(()=>{if(!visible)return;if(page==='performance'){post('refresh',{page});return}if(data?.clock?.rate>1||++refreshCycles>=6){refreshCycles=0;post('refresh')}},5000);

let testPending=false,testTimer=null,selectedItem='';
function renderItems(){
 const items=Object.values(data?.testing?.items||{}),search=$('itemSearch').value.trim().toLowerCase(),select=$('testItem');
 const old=select.value||selectedItem;select.replaceChildren();
 const matched=items.filter(i=>[i.id,i.name,i.category].some(v=>(window.FrontierLocale?.matches(v,search)??String(v||'').toLowerCase().includes(search))));
 for(const i of matched)select.append(new Option(i.name+' · '+i.id,i.id));
 if(matched.some(i=>i.id===old))select.value=old;
 selectedItem=select.value;$('itemCount').textContent=matched.length+' / '+items.length;
 $('giveItem').disabled=testPending||!data?.testing?.allowed||!select.value;
}
let targetChoice='';
function targetRow(){return Object.values(data?.testing?.players||{}).find(p=>String(p.id)===targetChoice)}
function renderTesting(){
 const v=data?.testing||{},list=$('adminTarget'),players=Object.values(v.players||{});
 if(!players.some(p=>String(p.id)===targetChoice))targetChoice=String(v.self||players[0]?.id||'');
 list.replaceChildren(...players.map(p=>new Option(p.name+' (#'+p.id+')'+(p.id===v.self?' · you':''),String(p.id))));
 list.value=targetChoice;const t=targetRow(),self=t?.id===v.self;
 $('targetInfo').textContent=t?'All changes apply to '+t.name+' (#'+t.id+').':'No loaded character selected.';
 $('testingPermission').textContent=v.allowed?'Testing permission active. All grants are logged.':'Testing requires frontier.admin.testing ACE.';
 $('teleportPermission').textContent=v.teleport?'Authorised':'Requires teleport ACE';
 $('godState').textContent=t?.god?'Enabled':'Disabled';
 $('testCash').textContent=self?money(v.balances?.cash):'—';$('testBank').textContent=self?money(v.balances?.bank):'—';
 $('godOn').disabled=testPending||!v.allowed||!t||t.god===true;$('godOff').disabled=testPending||!v.allowed||!t||t.god!==true;
 for(const id of ['giveMoney','removeMoney'])$(id).disabled=testPending||!v.allowed||!t;
 for(const id of ['tpCoords','goPlayer','bringPlayer'])$(id).disabled=testPending||!v.teleport||!t;
 $('tpMarker').disabled=testPending||!v.teleport||!self;
 for(const id of ['removeItem','licenseGrant','licenseRevoke','injurePlayer','removeWound','healPlayer','wantedSet','custodyRelease','medGrant','medRevoke','lawGrant','lawRevoke'])$(id).disabled=testPending||!v.allowed||!t;
 renderItems();
}
function testAction(action,payload={}){
 if(testPending||!visible)return;
 const target=targetRow();if(!target)return;
 testPending=true;$('testingResult').textContent='Submitting…';renderTesting();
 post('testAction',{action,...payload,target:target.id,character:target.character});
 testTimer=setTimeout(()=>{testPending=false;if(visible){$('testingResult').textContent='No confirmation. Check chat and balance before retrying.';renderTesting();post('refresh')}},8000)
}
$('godOn').onclick=()=>testAction('god',{enabled:true});$('godOff').onclick=()=>testAction('god',{enabled:false});
$('teleportForm').onsubmit=e=>{e.preventDefault();testAction('coords',{x:$('tpX').value,y:$('tpY').value,z:$('tpZ').value})};
$('tpMarker').onclick=()=>testAction('marker');
function adjust(kind){if($('testAmount').reportValidity())testAction('money',{kind,account:$('testAccount').value,amount:$('testAmount').value})}
$('giveMoney').onclick=()=>adjust('credit');$('removeMoney').onclick=()=>adjust('debit');
$('itemSearch').oninput=renderItems;$('testItem').onchange=()=>{selectedItem=$('testItem').value};
$('giveItem').onclick=()=>{if($('testQuantity').reportValidity())testAction('item',{item:$('testItem').value,quantity:$('testQuantity').value})};

$('adminTarget').onchange=()=>{targetChoice=$('adminTarget').value;renderTesting()};
$('removeItem').onclick=()=>{if($('testQuantity').reportValidity())testAction('item',{item:$('testItem').value,quantity:$('testQuantity').value,remove:true})};
$('goPlayer').onclick=()=>testAction('goto');$('bringPlayer').onclick=()=>testAction('bring');
for(const [id,enabled] of [['licenseGrant',true],['licenseRevoke',false]])$(id).onclick=()=>testAction('license',{category:$('adminLicense').value,company:$('adminCompany').value.trim(),enabled});
$('injurePlayer').onclick=()=>testAction('medical',{mode:'add',region:$('adminRegion').value,kind:$('adminInjury').value,raw:Number($('adminSeverity').value)});
$('removeWound').onclick=()=>testAction('medical',{mode:'remove',region:$('adminRegion').value});
$('healPlayer').onclick=()=>testAction('medical',{mode:'reset'});
$('wantedSet').onclick=()=>testAction('law',{mode:'wanted',level:Number($('adminWanted').value)});
$('custodyRelease').onclick=()=>testAction('law',{mode:'release'});
$('medGrant').onclick=()=>testAction('medical',{mode:'membership',kind:'on'});$('medRevoke').onclick=()=>testAction('medical',{mode:'membership',kind:'off'});
$('lawGrant').onclick=()=>testAction('law',{mode:'appoint',department:$('adminDept').value,rank:Number($('adminRank').value)});
$('lawRevoke').onclick=()=>testAction('law',{mode:'revoke'});

showPage('testing');
