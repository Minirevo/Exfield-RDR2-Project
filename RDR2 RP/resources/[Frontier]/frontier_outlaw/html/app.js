'use strict';
const $=id=>document.getElementById(id),rows=x=>Array.isArray(x)?x:Object.values(x||{}),money=n=>'$'+(Number(n||0)/100).toFixed(2),when=n=>new Date(Number(n)*1000).toLocaleString();
let data,tab='world',busy=false,timer,selectedGang='',selectedTown='';
function el(tag,t,p,c){const n=document.createElement(tag);if(t!==undefined&&t!==null)n.textContent=String(t);if(c)n.className=c;if(p)p.append(n);return n}
function button(p,t,fn,off=false,c=''){const b=el('button',t,p,c);b.type='button';b.disabled=busy||off;b.onclick=fn;return b}
function post(route,d={}){return fetch('https://'+GetParentResourceName()+'/'+route,{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(d)}).then(r=>r.json())}
function send(op,detail={}){if(busy)return;busy=true;$('status').textContent='Processing…';for(const b of document.querySelectorAll('#law button'))b.disabled=true;clearTimeout(timer);timer=setTimeout(()=>{busy=false;$('status').textContent='No confirmation. Refresh before retrying.';render()},15000);post('action',{op,...detail}).then(r=>{if(!r.ok){busy=false;render()}}).catch(()=>{busy=false;render()})}
function heading(p,t,d){el('div','THE UNDERWORLD',p,'eyebrow');el('h2',t,p);if(d)el('p',d,p,'muted')}
function card(p,t,d){const a=el('article',undefined,p,'card');if(t)el('h3',t,a);if(d)el('p',d,a,'muted');return a}
function metric(p,t,v){const a=el('div',undefined,p,'metric');el('small',t,a);el('strong',v,a)}
function field(p,t,v='',type='text'){const l=el('label',t,p),n=el('input',undefined,l);n.type=type;n.value=v;return n}
function select(p,t,opts,v){const l=el('label',t,p),n=el('select',undefined,l);for(const [id,label] of opts)el('option',label,n).value=String(id);if(opts.some(x=>String(x[0])===String(v)))n.value=String(v);return n}
function table(p,headers,records){const t=el('table',undefined,p,'table'),head=el('tr',undefined,t);for(const h of headers)el('th',h,head);for(const record of records){const r=el('tr',undefined,t);for(const value of record){const c=el('td',undefined,r);if(typeof value==='function')value(c);else c.textContent=value??''}}return t}
function empty(p,t){el('div',t,p,'empty')}
const gang=id=>rows(data.gangs).find(g=>g.id===id),gname=id=>gang(id)?.name||'Unaffiliated',town=id=>data.townConfig?.[id]?.name||id,rank=()=>Number(data.member?.rank_no||0),mine=()=>data.member?.gang_id,local=()=>!!data.town,leader=()=>rank()===4,standing=n=>n>=600?'Notorious':n>=300?'Established':n>=100?'Outlaw':n>=25?'Known':'Unknown',feudLabel=n=>n>=90?'Leadership challenge':n>=75?'Open conflict':n>=50?'Feud':n>=25?'Hostile':'Neutral';
function choose(next){if(!busy){tab=next;render()}}
function color(id){let n=0;for(const c of id)n=(n*31+c.charCodeAt(0))>>>0;return ['#a67250','#788c9e','#858d56','#9b6b85','#b2a068','#8f7761'][n%6]}
function world(p){
 heading(p,'Territory & influence','Gang influence changes through criminal operations, NPC decisions and rival contests.');
 const m=el('div',undefined,p,'metrics');metric(m,'Organisations',rows(data.gangs).length);metric(m,'On-duty sheriffs',data.police);metric(m,'Your standing',standing(Number(data.member?.fame||0)));
 const g=el('div',undefined,p,'world-grid');
 for(const t of rows(data.towns)){const a=card(g,town(t.id),data.townConfig[t.id].region);const inf=rows(data.influence).filter(x=>x.town===t.id&&Number(x.points)>0),sum=Math.max(100,inf.reduce((s,x)=>s+Number(x.points),0));const b=el('div',undefined,a,'territory');for(const x of inf){const v=el('span',undefined,b);v.style.width=100*Number(x.points)/sum+'%';v.style.background=color(x.gang_id);v.title=gname(x.gang_id)}
 for(const x of inf){const r=el('div',undefined,a,'row');const k=el('span','●',r);k.style.color=color(x.gang_id);el('strong',gname(x.gang_id),r);el('span',Math.floor(100*Number(x.points)/sum)+'%',r)}
 el('p','Heat '+t.heat+'/100 · Protection: '+(t.protection?gname(t.protection):'None'),a,'muted');el('p','Local criminal reserve '+money(t.reserve),a,'muted');
 if(local()&&leader()&&data.town===t.id&&!t.protection)button(a,'Demand protection',()=>send('protection'),false,'primary');
 }
 el('h3','Underworld news',p);for(const h of rows(data.history).slice(0,18)){const a=el('div',undefined,p,'record');el('small',when(h.created)+' · '+town(h.town)+' · '+h.kind,a);el('p',h.detail,a)}
}
function gangs(p){
 if(data.member?.kind==='player'){const h=card(p,'Gang headquarters',data.hq?.name||'No headquarters registered');if(data.hq)button(h,'Mark headquarters',()=>post('mark',{x:data.hq.x,y:data.hq.y,z:data.hq.z,name:data.hq.name}));if(Number(data.member.rank_no)===4)button(h,'Register property headquarters',()=>send('setHQ'));}

 heading(p,'Gang registry','Join an NPC faction or register an independent player organisation.');
 if(data.member){const a=card(p,data.member.gang_name,data.ranks[data.member.rank_no]+' · '+data.member.specialty);const m=el('div',undefined,a,'metrics');metric(m,'Fame',data.member.fame);metric(m,'Gang treasury',money(data.member.treasury));metric(m,'Home contact',town(data.member.home)||'NPC network');
 if(data.member.kind==='player'){const r=el('div',undefined,a,'inline'),n=field(r,'Treasury amount ($)','1','number');button(r,'Deposit',()=>send('depositGang',{amount:Math.round(Number(n.value)*100)}),!local()||rank()<2);button(r,'Withdraw',()=>send('withdraw',{amount:Math.round(Number(n.value)*100)}),!local()||!leader());button(a,'Open hideout storage',()=>send('hideout'),(data.town!==data.member.home&&!data.hqAccess)||rank()<2,'primary')}
 if(rank()<4)button(a,'Leave gang',()=>send('leave'),!local(),'quiet');
 const members=rows(data.members);table(a,['Member','Rank','Management'],members.map(x=>[x.name,data.ranks[x.rank_no],td=>{if(leader()&&Number(x.rank_no)<4){const r=select(td,'Rank',[[1,'Associate'],[2,'Member'],[3,'Captain']],x.rank_no);button(td,'Set rank',()=>send('rank',{id:x.character_id,rank:Number(r.value)}),!local());button(td,'Remove',()=>send('kick',{id:x.character_id}),!local(),'danger');if(Number(x.rank_no)>=2)button(td,'Transfer leadership',()=>{if(confirm('Transfer gang leadership to '+x.name+'?'))send('transferLeadership',{id:x.character_id})},!local(),'quiet')}}]));
 if(rank()>=3&&data.member.kind==='player'){const x=select(a,'Nearby character',[['','Select'],...rows(data.nearby).map(p=>[p.source,p.name])]);button(a,'Invite',()=>send('invite',{target:Number(x.value)}),!local()||!rows(data.nearby).length)}
 }else{
 if(data.invite){const a=card(p,'Invitation · '+data.invite.name);button(a,'Accept',()=>send('acceptInvite'),!local(),'primary')}
 const a=card(p,'Found a gang','Registration '+money(data.fee));const r=el('div',undefined,a,'inline'),n=field(r,'Gang name'),s=select(r,'Specialty',[['theft','Theft'],['arms','Arms'],['smuggling','Smuggling'],['forgery','Forgery'],['bootlegging','Bootlegging']]);button(a,'Register organisation',()=>send('create',{name:n.value,specialty:s.value}),!local(),'primary')
 }
 const g=el('div',undefined,p,'grid');for(const x of rows(data.gangs)){const a=card(g,x.name,x.kind==='npc'?'NPC organisation':'Player organisation');el('p',x.specialty+' · '+standing(Number(x.fame))+' · '+x.fame+' fame',a,'muted');if(!data.member&&x.kind==='npc')button(a,'Join as associate',()=>send('join',{id:x.id}),!local(),'primary')}
}
function market(p){heading(p,'Black market','Regional supply and demand determine prices. Goods are actual persistent inventory items.');if(!local())return empty(p,'Visit an underworld contact to trade.');const g=el('div',undefined,p,'grid');for(const x of rows(data.market)){const d=data.goods[x.item];if(!d)continue;const a=card(g,d.name,d.kind+' · You carry '+(data.counts?.[x.item]||0));el('p','Stock '+x.stock+' · Demand '+x.demand,a,'muted');el('div',money(x.buy)+' buy / '+money(x.sell)+' sell',a,'price');const n=field(a,'Quantity','1','number');n.min='1';n.max='20';const r=el('div',undefined,a,'row');button(r,'Buy',()=>send('buy',{item:x.item,quantity:Number(n.value)}),!Number(x.stock)||!!data.order,'primary');button(r,'Sell',()=>send('sell',{item:x.item,quantity:Number(n.value)}),!Number(x.demand)||!(data.counts?.[x.item]>0)||!!data.order)}}
function workshops(p){
 heading(p,'Underground workshops','Use an authorized property workstation. Supplies and output use your persistent inventory.');
 const w=data.workshop;if(!w)return empty(p,'Approach a brewery, apothecary, carpentry or gunsmith station on a property you can work at.');
 el('p',w.plotName+' · '+w.name,p,'muted');
 el('p','Supplies carried: '+(data.counts?.outlaw_material||0),p,'muted');
 const g=el('div',undefined,p,'grid');for(const [id,x] of Object.entries(data.recipes||{})){if(!w.recipes[id])continue;const a=card(g,x.label,data.goods[x.item].name+' × '+x.out);el('p',x.cost+' supplies · '+x.seconds+' sec / batch · '+x.skill,a,'muted');const n=field(a,'Batches','1','number');n.min='1';n.max='3';button(a,'Queue production',()=>send('craft',{id,quantity:Number(n.value),plot:w.plot,fixture:w.fixture}),!!data.order||Number(data.counts?.outlaw_material||0)<x.cost,'primary')}
 if(data.order?.kind==='craft')button(p,'Collect / finish',()=>send('collect'),false,'primary');
}
function cases(p){
 heading(p,'Witness reports','Police suspicion is kept in the sheriff case registry. It appears only after someone reports observed illegal production.');
 if(data.lawInvestigator){const a=card(p,'Property investigations','On-duty officers manage evidence, warrants and property locations in the Sheriff menu.');button(a,'Open Sheriff investigations',()=>post('openSheriff').catch(()=>{}),false,'primary');return}
 const a=card(p,'Report observed illegal workshop');
 if(data.observation){el('p',data.observation.name+' · '+data.observation.station,a);button(a,'Submit witness report',()=>send('witness'),false,'primary')}
 else{empty(a,'No active illicit workshop is observable from here.');el('p','Stand beside an active workshop and refresh this menu, or use /reportworkshop nearby. Own work cannot be reported as independent evidence.',a,'muted')}
}
function activities(p){heading(p,'Criminal opportunities','Shop cash is independent of NPC gang reserves. Major raids require an active sheriff.');
 if(data.order){const o=data.order,a=card(p,'Active operation · '+o.kind,o.state+' · '+town(o.town));el('p',Number(o.available_at)>data.now?'Ready '+when(o.available_at):'Ready for collection or settlement.',a,'muted');if(o.kind!=='robbery'&&o.kind!=='heist')button(a,'Collect / finish',()=>send('collect'),false,'primary');else el('p','Complete the operation in the world.',a,'muted')}
 const a=card(p,'Store raid',data.raidCash?'Location: '+data.raidCash.name:'Approach any managed retail shop.');
 const t=data.raidCash,remaining=t?Math.max(0,Number(t.next_robbery)-data.now):0;
 if(t){el('p','Shop cash: '+money(t.reserve),a);el('p',remaining>0?'Shop cooldown: '+Math.ceil(remaining/60)+' min remaining':Number(t.reserve)<t.minorMin?'Reserve depleted · replenishes every 15 minutes':'Minor '+money(t.minorMin)+'–'+money(Math.min(t.minorMax,Number(t.reserve)))+' / major '+(Number(t.reserve)<t.majorMin?'insufficient cash':money(t.majorMin)+'–'+money(Math.min(t.majorMax,Number(t.reserve)))),a,'muted')}
 el('p','Intimidate the shopkeeper in the world. Demand money appears when the clerk complies. No ledger required.',a,'muted');
 const camps=card(p,'Gang camp contacts','Visit a contact to trade and manage the gang.');for(const t of rows(data.camps)){button(camps,t.name,()=>post('mark',{x:t.x,y:t.y,z:t.z,name:t.name}));}
 const rail=card(p,'Freight depot raids','Steal stationary freight from established logistics depots. Moving-train robberies are not available yet.');
 for(const t of rows(data.rail)){
  const a=card(rail,t.name,t.near?'At depot · ready to raid':'Travel to depot');
  button(a,'Track freight depot',()=>post('mark',{id:t.id,x:t.x,y:t.y,z:t.z,name:t.name}).catch(()=>{}),false,'primary');
  if(t.near){button(a,'Raid freight cargo',()=>send('freightRaid',{id:t.id,major:false}));button(a,'Major freight raid',()=>send('freightRaid',{id:t.id,major:true}),!data.member||Number(data.member.fame)<100||Number(data.police)<Number(data.majorPolice));}
 }
 el('p','Follow the route and gold ground marker. At the depot, use G to start the raid. Small raids begin immediately.',rail,'muted');
 el('p','Bank and freight operations pay only after the crew delivers the cargo. Major operations require two gang members and an active sheriff.',rail,'muted');
 el('h3','Criminal supply contracts',p);for(const x of rows(data.contracts)){const a=card(p,gname(x.gang_id),town(x.origin)+' → '+town(x.destination));el('p',(data.goods[x.item]?.name||x.item)+' × '+x.quantity+' · Expires '+when(x.expires),a);el('div',money(x.reward),a,'price');if(x.state==='open')button(a,'Accept',()=>send('acceptContract',{id:x.id}),data.town!==x.origin,'primary');if(x.state==='accepted')button(a,'Deliver goods',()=>send('deliverContract',{id:x.id}),data.town!==x.destination||!!data.order,'primary')}
 if(!rows(data.contracts).length)empty(p,'No open contracts. NPC gangs refresh opportunities periodically.');
}
function diplomacy(p){
 heading(p,'Rivalries & challenges','Influence contests are abstract strategic events. Player leadership contests require acceptance.');if(!mine())return empty(p,'Join a gang to view its relationships.');
 const others=rows(data.gangs).filter(g=>g.id!==mine());for(const g of others){const rel=rows(data.relations).find(x=>[x.gang_a,x.gang_b].includes(mine())&&[x.gang_a,x.gang_b].includes(g.id));const n=Number(rel?.feud||0),a=card(p,g.name,feudLabel(n));el('p',n+'/100 feud'+(Number(rel?.pact_until)>data.now?' · Ceasefire until '+when(rel.pact_until):''),a,'muted');const m=el('div',undefined,a,'meter');el('i',undefined,m).style.width=n+'%';
 if(leader()&&local()){const r=el('div',undefined,a,'row');button(r,'Pressure rival ($1)',()=>send('rivalry',{id:g.id}),Number(rel?.pact_until)>data.now);button(r,'Send tip to sheriff',()=>send('tip',{id:g.id}),n<25);button(r,'Negotiate ceasefire ($2)',()=>send('truce',{id:g.id}),g.kind!=='npc'||!n);button(r,'Leadership contest',()=>send('challenge',{id:g.id}),n<90,'danger');if(g.kind==='npc'&&n>=50){const v=field(a,'Bounty ($)','5','number');button(a,'Post NPC bounty',()=>send('bounty',{id:g.id,amount:Math.round(Number(v.value)*100)}))}}
 }
 for(const x of rows(data.challenges)){const a=card(p,'Leadership challenge',gname(x.challenger)+' vs '+gname(x.rival)+' · '+town(x.town));if(x.rival===mine()&&leader()){button(a,'Accept strategic contest',()=>send('acceptChallenge',{id:x.id}),data.town!==x.town,'primary');button(a,'Decline',()=>send('declineChallenge',{id:x.id}),!local())}}
}
function nemesis(p){heading(p,'Nemesis registry','Persistent NPC leaders and captains have traits, ambitions, grudges and a record of past encounters.');const g=el('div',undefined,p,'grid');for(const n of rows(data.nemeses)){const a=card(g),r=el('div',undefined,a,'rowtop');el('div',n.name?.[0]||'?',r,'portrait');const q=el('div',undefined,r);el('h3',n.name,q);el('small',gname(n.gang_id)+' · '+(Number(n.rank_no)===4?'Leader':Number(n.rank_no)===3?'Captain':'Member')+' · '+n.state,q);el('p',n.trait+' · '+n.encounters+' encounters',a,'muted');for(const k of ['combat','leadership','loyalty','ambition','grudge']){const t=el('div',undefined,a,'stat');el('small',k,t);el('i',undefined,el('div',undefined,t,'meter')).style.width=n[k]+'%';el('small',n[k],t)}if(n.rival)el('p','Rival: '+gname(n.rival),a,'dangerText')}}
function bounties(p){heading(p,'Underworld bounty board','Escrow-funded, abstract NPC rival encounters. No player assassination contracts.');for(const x of rows(data.bounties)){const a=card(p,gname(x.target),'Posted by '+gname(x.issuer));el('div',money(x.amount),a,'price');button(a,'Attempt rival encounter',()=>send('claimBounty',{id:x.id}),!local()||!!data.order,'primary')}if(!rows(data.bounties).length)empty(p,'No open bounties.')}
function render(){if(!data)return;$('title').textContent=data.town?town(data.town)+' contact':'Underworld ledger';const h=$('identity');h.replaceChildren();el('small',data.member?.gang_name||'Unaffiliated',h);el('strong',data.member?standing(Number(data.member.fame)):'Independent',h);const nav=$('tabs');nav.replaceChildren();for(const [id,label] of [['world','Territories'],['gangs','Gangs'],['market','Black market'],['workshops','Workshops'],['activities','Operations'],['diplomacy','Diplomacy'],['nemesis','Nemeses'],['bounties','Bounties'],['cases','Witness reports']])button(nav,label,()=>choose(id),false,id===tab?'active':'');$('close').disabled=busy;$('refresh').disabled=busy;const p=$('content');p.replaceChildren();if(data.order&&tab!=='activities'){const r=el('div',undefined,p,'row');el('strong','Pending: '+data.order.kind+' · '+data.order.state,r);button(r,'View operation',()=>choose('activities'))}({world,gangs,market,workshops,activities,diplomacy,nemesis,bounties,cases})[tab](p)}
function close(){$('law').hidden=true;data=null;busy=false;clearTimeout(timer);post('close').catch(()=>{})}
$('close').onclick=close;$('refresh').onclick=()=>send('refresh');document.addEventListener('keydown',e=>{if(e.key==='Escape'&&data&&!busy)close()});
window.addEventListener('message',e=>{const m=e.data;if(m.type==='view'){if(!data){tab=m.data.raid?'activities':'world';$('status').textContent=''}data=m.data;busy=false;clearTimeout(timer);$('law').hidden=false;render()}else if(m.type==='notice'){$('status').textContent=m.message;busy=false;clearTimeout(timer);render()}else if(m.type==='close'){$('law').hidden=true;data=null;busy=false;clearTimeout(timer)}});

window.addEventListener('message',e=>{const m=e.data;if(m.type==='raidStart'){$('raidDistance').hidden=true;$('raidType').textContent='UNDERWORLD · STORE RAID';$('raidHint').textContent='Stay nearby while the clerk complies';$('raidHud').hidden=false;$('raidName').textContent=m.data.name+(m.data.major?' · Major raid':' · Store raid');$('raidTime').textContent=m.data.duration+' seconds remaining';$('raidBar').style.width='0%'}else if(m.type==='raidProgress'){$('raidTime').textContent=m.remaining>0?'Shopkeeper is handing over the money…':'Settling reward…';$('raidBar').style.width=Math.min(100,Math.max(0,100*(1-m.remaining/m.duration)))+'%'}else if(m.type==='raidEnd'){$('raidHud').hidden=true}});
window.addEventListener('message',e=>{const m=e.data;if(m.type==='fearStage'){const label={nervous:'Nervous',frightened:'Frightened',complying:'Complying'}[m.stage];$('fearHud').hidden=!label;$('fearRole').textContent=m.kind==='bank'?'BANK CLERK':m.kind==='gunsmith'?'GUNSMITH':'SHOPKEEPER';$('fearText').textContent=label||''}else if(m.type==='raidStart')$('fearHud').hidden=true});
let worldOperation, trackedFreight=false;
window.addEventListener('message',e=>{
 const m=e.data;
 if(m.type==='operation'){
  worldOperation=m.data;$('trackHud').hidden=true;$('raidHud').hidden=false;$('fearHud').hidden=true;$('raidDistance').hidden=false;
  $('raidType').textContent=({lobby:'UNDERWORLD · RECRUIT CREW',work:'UNDERWORLD · SECURE CARGO',escape:'UNDERWORLD · DELIVER CARGO'})[m.data.phase];
  $('raidName').textContent=m.data.phase==='escape'?(m.data.destination||m.data.name):m.data.name;
  $('raidHint').textContent=m.data.phase==='lobby'?(m.data.leader?'Recruit at least one gang member here, then press G to begin.':'Wait here for your crew leader to begin.'):m.data.phase==='work'?'Remain in this area while the cargo is secured.':'Follow the GPS route to the named contact, then press G.';
  $('raidTime').textContent=m.data.remaining+' s';$('raidBar').style.width='100%';
  $('raidDistance').textContent=m.data.phase==='lobby'?'Crew: '+m.data.count+' / 4':'';
 }else if(m.type==='operationTimer'&&worldOperation){
  $('raidTime').textContent=m.remaining+' s';$('raidBar').style.width=Math.max(0,Math.min(100,100*m.remaining/Math.max(1,worldOperation.remaining)))+'%';
  if(worldOperation.phase==='escape'){$('raidDistance').textContent=m.distance+' m';$('raidHint').textContent=m.near?'G — Deliver stolen cargo (or /underworldready).':'Follow the GPS route to the named contact, then press G.';}
  else if(worldOperation.phase==='lobby'){$('raidDistance').textContent='Crew: '+worldOperation.count+' / 4';if(worldOperation.leader)$('raidHint').textContent=worldOperation.count>=2?'G — Begin major raid (or /underworldready).':'Recruit at least one gang member here, then press G to begin.';}
  else $('raidDistance').textContent=m.near?'At objective':m.distance+' m';
 }else if(m.type==='operationEnd'){worldOperation=null;$('raidHud').hidden=true}
 else if(m.type==='track'){trackedFreight=m.freight===true;$('trackHud').hidden=false;$('trackName').textContent=m.name;$('trackDistance').textContent='';$('trackHint').textContent='Follow the GPS route and gold ground marker.';}
 else if(m.type==='trackDistance'){$('trackDistance').textContent=m.distance+' m';$('trackHint').textContent=m.near?(trackedFreight?'G — Raid freight cargo':'Destination reached. Open /outlaw to interact.'):'Follow the GPS route and gold ground marker.';}
 else if(m.type==='trackEnd'){$('trackHud').hidden=true;trackedFreight=false}
});
