'use strict';
const byId = (id) => document.getElementById(id);
let state;
const rows = (value) => Object.values(value || {});
const types = { active: 'Active', expired: 'Expired', cancelled: 'Cancelled', closed: 'Closed',
    stock: 'Stock verification', payment: 'Payment pending', complete: 'Settled', rejected: 'Rejected' };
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
        status(reply.ok ? 'Request sent. Check the game chat, then refresh.' : 'Invalid input.');
    } catch { status('Trade is currently unavailable.'); }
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
function tradeEntry(parent,title,subtitle,price){
 const node=record(parent,'');const grid=document.createElement('div');grid.className='trade-entry';
 const info=document.createElement('div'),h=document.createElement('h3'),p=document.createElement('p');h.textContent=title;p.textContent=subtitle;info.append(h,p);
 const value=document.createElement('strong');value.className='trade-price';value.textContent=price||'';
 const controls=document.createElement('div');controls.className='entry-actions';grid.append(info,value,controls);node.append(grid);
 return {node,grid,controls};
}
function detail(grid,label,message){const d=document.createElement('details'),s=document.createElement('summary'),p=document.createElement('p');s.textContent=label;p.textContent=message;d.append(s,p);grid.append(d);return d}
function updateOrderTotal(){const q=Number(byId('quantity').value),p=Number(byId('price').value);byId('orderTotal').textContent=q>0&&p>0?'Total value: '+dollars(q*p):'Enter quantity and unit price.'}
function render() {
    if (!state) return;
    renderExchange();
    const filter = byId('filter').value;
    const offers = byId('offers'), sales = byId('sales');
    offers.replaceChildren(); sales.replaceChildren();
    const name = (id) => state.products[id] || window.FrontierLocale?.item(id) || id;
    const market = byId('requests'), contracts = byId('contracts'), deliveries = byId('deliveries'), prices = byId('prices');
    market.replaceChildren(); contracts.replaceChildren(); deliveries.replaceChildren(); prices.replaceChildren();
    for (const row of rows(state.offers)) {
        if (filter && filter !== row.item_id) continue;
        const labels = { stock: 'Stock verification', open: 'Open', return: 'Return pending', closed: 'Closed', rejected: 'Rejected' };
        const {controls:node} = tradeEntry(offers,name(row.item_id),row.available+' available · '+(labels[row.state]||row.state),dollars(row.unit_minor)+' / unit');
        if (Number(row.buyable)) {
            const count = document.createElement('input');
            count.type = 'number'; count.min = '1'; count.max = String(row.available); count.value = '1';
            count.setAttribute('aria-label','Purchase quantity');
            node.append(count,button('Buy',() => {
                if (!count.checkValidity()) { count.reportValidity(); return; }
                submit('buy',[row.id,count.value]);
            }));
        }
        if (Number(row.cancellable)) node.append(button('Cancel offer',() => submit('cancelOffer',[row.id])));
    }
    for (const row of rows(state.sales)) {
        const node = record(sales,name(row.item_id) + ' × ' + row.quantity + ' | ' +
            (row.claimed_at ? 'Collected' : row.state === 'reverse' ? 'Returned goods' : types[row.state]) + ' ');
        if (Number(row.claimable)) node.append(button('Collect purchase',() => submit('claimSale',[row.id])));
    }
    for (const row of rows(state.requests)) {
        if (filter && filter !== row.item_id) continue;
        const {controls:node,grid} = tradeEntry(market,name(row.item_id),row.remaining+' requested · Bid closes '+(row.bid_deadline?FrontierTime.format(row.bid_deadline):'pending'),dollars(row.price_minor)+' max / unit');
        if(row.best_bid!=null)detail(grid,'Current best bid',dollars(row.best_bid)+' per unit');
        if (Number(row.available)) {
 const bid=document.createElement('input');bid.type='number';bid.min='1';bid.max=String(row.price_minor);bid.value=String(Math.max(1,Math.min(Number(row.price_minor),row.best_bid==null?Number(row.price_minor):Number(row.best_bid)-1)));bid.setAttribute('aria-label','Bid in cents per unit');
 node.append(bid,button('Place bid',()=>{if(bid.reportValidity())submit('accept',[row.id,bid.value])}));
}
        if (Number(row.cancellable)) node.append(button('Cancel', () => submit('cancel', [row.id])));
    }
    for (const row of rows(state.contracts)) {
        const {controls:node} = tradeEntry(contracts,name(row.item_id),(types[row.state]||row.state)+' · Due '+FrontierTime.format(row.due_at),row.remaining+' remaining');
        if (Number(row.cancellable)) node.append(button('Cancel contract', () => submit('cancelContract', [row.id])));
        if (Number(row.deliverable)) {
            const count = document.createElement('input');
            count.type = 'number'; count.min = '1'; count.max = String(row.remaining); count.value = '1';
            count.setAttribute('aria-label', 'Delivery quantity');
            node.append(count, button('Deliver', () => {
                if (!count.checkValidity()) { count.reportValidity(); return; }
                submit('deliver', [row.id, count.value]);
            }));
        }
    }
    for (const row of rows(state.deliveries)) {
        const node = record(deliveries, name(row.item_id) + ' × ' + row.quantity + ' | ' + (row.claimed_at ? 'Collected' : types[row.state]) + ' ');
        if (Number(row.claimable)) node.append(button('Collect', () => submit('claim', [row.id])));
    }
    for (const row of rows(state.prices)) {
        if (filter && filter !== row.item_id) continue;
        record(prices, name(row.item_id) + ' | ' + row.price_minor + ' cents | ' + FrontierTime.format(row.quoted_at));
    }
    for (const node of [market, contracts, deliveries, prices, offers, sales]) if (!node.childElementCount) record(node, 'No entries.');
}
window.addEventListener('message', ({ data: event }) => {
    if (event?.type === 'close') { document.body.hidden = true; state = null; byId('exchangeResult').textContent=''; showTradePage('buy'); return; }
    if (event?.type === 'status') { status(event.message); return; }
    if (event?.type === 'exchangeResult') { byId('exchangeResult').textContent = event.message; status(event.message); refresh(); return; }
    if (event?.type !== 'snapshot') return;
    const oldFilter = byId('filter').value,oldProduct=byId('product').value;
    state = event.data;
    const options = (values) => Object.entries(values).map(([id,label]) => new Option(label,id));
    byId('market').replaceChildren(...options(state.markets));
    byId('market').value = state.market;
    byId('product').replaceChildren(...options(state.products));
    if(oldProduct&&state.products[oldProduct])byId('product').value=oldProduct;
    byId('filter').replaceChildren(new Option('All products',''),...options(state.products));
    if (oldFilter && state.products[oldFilter]) byId('filter').value = oldFilter;
    document.body.hidden = false;
    if(!state.available)status('Market data is currently incomplete.');
    render();
    if(event.depot){showTradePage('buy');byId('exchangeResult').textContent='Trading depot: '+event.depot;}
});
const close = () => nui('close').catch(() => status('Unable to close.'));
const refresh = () => nui('refresh', { market: byId('market').value }).catch(() => status('Unable to refresh.'));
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

byId('propertyMarket').addEventListener('click',()=>nui('propertyMarket').catch(()=>status('Property market unavailable.')));

let tradePage='buy';
const pages={
 buy:['Wholesale market','Choose a product. Compare suppliers and buyers, mark the outdoor freight yard, or select a location to see its price history.'],
 sell:['Sell & export','Compare regional buyers, harbour exports and funded requests. Deliver to the selected counter.'],
 offers:['Player offers','Buy stock listed for sale by other traders. Collect purchased goods under Collections.'],
 bids:['Buyer requests','Bid on funded purchase orders. Winning a bid creates a delivery contract.'],
 create:['Post an order','Create a purchase request or offer your own goods for sale.'],
 contracts:['My contracts','Manage accepted delivery contracts and check outstanding quantities.'],
 collections:['Collections','Collect purchased goods and completed deliveries.'],
 prices:['Price history','Compare recorded wholesale purchase and buyer prices. Local market records are below.'],
 receipts:['Counter receipts','Your regional, depot and harbour transactions, including pending settlements.']
};
function showTradePage(page){
 if(!pages[page])page='buy';tradePage=page;
 for(const panel of document.querySelectorAll('[data-page]'))panel.hidden=panel.dataset.page!==page;
 for(const b of document.querySelectorAll('[data-trade]'))b.setAttribute('aria-pressed',String(b.dataset.trade===page));
 byId('pageTitle').textContent=pages[page][0];byId('pageHint').textContent=pages[page][1];
 byId('localFilters').hidden=!['offers','bids','create','prices','contracts','collections'].includes(page);
 byId('productFilterLabel').hidden=!['offers','bids','prices'].includes(page);
 byId('exchangeFilters').hidden=!['buy','sell','prices'].includes(page);
 byId('cargoLabel').hidden=page==='prices';
 byId('exchangeSummary').hidden=!['buy','sell'].includes(page);
 byId('exchangeResult').hidden=!['buy','sell'].includes(page);
 document.querySelector('.trade-pages').scrollTop=0;
}
for(const b of document.querySelectorAll('[data-trade]'))b.addEventListener('click',()=>{
 const was=tradePage;showTradePage(b.dataset.trade);
 if(state&&['buy','sell','prices'].includes(tradePage)){
  if(was!=='sell'&&tradePage==='sell'&&!exchangeWagon&&state.exchange?.owned&&!state.exchange.owned[exchangeItem]){
   exchangeItem=Object.keys(state.exchange.owned).find(id=>state.exchange.products?.[id]&&state.exchange.owned[id]>0)||exchangeItem;
  }
  renderExchange();
 }
});showTradePage(tradePage);

const dollars=n=>'$'+(Number(n)/100).toFixed(2);
let exchangeItem='',exchangeWagon='',historyMerchant='',historyName='';
byId('resetHistory').onclick=()=>{historyMerchant='';historyName='';if(state)renderExchange()};
function renderExchange(){
 const e=state.exchange,select=byId('exchangeProduct'),wagon=byId('exchangeWagon'),summary=byId('exchangeSummary'),buys=byId('exchangeBuys'),sells=byId('exchangeSells'),history=byId('exchangeHistory'),receipts=byId('exchangeReceipts');
 for(const n of [select,wagon,summary,buys,sells,history,receipts])n.replaceChildren();
 if(!e){record(summary,'Exchange not available.');return}
 const wagons=rows(e.wagons);if(!wagons.some(w=>w.id===exchangeWagon))exchangeWagon='';
 wagon.append(new Option('Personal satchel · personal bank','',false,!exchangeWagon));for(const w of wagons)wagon.append(new Option(w.name+' · '+w.ownerType+' bank',w.id,false,w.id===exchangeWagon));
 const owned=e.owned||{},personal=!exchangeWagon;const products=Object.entries(e.products||{}).sort((a,b)=>(tradePage==='sell'&&personal?(Number(owned[b[0]]||0)>0)-(Number(owned[a[0]]||0)>0):0)||a[1].name.localeCompare(b[1].name));
 if(!products.some(([id])=>id===exchangeItem))exchangeItem=(tradePage==='sell'&&personal?products.find(([id])=>Number(owned[id])>0)?.[0]:null)||products.find(([id])=>id==='bread')?.[0]||products[0]?.[0]||'';
 for(const [id,p] of products)select.append(new Option(p.name+(personal&&e.owned&&tradePage==='sell'?' · '+Number(owned[id]||0)+' owned':''),id,false,id===exchangeItem));
 const offers=rows(e.offers).filter(o=>o.item===exchangeItem);
 const sources=offers.filter(o=>o.kind==='buy'||o.kind==='company_offer').sort((a,b)=>a.price-b.price);
 const buyers=[...offers.filter(o=>o.kind==='export'),...rows(e.requests).filter(o=>o.item===exchangeItem)].sort((a,b)=>b.price-a.price);
 const best=sources.find(o=>Number(o.quantity)>0),bid=buyers[0];
 const selected=wagons.find(w=>w.id===exchangeWagon);
 const licensed=selected?selected.licensed===true:e.licensed===true;
 const companies=rows(e.commerceCompanies).map(c=>c.name);
 const hint=selected?(selected.ownerType==='company'?'Company':'Personal')+' wagon · '+(licensed?'Commerce licence active':'Commerce licence not detected'):e.licensed?'Personal Commerce licence active':'Personal Commerce licence not detected';
 const licence=document.createElement('p');licence.textContent=(e.issue?e.issue+' · ':'')+hint;summary.append(licence);
 const metrics=document.createElement('div');metrics.className='exchange-metrics';summary.append(metrics);
 for(const [label,value] of [['Lowest available purchase',best?dollars(best.price)+' / unit':'No stock'],['Highest buyer quote',bid?dollars(bid.price)+' / unit':'No buyer'],['Quoted gross spread',best&&bid?dollars(Number(bid.price)-Number(best.price))+' / unit':'Unavailable']]){
  const card=document.createElement('div');card.className='exchange-metric';const title=document.createElement('small'),val=document.createElement('strong');title.textContent=label;val.textContent=value;card.append(title,val);metrics.append(card);
 }
 if(best&&bid)detail(summary,'About quoted prices','Indicative spread only; no reservation, travel costs or eligibility guaranteed.');
 if(!selected&&!e.licensed&&companies.length)detail(summary,'Company licence available','Licensed company: '+companies.join(', ')+'. Bring its stationary authorised company wagon to the depot, refresh and select it under Pay / load using. Company licences do not cover your personal satchel.');
 if(!e.businessReady)record(summary,'Business service unavailable; licences cannot be verified.');
 if(!licensed&&!companies.length&&e.businessReady)summary.append(button('Open bank licences',()=>nui('licenseRegistry',{})));
 function line(parent,o){
  const {controls:n,grid}=tradeEntry(parent,o.name,o.region+' · '+(o.kind==='export'?(o.regional?'Regional buyer · '+o.quantity+' units wanted':'Standing harbour export'):o.quantity+' units'),dollars(o.price)+' / unit');
  n.append(button('Price trend',()=>{historyMerchant=o.merchant;historyName=o.name;byId('priceFold').open=true;renderExchange()}));if(o.point)n.append(button('Mark freight yard',()=>nui('exchangeWaypoint',o.point)));
  if(o.kind==='company_offer'){n.append(button('View player offers',()=>{byId('filter').value=exchangeItem;render();showTradePage('offers')}));detail(grid,'Company offer details','Reputation '+o.reputation+'/100. Purchase via player offers or Business.');return}
  if(o.kind==='buy'||o.kind==='export'){
   // Never hide purchase controls based on a cached licence result.
   // Actual permission is checked again on the server at checkout.
   const available=o.kind==='export'?Math.min(500,o.regional?Number(o.quantity):500,personal&&e.owned?Number(owned[o.item]||0):500,Math.floor(250000/Number(o.price))):Math.max(0,Math.min(500,Number(o.quantity),Math.floor(250000/Number(o.price))));
   const qty=document.createElement('input');qty.type='number';qty.min='1';qty.max=String(Math.max(1,available));qty.value='1';qty.setAttribute('aria-label','Quantity');
   const total=document.createElement('span');const update=()=>{total.textContent=' '+dollars(Number(qty.value)*Number(o.price))};qty.oninput=update;update();
   const purchase=button(o.kind==='buy'?'Buy at depot':o.regional?'Sell at regional counter':'Export at harbour',()=>{
    if(qty.reportValidity()){
     byId('exchangeResult').textContent='Submitting order — server will verify licence, location and stock.';
     submit('exchangeOrder',[o.kind,o.merchant,o.item,qty.value,String(o.price),...(exchangeWagon?[exchangeWagon]:[])]);
    }
   });
   const unavailable=available<1;
   purchase.dataset.questTarget=o.kind==='buy'?'wholesale-buy':'wholesale-sell';purchase.disabled=unavailable;qty.disabled=unavailable;
   n.append(qty,total,purchase);
   if(unavailable)n.append(document.createTextNode(o.kind==='export'?' · No eligible goods or demand':' · Out of stock'));
   else if(o.kind==='buy'&&!licensed)detail(grid,'Licence required','Commerce licence must be verified at checkout.');
   if(selected&&((o.kind==='buy'&&!selected.canBuy)||(o.kind==='export'&&!selected.canExport)))detail(grid,'Wagon permissions','Check whether the selected wagon is authorised for this transaction.');
  }else n.append(button('View buyer requests',()=>{byId('filter').value=exchangeItem;render();showTradePage('bids')}));
 }
 sources.forEach(o=>line(buys,o));buyers.forEach(o=>line(sells,o));
 if(!sources.length)record(buys,'No wholesale sources.');if(!buyers.length)record(sells,'No known buyers.');
 byId('historyTitle').textContent='Price development · '+(historyName||'Market average');
 const points=rows(e.history).map(p=>({at:p.at,...(historyMerchant?p.items?.[exchangeItem]?.places?.[historyMerchant]:p.items?.[exchangeItem])}));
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
  history.append(s);record(history,'Blue: purchase price · Gold: selling price · '+points.length+' recorded observations (current server session)');
 }else record(history,'Waiting for recorded prices.');
 for(const o of rows(e.orders))record(receipts,o.direction+' '+o.quantity+' × '+(window.FrontierLocale?.item(o.item_id)??o.item_id)+' | '+dollars(o.amount)+' | '+o.state+(o.receipt?' · receipt '+o.receipt:'')+(o.issue?' · '+o.issue:''));
 if(!receipts.children.length)record(receipts,'No counter transactions.');
}
byId('exchangeProduct').onchange=()=>{exchangeItem=byId('exchangeProduct').value;historyMerchant='';historyName='';if(state)renderExchange()};

byId('exchangeWagon').onchange=()=>{exchangeWagon=byId('exchangeWagon').value;if(state)renderExchange()};
for(const id of ['quantity','price'])byId(id).addEventListener('input',updateOrderTotal);updateOrderTotal();
