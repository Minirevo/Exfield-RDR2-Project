'use strict';
const $=id=>document.getElementById(id), content=$('content'), nav=$('navigation');
const pages=[
 ['character','Character','Your personal affairs and identity','M12 12a4 4 0 1 0 0-8 4 4 0 0 0 0 8 M4 21v-2a8 8 0 0 1 16 0v2'],
 ['quests','Quests','Optional visual guides and rewards','M4 3h16v18H4zM7 8l2 2 4-4M7 15l2 2 4-4M14 9h3M14 16h3'],
 ['activities','Activity journal','Active tasks, obligations and collections','M4 3h16v18H4zM8 7h8M8 12h8M8 17h8'],
 ['social','Saloon & games','Social tables, card games and competitions','M4 3h7v10H4zM13 11h7v10h-7z'],
 ['post','Post & telegrams','Letters and correspondence','M3 5h18v14H3zM3 5l9 8 9-8'],
 ['inventory','Inventory','Manage the items, tools and equipment you carry','M6 7h12l2 14H4z M9 7V5a3 3 0 0 1 6 0v2'],
 ['trade','Trade','Regional markets, listings and exchange depots','M3 7h17m-4-4 4 4-4 4M21 17H4m4-4-4 4 4 4'],
 ['business','Business','Your companies, ledgers and commercial affairs','M3 21V7h18v14M8 7V3h8v4M2 21h20M9 21v-6h6v6'],
 ['contracts','Contracts','Trade and freight obligations in your own name','M5 3h14v18H5zM8 8h8M8 12h8M8 16h5'],
 ['employment','Employment','Your occupation, wages and job board records','M3 7h18v14H3zM8 7V4h8v3M3 12h18M10 11v3h4v-3'],
 ['properties','Properties','Your land, settlements and property rights','M2 11 12 3l10 8M5 9v12h14V9M10 21v-7h4v7'],
 ['transport','Horses & Wagons','Your animals, transport and registered vehicles','M3 6h12l3 5h3v6H3zM7 17a3 3 0 1 0 0 6 3 3 0 0 0 0-6M17 17a3 3 0 1 0 0 6 3 3 0 0 0 0-6'],
 ['billing','Bills & fines','Personal invoices, fines and loan balances','M5 3h14v18H5zM8 8h8M8 12h8M8 16h5'],
 ['licenses','Licenses','Personal and company permits','M6 3h12v15H6zM9 7h6M9 11h6M9 18v4l3-2 3 2v-4'],
 ['professions','Professions','Experience and progression across the Frontier','M3 21h18M5 18v-6h4v6M10 18V8h4v10M15 18V3h4v15'],
 ['news','Newspaper','The Frontier Gazette · territorial and local editions','M3 4h15v16H3zM18 7h3v13h-3M6 7h9M6 10h4v5H6zM12 10h3M12 13h3M6 17h9'],
 ['wiki','Wiki','Spielerhandbuch · Anleitung und Spielsysteme','M3 4h7l2 2 2-2h7v15h-7l-2 2-2-2H3zM12 6v15'],
 ['settings','Settings','Make this ledger your own','M12 8a4 4 0 1 0 0 8 4 4 0 0 0 0-8M12 2v3M12 19v3M2 12h3M19 12h3M5 5l2 2M17 17l2 2M19 5l-2 2M7 17l-2 2']
];
const L=(en,de)=>window.FrontierLocale?.language==='en'?en:de;
const sections=[['character','Overview','Übersicht',['character']],['journal','Journal','Tagebuch',['quests','activities','contracts']],['career','Work & skills','Arbeit & Berufe',['employment','professions']],['possessions','Possessions','Besitz',['properties','transport','inventory']],['business','Business & trade','Unternehmen & Handel',['business','trade']],['finance','Finances','Finanzen',['billing','licenses']],['world','World & help','Welt & Hilfe',['post','news','wiki']],['settings','Settings','Einstellungen',['settings']]];
const sectionChoices={};
let current='character', data={}, available={}, pending=false, launching=false, open=false, message='',timer;
const list=x=>Array.isArray(x)?x:Object.values(x||{});
const money=x=>x===null||x===undefined?'Unavailable':'$'+(Number(x)/100).toFixed(2);
const nice=x=>String(x??'Unknown').replace(/_/g,' ').replace(/^./,m=>m.toUpperCase());
const date=x=>x?new Date(Number(x)*1000).toLocaleDateString():'Not specified';
const create=(tag,parent,text,cls)=>{const e=document.createElement(tag);if(text!==undefined)e.textContent=String(text);if(cls)e.className=cls;parent?.append(e);return e};
const icon=(path,parent)=>{const ns='http://www.w3.org/2000/svg',s=document.createElementNS(ns,'svg'),p=document.createElementNS(ns,'path');s.setAttribute('viewBox','0 0 24 24');s.setAttribute('aria-hidden','true');p.setAttribute('d',path);s.append(p);parent.append(s)};
function post(route,d={}){return fetch('https://'+GetParentResourceName()+'/'+route,{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(d)}).then(r=>r.json())}
function notice(s){$('notice').hidden=!s;$('notice').textContent=s||'';clearTimeout(timer);if(s)timer=setTimeout(()=>{$('notice').hidden=true},6000)}
function select(id){if(!open||pending||launching||!pages.some(p=>p[0]===id))return;if(id==='inventory'){if(!available.inventory){notice('Inventory is unavailable.');return}launch('inventory');return}pending=true;post('page',{page:id}).then(r=>{if(!r.ok){pending=false;notice('Section unavailable.')}}).catch(()=>{pending=false;notice('Could not contact client.')})}
function launch(key){if(key==='activities'){select('activities');return}if(launching||!available[key])return;launching=true;post('launch',{action:key}).then(r=>{launching=false;if(!r.ok)notice('This action is not available right now.')}).catch(()=>{launching=false;notice('Could not open this interface.')})}
function actions(items,parent=content){const p=create('div',parent,undefined,'actions');for(const [key,label] of items){const b=create('button',p,label,'frontier-button');b.dataset.questTarget='action:'+key;b.disabled=!available[key];b.onclick=()=>launch(key)}}
function group(title){const g=create('section',content,undefined,'group');create('h3',g,title);return g}
function row(parent,title,sub,value,status){const r=create('div',parent,undefined,'row'),l=create('div',r);create('strong',l,title);if(sub)create('small',l,sub);if(value!==undefined)create('span',r,value,status===true?'status':status===false?'warn':undefined);return r}
function records(title,items,render,empty='No records found.'){const g=group(title);const a=list(items);if(!a.length)create('div',g,empty,'empty');else a.forEach(x=>render(g,x))}
function hint(text){create('div',content,text,'hint')}
function meter(parent,title,val){const v=Math.min(100,Math.max(0,Number(val)||0)),m=create('div',parent,undefined,'meter'),l=create('label',m);create('span',l,title);create('span',l,Math.round(v)+'%');const b=create('div',m,undefined,'bar');create('i',b).style.width=v+'%'}
function metric(p,label,value){const m=create('div',p,undefined,'metric');create('small',m,label);create('strong',m,value)}
const professionState={};
let newsScope='global',newsRegion='';
const renderers={
 quests(){window.FrontierQuestUI.render(content,data,{create,post,notice,select,launch,available,rerender:render})},
 social(){window.FrontierSocialUI.render(content,data,{create,group,row,money,nice,post,notice,select,update(next){if(current==='social'&&open){data=next;render()}}})},
 activities(){window.FrontierLivingUI.journal(content,data,{create,group,row,records,actions,money,nice,date,select})},
 post(){window.FrontierLivingUI.post(content,data,{create,group,row,records,money,nice,date,post,notice,select})},
 character(){
  const o=create('section',content,undefined,'book-overview');o.dataset.noTranslate='1';
  const identity=create('div',o,undefined,'book-identity');
  const person=create('div',identity);create('strong',person,data.name||L('Unknown','Unbekannt'));create('small',person,Number.isInteger(data.age)?data.age+' '+L('years','Jahre'):L('Age not registered','Alter nicht registriert'));
  for(const [key,en,de] of [['cash','Cash','Bargeld'],['bank','Bank','Bankkonto']]){const m=create('div',identity);create('small',m,L(en,de));create('strong',m,data[key]==null?'—':money(data[key]))}
  const doc=create('button',identity,L('Show ID','Ausweis zeigen'),'frontier-button');doc.disabled=!available.documents;doc.onclick=()=>launch('documents');
  const condition=create('section',o,undefined,'book-panel');create('h3',condition,L('Condition','Zustand'));const stats=create('div',condition,undefined,'book-condition');const n=data.needs||{};
  for(const [key,en,de] of [['health','Health','Gesundheit'],['hunger','Hunger','Hunger'],['thirst','Thirst','Durst'],['energy','Energy','Energie'],['stamina','Stamina','Ausdauer']]){if(key==='health'&&n.condition&&n[key]==null)continue;if(n[key]!=null)meter(stats,L(en,de),n[key]);else{const m=create('div',stats,undefined,'meter');create('small',m,L(en,de)+' · —')}}
  if(n.condition){const symptoms={'Deceased':['Deceased','Verstorben'],'Unconscious':['Unconscious','Bewusstlos'],'Symptoms present':['Symptoms present','Symptome vorhanden'],'No reported symptoms':['No reported symptoms','Keine gemeldeten Symptome']};create('small',condition,L('Medical: ','Medizinisch: ')+(symptoms[n.condition]?L(...symptoms[n.condition]):n.condition),'book-condition-note')}
  const affairs=create('section',o,undefined,'book-panel');create('h3',affairs,L('Your affairs','Deine Angelegenheiten'));
  function entry(name,detail,target){const r=create('div',affairs,undefined,'book-affair');create('span',r,name);create('strong',r,detail);const b=create('button',r,L('View','Ansehen'),'frontier-button');b.onclick=()=>select(target);b.dataset.bookShortcut=target}
  const count=data.summary?.bills;entry(L('Open bills & fines','Offene Rechnungen & Bußgelder'),count==null?'—':String(count)+(data.summary?.partial?' + ?':''),'billing');
  entry(L('Work status','Arbeitsstatus'),data.summary?.shifts==null?L('View journal','Im Tagebuch'):Number(data.summary.shifts)>0?L('On duty','Im Dienst'):L('No active shift','Kein aktiver Dienst'),'activities');
  const q=data.quest;entry(L('Tracked quest','Verfolgte Aufgabe'),q?.step?L(q.step[0],q.step[1]):L('None tracked','Keine verfolgt'),'quests');
 },
 billing(){window.FrontierBillingUI.render(content,data,{create,group,money,notice,select,launch,available,post,isCurrent:()=>open&&current==='billing'})},
 trade(){actions([['trade','Open regional trade market'],['propertyMarket','Property market']]);records('Your purchase requests',data.requests,(g,r)=>row(g,nice(r.item_id),nice(r.market_id)+' · '+r.remaining+' remaining',money(r.price)));records('Your sale offers',data.offers,(g,r)=>row(g,nice(r.item_id),nice(r.market_id)+' · '+r.available+' available',money(r.price)));hint('Company listings are available through the Business Ledger. Visit the appropriate depot to collect or export goods.')},
 business(){actions([['business','Open Business Ledger']]);records('Your companies',data.companies,(g,r)=>row(g,r.name,[r.units!=null?(Number(r.units)/100).toFixed(2)+'% ownership':null,r.rank_name].filter(Boolean).join(' · '),nice(r.status),r.status==='active'));hint('Full company management, finances, NPC commissions, stock and employee permissions remain in the Business Ledger.')},
 contracts(){actions([['activities','Active activities'],['trade','Trade contracts & collections'],['freight','Freight registry'],['business','Company contracts']]);records('Personal trade contracts',data.trade,(g,r)=>row(g,nice(r.item_id),r.remaining+' remaining · '+money(r.price)+' per unit',nice(r.state)));records('Personal freight contracts',data.freight,(g,r)=>row(g,'Freight · '+String(r.id).slice(0,8),date(r.deadline)+' · '+money(r.reward),nice(r.state)));hint('Only contracts in your own name appear here. Open the relevant management interface for company obligations and actions.')},
 employment(){actions([['activities','Active activities'],['employment','My jobs & history'],['business','Employment & companies']]);records('Current employment',data.employment,(g,r)=>row(g,r.company,r.rank_name+' · '+nice(r.status),money(r.wage)+' / 10 min'));hint('Visit a job board or employer to accept public work. Your accepted jobs are available in My Jobs.')},
 properties(){actions([['property','Manage nearby property'],['propertyMarket','Browse property market']]);records('Owned settlements',data.plots,(g,r)=>row(g,r.name||'Settlement',r.radius!=null?r.radius+' m radius':'Registered plot',nice(r.status||'active')));hint('Building, furniture placement and stock access require being at the property.')},
 transport(){actions([['horsecall','Call horse'],['stable','Visit stable'],['logistics','Wagons & freight']]);records('Personal horses',data.horses,(g,r)=>row(g,r.name,nice(r.stable)+' · '+nice(r.model),nice(r.status)));records('Personal wagons',data.wagons,(g,r)=>row(g,r.name,'Condition '+r.condition_value+' · Quality '+r.quality,nice(r.state)));hint('Stable purchases and horse management require a nearby stable; company-owned transport is available in its management interface.')},
 licenses(){actions([['documents','Present documents'],['bankLicenses','Open bank licenses']]);records('Registered permits',data.licenses,(g,r)=>row(g,nice(r.category)+' license',(r.company||'Personal')+' · Tax due '+date(r.next_tax)+(Number(r.debt)>0?' · Debt '+money(r.debt):''),Number(r.active)===1&&(!r.status||r.status==='active')?'Active':'Inactive',Number(r.active)===1&&(!r.status||r.status==='active')));hint('Purchase permits at any bank branch; weekly tax is automatic and company permissions still apply.')},
 professions(){if(window.FrontierProfessions)window.FrontierProfessions.render(content,data.skills,professionState);else hint('Profession interface unavailable. Restart frontier_ui and the ledger.')},
 news(){
  const paper=create('section',content,undefined,'gazette');
  const mast=create('header',paper,undefined,'gazette-mast');create('small',mast,'INDEPENDENT REPORTING ACROSS THE FRONTIER');create('h3',mast,'The Frontier Gazette');create('p',mast,'Territorial dispatches · Trade reports · Local affairs');
  const filters=create('div',paper,undefined,'gazette-filters');
  for(const [id,label] of [['global','Global news'],['local','Local news']]){const b=create('button',filters,label,'gazette-tab');b.setAttribute('aria-pressed',String(newsScope===id));b.onclick=()=>{newsScope=id;render()}}
  const regions=list(data.regions);if(!regions.some(r=>r.id===newsRegion))newsRegion=data.localRegion||regions[0]?.id||'';
  if(newsScope==='local'){const picker=create('select',filters,undefined,'gazette-region');picker.setAttribute('aria-label','Local newspaper edition');for(const r of regions){const o=create('option',picker,r.name+(r.id===data.localRegion?' · Nearby':''));o.value=r.id;o.selected=r.id===newsRegion}picker.onchange=()=>{newsRegion=picker.value;render()}}
  const articles=newsScope==='global'?list(data.global):list(data.localNews?.[newsRegion]);
  const edition=newsScope==='global'?'Territorial edition':(regions.find(r=>r.id===newsRegion)?.name||'Local')+' edition';
  const heading=create('div',paper,undefined,'gazette-edition');create('strong',heading,edition);create('span',heading,articles.length+' recent reports');
  if(!articles.length)create('p',paper,'No reports in this edition yet. Check back when new dispatches arrive.','gazette-empty');
  for(const article of articles){const story=create('article',paper,undefined,'gazette-story');const meta=create('div',story,undefined,'gazette-meta');create('span',meta,nice(article.category||'general'));create('time',meta,date(article.published));create('h4',story,article.headline);create('p',story,article.body);if(article.expires&&Number(article.expires)>0)create('small',story,Number(article.expires)>Number(data.now)?'Notice active until '+new Date(Number(article.expires)*1000).toLocaleString():'Notice concluded','gazette-expiry')}
 },
 wiki(){if(window.FrontierWiki)window.FrontierWiki.render(content,data.services,async id=>{try{const r=await post('serviceRoute',{id});notice(r.ok?'Route marked on map.':'Route unavailable.')}catch{notice('Route unavailable.')}});else hint('Wiki konnte nicht geladen werden. Ressource neu starten.')},
 settings(){const g=group('Personal ledger preferences');const langRow=create('label',g,undefined,'pref');create('span',langRow,'Language / Sprache');const lang=create('select',langRow);for(const [id,label] of [['de','Deutsch'],['en','English']]){const o=create('option',lang,label);o.value=id}lang.value=window.FrontierLocale?.language||'de';lang.onchange=async()=>{try{if(!window.FrontierLocale||!await window.FrontierLocale.setLanguage(lang.value))throw Error();render()}catch{notice('Language setting unavailable.')}};const l=create('label',g,undefined,'pref');create('span',l,'Interface scale');const i=create('input',l);i.type='range';i.min='85';i.max='105';i.step='5';i.value=String(scale);i.oninput=()=>{scale=Number(i.value);applyScale();savePrefs()};const r=create('label',g,undefined,'pref');create('span',r,'Show contextual hints');const c=create('input',r);c.type='checkbox';c.checked=showHints;c.onchange=()=>{showHints=c.checked;savePrefs()};for(const [key,label] of [['hud','Show HUD'],['notifications','Show HUD notifications']]){if(typeof data.hud?.[key]!=='boolean')continue;const l=create('label',g,undefined,'pref');create('span',l,label);const c=create('input',l);c.type='checkbox';c.checked=data.hud[key];c.onchange=async()=>{try{const r=await post('hudPreference',{key,value:c.checked});if(!r.ok)throw Error();data.hud[key]=c.checked}catch{c.checked=data.hud[key];notice('Setting unavailable.')}}}const mg=group('Map markers · public services');for(const [key,label] of [['bank','Banks'],['shops','Shops'],['stables','Stables'],['jobs','Employment'],['medical','Hospitals'],['sheriff','Sheriff offices'],['wholesale','Wholesale yards']]){if(typeof data.markers?.[key]!=='boolean')continue;const l=create('label',mg,undefined,'pref');create('span',l,label);const c=create('input',l);c.type='checkbox';c.checked=data.markers[key];c.onchange=async()=>{try{const r=await post('markerPreference',{key,value:c.checked});if(!r.ok)throw Error();data.markers[key]=c.checked}catch{c.checked=data.markers[key];notice('Setting unavailable.')}}}const b=create('button',g,'Restore ledger defaults','frontier-button');b.onclick=()=>{scale=100;showHints=true;savePrefs();applyScale();render()};hint('Hold TAB, move to Character and release. Escape closes the ledger. The return button on supported management screens brings you back.')}
};
let scale=100,showHints=true;try{const p=JSON.parse(localStorage.getItem('frontierLedgerPrefs')||'{}');if([85,90,95,100,105].includes(p.scale))scale=p.scale;showHints=p.hints!==false}catch{}
function savePrefs(){try{localStorage.setItem('frontierLedgerPrefs',JSON.stringify({scale,hints:showHints}))}catch{}}
function applyScale(){$('ledger').style.transform='scale('+scale/100+')'}
function render(){
 if(current!=='social'||pending)window.FrontierSocialUI?.close();
 document.body.classList.toggle('saloon-mode',current==='social');
 document.body.dataset.bookPage=current;
 const p=pages.find(x=>x[0]===current)||pages[0],section=sections.find(g=>g[3].includes(current));
 $('title').textContent=current==='character'?L('Overview','Übersicht'):current==='billing'?L('Bills & fines','Rechnungen & Bußgelder'):current==='quests'?L('Quests','Quests & Aufgaben'):p[1];
 $('subtitle').textContent=current==='character'?'':current==='billing'?L('Personal payments and loan balances','Persönliche Zahlungen und Kredite'):current==='quests'?L('Learn by doing · Choose any questline','Lernen durch Spielen · Wähle eine beliebige Questreihe'):p[2];
 for(const id of ['title','subtitle']){if(['character','billing','quests'].includes(current))$(id).setAttribute('data-no-translate','');else $(id).removeAttribute('data-no-translate')}
 $('refresh').disabled=pending||current==='settings'||current==='wiki';
 nav.replaceChildren();const sub=$('subnav');sub.replaceChildren();sub.hidden=!section||section[3].length===1;
 if(section)sectionChoices[section[0]]=current;
 for(const [id,en,de,items] of sections){const b=create('button',nav,undefined,'book-section');b.dataset.bookGroup=id;icon(pages.find(x=>x[0]===items[0])[3],b);const label=create('span',b,L(en,de));label.dataset.noTranslate='1';if(section?.[0]===id)b.setAttribute('aria-current','page');b.onclick=()=>{if(section?.[0]!==id)select(sectionChoices[id]||items[0])}}
 if(section&&!sub.hidden)for(const id of section[3]){const item=pages.find(x=>x[0]===id);const b=create('button',sub,id==='billing'?L('Bills & fines','Rechnungen & Bußgelder'):id==='quests'?L('Quests','Quests & Aufgaben'):item[1],'book-tab');b.dataset.fwKey=id;if(['billing','quests'].includes(id))b.dataset.noTranslate='1';if(id===current)b.setAttribute('aria-current','page');if(id==='inventory')b.disabled=!available.inventory;b.onclick=()=>{if(current!==id)select(id)}}
 content.classList.remove('fp-root','saloon-root');content.replaceChildren();content.scrollTop=0;
 if(pending){hint('Consulting the registry…');return}if(message){hint(message);return}renderers[current]?.();if(!showHints&&current!=='settings')content.querySelectorAll('.hint').forEach(e=>e.hidden=true)
}
window.addEventListener('message',e=>{const d=e.data;if(!d||typeof d!=='object')return;
 if(d.type==='open'){open=true;document.body.hidden=false;available=d.available||{};current=d.page||'character';if(current==='social')window.FrontierSocialUI?.setTab(d.socialTab||'cashier');data={};message='';if(current==='character')$('name').textContent='Character';pending=true;applyScale();render()}
 if(d.type==='close'){for(const k of Object.keys(professionState))delete professionState[k];open=false;window.FrontierSocialUI?.close();newsScope='global';newsRegion='';document.body.hidden=true;pending=false;launching=false;data={};notice('');return}
 if(!open)return;
 if(d.type==='loading'){current=d.page;available=d.available||available;pending=true;message='';data={};render()}
 if(d.type==='page'&&d.page===current){pending=false;message='';data=d.data||{};if(current==='character'&&data.name)$('name').textContent=data.name;render()}
 if(d.type==='error'&&d.page===current){pending=false;message=d.message||'Section unavailable';render()}
 if(d.type==='socialTab'){window.FrontierSocialUI.setTab(d.tab);if(current==='social'&&!pending)render()}
 if(d.type==='questData'&&current==='quests'&&!pending){data=d.data||{};render()}
 if(d.type==='frontierQuestGuide'&&current==='character'&&!pending){data.quest=d.overview||null;render()}
 if(d.type==='notice')notice(d.message)
});
$('close').onclick=()=>post('close').catch(()=>{});$('refresh').onclick=()=>select(current);document.addEventListener('keydown',e=>{if(open&&e.key==='Escape'){e.preventDefault();post('close').catch(()=>{})}});post('ready').catch(()=>{});

window.addEventListener('frontierLocaleChanged',()=>{if(open&&!pending){for(const b of nav.querySelectorAll('[data-book-group]')){const g=sections.find(x=>x[0]===b.dataset.bookGroup);if(g)b.querySelector('span').textContent=L(g[1],g[2])}if(['character','quests','billing'].includes(current))render();else if(!$('subnav').hidden){for(const b of $('subnav').querySelectorAll('[data-fw-key]')){if(b.dataset.fwKey==='billing')b.textContent=L('Bills & fines','Rechnungen & Bußgelder');if(b.dataset.fwKey==='quests')b.textContent=L('Quests','Quests & Aufgaben')}}}});
