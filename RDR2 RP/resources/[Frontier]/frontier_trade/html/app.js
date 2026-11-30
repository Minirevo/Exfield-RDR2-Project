'use strict';
const byId = (id) => document.getElementById(id);
let state;
const rows = (value) => Object.values(value || {});
const types = { active: 'Aktiv', expired: 'Abgelaufen', cancelled: 'Storniert', closed: 'Abgeschlossen',
    stock: 'Warenprüfung', payment: 'Zahlung ausstehend', complete: 'Abgerechnet', rejected: 'Abgelehnt' };
async function nui(action, data = {}) {
    const response = await fetch('https://' + GetParentResourceName() + '/' + action, {
        method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(data),
    });
    return response.json();
}
function status(message) { byId('status').textContent = message; }
async function submit(action, args) {
    try {
        const reply = await nui('action', { action, args });
        status(reply.ok ? 'Anfrage weitergeleitet. Ergebnis im Spielchat; danach aktualisieren.' : 'Ungültige Eingabe.');
    } catch { status('Der Handel ist momentan nicht erreichbar.'); }
}
function button(label, handler) {
    const node = document.createElement('button');
    node.type = 'button';
    node.textContent = label;
    node.addEventListener('click', handler);
    return node;
}
function record(list, text) {
    const node = document.createElement('article');
    node.textContent = text;
    list.append(node);
    return node;
}
function render() {
    if (!state) return;
    renderExchange();
    const filter = byId('filter').value;
    const offers = byId('offers'), sales = byId('sales');
    offers.replaceChildren(); sales.replaceChildren();
    const name = (id) => state.products[id] || id;
    const market = byId('requests'), contracts = byId('contracts'), deliveries = byId('deliveries'), prices = byId('prices');
    market.replaceChildren(); contracts.replaceChildren(); deliveries.replaceChildren(); prices.replaceChildren();
    for (const row of rows(state.offers)) {
        if (filter && filter !== row.item_id) continue;
        const labels = { stock: 'Warenprüfung', open: 'Offen', return: 'Rückgabe läuft', closed: 'Abgeschlossen', rejected: 'Abgelehnt' };
        const node = record(offers, name(row.item_id) + ' × ' + row.available + ' | ' + row.unit_minor + ' Cent | ' + labels[row.state] + ' ');
        if (Number(row.buyable)) {
            const count = document.createElement('input');
            count.type = 'number'; count.min = '1'; count.max = String(row.available); count.value = '1';
            count.setAttribute('aria-label','Kaufmenge');
            node.append(count,button('Kaufen',() => {
                if (!count.checkValidity()) { count.reportValidity(); return; }
                submit('buy',[row.id,count.value]);
            }));
        }
        if (Number(row.cancellable)) node.append(button('Angebot stornieren',() => submit('cancelOffer',[row.id])));
    }
    for (const row of rows(state.sales)) {
        const node = record(sales,name(row.item_id) + ' × ' + row.quantity + ' | ' +
            (row.claimed_at ? 'Abgeholt' : row.state === 'reverse' ? 'Warenrückgabe' : types[row.state]) + ' ');
        if (Number(row.claimable)) node.append(button('Kauf abholen',() => submit('claimSale',[row.id])));
    }
    for (const row of rows(state.requests)) {
        if (filter && filter !== row.item_id) continue;
        const node = record(market, name(row.item_id) + ' × ' + row.remaining + ' | ' + row.price_minor + ' Cent maximal | Frist: ' + (row.bid_deadline?FrontierTime.format(row.bid_deadline):'wird vorbereitet') + ' | Bestes Gebot: ' + (row.best_bid??'—') + ' ');
        if (Number(row.available)) {
 const bid=document.createElement('input');bid.type='number';bid.min='1';bid.max=String(row.price_minor);bid.value=String(Math.max(1,Math.min(Number(row.price_minor),row.best_bid==null?Number(row.price_minor):Number(row.best_bid)-1)));bid.setAttribute('aria-label','Gebot in Cent je Stück');
 node.append(bid,button('Gebot abgeben',()=>{if(bid.reportValidity())submit('accept',[row.id,bid.value])}));
}
        if (Number(row.cancellable)) node.append(button('Stornieren', () => submit('cancel', [row.id])));
    }
    for (const row of rows(state.contracts)) {
        const node = record(contracts, name(row.item_id) + ' | ' + types[row.state] + ' | Offen: ' + row.remaining + ' | Frist ' + FrontierTime.format(row.due_at) + ' ');
        if (Number(row.cancellable)) node.append(button('Vertrag stornieren', () => submit('cancelContract', [row.id])));
        if (Number(row.deliverable)) {
            const count = document.createElement('input');
            count.type = 'number'; count.min = '1'; count.max = String(row.remaining); count.value = '1';
            count.setAttribute('aria-label', 'Liefermenge');
            node.append(count, button('Liefern', () => {
                if (!count.checkValidity()) { count.reportValidity(); return; }
                submit('deliver', [row.id, count.value]);
            }));
        }
    }
    for (const row of rows(state.deliveries)) {
        const node = record(deliveries, name(row.item_id) + ' × ' + row.quantity + ' | ' + (row.claimed_at ? 'Abgeholt' : types[row.state]) + ' ');
        if (Number(row.claimable)) node.append(button('Abholen', () => submit('claim', [row.id])));
    }
    for (const row of rows(state.prices)) {
        if (filter && filter !== row.item_id) continue;
        record(prices, name(row.item_id) + ' | ' + row.price_minor + ' Cent | ' + FrontierTime.format(row.quoted_at));
    }
    for (const node of [market, contracts, deliveries, prices, offers, sales]) if (!node.childElementCount) record(node, 'Keine Einträge.');
}
window.addEventListener('message', ({ data: event }) => {
    if (event?.type === 'close') { document.body.hidden = true; state = null; byId('exchangeResult').textContent=''; return; }
    if (event?.type === 'status') { status(event.message); return; }
    if (event?.type === 'exchangeResult') { byId('exchangeResult').textContent = event.message; refresh(); return; }
    if (event?.type !== 'snapshot') return;
    const oldFilter = byId('filter').value;
    state = event.data;
    const options = (values) => Object.entries(values).map(([id,label]) => new Option(label,id));
    byId('market').replaceChildren(...options(state.markets));
    byId('market').value = state.market;
    byId('product').replaceChildren(...options(state.products));
    byId('filter').replaceChildren(new Option('Alle Waren',''),...options(state.products));
    if (oldFilter && state.products[oldFilter]) byId('filter').value = oldFilter;
    document.body.hidden = false;
    status(state.available ? '' : 'Marktdaten sind momentan unvollständig.');
    render();
    if(event.depot){showTradePage('exchange');byId('exchangeResult').textContent='Trading depot: '+event.depot;}
});
const close = () => nui('close').catch(() => status('Schließen fehlgeschlagen.'));
const refresh = () => nui('refresh', { market: byId('market').value }).catch(() => status('Aktualisieren fehlgeschlagen.'));
byId('close').addEventListener('click',close);
byId('refresh').addEventListener('click',refresh);
byId('market').addEventListener('change',refresh);
byId('filter').addEventListener('change',render);
document.addEventListener('keydown',(event) => { if (event.key === 'Escape' && !document.body.hidden) close(); });
byId('create').addEventListener('submit',(event) => {
    event.preventDefault();
    const args = [byId('market').value,byId('product').value,byId('quantity').value,byId('price').value];
    args.push(byId('price').value,byId('bidHours').value);
    submit('create',args);
});
byId('sell').addEventListener('click',() => {
    if (!byId('quantity').reportValidity() || !byId('price').reportValidity()) return;
    submit('sell',[byId('market').value,byId('product').value,byId('quantity').value,byId('price').value]);
});
nui('ready').catch(() => {});

byId('propertyMarket').addEventListener('click',()=>nui('propertyMarket').catch(()=>status('Grundstücksmarkt nicht erreichbar.')));

let tradePage='market';
function showTradePage(page){tradePage=page;for(const panel of document.querySelectorAll('[data-page]'))panel.hidden=panel.dataset.page!==page;for(const b of document.querySelectorAll('[data-trade]'))b.setAttribute('aria-pressed',String(b.dataset.trade===page));document.querySelector('.trade-pages').scrollTop=0}
for(const b of document.querySelectorAll('[data-trade]'))b.addEventListener('click',()=>showTradePage(b.dataset.trade));showTradePage(tradePage);

const dollars=n=>'$'+(Number(n)/100).toFixed(2);
let exchangeItem='',exchangeWagon='';
function renderExchange(){
 const e=state.exchange,select=byId('exchangeProduct'),wagon=byId('exchangeWagon'),summary=byId('exchangeSummary'),buys=byId('exchangeBuys'),sells=byId('exchangeSells'),history=byId('exchangeHistory'),receipts=byId('exchangeReceipts');
 for(const n of [select,wagon,summary,buys,sells,history,receipts])n.replaceChildren();
 if(!e){record(summary,'Exchange not available.');return}
 const wagons=rows(e.wagons);if(!wagons.some(w=>w.id===exchangeWagon))exchangeWagon='';
 wagon.append(new Option('Personal satchel · personal bank','',false,!exchangeWagon));for(const w of wagons)wagon.append(new Option(w.name+' · '+w.ownerType+' bank',w.id,false,w.id===exchangeWagon));
 const products=Object.entries(e.products||{}).sort((a,b)=>a[1].name.localeCompare(b[1].name));
 if(!products.some(([id])=>id===exchangeItem))exchangeItem=products.find(([id])=>id==='bread')?.[0]||products[0]?.[0]||'';
 for(const [id,p] of products)select.append(new Option(p.name,id,false,id===exchangeItem));
 const offers=rows(e.offers).filter(o=>o.item===exchangeItem);
 const sources=offers.filter(o=>o.kind==='buy'||o.kind==='company_offer').sort((a,b)=>a.price-b.price);
 const buyers=[...offers.filter(o=>o.kind==='export'),...rows(e.requests).filter(o=>o.item===exchangeItem)].sort((a,b)=>b.price-a.price);
 const best=sources.find(o=>Number(o.quantity)>0),bid=buyers[0];
 const selected=wagons.find(w=>w.id===exchangeWagon);
 const licensed=selected?selected.licensed===true:e.licensed===true;
 const companies=rows(e.commerceCompanies).map(c=>c.name);
 const hint=selected?(selected.ownerType==='company'?'Company':'Personal')+' wagon · '+(licensed?'Commerce licence active':'Commerce licence not detected'):e.licensed?'Personal Commerce licence active':'Personal Commerce licence not detected';
 record(summary,(e.issue||'Real available inventory and funded requests')+' · '+hint);
 const metrics=document.createElement('div');metrics.className='exchange-metrics';summary.append(metrics);
 for(const [label,value] of [['Lowest available purchase',best?dollars(best.price)+' / unit':'No stock'],['Highest buyer quote',bid?dollars(bid.price)+' / unit':'No buyer'],['Quoted gross spread',best&&bid?dollars(Number(bid.price)-Number(best.price))+' / unit':'Unavailable']]){
  const card=document.createElement('div');card.className='exchange-metric';const title=document.createElement('small'),val=document.createElement('strong');title.textContent=label;val.textContent=value;card.append(title,val);metrics.append(card);
 }
 if(best&&bid)record(summary,'Indicative spread only; no reservation, travel costs or eligibility guaranteed.');
 if(!selected&&!e.licensed&&companies.length)record(summary,'Licensed company: '+companies.join(', ')+'. Bring its stationary authorised company wagon to the depot, refresh and select it under Cargo. Company licences do not cover your personal satchel.');
 if(!e.businessReady)record(summary,'Business service unavailable; licences cannot be verified.');
 if(!licensed&&!companies.length&&e.businessReady)record(summary,'Check Personal → Personal licenses at the registry; refresh after the licence purchase is complete.');
 function line(parent,o){
  const n=record(parent,o.name+' · '+o.region+' | '+dollars(o.price)+' / unit | '+(o.kind==='export'?'Standing export offer':o.quantity+' units'));
  if(o.point)n.append(button('Mark depot',()=>nui('exchangeWaypoint',o.point)));
  if(o.kind==='company_offer'){n.append(document.createTextNode(' · Company wholesale offer · reputation '+o.reputation+'/100 · purchase via Business/Trade sales offers'));return}
  if(o.kind==='buy'||o.kind==='export'){
   // Never hide purchase controls based on a cached licence result.
   // Actual permission is checked again on the server at checkout.
   const qty=document.createElement('input');qty.type='number';qty.min='1';qty.max=String(o.kind==='export'?500:Math.max(1,Math.min(500,Number(o.quantity))));qty.value='1';qty.setAttribute('aria-label','Quantity');
   const total=document.createElement('span');const update=()=>{total.textContent=' '+dollars(Number(qty.value)*Number(o.price))};qty.oninput=update;update();
   const purchase=button(o.kind==='buy'?'Buy at depot':'Export at harbour',()=>{
    if(qty.reportValidity()){
     byId('exchangeResult').textContent='Submitting order — server will verify licence, location and stock.';
     submit('exchangeOrder',[o.kind,o.merchant,o.item,qty.value,String(o.price),...(exchangeWagon?[exchangeWagon]:[])]);
    }
   });
   const unavailable=o.kind==='buy'&&Number(o.quantity)<1;
   purchase.disabled=unavailable;qty.disabled=unavailable;
   n.append(qty,total,purchase);
   if(unavailable)n.append(document.createTextNode(' · Out of stock'));
   else if(o.kind==='buy'&&!licensed)n.append(document.createTextNode(' · Commerce licence must be verified at checkout'));
   if(selected&&((o.kind==='buy'&&!selected.canBuy)||(o.kind==='export'&&!selected.canExport)))n.append(document.createTextNode(' · Check wagon permissions'));
  }else n.append(document.createTextNode(' · Funded demand; submit a bid in the Market tab.'));
 }
 sources.forEach(o=>line(buys,o));buyers.forEach(o=>line(sells,o));
 if(!sources.length)record(buys,'No wholesale sources.');if(!buyers.length)record(sells,'No known buyers.');
 const points=rows(e.history).map(p=>({at:p.at,cycle:p.cycle,...p.items?.[exchangeItem]}));
 const vals=points.flatMap(p=>[p.ask,p.bid]).filter(v=>v!=null&&Number.isFinite(Number(v))).map(Number);
 if(vals.length){
  const NS='http://www.w3.org/2000/svg',s=document.createElementNS(NS,'svg');s.setAttribute('viewBox','0 0 580 150');s.setAttribute('class','exchange-chart');const lo=Math.max(0,Math.min(...vals)-1),hi=Math.max(lo+1,Math.max(...vals)+1);
  const x=i=>48+520*(points.length===1?.5:i/(points.length-1)),y=v=>12+112*(hi-v)/(hi-lo);
  function node(tag,attrs,text){const n=document.createElementNS(NS,tag);for(const [k,v] of Object.entries(attrs))n.setAttribute(k,v);if(text!==undefined)n.textContent=text;s.append(n);return n}
  for(let i=0;i<4;i++){const v=Math.round(lo+(hi-lo)*i/3);node('line',{x1:48,x2:568,y1:y(v),y2:y(v),stroke:'#555'});node('text',{x:42,y:y(v)+4,'text-anchor':'end',fill:'currentColor','font-size':11},dollars(v))}
  for(const [key,color] of [['ask','#77b6d3'],['bid','#dfba77']]){
   let seg=[];const flush=()=>{if(seg.length>1)node('polyline',{points:seg.join(' '),fill:'none',stroke:color,'stroke-width':2});seg=[]};
   points.forEach((p,i)=>{if(p[key]==null){flush();return}seg.push(x(i)+','+y(p[key]));node('circle',{cx:x(i),cy:y(p[key]),r:2,fill:color})});flush()
  }
  history.append(s);record(history,'Blue: cheapest available wholesale source · Gold: highest funded domestic/export bid · '+points.length+' recorded ticks (persisted)');
 }else record(history,'Waiting for recorded prices.');
 for(const o of rows(e.orders))record(receipts,o.direction+' '+o.quantity+' × '+o.item_id+' | '+dollars(o.amount)+' | '+o.state+(o.receipt?' · receipt '+o.receipt:'')+(o.issue?' · '+o.issue:''));
 if(!receipts.children.length)record(receipts,'No counter transactions.');
}
byId('exchangeProduct').onchange=()=>{exchangeItem=byId('exchangeProduct').value;if(state)renderExchange()};

byId('exchangeWagon').onchange=()=>{exchangeWagon=byId('exchangeWagon').value;if(state)renderExchange()};
