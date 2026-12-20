'use strict';
const $=id=>document.getElementById(id),hud=$('hud'),root=$('status'),nodes={};
const fields=[
 ['health','Health','#c47365','M12 20 4 12C-1 6 6 1 12 7c6-6 13-1 8 5z'],
 ['endurance','Stamina','#d3b36c','M13 2 4 14h7l-1 8 10-13h-7z'],
 ['hunger','Food','#c49860','M5 2v7m4-7v7M3 2v6q0 4 4 4v10M19 2q-5 5-5 11h5v9z'],
 ['thirst','Water','#77b6c5','M12 2C9 7 4 11 4 16a8 8 0 0 0 16 0c0-5-5-9-8-14z'],
 ['energy','Energy','#9caf79','M20 3a9 9 0 1 0 1 15A10 10 0 0 1 20 3z']
];
for(const [key,label,color,path] of fields){
 const stat=document.createElement('div'),svg=document.createElementNS('http://www.w3.org/2000/svg','svg'),shape=document.createElementNS(svg.namespaceURI,'path'),name=document.createElement('small'),value=document.createElement('span'),meter=document.createElement('div'),fill=document.createElement('i');
 stat.className='stat';stat.style.setProperty('--color',color);svg.setAttribute('viewBox','0 0 24 24');shape.setAttribute('d',path);svg.append(shape);name.textContent=label;value.className='value';value.textContent='—';meter.className='meter';meter.append(fill);stat.append(svg,name,value,meter);root.append(stat);nodes[key]={stat,value,fill};
}
const valid=v=>typeof v==='number'&&Number.isFinite(v),number=v=>valid(v)?Math.max(0,Math.floor(v)):'—',money=v=>valid(v)||typeof v==='string'&&v.trim()!==''&&Number.isFinite(Number(v))?new Intl.NumberFormat('en-US',{style:'currency',currency:'USD'}).format(Number(v)/100):'—';
const txt=(id,v)=>{$(id).textContent=v??'—'};
const notifications=new Map(),pending=new Map();
function flush(){for(const d of pending.values())notify(d);pending.clear()}
function removeNotice(key){const n=notifications.get(key);if(!n)return;clearTimeout(n.timer);n.el.remove();notifications.delete(key)}
function notify(d){
 if(typeof d.message!=='string'||!d.message.trim())return;
 const title=String(d.title||'Frontier').slice(0,64),message=d.message.slice(0,280),key=title+'\n'+message;
 if(notifications.has(key))return;
 while(notifications.size>=3)removeNotice(notifications.keys().next().value);
 const el=document.createElement('article'),seal=document.createElement('span'),heading=document.createElement('span'),body=document.createElement('span'),expiry=document.createElement('i');
 if(d.quest)el.dataset.noTranslate='1';el.className='notice'+(d.kind==='warning'?' warn':'');seal.className='seal';seal.textContent=d.kind==='warning'?'!':'✦';heading.className='eyebrow';heading.textContent=title.toUpperCase();body.className='message';body.textContent=message;expiry.className='expiry';el.append(seal,heading,body,expiry);$('notices').append(el);
 notifications.set(key,{el,timer:setTimeout(()=>removeNotice(key),5000)});
}
const qL=(en,de)=>window.FrontierLocale?.language==='en'?en:de;
const qText=v=>Array.isArray(v)?qL(v[0],v[1]):'';
let lastQuest=null;
function quest(q){
 lastQuest=q||null;const panel=$('quest');panel.hidden=!q;$('task').classList.toggle('quest-tracked',!!q);if(!q)return;
 txt('quest-label',qL('TRACKED QUEST','VERFOLGTE QUEST'));txt('quest-title',(q.icon||'')+' '+qText(q.title));
 txt('quest-step',qText(q.step));txt('quest-hint',qText(q.hint));$('quest-hint').hidden=!q.hint;
 txt('quest-count',number(q.current)+' / '+number(q.total));txt('quest-shortcut','/quests');
 $('quest-fill').style.width=(q.total>0?Math.min(100,Math.max(0,100*q.current/q.total)):0)+'%';
 panel.classList.toggle('with-duty',!$('task').hidden);
}
window.addEventListener('frontierLocaleChanged',()=>quest(lastQuest));
function task(t){
 $('task').hidden=!t;if(!t)return;
 txt('task-title',t.title);txt('task-detail',t.detail);const total=valid(t.total)&&t.total>0?t.total:null,current=number(t.current);
 txt('task-count',total?current+' / '+total+' units':current+' units worked');txt('task-earned',valid(t.earned)?money(t.earned):'');$('task-track').hidden=!total;$('task-track').firstElementChild.style.width=total&&valid(t.current)?Math.min(100,Math.max(0,t.current/total*100))+'%':'0%';
}
function weapon(w){
 $('weapon').hidden=!w;if(!w)return;
 txt('weapon-name',w.name);txt('loaded',number(w.loaded));txt('capacity','/ '+number(w.capacity));txt('quick',number(w.quick));txt('bag',number(w.bag));txt('reload',w.reloading?'RELOADING':'');
 $('native-reserve').hidden=!(valid(w.nativeReserve)&&w.nativeReserve>0);txt('native-reserve',number(w.nativeReserve)+' rounds ready to chamber');
}
function wanted(w){const panel=$('wanted');if(!panel)return;const n=Math.max(0,Math.min(5,Math.floor(Number(w?.stars)||0)));panel.hidden=n===0;if(!n)return;txt('wanted-stars','★'.repeat(n)+'☆'.repeat(5-n));txt('wanted-detail',n>=2?'BOUNTY '+money(w.bounty):'UNDER INVESTIGATION');panel.dataset.level=String(n)}
function transport(t){
 const panel=$('transport');if(!panel)return;panel.hidden=!t;if(!t)return;
 txt('transport-kind',t.kind==='wagon'?'WAGON':'MOUNT');txt('transport-name',t.name);
 if(t.kind==='wagon'){txt('transport-info',(Number(t.weight||0)/1000).toFixed(1)+' / '+(Number(t.limit||0)/1000).toFixed(1)+' kg');txt('transport-extra','Condition '+number(t.condition)+'% · Team '+number(t.team)+(t.rental?' · Rental':''));$('transport-fill').style.width=(t.limit>0?Math.min(100,t.weight/t.limit*100):0)+'%'}else{txt('transport-info','Health '+number(t.health)+'% · Care '+number(t.care)+'%');txt('transport-extra','Training '+number(t.training)+'%');$('transport-fill').style.width=Math.max(0,Math.min(100,Number(t.health)||0))+'%'}
}
window.addEventListener('message',({data:d})=>{
 if(d?.type==='hide'){hud.hidden=true;return}
 if(d?.type==='reset'){hud.hidden=true;for(const k of notifications.keys())removeNotice(k);pending.clear();task(null);quest(null);weapon(null);transport(null);wanted(null);return}
 if(d?.type==='notice'){notify(d);return}
 if(d?.type==='questCompleted'){notify({quest:true,title:d.tip?qL('Quest guide','Questhilfe'):qL('Quest updated','Quest aktualisiert'),message:(d.tip?'◈ ':'✓ ')+qText(d.title)});return}
 if(d?.type!=='status')return;
 hud.hidden=false;flush();txt('cash',money(d.cash));txt('bank','Bank '+money(d.bank));task(d.task);quest(d.quest);weapon(d.weapon);transport(d.transport);wanted(d.wanted);
 for(const [key] of fields){const n=nodes[key],v=valid(d[key])?Math.max(0,Math.min(100,d[key])):null;n.stat.hidden=key==='health'&&d.medical;n.stat.classList.toggle('unknown',v===null);n.stat.classList.toggle('low',v!==null&&v<=20);n.value.textContent=v===null?'—':Math.round(v);n.fill.style.width=(v??0)+'%'}
});
async function ready(){try{const r=await fetch('https://'+GetParentResourceName()+'/ready',{method:'POST',headers:{'Content-Type':'application/json'},body:'{}'});if(!r.ok)throw Error('ready');await r.json()}catch{setTimeout(ready,500)}}ready();

let hospitalityFeed=null,hospitalityUntil=0;
const hIcon=id=>/coffee|tea|milk|juice|water|beer|wine|whiskey|brandy|rum|punch|spritzer/.test(id)?(/coffee|tea/.test(id)?'☕':'🥃'):/bread|toast|sandwich/.test(id)?'🍞':/pie|tart|pancake/.test(id)?'🥧':/soup|chowder|stew/.test(id)?'🥣':/fish/.test(id)?'🐟':'🍽';
const hItem=id=>window.FrontierLocale?.item(id)||String(id).replace(/^saloon_/,'').replace(/_/g,' ');
function hPanel(){
 const panel=$('hospitality'),root=$('hospitality-orders');root.replaceChildren();
 panel.hidden=!hospitalityFeed||Date.now()>hospitalityUntil;if(panel.hidden)return;
 const f=hospitalityFeed,roles={manager:qL('MANAGER','LEITUNG'),waiter:qL('SERVICE','SERVICE'),cook:qL('KITCHEN','KÜCHE'),bartender:qL('BAR','BAR'),general:qL('SERVICE & KITCHEN','SERVICE & KÜCHE'),supplier:qL('STOCK','LAGER')};txt('hospitality-title',roles[f.role]||f.role);
 const orders=(f.orders||[]).filter(o=>Number(o.expires)*1000>Date.now());
 for(const o of orders.slice(0,5)){const line=document.createElement('div'),icon=document.createElement('span'),name=document.createElement('span'),badge=document.createElement('small');icon.textContent=hIcon(o.item);name.textContent=o.quantity+' × '+hItem(o.item);badge.textContent=o.ready?qL('READY','FERTIG'):qL('PREP','KOCHEN');badge.className=o.ready?'ready':'';line.append(icon,name,badge);root.append(line)}
 if(!orders.length){const line=document.createElement('small');line.textContent=qL('No open orders','Keine offenen Bestellungen');root.append(line)}
 else if(orders.length>5){const line=document.createElement('small');line.textContent='+'+(orders.length-5)+' '+qL('more','weitere');root.append(line)}
}
window.addEventListener('message',({data:d})=>{
 if(d?.type==='hospitalityFeed'){hospitalityFeed=d.feed||null;hospitalityUntil=Date.now()+14000;hPanel();if(!hospitalityFeed)$('hospitality-labels').replaceChildren()}
 if(d?.type==='hospitalityLabels'){const root=$('hospitality-labels');root.replaceChildren();if(!hospitalityFeed||Date.now()>hospitalityUntil)return;
 const stacked=[];for(const o of (d.labels||[]).slice(0,12)){if(!Number.isFinite(o.x)||!Number.isFinite(o.y)||o.x<0||o.x>1||o.y<0||o.y>1)continue;const n=document.createElement('div');n.className='hospitality-label'+(o.ready?' ready':'');n.textContent=hIcon(o.item)+' '+o.quantity+' × '+hItem(o.item);const offset=stacked.filter(v=>Math.abs(v.x-o.x)<.035&&Math.abs(v.y-o.y)<.035).length;stacked.push(o);n.style.left=(o.x*100)+'%';n.style.top='calc('+(o.y*100)+'% - '+(offset*28)+'px)';root.append(n)}}
 if(d?.type==='reset'||d?.type==='hide')$('hospitality-labels').replaceChildren();
 if(d?.type==='reset'){hospitalityFeed=null;hPanel()}
});
window.addEventListener('frontierLocaleChanged',hPanel);setInterval(hPanel,2000);
