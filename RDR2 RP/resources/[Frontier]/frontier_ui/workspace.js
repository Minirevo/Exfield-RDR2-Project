/* Frontier 0.9.8 — shared navigation, not a second gameplay/authority layer.
   Existing buttons and handlers are retained. The module never sends NUI requests. */
(function(root,factory){const api=factory();if(typeof module==='object'&&module.exports)module.exports=api;if(root&&root.document){root.FrontierWorkspace=api;api.mount(root.document)}})(typeof window!=='undefined'?window:null,function(){
 'use strict';
 const groups={
  character:[['Personal affairs',['character','activities','quests','inventory','professions']],['Work & business',['employment','business','trade','contracts','properties','transport','licenses']],['World & help',['post','news','wiki','settings']]],
  business:[['Company',['overview','finance','employees','recruitment','ownership']],['Operations',['venues','property','workplaces','stock','trade']],['Records & registry',['licenses','receipts','invoices','history','orders','inbox','registry']]],
  venue:[['Service',['hospitality','orders','shop','kitchen']],['Management',['manage','supplies','staff','events']],['Records & setup',['sales','venue','ledger']]],
  bank:[['Your money',['accounts','transfers','loans']],['Business & permits',['businesses','licenses','vault']],['Records',['statements']]],
  horses:[['Transport',['horses','wagons']],['Buy & rent',['market','rentals','shop']]],
  property:[['Your property',['Overview','Construction','Buildings','Furniture','Facilities']],['Management',['Members','Finances','Settings']]],
  jobs:[['Current work',['employment','companyWork','mine','marketWork']],['Find work',['employers','board']],['Recruitment',['manage','applications']],['Records',['employmentHistory','history']]],
  sheriff:[['Duty & field work',['desk','dispatch','field','armoury']],['Investigations',['cases','properties','warrants','registry']],['Administration',['fines','staff']]],
  outlaw:[['Outlaw operations',['activities','market','workshops']],['Gang affairs',['world','gangs','diplomacy','nemesis']],['Records',['bounties','cases']]],
  admin:[['Player & server',['testing','performance']],['Economy',['overview','shops','supply','money','business','regions']]],
  farming:[['Daily operations',['Overview','Cultivation','Animals','Work','Harvest','Production','Training']],['Management',['Supplies','Breeding','Sales','Settings']]],
  production:[['Make & collect',['work','recipes','stock']],['Management',['staff']]],
  station:[['Work',['craft','orders']],['Management',['maintenance','management']]],
  medical:[['Patient',['assessment','firstaid','vitals']],['Treatment & records',['procedures','billing']]],
  hospital:[['Duty & care',['service','dispatch']],['Management',['supplies','archive','finance']]],
  trade:[['Trade',['buy','sell','offers','bids','create']],['Deliver & collect',['contracts','collections']],['Records',['prices','receipts','propertyMarket']]],
  economy:[['Your money',['deposit','withdraw','transfer']],['Records',['history']]],
  logistics:[['Transport',['fleet','horses']],['Buy & rent',['purchase','market']],['Deliveries',['work']]],
  cargo:[['Wagon',['cargo','details','management']],['Deliveries',['work','contracts','deliveries']]]
 };
 const descriptors={
  character:'Identity, status and your character information',quests:'Optional guides to learn game systems',activities:'Active work, tasks and obligations',inventory:'Items you carry and equipment',employment:'Contracts, assignments and job offers',business:'Company records and management',trade:'Regional sales, purchase orders and deliveries',properties:'Manage your settlements',transport:'Horses, wagons and freight',licenses:'Permits and licenses',professions:'Skills and experience',news:'Local and regional newspaper',wiki:'Player handbook',settings:'Language and interface preferences',
  horses:'Retrieve, board, care for and equip horses',wagons:'Manage wagons and freight',market:'Browse available offers',rentals:'Rent or return transport',shop:'Equipment and supplies',fleet:'Manage registered wagons and draft teams',purchase:'Buy or rent transport',work:'Current tasks and deliveries',
  hospitality:'Venue status and everyday work',orders:'Orders waiting for service or completion',kitchen:'Prepare food and drinks at linked stations',supplies:'Pantry and suppliers',staff:'Staff roles and permissions',manage:'Stock and prices',events:'Host gaming events and see their results',sales:'Income and customer statistics',venue:'Configure linked furniture, entrance and venue',venues:'Registered counters and establishment status',ledger:'Open the company ledger',
  finance:'Company account, taxes and payments',employees:'Manage staff and ranks',recruitment:'Post work and review applicants',ownership:'Owners, shares and voting',property:'Registered company locations and rights',workplaces:'Workplaces and employee assignments',stock:'Stored goods',receipts:'Completed transaction receipts',history:'Recorded activity',invoices:'Create and review bills',registry:'Official registrations',inbox:'Pending invitations',
  Overview:'Summary and key actions',Construction:'Building works and contracts',Buildings:'Placed buildings',Furniture:'Place, move or remove furniture',Facilities:'Functional facilities',Members:'Property access and members',Finances:'Property taxes and records',Settings:'Property settings',
  statements:'Recent account transactions and payment orders',accounts:'Balances, deposits and withdrawals',transfers:'Send funds to another account',loans:'Credit, repayments and loan status',businesses:'Company accounts',vault:'Safe deposit storage',
  desk:'Duty status and department desk',dispatch:'Calls and routes',field:'Arrests and custody',cases:'Investigate reported crimes',properties:'Property investigations',warrants:'Wanted people and bounties',armoury:'Duty equipment',
  activities:'Active tasks, obligations and collections',world:'Territory and regional standing',gangs:'Your gang and membership',diplomacy:'Gang relations',nemesis:'Rival encounters',bounties:'Posted underworld bounties',workshops:'Illegal production',cases:'Reports and investigations',
  assessment:'Review the selected patient',firstaid:'Immediate treatment',vitals:'Patient vital readings',procedures:'Advanced medical procedures',billing:'Issue treatment bills',
  craft:'Choose a recipe and begin production',maintenance:'Service or repair equipment',management:'Station ownership, worker and storage links',
  testing:'Player management and test controls',performance:'Server performance and database statistics',overview:'Summary and main actions'
 };
 const normalize=s=>String(s||'').trim().toLowerCase();
 function plan(name,entries){
  const rules=groups[name]||[],index=new Map();rules.forEach(([label,keys])=>keys.forEach(key=>index.set(key,label)));
  const out=[],byLabel=new Map();
  for(const entry of entries){const label=index.get(entry.key)||'Other sections';if(!byLabel.has(label)){const g={label,entries:[]};byLabel.set(label,g)}byLabel.get(label).entries.push(entry)}
  for(const [label] of rules)if(byLabel.has(label))out.push(byLabel.get(label));
  if(byLabel.has('Other sections'))out.push(byLabel.get('Other sections'));
  return out;
 }
 function tr(s){return typeof window!=='undefined'&&window.FrontierLocale?.t?window.FrontierLocale.t(s):s}
 const specs={
  character:[['#navigation','character',true]],business:[['#nav','business',true]],bank:[['#tabs','bank']],horses:[['#tabs','horses']],property:[['#sections','property']],jobs:[['#tabs','jobs']],sheriff:[['#tabs','sheriff']],outlaw:[['#tabs','outlaw']],admin:[['#navigation','admin',true]],farming:[['#pages','farming']],production:[['main nav','production'],['#st-tabs','station']],medical:[['#medical-tabs','medical'],['#hospital-tabs','hospital',true]],trade:[['#tradeTabs','trade',true]],economy:[['main>nav','economy']],logistics:[['#registry-tabs','logistics'],['.cargo-tabs','cargo']]
 };
 function keyFor(button){return button.dataset.fwKey||button.dataset.tab||button.dataset.page||button.dataset.trade||button.dataset.panel||button.dataset.mode||button.dataset.hospitalTab||button.id||button.textContent.trim()}
 function isActive(b){return b.classList.contains('active')||b.classList.contains('selected')||b.getAttribute('aria-current')==='page'||b.getAttribute('aria-pressed')==='true'}
 function make(doc,tag,cls,text){const n=doc.createElement(tag);if(cls)n.className=cls;if(text)n.textContent=tr(text);return n}
 // Existing tab buttons can be replaced by their owning renderer at any time.
 // Only direct tab buttons are regrouped; nested forms/pagination are untouched.
 function decorate(nav,name,sidebar,doc){
  if(!nav)return;
  const buttons=[...nav.children].filter(b=>b.tagName==='BUTTON'&&!b.dataset.fwTools);
  if(!buttons.length)return;
  const entries=buttons.map(button=>({button,key:keyFor(button)}));
  if(entries.length<4||!groups[name]){for(const {button,key} of entries)if(descriptors[key]&&!button.title)button.title=tr(descriptors[key]);return}
  const grouped=plan(name,entries);if(grouped.length<2)return;
  nav.classList.add('fw-grouped-nav');nav.classList.toggle('fw-side-nav',!!sidebar);
  const expanded=nav._fwExpanded||(nav._fwExpanded=new Set());
  const fragment=doc.createDocumentFragment();
  for(const group of grouped){
   const active=group.entries.some(e=>isActive(e.button));
   const holder=make(doc,sidebar?'details':'section','fw-nav-group');
   holder.dataset.group=group.label;
   if(sidebar){holder.open=active||expanded.has(group.label);holder.addEventListener('toggle',()=>{if(holder.open)expanded.add(group.label);else expanded.delete(group.label)});}
   const label=make(doc,sidebar?'summary':'div','fw-nav-heading',group.label);holder.append(label);
   const actions=make(doc,'div','fw-nav-buttons');holder.append(actions);
   for(const {button,key} of group.entries){
    button.classList.add('fw-section-button');button.dataset.fwKey=key;
    if(descriptors[key]&&!button.title)button.title=tr(descriptors[key]);
    actions.append(button);
   }
   fragment.append(holder);
  }
  nav.append(fragment);
  if(sidebar&&entries.length>=8){search(nav,doc);if(nav._fwSearch.input.value)nav._fwSearch.match()}
 }
 function search(nav,doc){
  if(nav._fwSearch)return;
  const tools=make(doc,'div','fw-nav-search'),label=make(doc,'label','', 'Find a section'),input=make(doc,'input');
  input.type='search';input.placeholder=tr('Search sections');input.setAttribute('aria-label',tr('Search sections'));label.append(input);tools.append(label);
  const status=make(doc,'small','fw-nav-empty');status.setAttribute('role','status');status.hidden=true;tools.append(status);
  nav.before(tools);nav._fwSearch={input,status};
  const match=()=>{const q=normalize(input.value);let count=0;for(const group of nav.querySelectorAll('.fw-nav-group')){
   let visible=0;for(const b of group.querySelectorAll('button')){
    const phrase=b.textContent+' '+b.title+' '+(descriptors[b.dataset.fwKey]||'');const ok=!q||(typeof window!=='undefined'&&window.FrontierLocale?.matches?window.FrontierLocale.matches(phrase,q):normalize(phrase).includes(q));b.classList.toggle('fw-nav-filtered',!ok);if(ok&&!b.hidden){visible++;count++}
   }
   group.classList.toggle('fw-nav-filtered',!!q&&!visible);if(q&&visible&&group.tagName==='DETAILS')group.open=true;
  }status.hidden=!q||count>0;status.textContent=tr('No matching sections');};
  input.addEventListener('input',match);input.addEventListener('keydown',e=>{if(e.key==='Escape'&&input.value){e.stopPropagation();input.value='';match()}else if(e.key==='Enter'){const items=[...nav.querySelectorAll('button:not(.fw-nav-filtered):not([hidden]):not(:disabled)')];if(items.length===1){e.preventDefault();items[0].click();input.value='';match()}}});
  nav._fwSearch.match=match;nav.addEventListener('click',e=>{if(e.target.closest('button')&&input.value){input.value='';match()}});
 }
 function sync(nav){
  for(const section of nav.querySelectorAll('.fw-nav-group')){
   const buttons=[...section.querySelectorAll('button')];section.hidden=buttons.every(b=>b.hidden);const active=buttons.some(b=>!b.hidden&&isActive(b));
   section.classList.toggle('fw-nav-active',active);if(active&&section.tagName==='DETAILS'&&!section._fwWasActive)section.open=true;section._fwWasActive=active;
  }
  if(nav._fwSearch){const enabled=nav.querySelectorAll('button').length>=8;nav._fwSearch.input.closest('.fw-nav-search').hidden=!enabled;}
 }
 function mount(doc){
  const init=()=>{
   const page=doc.body?.dataset.fwWorkspace;if(!page)return;
   const refresh=()=>{
    for(const [selector,type,sidebar] of specs[page]||[]){
     const nav=doc.querySelector(selector);if(!nav)continue;
     decorate(nav,nav.dataset.fwNav||type,sidebar,doc);sync(nav);
    }
    for(const node of doc.querySelectorAll('#status,#st-status,#notice,#feedback')){if(!node.hasAttribute('role'))node.setAttribute('role','status');if(!node.hasAttribute('aria-live'))node.setAttribute('aria-live','polite')}
   };
   let queued=false;
   const schedule=()=>{if(queued)return;queued=true;requestAnimationFrame(()=>{queued=false;refresh()})};
   if(!(specs[page]||[]).length){refresh();return}
   const navSelector='nav,#tradeTabs';
   const touchesNavigation=r=>{
    const target=r.target?.nodeType===1?r.target:r.target?.parentElement;
    if(r.type!=='childList')return target?.tagName==='BUTTON'&&!!target.closest(navSelector);
    if(target?.closest(navSelector))return true;
    return [...r.addedNodes,...r.removedNodes].some(n=>n.nodeType===1&&(n.matches(navSelector)||n.querySelector(navSelector)));
   };
   const observer=new MutationObserver(records=>{if(records.some(touchesNavigation))schedule()});
   observer.observe(doc.body,{childList:true,subtree:true,attributes:true,attributeFilter:['class','aria-current','aria-pressed','hidden']});
   window.addEventListener('message',e=>{if(e.data?.type==='frontierLanguage')schedule()});
   refresh();
  };
  if(doc.readyState==='loading')doc.addEventListener('DOMContentLoaded',init,{once:true});else init();
 }
 return {groups,descriptors,plan,keyFor,isActive,decorate,sync,mount};
});
