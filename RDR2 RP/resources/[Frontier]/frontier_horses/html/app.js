'use strict';
const $=id=>document.getElementById(id), money=n=>'$'+(Number(n)/100).toFixed(2), values=x=>Object.values(x||{});
let data,tab='horses',busy=false,timer,selectedKey=null,previewKey=null,previewMessage='',marketOwner='',filter='all',ownedKey=null,rentalHours=4;
function el(tag,text,parent,cls){const n=document.createElement(tag);if(text!==undefined&&text!==null)n.textContent=text;if(cls)n.className=cls;if(parent)parent.append(n);return n}
function button(p,t,fn,off=false,cls=''){const b=el('button',t,p,cls);b.type='button';b.onclick=fn;b.disabled=busy||off;return b}
function post(route,p={}){return fetch('https://'+GetParentResourceName()+'/'+route,{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(p)}).then(r=>r.json())}
function send(op,d={}){if(busy)return;busy=true;$('status').textContent='Processing request…';render();clearTimeout(timer);timer=setTimeout(()=>{busy=false;$('status').textContent='No response. Refresh before retrying.';render()},15000);post('action',{op,data:d}).then(r=>{if(!r.ok){busy=false;$('status').textContent='Request unavailable. Reopen the stable.';render()}}).catch(()=>{busy=false;clearTimeout(timer);$('status').textContent='Connection failed. Refresh the stable before retrying.';render()})}
function eyebrow(p,t){return el('div',t,p,'eyebrow')}
function section(p,t,d){const a=el('section',undefined,p,'intro');eyebrow(a,'STABLE REGISTER');el('h2',t,a);el('p',d,a);return a}
function tags(p,h){const wrap=el('div',undefined,p,'tags');for(const t of h.tags||[])el('span',t,wrap,'tag');return wrap}
function stat(p,name,value){if(value===null||value===undefined||!Number.isFinite(Number(value)))return;const v=Math.round(Math.max(0,Math.min(100,Number(value))));const a=el('div',undefined,p,'stat');const l=el('div',undefined,a,'statline');el('span',name,l);el('strong',v+' / 100',l);const track=el('div',undefined,a,'track');const fill=el('i',undefined,track);fill.style.width=v+'%'}
function stats(p,h,full=true){const a=el('div',undefined,p,'stats');for(const [k,l] of [['speed','Speed'],['stamina','Stamina'],['health','Health potential'],['handling','Handling potential'],['strength','Strength potential']])stat(a,l,h.genes?.[k]);if(full){stat(a,'Condition',h.health);stat(a,'Training',h.training)}return a}
function select(p,label,options,chosen){const l=el('label',label,p);const n=el('select',undefined,l);for(const [v,t] of options){el('option',t,n).value=String(v)}if(options.some(x=>String(x[0])===String(chosen)))n.value=String(chosen);return n}
function duration(p,selected,onchange){const n=select(p,'Rental duration · real time',(data.rentalHours||[1,2,4,8,24]).map(h=>[h,h+' hours']),selected);n.onchange=()=>onchange(Number(n.value));return n}
function stopPreview(){if(previewKey!==null){previewKey=null;previewMessage='';post('previewStop').catch(()=>{})}}
function choosePreview(h){if(previewKey===h.key)return;previewKey=h.key;previewMessage='Loading live preview…';if(!h.model){previewMessage='Appearance unavailable';return}post('previewHorse',{key:h.key}).then(r=>{if(!r.ok&&previewKey===h.key){previewMessage='3D preview unavailable';const n=$('previewStatus');if(n)n.textContent=previewMessage}}).catch(()=>{if(previewKey===h.key){previewMessage='3D preview unavailable';const n=$('previewStatus');if(n)n.textContent=previewMessage}})}
function offers(){const all=[...Object.entries(data.breeds||{}).map(([id,h])=>({...h,id,key:'npc:'+id,source:'npc'})),...(data.listings||[]).map(h=>({...h,key:'ranch:'+h.id,source:'ranch'}))];return all.sort((a,b)=>a.price-b.price||a.key.localeCompare(b.key))}
function displayOffers(){const all=tab==='rentals'?(data.rentals||[]).map(h=>({...h,key:'rent:'+(h.offer||h.breed),source:'rental'})):offers();return filter==='all'||tab==='rentals'?all:all.filter(h=>filter==='ranch'?h.source==='ranch':filter==='npc'?h.source==='npc':(h.tags||[]).includes(filter))}
function move(step){if(busy||!data||!['market','rentals'].includes(tab))return;const rows=displayOffers();if(!rows.length)return;const i=rows.findIndex(h=>h.key===selectedKey);selectedKey=rows[(Math.max(0,i)+step+rows.length)%rows.length].key;render()}
function showroom(root){
 const rows=displayOffers(),all=tab==='market'?offers():rows;
 const left=el('aside',undefined,root,'catalogue panel');
 eyebrow(left,tab==='market'?'AVAILABLE STOCK':'TEMPORARY MOUNTS');el('h2',tab==='market'?'Find your horse':'Hire a horse',left);
 el('p',tab==='market'?'Individual animals · regional stock':'A fitted saddle is included.',left,'muted');
 if(tab==='market'){const roles=[...new Set(all.flatMap(h=>h.tags||[]))].sort();const f=select(left,'Browse',[['all','All horses'],['npc','Stable stock'],['ranch','Player ranches'],...roles.map(t=>[t,t])],filter);f.onchange=()=>{filter=f.value;selectedKey=null;render()}}
 const list=el('div',undefined,left,'offer-list');
 let i=rows.findIndex(h=>h.key===selectedKey);if(i<0)i=0;
 for(const [j,h] of rows.entries()){const b=button(list,'',()=>{selectedKey=h.key;render()},false,'offer'+(j===i?' selected':''));const top=el('div',undefined,b,'offer-top');el('strong',h.name,top);el('span',tab==='market'?money(h.price):money(h.rate)+'/h',top);el('small',(h.breedName||h.breed||h.name)+' · '+(h.appearance?.coat||'See preview'),b);el('small',(h.tags||[]).join(' / ')||(h.source==='ranch'?'Player ranch':'Stable stock'),b,'offer-role')}
 el('div',rows.length+' available',left,'stock-count');
 if(!rows.length){stopPreview();el('p','No offers match this selection.',left);return}
 const h=rows[i];selectedKey=h.key;choosePreview(h);
 const right=el('article',undefined,root,'marketCard panel');
 eyebrow(right,(h.breedName||h.breed||h.name).toUpperCase());el('h2',h.name,right,'horse-name');tags(right,h);
 const sex=h.sex==='male'?'Stallion':h.sex==='female'?'Mare':null;
 const meta=[sex,h.years?h.years+' years':h.source==='ranch'?(h.age<345600?'Foal':'Adult'):null,h.appearance?.coat||'See preview'].filter(Boolean).join(' · ');
 el('p',meta,right,'meta');el('p',h.appearance?.pattern||'',right,'muted');
 eyebrow(right,'INDIVIDUAL ATTRIBUTES');stats(right,h,true);
 const purchase=el('div',undefined,right,'purchase');
 if(tab==='rentals'){
  eyebrow(purchase,'RENTAL TERMS');const dur=duration(purchase,rentalHours,v=>{rentalHours=v;render()});
  const bill=el('div',undefined,purchase,'bill');el('span','Hire · '+money(h.rate)+'/h',bill);el('span','Deposit · '+money(h.deposit),bill);
  el('strong',money(h.rate*Number(dur.value)+h.deposit),purchase,'horsePrice');
  if(h.own)button(purchase,'Withdraw hire offer',()=>send('cancelRental',{offer:h.offer}),false,'primary');else button(purchase,'Rent this horse',()=>send(h.offer?'rentPrivate':'rent',{offer:h.offer,breed:h.breed,hours:Number(dur.value)}),data.cash<h.rate*Number(dur.value)+h.deposit,'primary').dataset.questTarget='horse-get';
  el('small',(h.offer?'Return to this dealership. ':'Return at a public stable. ')+'Unused full hours refunded; damage and overdue charges apply.',purchase,'muted');
 }else{
  eyebrow(purchase,h.source==='ranch'?'PLAYER RANCH SALE':'STABLE STOCK · ONE AVAILABLE');
  el('strong',money(h.price),purchase,'horsePrice');
  if(h.source==='npc'){
   const own=select(purchase,'Register to',[['','Personal cash'],...(data.companies||[]).map(c=>[c.id,c.name])],marketOwner);
   const buy=button(purchase,'Purchase this horse',()=>send('buy',{offer:h.id,company:own.value}),!own.value&&data.cash<h.price,'primary');
   buy.dataset.questTarget='horse-get';own.onchange=()=>{marketOwner=own.value;buy.disabled=busy||(!own.value&&data.cash<h.price)};
   el('small','Saddle sold separately · exact horse shown',purchase,'muted');
  }else button(purchase,'Purchase from ranch',()=>send('buyRanch',{facility:h.facility,id:h.id,price:h.price}),data.cash<h.price,'primary').dataset.questTarget='horse-get';
 }
 const nav=el('div',undefined,root,'showroomNav panel');button(nav,'‹',()=>move(-1),rows.length<=1,'square');el('span',(i+1)+' / '+rows.length,nav,'counter');button(nav,'›',()=>move(1),rows.length<=1,'square');el('span','',nav,'nav-divider');button(nav,'↶ Rotate',()=>post('previewRotate',{direction:'left'}),false,'quiet');button(nav,'Rotate ↷',()=>post('previewRotate',{direction:'right'}),false,'quiet');
 const st=el('small',previewMessage,root,'previewStatus');st.id='previewStatus';
}
function horsesForBoard(){return (data.horses||[]).some(h=>h.status==='out'&&h.rental?.home===data.site)}
function owned(root){
 const intro=section(root,'Your horses','Select a horse to ride, care for or equip it.');
 const localCount=(data.horses||[]).filter(h=>h.stable===data.site).length;
 const summary=el('div',undefined,intro,'summary');el('span',(data.horses||[]).length+' registered',summary);el('span',data.private?localCount+' / '+data.capacity+' spaces':localCount+' boarded here',summary);button(summary,'Board active horse',()=>send('board'),data.private&&!data.work&&!horsesForBoard(),'primary');
 const horses=data.horses||[];
 if(!horses.length){const empty=el('div',undefined,root,'empty panel');el('h2','Your first mount awaits',empty);el('p','Purchase or rent a horse at the public stable, or register an adult ranch horse.',empty);if(!data.private)button(empty,'Browse horse market',()=>changeTab('market'),false,'primary');return}
 if(!horses.some(h=>h.id===ownedKey))ownedKey=horses[0].id;
 const layout=el('div',undefined,root,'owned-layout');
 const list=el('aside',undefined,layout,'owned-list panel');
 eyebrow(list,'YOUR HORSES');for(const h of horses){const b=button(list,'',()=>{ownedKey=h.id;render()},false,'offer'+(h.id===ownedKey?' selected':''));el('strong',h.name,b);el('small',(h.breedName||h.breed)+' · '+(h.rental?'Rental':h.assigned?'Draft team':h.status==='out'?'Deployed':data.sites[h.stable]?.name||h.stable),b)}
 const h=horses.find(x=>x.id===ownedKey);const a=el('article',undefined,layout,'owned-detail panel');
 eyebrow(a,(h.breedName||h.breed||'Registered horse').toUpperCase());el('h2',h.name,a,'horse-name');tags(a,h);
 el('p',[h.sex==='male'?'Stallion':'Mare',h.appearance?.coat,h.ownerType,h.assigned?'Assigned to wagon':h.status==='out'?'Out riding':data.sites[h.stable]?.name||h.stable].filter(Boolean).join(' · '),a,'meta');
 stat(a,'Health',h.health);stat(a,'Care',h.care);
 
 const trip=el('section',undefined,a,'horse-task');el('h3','Ride or transfer',trip);const controls=el('div',undefined,trip,'actions');
 const authorized=!data.private||data.work||h.rental?.home===data.site;
 if(h.impounded)el('p','Impounded — recover at '+(data.sites?.[h.stable]?.name||h.stable),a,'meta');
 const local=authorized&&h.status==='stored'&&h.stable===data.site&&!h.assigned&&!h.pending;
 if(!local){const why=h.pending?'Horse operation pending':h.assigned?'Horse is assigned to a wagon':h.status==='out'?'Horse is already deployed':h.stable!==data.site?'Horse is stored at another stable':!authorized?'Stable access required':'';if(why)el('p',why,controls,'fw-reason')}
 if(h.rental){
  eyebrow(a,'RENTAL AGREEMENT');el('p',(h.rental.expires<=data.now?'OVERDUE · ':'Expires ')+new Date(h.rental.expires*1000).toLocaleString()+' · '+money(h.rental.rate)+'/h',a,'meta');
  if((!data.private||h.rental.home===data.site)&&!h.pending){const dur=duration(a,4,()=>{});button(a,'Extend rental',()=>send('rentExtend',{id:h.id,hours:Number(dur.value)}),h.rental.expires<=data.now);if(local)button(a,'Return rental',()=>send('rentReturn',{id:h.id}),false,'primary')}
 }else if(authorized&&h.status==='stored'&&h.stable!==data.site&&!h.assigned&&!h.pending)button(controls,'Transfer here · '+money(data.transferPrice),()=>send('transfer',{id:h.id,site:data.site}));
 if(local){
  const reason=!h.gear?.saddle?'Fit a saddle first':h.health<30?'Horse requires veterinary recovery':h.age<345600?'Horse is not old enough to ride':h.rental&&h.rental.expires<=data.now?'Rental has expired':'';
  const retrieve=button(controls,h.impounded?'Recover impounded horse':'Retrieve horse',()=>send('retrieve',{id:h.id}),!!reason,'primary');retrieve.dataset.questTarget='horse-retrieve';if(reason){retrieve.title=reason;el('p',reason,controls,'fw-reason')}

  const care=el('section',undefined,a,'horse-task');el('h3','Care & treatment',care);const careControls=el('div',undefined,care,'actions');if(!data.private){button(careControls,'Feed & groom · '+money(data.carePrice),()=>send('care',{id:h.id}));button(careControls,h.health<30?'Veterinary recovery':'Treatment · '+money(data.healPrice),()=>send('heal',{id:h.id}))}else button(careControls,'Feed & groom · 1 hay',()=>send('feed',{id:h.id}));
  if(!h.rental&&data.private&&data.manage&&data.public&&h.gear?.saddle&&!h.gear?.bags&&h.health>=90){const hire=el('details',undefined,a,'hire-list fw-action-fold');el('summary','Dealership hire',hire);const rate=el('input',undefined,el('label','Hourly rate ($)',hire));rate.type='number';rate.min='.01';rate.step='.01';rate.value='.60';const deposit=el('input',undefined,el('label','Deposit ($)',hire));deposit.type='number';deposit.min='0';deposit.step='.01';deposit.value='5';button(hire,'List horse for hire',()=>send('listRental',{id:h.id,rate:Math.round(Number(rate.value)*100),deposit:Math.round(Number(deposit.value)*100)}),false,'primary')}
  if(!h.rental){const equipment=el('details',undefined,a,'fw-action-fold');equipment.open=!h.gear?.saddle;el('summary','Name & fitted equipment',equipment);if(!h.gear?.saddle&&!data.private){el('p','Fit a saddle you own or purchase one from Tack & services.',equipment,'muted');button(equipment,'Open tack & services',()=>changeTab('shop'));}const row=el('div',undefined,equipment,'rename');const input=el('input',undefined,row);input.value=h.name;input.maxLength=48;button(row,'Rename',()=>send('rename',{id:h.id,name:input.value}));eyebrow(equipment,'FITTED EQUIPMENT');const gear=el('div',undefined,equipment,'gear-list');for(const [id,g] of Object.entries(data.gear||{})){const item=el('div',undefined,gear,'gear');el('strong',g.name,item);const fitted=h.gear?.[g.slot]===id;el('small',fitted?'Fitted':g.owned+' in satchel',item);if(fitted)button(item,'Remove',()=>send('unequip',{id:h.id,slot:g.slot}));else if(!h.gear?.[g.slot])button(item,'Fit',()=>send('equip',{id:h.id,item:id}),!g.owned)}}
 }
 const cert=el('details',undefined,a,'fw-action-fold');el('summary','Genetics & registration',cert);stats(cert,h);el('p',h.id,cert);
}
function shop(root){section(root,'Equipment & services','Purchase tack here; fit it from your horse’s registration.');const grid=el('div',undefined,root,'shop-grid');for(const [id,g] of Object.entries(data.gear||{})){const a=el('article',undefined,grid,'panel equipment');eyebrow(a,g.slot.toUpperCase());el('h2',g.name,a);el('p',g.owned+' in satchel',a,'muted');el('strong',money(g.price),a,'horsePrice');button(a,'Buy equipment',()=>send('gear',{item:id}),data.cash<g.price,'primary')}}
function render(){
 if(!data)return;
 const showroomMode=tab==='market'||tab==='rentals';document.body.classList.toggle('showroom',showroomMode);if(!showroomMode)stopPreview();
 $('title').textContent=data.sites[data.site].name;$('cash').textContent=money(data.cash);
 for(const b of $('tabs').querySelectorAll('button')){b.classList.toggle('active',b.dataset.tab===tab);if(b.dataset.tab&&b.dataset.tab!=='horses')b.hidden=!!data.private&&!(b.dataset.tab==='rentals'&&data.public)}
 $('footnote').textContent=tab==='market'?'Regional stock · refreshed on access · exact individual shown':tab==='rentals'?'Real-hour hire · fitted saddle included':data.private?'Private stable · '+data.capacity+' horse spaces':'Frontier transport registry';
 const p=$('content');p.replaceChildren();if(showroomMode)showroom(p);else if(tab==='horses')owned(p);else shop(p)
}
function changeTab(next){if(busy||!data)return;tab=next;selectedKey=null;filter='all';$('status').textContent='';render()}
$('tabs').onclick=e=>{const b=e.target.closest('button');if(b?.dataset.tab)changeTab(b.dataset.tab)};
$('refresh').onclick=()=>send('refresh');$('wagons').onclick=()=>{if(!busy)post('wagons').catch(()=>{})};
function close(){stopPreview();document.body.classList.remove('showroom');document.body.hidden=true;data=null;busy=false;selectedKey=null;ownedKey=null;clearTimeout(timer);post('close').catch(()=>{})}
$('close').onclick=close;
document.addEventListener('keydown',e=>{if(!data)return;if(e.key==='Escape')close();else if(['market','rentals'].includes(tab)&&!['INPUT','SELECT','TEXTAREA'].includes(document.activeElement?.tagName)){if(e.key==='ArrowLeft'){e.preventDefault();move(-1)}else if(e.key==='ArrowRight'){e.preventDefault();move(1)}}});
window.addEventListener('message',e=>{const m=e.data;if(m.type==='view'){if(!data){tab='horses';selectedKey=null;ownedKey=null;marketOwner='';filter='all'}data=m.data;if(data.private&&!(tab==='rentals'&&data.public))tab='horses';busy=false;clearTimeout(timer);document.body.hidden=false;render()}else if(m.type==='notice'){$('status').textContent=m.message;busy=false;clearTimeout(timer);render()}else if(m.type==='previewStatus'&&m.key===previewKey){previewMessage=m.ok?'':m.message;const n=$('previewStatus');if(n)n.textContent=previewMessage}else if(m.type==='close'){previewKey=null;previewMessage='';selectedKey=null;document.body.classList.remove('showroom');document.body.hidden=true;data=null;busy=false;clearTimeout(timer)}});
