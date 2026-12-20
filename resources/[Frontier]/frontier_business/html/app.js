'use strict';
const $=id=>document.getElementById(id),vals=o=>Object.values(o||{}),money=n=>'$'+(Number(n||0)/100).toFixed(2);
let state=null,companyId=null,tab='overview',tradeTab='market',fixtureTab='shop',menuCategory='all',pending=null,sequence=0,timeout=null,mode='management',propertySelection={};
let ticketTimers=[];
function updateTicketTimers(){if(document.body.hidden)return;for(const x of ticketTimers){const left=Math.max(0,Math.ceil((x.until-Date.now())/1000));x.node.textContent=left+' '+(window.FrontierLocale?.t('seconds left')||'seconds left');if(left===0&&x.button)x.button.disabled=true}}
setInterval(updateTicketTimers,1000);
const decode=v=>{if(typeof v!=='string')return v||{};try{return JSON.parse(v)||{}}catch{return {}}};
const names={hospitalityMode:'Service mode',hospitalityServe:'Serve order',hospitalityCancel:'Cancel table order',hospitalityStaff:'Save role',stock:'Storage access',deposit:'Deposit stock',retrieve:'Withdraw stock',retail:'Retail sales',farm:'Farming',production:'Production',trade:'Trade contracts',hire:'Hire & dismiss',ranks:'Manage ranks',finance:'View finances',withdraw:'Withdraw funds',licenses:'Manage licenses',locations:'Manage locations',logs:'View logs'};
const hL=(en,de)=>window.FrontierLocale?.language==='en'?en:de;
const hIcon=id=>/coffee|tea|milk|juice|water|beer|wine|whiskey|brandy|rum|punch|spritzer/.test(id)?(/coffee|tea/.test(id)?'☕':'🥃'):/bread|toast|sandwich/.test(id)?'🍞':/pie|tart|pancake/.test(id)?'🥧':/soup|chowder|stew/.test(id)?'🥣':/fish/.test(id)?'🐟':'🍽';
const label=k=>names[k]||String(k).replace(/_/g,' ');
const amount=i=>i.value.trim()===''?NaN:Math.round(Number(i.value)*100);
const number=i=>i.value.trim()===''?NaN:Number(i.value);
function el(tag,text,parent,cls){const n=document.createElement(tag);if(text!==undefined)n.textContent=String(text);if(cls)n.className=cls;if(parent)parent.append(n);return n}
function button(p,t,fn,opts={}){const b=el('button',t,p,opts.cls);b.type='button';b.disabled=!!opts.disabled;b.onclick=fn;if(opts.action)b.dataset.action='true';return b}
function field(p,title,type='text',value=''){const l=el('label',undefined,p,'field');el('span',title,l);const i=el('input',undefined,l);i.type=type;i.value=value;if(type==='number')i.step='any';return i}
function select(p,title,items,value=''){const l=el('label',undefined,p,'field');el('span',title,l);const s=el('select',undefined,l);if(!items.length){let o=el('option','No options available',s);o.value='';s.disabled=true}else for(const [v,t] of items){let o=el('option',t,s);o.value=String(v)}if(items.some(([v])=>String(v)===String(value)))s.value=String(value);return s}
function check(p,k,on=false){let l=el('label',undefined,p,'check'),i=el('input',undefined,l);i.type='checkbox';i.checked=!!on;el('span',label(k),l);return i}
function actions(p){return el('div',undefined,p,'actions')}
function panel(p,t){let n=el('section',undefined,p,'panel');if(t)el('h3',t,n);return n}
function intro(p,t,d){el('h2',t,p);el('p',d,p,'intro')}
function empty(p,t){el('div',t,p,'empty')}
function hint(p,t){el('p',t,p,'hint')}
function row(p,t,sub){let r=el('div',undefined,p,'row'),d=el('div',undefined,r);el('strong',t,d);if(sub)el('small',sub,d);return r}
function detail(p,obj){el('div',typeof obj==='string'?obj:JSON.stringify(obj,null,2),p,'details')}
function metric(p,t,v){let x=el('div',undefined,p,'metric');el('span',t,x);el('strong',v,x)}
function status(msg,kind=''){let s=$('status');s.textContent=msg;s.className=kind}
function post(route,d={}){return fetch('https://'+GetParentResourceName()+'/'+route,{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(d)}).then(r=>r.json())}
function lock(){document.querySelectorAll('[data-action]').forEach(b=>{if(pending){if(!b.disabled)b.dataset.locked='1';b.disabled=true}else if(b.dataset.locked){b.disabled=false;delete b.dataset.locked}})}
function release(){pending=null;clearTimeout(timeout);lock()}
function act(action,data={}){
 if(pending)return;
 if(Object.values(data).some(v=>typeof v==='number'&&!Number.isFinite(v))){status('Complete all required fields first.','error');return}
 const request=++sequence;pending={request,action};status('Submitting '+label(action)+'…','pending');lock();
 timeout=setTimeout(()=>{if(pending?.request===request){release();status('No server response. Refresh before retrying; the request may already have been accepted.','error')}},12000);
 post('action',{action,data,request}).then(r=>{if(!r.ok&&pending?.request===request){release();status('The menu is no longer active. Reopen it.','error')}}).catch(()=>{if(pending?.request===request){release();status('Unable to contact the game client.','error')}});
}
function submit(p,t,a,d,opts={}){const b=button(p,t,()=>act(a,typeof d==='function'?d():d),{...opts,action:true});b.dataset.questTarget=a;return b}
function csubmit(p,t,b,a,d={},opts={}){return submit(p,t,a,()=>({company:b.id,...(typeof d==='function'?d():d)}),opts)}
function tabs(p,items,current,change){let n=el('div',undefined,p,'subnav');for(const [k,t] of items)button(n,t,()=>change(k),{cls:k===current?'active':''});return n}
function company(){return vals(state?.companies).find(b=>b.id===companyId)}
function rights(b,k){return b.status==='active'&&(b.owner||!!b.rights?.[k])}
function setTab(k){tab=k;render();const b=company();if(!b||pending)return;const data={trade:b.trade,stock:b.stock,history:b.logs,workplaces:b.workplaces,finance:b.stats,venues:b.venues};const perm={trade:'trade',stock:'stock',history:'logs',workplaces:'ranks',finance:'finance',venues:'retail'}[k];if(perm&&(b.owner||rights(b,perm))&&data[k]===undefined)act('ledgerSection',{company:b.id,section:k})}
function sectionNav(nav,pages,sections,current,change){
 for(const [heading,items] of window.FrontierWorkspace.group(pages,sections)){const box=el('div',undefined,nav,'fw-nav-section');el('div',heading,box,'fw-nav-label');for(const [key,title] of items){const control=button(box,title,()=>change(key),{cls:key===current?'active':''});control.dataset.fwKey=key;if(key===current)control.setAttribute('aria-current','page')}}
}
function render(){
 if(!state)return;ticketTimers=[];const root=$('content'),nav=$('nav'),ctx=$('context');root.replaceChildren();nav.replaceChildren();ctx.replaceChildren();
 if(state.fixture){mode='fixture';renderFixture(root,state.fixture,nav,ctx);lock();return}
 root.classList.remove('fixture-content');mode='management';const companies=vals(state.companies);
 if(companyId===null||(companyId!==''&&!companies.some(b=>b.id===companyId)))companyId=companies[0]?.id||'';
 const b=company();const options=[['','Personal'],...companies.map(c=>[c.id,c.name+(c.status==='active'?'':' · '+c.status)])];
 const picker=select(ctx,'Working as',options,companyId);picker.onchange=()=>{companyId=picker.value;tab='overview';render()};
 let pages=b?[['overview','Overview'],['finance','Finances'],['employees','Employees & ranks'],['recruitment','Employment & recruitment'],['ownership','Ownership & votes'],['property','Properties'],...(rights(b,'retail')?[['venues','Establishments']]:[]),...(b.owner?[['workplaces','Workplaces & assignments']]:[]),['stock','Storage'],['trade','Trade'],['licenses','Licenses'],['receipts','Receipts'],['invoices','Invoices'],['history','Activity log']]:[['overview','Personal overview'],['licenses','Personal licenses'],['receipts','Personal receipts'],['invoices','Invoices'],['orders','Purchases']];
 pages.push(['inbox','Invitations'],['registry','Government registry']);
 if(!pages.some(([k])=>k===tab))tab='overview';
 nav.dataset.fwNav='business';
 sectionNav(nav,pages,[['Daily operations',['overview','venues','stock','trade','property','workplaces']],['People & management',['employees','recruitment','ownership','finance']],['Records & documents',['licenses','receipts','invoices','history','orders','inbox','registry']]],tab,setTab);
 const handlers={overview:overview,finance:finance,employees:employees,recruitment:recruitment,ownership:ownership,property:property,venues:venues,workplaces:workplaces,stock:stock,trade:trade,licenses:licenses,receipts:receipts,invoices:invoices,history:history,orders:orders,inbox:inbox,registry:registry};
 handlers[tab](root,b);lock();
}
function overview(p,b){
 intro(p,b?b.name:'Personal ledger',b?b.description:'Review your personal permits, invitations and purchases.');
 const m=el('div',undefined,p,'metrics');
 if(b){metric(m,'Company status',b.status);metric(m,'Bank balance',b.balance===undefined?'Private':money(b.balance));metric(m,'Employees',vals(b.employees).length);metric(m,'Registered locations',vals(b.locations).length);
 let s=panel(p,'What would you like to do?');const shortcuts=el('div',undefined,s,'fw-work-grid');for(const [k,title,description,allowed] of [['venues','Run an establishment','Find your saloons, restaurants and sales counters.',rights(b,'retail')],['stock','Manage stock','Check inventories and move goods.',rights(b,'stock')],['trade','Buy and sell goods','Create orders and arrange deliveries.',rights(b,'trade')],['employees','Manage employees','Edit ranks and employee permissions.',b.owner||rights(b,'ranks')||rights(b,'hire')],['recruitment','Hire workers','Post jobs and review applicants.',b.owner||rights(b,'hire')],['finance','Manage finances','Review the company account, taxes and payments.',rights(b,'finance')],['property','Manage company properties','Review company locations and property access.',true]]){if(!allowed)continue;const card=el('article',undefined,shortcuts,'fw-work-card');el('h3',title,card);el('p',description,card);button(card,'Open',()=>setTab(k))}
 hint(s,'Company registration is available at the government registry; licenses are purchased at banks. Property rights and stock ownership are separate.');
 if(b.status==='liquidating')hint(s,'Recovery ends '+new Date(Number(b.liquidate_until)*1000).toLocaleString()+'.');}
 else{metric(m,'Companies',vals(state.companies).length);metric(m,'Licenses',vals(state.personal).length);metric(m,'Invitations',vals(state.invites).length+vals(state.offers).length);metric(m,'Paid purchases',vals(state.orders).length)}
}
function invoices(p,b){intro(p,'Invoices','Issue and voluntarily pay bills for goods or services.');if(!state.commerceReady){hint(p,'Commerce migration required');return}if(b&&!rights(b,'finance')){hint(p,'Finance permission required');return}const id=b?b.id:state.character,typ=b?'company':'character';let s=panel(p,'Issue invoice'),targetType=select(s,'Recipient',[['character','Online player ID'],['company','Company ID']]),target=field(s,'Player server ID or company ID'),description=field(s,'Description'),value=field(s,'Amount (USD)','number');submit(s,'Issue invoice','invoiceCreate',()=>({company:b?.id,targetType:targetType.value,target:target.value,description:description.value,amount:amount(value)}));s=panel(p,'Invoice book');for(const v of vals(b?b.invoices:state.invoices)){const outgoing=v.issuer_type===typ&&v.issuer_id===id;let x=row(s,v.description,(outgoing?'Issued to '+v.payer_id:'From '+v.issuer_id)+' · '+money(v.amount)+' · '+v.state);if(v.state==='pending'){if(outgoing)submit(x,'Cancel','invoiceCancel',{company:b?.id,id:v.id});else{submit(x,'Pay','invoicePay',{company:b?.id,id:v.id});submit(x,'Decline','invoiceDecline',{company:b?.id,id:v.id})}}}}
function finance(p,b){intro(p,'Finances','Manage the company bank account, taxes and dividend policies.');const m=el('div',undefined,p,'metrics');metric(m,'Bank balance',b.balance===undefined?'Private':money(b.balance));metric(m,'Base tax debt',money(b.debt));metric(m,'Withdrawal limit',money(b.withdrawal_limit));metric(m,'Daily withdrawals allowed',b.daily_limit);if(b.stats){metric(m,'7-day cash inflow',money(b.stats.credits));metric(m,'7-day cash outflow',money(b.stats.debits));metric(m,'Net cash movement',money(Number(b.stats.credits)-Number(b.stats.debits)));let best=panel(p,'Best-selling counter products · last 7 days');for(const x of vals(b.stats.best))row(best,x.item_id,x.units+' sold · '+money(x.revenue));hint(best,'Cash movement includes transfers; not accounting profit.')}else if(state.commerceReady&&rights(b,'finance'))csubmit(panel(p,'Financial statistics'),'Load 7-day statistics',b,'ledgerSection',{section:'finance'});
 let c=el('div',undefined,p,'columns'),s=panel(c,'Transfer funds'),i=field(s,'Amount (USD)','number');if(rights(b,'withdraw'))csubmit(actions(s),'Withdraw',b,'withdraw',()=>({amount:amount(i)}));if(b.owner&&b.status==='active')csubmit(actions(s),'Deposit',b,'deposit',()=>({amount:amount(i)}));if(rights(b,'finance'))csubmit(actions(s),'Pay base tax',b,'payTax',{}, {disabled:Number(b.debt)<=0});
 if(!b.owner||b.status!=='active')return;
 s=panel(c,'Withdrawal rules');let limit=field(s,'Maximum withdrawal (USD)','number',Number(b.withdrawal_limit)/100),daily=field(s,'Daily count','number',b.daily_limit);csubmit(s,'Propose changes',b,'policy',()=>({limit:amount(limit),daily:number(daily)}));hint(s,'All owners must approve these changes.');
 s=panel(c,'Dividend payout');let d=field(s,'Distribution amount (USD)','number');csubmit(s,'Propose distribution',b,'dividend',()=>({amount:amount(d)}));
 s=panel(c,'Automatic dividend policy');let mode=select(s,'Policy',['disabled','manual','fixed','percentage'].map(k=>[k,k]),b.dividend_mode),value=field(s,'Amount (USD) or percentage','number',Number(b.dividend_amount)/100),reserve=field(s,'Minimum reserve (USD)','number',Number(b.reserve_minor)/100);csubmit(s,'Propose policy',b,'dividendPolicy',()=>({mode:mode.value,amount:amount(value),reserve:amount(reserve)}));hint(s,'Review and approve proposals in Ownership & votes.');
}
function recruitment(p,b){
 intro(p,'Employment & recruitment','Advertise permanent positions and funded one-time work on town employment boards.');
 const s=panel(p,'Employment office');
 if(!rights(b,'hire')){hint(s,'An active company and Hire & dismiss permission are required to manage job advertisements.');return}
 hint(s,'Publish job advertisements, review applications, and approve completed tasks. Reserving paid tasks also requires Withdraw funds permission.');
 button(s,'Open employment management',()=>openRecruitment(b));
}
async function openRecruitment(b){
 try{
  const r=await post('jobs',{company:b.id});
  if(!r.ok)status(r.message||'Employment management could not open.','error');
 }catch(e){status('Employment resource unavailable. Verify frontier_jobs is started.','error')}
}
function employees(p,b){intro(p,'Employees & ranks','Employment is voluntary, and wages are determined by the assigned rank.');let c=el('div',undefined,p,'columns'),s=panel(c,'Employees');const ranks=vals(b.ranks);for(const e of vals(b.employees)){let r=row(s,e.character_id,(ranks.find(x=>x.id===e.rank_id)?.name||'Unknown rank')+(e.onDuty?' · On duty':''));if(b.owner){const pick=select(r,'Change rank',ranks.map(x=>[x.id,x.name]),e.rank_id);csubmit(r,'Apply rank',b,'employeeRank',()=>({target:e.character_id,rank:pick.value}),{disabled:!!e.onDuty})}if(rights(b,'hire'))csubmit(r,'Dismiss',b,'fire',{target:e.character_id},{cls:'danger'})}if(!vals(b.employees).length)empty(s,'No employees yet.');
 if(rights(b,'hire')){s=panel(c,'Recruitment advertisements');button(s,'Manage job postings',()=>setTab('recruitment'));s=panel(c,'Invite employee');let target=field(s,'Online player ID','number'),rank=select(s,'Rank',ranks.map(r=>[r.id,r.name+' · '+money(r.wage)]));csubmit(s,'Send invitation',b,'hire',()=>({target:number(target),rank:rank.value}),{disabled:!ranks.length});if(!ranks.length)hint(s,'Create a rank before hiring.')}
 s=panel(p,'Existing ranks');for(const r of ranks)row(s,r.name,'Level '+r.level_no+' · '+money(r.wage)+' every 10 minutes · '+Object.keys(decode(r.rights)).filter(k=>decode(r.rights)[k]).map(label).join(', '));if(!ranks.length)empty(s,'No ranks configured.');
 if(rights(b,'ranks')){s=panel(p,'Create rank');let n=field(s,'Rank name'),level=field(s,'Hierarchy level','number','1'),w=field(s,'Paycheck per 10 minutes (USD)','number','0'),grid=el('div',undefined,s,'checks'),checks={};for(const k of vals(state.permissions))checks[k]=check(grid,k);csubmit(s,'Create rank',b,'rank',()=>({name:n.value,level:number(level),wage:amount(w),rights:Object.fromEntries(Object.entries(checks).map(([k,v])=>[k,v.checked]))}))}
 if(vals(b.employees).some(e=>e.character_id===state.characterId))submit(panel(p,'Your employment'),'Resign','resign',{}, {cls:'danger'});
}
function ownership(p,b){intro(p,'Ownership & votes','Company ownership is independent from employee ranks.');let s=panel(p,'Shareholders');for(const v of vals(b.shares))row(s,v.character_id,(Number(v.units)/100).toFixed(2)+'%');s=panel(p,'Open proposals');for(const v of vals(b.proposals)){let d=decode(v.payload),r=row(s,label(v.kind),Object.entries(d).filter(([k])=>['amount','limit','daily','mode','reserve','units','target'].includes(k)).map(([k,x])=>k+': '+(['amount','limit','reserve'].includes(k)?money(x):x)).join(' · '));if(b.owner&&b.status==='active'&&v.kind!=='share')csubmit(r,'Approve',b,'vote',{id:v.id})}if(!vals(b.proposals).length)empty(s,'No open proposals.');
 if(b.owner&&b.status==='active'){s=panel(p,'Sell shares');let target=field(s,'Buyer player ID','number'),units=field(s,'Percentage to sell','number'),price=field(s,'Total sale price (USD)','number');csubmit(s,'Offer shares',b,'share',()=>({target:number(target),units:amount(units),amount:amount(price)}));s=panel(p,'Company closure');hint(s,'Closure requires shareholder approval. Operations stop and the recovery period begins.');button(s,'Propose closure',()=>{if(window.confirm('Propose closing this company?'))act('close',{company:b.id})},{cls:'danger',action:true})}
}
let workplaceRank='',workplaceId='';
function workplaces(p,b){
 intro(p,'Workplaces & assignments','Scope each rank to individual registered company fields, enclosures, wells and production stations. Names are shared across ranks.');
 if(b.workplaces===undefined){csubmit(panel(p,'Workplace data'),'Load workplaces',b,'ledgerSection',{section:'workplaces'});return}
 if(!b.workplaceReady){empty(p,'Apply business migration 005_workplaces.sql.');return}
 const contracts=vals(b.constructionContracts);if(contracts.length){const sec=panel(p,'Construction contracts');for(const c of contracts){row(sec,c.name,c.contract.state+' · '+money(c.contract.amount)+' · '+c.stage+' · '+Number(c.point.x).toFixed(0)+', '+Number(c.point.y).toFixed(0));hint(sec,c.contract.state==='offered'?'Visit the construction site to accept as shareholder.':'Assigned construction-rank employees find this site in My Jobs.');}}
 const list=vals(b.workplaces),ranks=vals(b.ranks);if(!list.length){empty(p,'No registered company farms on granted properties. Register facilities through the farm menu first.');return}
 if(!ranks.length){empty(p,'Create employee ranks first.');return}
 const top=panel(p,'Position and workplace');if(!ranks.some(r=>r.id===workplaceRank))workplaceRank=ranks[0].id;if(!list.some(f=>f.id===workplaceId))workplaceId=list[0].id;
 const rank=select(top,'Employee rank',ranks.map(r=>[r.id,r.name]),workplaceRank);rank.onchange=()=>{workplaceRank=rank.value;render()};
 const fsel=select(top,'Workplace',list.map(f=>[f.id,f.name]),workplaceId);fsel.onchange=()=>{workplaceId=fsel.value;render()};
 const f=list.find(f=>f.id===workplaceId),r=ranks.find(r=>r.id===workplaceRank),policy=b.workplacePolicies?.[r.id],entry=policy?.facilities?.[f.id];
 const n=field(top,'Workplace name','text',f.name.slice(0,60));csubmit(top,'Save workplace name',b,'workplaceName',()=>({facility:f.id,name:n.value.trim()}));
 hint(top,f.point.plotName+' · '+f.kind+' · '+(f.crop||f.species||'Empty')+' · '+Number(f.point.x).toFixed(1)+', '+Number(f.point.y).toFixed(1));
 if(!decode(r.rights)[f.kind==='production'?'production':'farm'])hint(top,'This rank also needs the general '+(f.kind==='production'?'Production':'Farming')+' permission. Workplace access never overrides it.');
 if(f.kind==='production'){
  const orders=panel(p,'Production order — '+f.name),o=f.order;
  if(o){row(orders,o.recipe_name,o.completed+' / '+o.target_units+' units complete · '+o.reserved+' reserved');const bar=el('progress',undefined,orders);bar.max=Number(o.target_units);bar.value=Number(o.completed);csubmit(orders,'Close order',b,'productionOrderClose',{facility:f.id},{disabled:Number(o.reserved)>0});}
  else{const recipe=select(orders,'Recipe',vals(f.recipes).map(r=>[r.id,r.name+' · '+r.quantity+' per batch'])),batches=field(orders,'Target batches','number','10');csubmit(orders,'Create production order',b,'productionOrderCreate',()=>({facility:f.id,recipe:recipe.value,batches:number(batches)}),{disabled:recipe.disabled});}
  hint(orders,'Scoped employees work from linked company stock. Progress counts goods actually delivered by the station.');
 }
 if(!policy){hint(top,'Legacy rank: all company farm facilities allowed under existing property grants. Enabling scope denies all fields until explicitly assigned.');button(top,'Enable scoped access',()=>{if(confirm('Enable scoped access? Existing employees lose access to unassigned farm facilities and production stations.'))act('workplaceEnable',{company:b.id,rank:r.id})},{action:true});return}
 const summary=panel(p,'Assigned workplaces');for(const v of list){const a=policy.facilities?.[v.id],rowEl=row(summary,v.name,a?.allowed?Object.keys(a.actions||{}).join(', ')+' · '+a.mode:'Not assigned');button(rowEl,'Edit',()=>{workplaceId=v.id;render()})}
 const edit=panel(p,'Permissions — '+f.name),allow=check(edit,'Allow this workplace',!!entry?.allowed);
 const actionNames={field:['plant','water','fertilize','harvest','clearCrop','fertilizer'],livestock:['water','feed','collect','manure','trainHorse','slaughter'],chicken:['water','feed','collect','manure','slaughter'],well:['fill'],production:['produce']};
 const grid=el('div',undefined,edit,'checks'),checks={};for(const k of actionNames[f.kind]||[])checks[k]=check(grid,k,entry?.actions?.[k]);
 const mode=select(edit,'Assignment style',[['free','Free work'],['auto','Automatic suggestions'],['manual','Manual instruction (only this action)']],entry?.mode||'free');
 const task=select(edit,'Manual task',(actionNames[f.kind]||[]).map(k=>[k,label(k)]),entry?.task||'');
 const crop=f.kind==='field'?select(edit,'Required crop when planting',[['','Any permitted crop'],...Object.entries(b.workplaceCrops||{}).map(([k,v])=>[k,v])],entry?.crop||''):null;
 hint(edit,'Manual instructions are standing orders until changed. Automatic suggestions do not override permissions. Workers use linked stock through farm actions; withdrawal remains a separate rank right.');
 csubmit(edit,'Save permissions & work instruction',b,'workplaceSave',()=>({rank:r.id,facility:f.id,allowed:allow.checked,actions:Object.fromEntries(Object.entries(checks).map(([k,v])=>[k,v.checked])),mode:mode.value,task:task.value,crop:crop?.value.trim()||''}));
}
function venues(p,b){
 intro(p,'Establishments','Find your registered counters and check their setup. Approach a counter to operate it.');
 const s=panel(p,'Registered establishments');
 if(b.venues===undefined){if(b.owner||rights(b,'retail'))csubmit(s,'Load establishments',b,'ledgerSection',{section:'venues'});else empty(s,'Retail permission required');return}
 if(!vals(b.venues).length){empty(s,'No registered counters. Place and register a sales counter on a property with retail rights.');return}
 for(const v of vals(b.venues)){
  const card=panel(s,v.name);row(card,'Establishment type',label(v.kind));row(card,'Venue status',v.open===false?'Closed':'Open');
  if(v.kind!=='store'){row(card,'Venue rating',((Number(v.quality)||0)/20).toFixed(1)+' / 5');row(card,'Customer entrance',v.entrance?'Configured':'Not set')}
  const a=actions(card);csubmit(a,'Open counter nearby',b,'openDirectoryVenue',{id:v.id});button(a,'Mark establishment',()=>post('markVenue',{point:v.point}).then(r=>status(r.ok?'Establishment marked':'Route unavailable',r.ok?'ok':'error')).catch(()=>status('Route unavailable','error')));
 }
}
function property(p,b){
 intro(p,'Properties','Grant the company usage rights on land you personally own. The company does not acquire the property.');
 const plots=vals(state.plots),grants=vals(b.locations),keys=['stock','retail','farm','production'];let s=panel(p,'Existing property agreements');
 for(const g of grants){const plot=plots.find(x=>x.id===g.property_id),r=row(s,plot?.name||g.property_name||g.property_id,keys.filter(k=>decode(g.rights)[k]).map(label).join(' · ')||'No rights');if(plot&&b.status==='active')csubmit(r,'Revoke',b,'revoke',{property:g.property_id},{cls:'danger'})}
 if(!grants.length)empty(s,'No property agreements yet.');
 s=panel(p,'Grant or edit usage rights');if(b.status!=='active'){empty(s,'This company is not active.');return}if(!plots.length){empty(s,'You do not own a settlement. Claim one through the Property system first.');return}
 let selected=propertySelection[b.id]||plots[0].id,plot=select(s,'Your settlement',plots.map(x=>[x.id,x.name||x.id]),selected),grid=el('div',undefined,s,'checks'),checks={};
 const fill=()=>{const g=grants.find(x=>x.property_id===plot.value),r=decode(g?.rights);grid.replaceChildren();for(const k of keys)checks[k]=check(grid,k,r[k]);propertySelection[b.id]=plot.value};plot.onchange=fill;fill();
 hint(s,'Storage and retail enable physical furniture registration. Farming and production are integration permissions.');
 button(s,'Save property usage rights',()=>{const r=Object.fromEntries(keys.map(k=>[k,checks[k].checked]));if(!plot.value||!Object.values(r).some(Boolean)){status('Select a settlement and at least one usage right.','error');return}act('grant',{company:b.id,property:plot.value,rights:r})},{action:true});
}
function stock(p,b){intro(p,'Storage','Physical stock is kept in individually registered furniture. You must approach the chest or counter to withdraw goods.');if(b.status==='liquidating')hint(p,'Recovery ends '+new Date(Number(b.liquidate_until)*1000).toLocaleString());if(b.stock===undefined){if(b.owner||rights(b,'stock'))csubmit(panel(p,'Storage data'),'Load storage',b,'ledgerSection',{section:'stock'});else empty(p,'Your rank does not have storage access.');return}let s=panel(p,'Registered storage');for(const f of vals(b.stock)){let r=row(s,f.name,f.kind+(f.position?' · '+[f.position.x,f.position.y,f.position.z].map(x=>Number(x).toFixed(1)).join(', '):''));if(f.available&&b.status!=='archived')csubmit(r,'Open nearby stock',b,'recoverFixture',{id:f.id});if(!f.available)hint(s,'Stock temporarily unavailable.');for(const v of vals(f.items))row(s,v.name||v.item,'Quantity: '+v.quantity)}if(!vals(b.stock).length)empty(s,'No registered storage. Place a functional chest on a granted plot and interact with it.')}
function trade(p,b){intro(p,'Trade','Buy and sell through the existing Frontier market using company funds and physical stock.');const t=b.trade;if(!t){if(b.owner||rights(b,'trade'))csubmit(panel(p,'Market data'),'Load trade market',b,'ledgerSection',{section:'trade'});else empty(p,'Trade is unavailable or your rank does not have access.');return}tabs(p,[['market','Market'],['contracts','Contracts'],['collections','Collections'],['recurring','Recurring supplies'],['specialty','NPC specialty']],tradeTab,k=>{tradeTab=k;render()});if(tradeTab==='specialty'){specialty(p,b);return}let s=panel(p,'Stock locations'),fs=vals(b.tradeFixtures),src=select(s,'Source (for sales and deliveries)',fs.filter(x=>x.retrieve).map(x=>[x.id,x.name])),dst=select(s,'Destination (for purchases)',fs.filter(x=>x.deposit).map(x=>[x.id,x.name]));const send=(p,t,operation,d,opts={})=>csubmit(p,t,b,'trade',()=>({operation,...(typeof d==='function'?d():d)}),opts);
 if(tradeTab==='recurring'){s=panel(p,'Recurring purchase requests');if(!state.commerceReady||!b.owner){hint(s,'Company owner and commerce migration required');return}let m=select(s,'Market',Object.entries(t.markets)),i=select(s,'Product',Object.entries(t.products)),q=field(s,'Quantity','number','100'),pr=field(s,'Maximum unit price (USD)','number'),hrs=field(s,'Repeat every (hours, 6–168)','number','48');csubmit(s,'Create schedule',b,'recurringCreate',()=>({market:m.value,item:i.value,quantity:number(q),price:amount(pr),fixture:dst.value,hours:number(hrs)}));for(const r of vals(b.recurring)){let x=row(s,r.quantity+' × '+r.item,r.state+' · every '+r.interval_seconds/3600+' h · '+money(r.price)+' maximum · '+(r.issue||'Scheduled'));if(r.state==='active')csubmit(x,'Cancel schedule',b,'recurringCancel',{id:r.id})}return}
 if(tradeTab==='market'&&b.status==='active'){s=panel(p,'Commercial standing');const c=t.commercial||{};row(s,'Company reputation',String(c.reputation??50)+' / 100 · deposit '+String(c.percent??15)+'%');hint(s,'Funded requests are awarded to the lowest eligible bid at the deadline. Company winners must fund a security deposit.');s=panel(p,'Create request or offer');let m=select(s,'Market',Object.entries(t.markets)),item=select(s,'Product',Object.entries(t.products)),q=field(s,'Quantity','number','1'),price=field(s,'Maximum bid / sale price (USD)','number'),hours=field(s,'Auction duration (hours, 1–12)','number','1');send(actions(s),'Create purchase request','request',()=>({market:m.value,item:item.value,quantity:number(q),price:amount(price),cap:amount(price),hours:number(hours),fixture:dst.value}),{disabled:dst.disabled});send(actions(s),'Create sale offer','offer',()=>({market:m.value,item:item.value,quantity:number(q),price:amount(price),fixture:src.value}),{disabled:src.disabled});
 s=panel(p,'Purchase requests');for(const r of vals(t.requests)){let x=row(s,r.remaining+' × '+r.item_id,r.market_id+' · '+money(r.price)+' maximum · '+r.state+' · '+(r.bid_deadline?FrontierTime.format(r.bid_deadline,'en-GB'):'Preparing')+' · best '+(r.best_bid==null?'—':money(r.best_bid)));if(r.state==='open'&&!r.active_contract){if(r.buyer_id===b.id)send(x,'Cancel request','cancelRequest',{id:r.id});else if(r.auction_stage==='open'){let bid=field(x,'Bid (USD per unit)','number',(Math.max(1,Math.min(Number(r.price),r.best_bid==null?Number(r.price):Number(r.best_bid)-1))/100).toFixed(2));send(x,'Submit bid','accept',()=>({id:r.id,quote:amount(bid)}))}}}
 s=panel(p,'Sales offers');for(const r of vals(t.offers)){let x=row(s,r.available+' × '+r.item_id,r.market_id+' · '+money(r.price)+' · '+r.state);if(r.state==='open'&&!r.active_sale){if(r.seller_id===b.id)send(x,'Cancel offer','cancelOffer',{id:r.id});else{let n=field(x,'Quantity','number','1');send(x,'Buy','buy',()=>({id:r.id,quantity:number(n),fixture:dst.value}),{disabled:dst.disabled})}}}}
 if(tradeTab==='contracts'){s=panel(p,'Deposits & reputation');for(const d of vals(t.commercial?.contracts)){row(s,d.quantity+' × reserved · '+money(d.deposit)+' deposit',d.state+' · delivered '+d.delivered+' · returned '+money(d.returned)+' · reputation '+d.delta+(d.issue?' · '+d.issue:''))}s=panel(p,'Company contracts');for(const r of vals(t.contracts)){let x=row(s,r.remaining+' × '+r.item_id,r.state+' · '+money(r.price)+(r.due_at?' · Due '+FrontierTime.format(r.due_at,'en-GB'):''));if(b.status==='active'&&r.state==='active'&&!r.active_delivery){send(x,'Cancel','cancelContract',{id:r.id});if(r.seller_id===b.id){if(Number(r.wagon_required))x.append(el('p','Physical delivery: load goods into a company wagon and deliver from its cargo menu at the buyer warehouse.'));else{let n=field(x,'Quantity','number','1');send(x,'Dispatch','deliver',()=>({id:r.id,quantity:number(n),fixture:src.value}),{disabled:src.disabled})}}}}if(!vals(t.contracts).length)empty(s,'No contracts.')}
 if(tradeTab==='collections'){s=panel(p,'Deliveries and purchases');for(const [list,op] of [[t.deliveries,'claimDelivery'],[t.sales,'claimSale']])for(const r of vals(list)){let x=row(s,r.quantity+' × '+r.item_id,r.state+(r.claimed_at?' · Collected':''));if(r.buyer_id===b.id&&r.state==='complete'&&!r.claimed_at)send(x,'Collect',''+op,{id:r.id})}}
}
let specialtyRegion='';
function specialty(p,b){
 const v=b.specialty;if(!v){const s=panel(p,'NPC specialty market');hint(s,'Load this market on demand to avoid querying it while using the rest of the Business Ledger.');csubmit(s,'Load specialty market',b,'specialtyView',{});return}
 const send=(p,t,operation,d,opts={})=>csubmit(p,t,b,'specialty',()=>({operation,...(typeof d==='function'?d():d)}),opts);
 let s=panel(p,'NPC specialty market');
 row(s,'Company reputation',String(v.reputation)+' / 100');
 hint(s,'List finished crafted weapons, quality tools or company horses. Customers match automatically if their budget, regional demand and valuation allow it. Priced public counters also sell eligible everyday goods automatically.');
 let items=vals(v.items),horses=vals(v.horses);
 s=panel(p,'Crafted stock');
 for(const r of items){let x=row(s,r.name,label(r.region)+' · slot '+r.slot+' · quality '+(r.quality??'—')+' · '+(r.quote?'NPC estimate '+money(r.quote):r.profile||'No matching customer'));let price=field(x,'Asking price (USD)','number',r.quote?(r.quote/100).toFixed(2):'');send(x,'List for NPC sale','list',()=>({fixture:r.fixture,slot:Number(r.slot),price:amount(price)}))}
 if(!items.length)empty(s,'No eligible crafted stock in licensed company storage.');
 s=panel(p,'Company horses');for(const r of horses){let x=row(s,r.name,label(r.region)+' · '+(r.quote?'NPC estimate '+money(r.quote):r.profile||'No matching customer'));let price=field(x,'Asking price (USD)','number',r.quote?(r.quote/100).toFixed(2):'');send(x,'List horse','horse',()=>({asset:r.id,price:amount(price)}))}
 if(!horses.length)empty(s,'No eligible boarded company horses.');
 s=panel(p,'Commission board');let board=vals(v.board),regions=[...new Set(board.map(r=>r.region))];let filter=select(s,'Region',[['','All regions'],...regions.map(k=>[k,label(k)])],specialtyRegion);filter.onchange=()=>{specialtyRegion=filter.value;render()};
 for(const r of board.filter(r=>!specialtyRegion||r.region===specialtyRegion)){let x=row(s,r.title+' · '+r.units+' × '+label(r.category),label(r.region)+' · '+money(Number(r.amount)*Number(r.units))+' total · '+r.hours_left+'h remaining · quality ≥ '+r.min_quality+' · condition ≥ '+r.min_condition+' · reputation ≥ '+r.min_rep);send(x,'Accept commission','accept',{id:r.id},{disabled:Number(v.reputation)<Number(r.min_rep)})}
 if(!board.length)empty(s,'No licensed commissions available.');
 s=panel(p,'Listings and accepted orders');for(const r of vals(v.orders)){let x=row(s,label(r.mode)+' · '+r.quantity+' × '+label(r.item_id),label(r.region)+' · '+money(r.amount)+' · '+label(r.state)+(r.issue?' · '+r.issue:'')+(r.hours_left!=null?' · '+r.hours_left+'h left':''));if(r.state==='open'||r.state==='commission')send(x,'Cancel','cancel',{id:r.id},{cls:'secondary'});if(r.state==='commission'){
 hint(x,'Quality ≥ '+r.min_quality+' · condition ≥ '+r.min_condition+' · '+label(r.profile));
 if(r.category==='horse'){let options=horses.filter(h=>h.region===r.region),sel=select(x,'Deliver horse',options.map(h=>[h.id,h.name]));send(x,'Fulfil','fulfillhorse',()=>({id:r.id,asset:sel.value}),{disabled:sel.disabled})}
 else{let options=items.filter(i=>i.category===r.category&&i.region===r.region),sel=select(x,'Deliver crafted item',options.map((i,n)=>[n,i.name+' · slot '+i.slot+' · Q'+i.quality]));send(x,'Fulfil','fulfill',()=>({id:r.id,fixture:options[Number(sel.value)]?.fixture,slot:Number(options[Number(sel.value)]?.slot)}),{disabled:sel.disabled})}
 }}
 if(!vals(v.orders).length)empty(s,'No orders yet.');
}
function licenses(p,b){intro(p,b?'Company licenses':'Personal licenses','Licenses are purchased and managed through the bank. This is a read-only record.');const g=panel(p,'Registered permits');for(const l of vals(b?b.licenses:state.personal))row(g,label(l.category),((l.active===true||Number(l.active)===1)?'Active':'Inactive')+' · Tax debt '+money(l.debt));if(!vals(b?b.licenses:state.personal).length)empty(g,'No registered licenses.');button(actions(g),'Open bank licenses',()=>post('bankLicenses',{company:b?.id||''}).then(r=>{if(!r.ok)status('Bank unavailable.','error')}).catch(()=>status('Bank unavailable.','error')),{disabled:!!b&&!rights(b,'licenses')})}
function receipts(p,b){intro(p,'Receipts','Completed purchases and sales. Hiding a receipt does not erase the underlying transaction.');let s=panel(p,'Receipt book'),list=vals(b?b.receipts:state.receipts);for(const v of list){let d=decode(v.detail),r=row(s,(d.quantity||'')+' × '+(d.item||'Transaction'),money(d.total)+' · '+v.reference_id);submit(r,'Hide','hideReceipt',{id:v.id,...(b?{company:b.id}:{})},{cls:'secondary'})}if(!list.length)empty(s,'No visible receipts.')}
function history(p,b){intro(p,'Activity log','Company actions, storage movements and government confiscation records.');if(b.logs===undefined){if(b.owner||rights(b,'logs'))csubmit(panel(p,'History data'),'Load activity log',b,'ledgerSection',{section:'history'});else empty(p,'Your rank does not have log access.');return}for(const [title,list] of [['Company activity',b.logs],['Stock movements',b.storageAudit],['Confiscations',b.confiscations]]){let s=panel(p,title);for(const v of vals(list)){let r=row(s,label(v.action||v.status),v.created?new Date(Number(v.created)*1000).toLocaleString():'');detail(r,decode(v.detail||v.snapshot))}if(!vals(list).length)empty(s,'No available records.')}}
function orders(p){intro(p,'Paid purchases','Retail purchases are delivered automatically. Only paid purchases requiring recovery appear here. Collect at the counter, or at the registry if it has closed.');let s=panel(p,'Awaiting collection');for(const v of vals(state.orders)){let r=row(s,v.quantity+' × '+v.item_id,money(v.price));submit(r,'Collect','claimRetail',{id:v.id})}if(!vals(state.orders).length)empty(s,'No purchases awaiting collection.')}
function inbox(p){intro(p,'Invitations','Employment invitations and shareholder offers.');let s=panel(p,'Employment');for(const v of vals(state.invites)){let r=row(s,'Employment offer',money(v.wage)+' every 10 minutes');submit(r,'Accept','accept',{id:v.id})}if(!vals(state.invites).length)empty(s,'No employment invitations.');s=panel(p,'Share offers');for(const v of vals(state.offers)){let d=decode(v.payload),r=row(s,(Number(d.units)/100)+'% ownership',money(d.amount));submit(r,'Accept','vote',{company:v.company_id,id:v.id})}if(!vals(state.offers).length)empty(s,'No share offers.');if(state.employed)submit(panel(p,'Current employment'),'Resign','resign',{}, {cls:'danger'})}
function registry(p){intro(p,'Government registry','Register companies at the registry office; purchase licenses at a bank.');let s=panel(p,'Company registration');if(!state.office){hint(s,'You must be within the registry office interaction radius.');return}let n=field(s,'Company name'),d=field(s,'Description');submit(s,'Register company','register',()=>({name:n.value,description:d.value}));button(actions(s),'Personal licenses',()=>{companyId='';tab='licenses';render()})}
const counterReasons={service_offline:'Manual service is offline',service_food_only:'Manual service accepts prepared meals and drinks',service_full:'All service places are occupied',no_market_product:'Not an NPC market product',license_or_grant:'Missing company licence or property retail rights',agriculture_license:'Agriculture licence required',alcohol_license:'Alcohol licence required',invalid_region_or_price:'Invalid region or price',price_high:'Price above NPC valuation',daily_limit:'Regional daily demand reached',recent_purchase:'Regional purchase cooldown',stock_not_eligible:'Item cannot be sold to NPCs',out_of_stock:'Out of stock',wallet_unavailable:'NPC wallet unavailable',no_demand:'No available demand',purchase_pending:'Purchase processing',write_failed:'Could not create purchase',market_error:'Market error — see server console',venue_closed:'Establishment closed',awaiting_scan:'Waiting for next market scan'};
function renderFixture(p,f,nav,ctx){
 p.classList.add('fixture-content');
 el('strong',f.registered?.name||f.kind,ctx);
 const hospitality=['saloon','restaurant','cafe'].includes(f.layout?.kind);const h=f.hospitality;const t=x=>window.FrontierLocale?.t(x)||x;
 nav.dataset.fwNav=hospitality?'venue':'business';
 const tabsList=[['shop',hospitality?'Food & drinks':f.kind==='counter'?'Shop':'Storage']];
 if(hospitality&&h){if(!f.tableOrder)tabsList.unshift(['hospitality','Venue overview']);if(h.canServe||f.access)tabsList.push(['orders','Service orders']);if(!f.tableOrder){tabsList.push(['kitchen','Kitchen & bar'],['supplies','Pantry & suppliers']);if(h.canStaff)tabsList.push(['staff','Staff roles']);if(h.events)tabsList.push(['events','Events & reputation']);if(h.v3?.gaming&&(f.layout?.gambling||Number(h.v3.gaming.balance)>0))tabsList.push(['gaming',hL('Gambling reserve','Spielkasse')]);}}
 if(!f.tableOrder){if(f.manage||f.access)tabsList.push(['manage','Menu & stock'],['sales','Sales & finances']);if(f.canLink)tabsList.push(['venue','Establishment']);}
 if(!tabsList.some(([k])=>k===fixtureTab))fixtureTab=tabsList[0][0];
 if(hospitality&&!f.tableOrder&&(f.manage||f.access||h?.role||h?.canServe)){sectionNav(nav,tabsList,[['Daily service',['hospitality','orders','shop']],['Preparation & stock',['kitchen','supplies','manage']],['Management',['staff','gaming','events','sales','venue']]],fixtureTab,k=>{fixtureTab=k;render()})}else for(const [k,t]of tabsList){const b=button(nav,t,()=>{fixtureTab=k;render()},{cls:fixtureTab===k?'active':''});b.dataset.fwKey=k}
 if(!f.tableOrder&&(f.manage||f.access||f.setup))button(nav,'Business ledger',()=>{if(f.registered?.owner_type==='company')companyId=f.registered.owner_id;post('management')}).dataset.fwKey='ledger';
 intro(p,f.registered?.name||'Unregistered '+f.kind,f.tableOrder?'Order from your dining table':hospitality?'Hospitality · linked furniture':'Physical property furniture · '+f.kind);
 if(!f.registered){let s=panel(p,'Open your business');hint(s,'1. Name the counter. 2. Choose a company with retail rights. 3. Add stock. 4. Set menu prices.');if(!f.setup){hint(s,'The property owner must register this furniture first.');return}let n=field(s,'Business / counter name'),co=select(s,'Stock ownership',[['','Personal — player sales only'],...vals(f.companies).map(b=>[b.id,b.name])]);submit(s,'Register','fixtureSetup',()=>({name:n.value,company:co.value}));return}
 if(fixtureTab==='venue'&&f.canLink){
  const l=f.layout||{},s=panel(p,'Establishment setup');
  const type=select(s,'Establishment type',[['store','General store'],['saloon','Saloon'],['restaurant','Restaurant'],['cafe','Café']],l.configured?l.kind:'saloon');
  submit(s,'Save establishment type','fixtureType',()=>({kind:type.value}));
  hint(s,'No building or room detection is required. Furniture can be inside or outside, on the same property and within 40 m of this counter.');
  submit(s,hL('Enter furniture editing mode','Möbel-Bearbeitungsmodus starten'),'fixtureFurnitureMode',{});
  submit(s,'Link furniture in world','fixtureLink',()=>({kind:type.value}));
  hint(s,'Walk up to furniture and press G to link or unlink. Stand at your desired entrance and use /propertyentrance. Finish with /propertyfinish.');
  const m=el('div',undefined,s,'metrics');metric(m,'Venue rating',((l.quality||0)/20).toFixed(1)+' / 5');metric(m,'NPC price tolerance',Math.round((l.priceFactor||1)*100)+'%');metric(m,'Active customer visits',String(l.visits||0));
  row(s,'Customer entrance',l.entrance?'Configured':'Not set');if(!l.entrance&&hospitality)hint(s,'Set an entrance to see physical customers. Use /propertycustomers in F8 to diagnose visits.');
  row(s,'Gambling tables',String(vals(l.gamingTables).length));row(s,'Gambling seats',String(vals(l.gameSeats).length));row(s,hL('NPC gaming reserve','NPC-Spielkasse'),money(h?.v3?.gaming?.balance));
  if(hospitality)submit(s,l.gambling?'Disable gambling':'Enable gambling','fixtureGambling',{enabled:!l.gambling});
  if(l.gambling){const groups=new Map();for(const seat of vals(l.gameSeats))groups.set(seat.table,(groups.get(seat.table)||0)+1);const eligible=[...groups.values()].filter(n=>n>=2);
   row(s,'Ready gaming tables',String(eligible.length));const g=l.gamblingSession||{};
   row(s,'Active NPC gamblers',String(g.active||0)+' / '+String(g.maxPatrons||8));
   if(g.limit!==undefined)row(s,'NPC earnings allowance remaining today',money(g.remaining)+' / '+money(g.limit));
   if(g.premiumLimit!==undefined)row(s,'Rare patron allowance today',money(g.premiumRemaining)+' / '+money(g.premiumLimit));
   if(g.eligible===false)hint(s,'Register the gaming counter to an authorized company or individual owner.');
   if(!eligible.length)hint(s,'Link a card table and at least two separate nearby chairs for NPC gambling.');
   else if(l.entrance)hint(s,'NPC groups use two to four linked seats per table while a player is nearby. Additional ready tables can run together.');
  }
  row(s,'Linked furniture',String(l.active||0)+' active / '+String(l.linked||0)+' linked');
  row(s,'Functional seats',String(l.seats||0));row(s,'Dining tables',String(l.tables||0));row(s,'Kitchen stations',String(l.kitchen||0));row(s,'Storage chests',String(l.storage||0));row(s,'Entertainment types',String(l.entertainment||0));
  hint(s,'Seats count only beside dining tables. Links identify venue furniture; storage and production permissions stay separate.');
  const linkedPanel=panel(p,'Linked furniture');
  if(l.kind!=='store'&&l.breakdown)hint(linkedPanel,hL('Rating: base '+l.breakdown.base+' + '+l.breakdown.quality+' furniture points. Demand: base 65% + '+Number(l.breakdown.demand).toFixed(1)+' points (maximum 140%).','Bewertung: Basis '+l.breakdown.base+' + '+l.breakdown.quality+' Möbelpunkte. Nachfrage: Basis 65 % + '+Number(l.breakdown.demand).toFixed(1)+' Punkte (max. 140 %).'));
  const effects={functional:hL('Functional','Funktional'),inactive:hL('Inactive · out of range','Inaktiv · außer Reichweite'),store:hL('No hospitality bonus in store mode','Kein Gastronomiebonus im Ladenmodus'),diningSeat:hL('Dining seat','Essplatz'),gamingSeat:hL('Gaming seat','Spielplatz'),unseated:hL('No suitable linked table','Kein geeigneter verknüpfter Tisch'),cap:hL('Bonus limit reached','Bonuslimit erreicht'),duplicateOrCap:hL('Repeat item / bonus limit','Doppeltes Möbel / Bonuslimit')};
  for(const v of vals(l.links)){const fx=v.effects;const desc=fx?(effects[fx.status]||'')+((fx.rating||fx.demand)?' · +'+fx.rating+hL(' rating points',' Bewertungspunkte')+' · +'+fx.demand+hL(' demand pts',' Nachfragepunkte'):''):v.active?'Active':'Inactive · out of range';const r=row(linkedPanel,v.name,desc);submit(r,'Unlink','fixtureUnlink',{fid:v.id})}if(!vals(l.links).length)empty(linkedPanel,'No furniture linked yet.');return
 }
 if(h&&['hospitality','orders','kitchen','supplies','staff','events','gaming'].includes(fixtureTab)){
  renderHospitality(p,f,h);return
 }
 if(fixtureTab==='shop'){
  let s=panel(p,f.kind==='counter'?'Food, drinks & products':'Stock access');
  if(f.canLink&&!f.layout?.configured)hint(s,'To set up a saloon or restaurant, open the Establishment tab.');
  if(f.access)submit(s,'Open stock inventory','fixtureStock',{});
  if(f.layout?.open===false)hint(s,'This establishment is closed.');
  const manualTable=f.tableOrder&&hospitality;
  if(manualTable){
   hint(s,'Manual table service: place an order and wait for staff. Payment is taken only after service. You may cancel before service.');
   const ticket=panel(s,'Your table orders');for(const o of vals(f.myOrders)){
    const r=row(ticket,(vals(f.products).find(x=>x.item===o.item_id)?.name||o.item_id)+' × '+o.quantity,money(o.amount)+' · '+(o.ticket_status==='waiting'&&o.remaining>0?(window.FrontierLocale?.t('Waiting for staff')||'Waiting for staff'):o.state==='complete'||o.state==='paid'?(window.FrontierLocale?.t('Payment settled')||'Payment settled'):o.state==='failed'||o.remaining<=0&&o.ticket_status==='waiting'?(window.FrontierLocale?.t('Not completed')||'Not completed'):(window.FrontierLocale?.t('Settlement pending')||'Settlement pending')));
    if(o.ticket_status==='waiting'&&o.remaining>0)submit(r,'Cancel table order','hospitalityCancel',{id:o.id});
   }if(!vals(f.myOrders).length)empty(ticket,'No table orders yet.');button(ticket,'Refresh',()=>post('refresh'));
  }
  const filters=el('div',undefined,s,'subnav'),list=el('div',undefined,s,'counter-items');const search=hospitality?field(s,'Find menu item','search'):null;
  const paintMenu=()=>{list.replaceChildren();filters.replaceChildren();if(hospitality)for(const [k,n] of [['all','All'],['food','Meals'],['drink','Drinks'],['alcohol','Alcohol'],['other','Other products']])button(filters,n,()=>{menuCategory=k;paintMenu()},{cls:k===menuCategory?'active':''});
  for(const v of vals(f.products).filter(x=>!hospitality||(menuCategory==='all'||(x.group||'other')===menuCategory)&&(!search?.value||(window.FrontierLocale?.matches(x.title||x.name||x.item,search.value)??String(x.title||x.name||x.item).toLowerCase().includes(search.value.toLowerCase()))))){let r=el('article',undefined,list,'fixture-product'),info=el('div',undefined,r,'fixture-product-info');if(hospitality)el('span',hIcon(v.item),info,'hospitality-item-icon');el('strong',v.title||v.name||v.item,info);if(v.description)el('p',v.description,info,'hint');el('small',(manualTable?'':v.quantity+' available · ')+money(v.price),info);let controls=el('div',undefined,r,'fixture-order-controls'),q=field(controls,'Quantity','number','1');submit(controls,'Order','fixtureBuy',()=>({item:v.item,quantity:number(q)}),{disabled:(!manualTable&&Number(v.quantity)<=0)||f.layout?.open===false||(manualTable&&(!f.layout?.playerTickets||!['food','drink','alcohol'].includes(v.group)))})} if(!list.children.length&&vals(f.products).length)empty(list,'No matching menu items.');};if(search)search.oninput=paintMenu;paintMenu();
  if(f.kind==='counter'&&!vals(f.products).length)empty(s,'No products available. The owner must add stock and prices.');return
 }
 if(!f.manage&&!f.access){empty(p,'Management permission required.');return}
 if(fixtureTab==='sales'){
  const v=f.summary||{},s=panel(p,'Today · UTC · gross sales');
  row(s,'NPC revenue',money(v.npcRevenue));row(s,'Player revenue',money(v.playerRevenue));row(s,'Total revenue',money(Number(v.npcRevenue||0)+Number(v.playerRevenue||0)));row(s,'Units sold',String(Number(v.npcUnits||0)+Number(v.playerUnits||0)));
  hint(s,'Gross revenue only. Material costs and company wages are tracked separately in the business ledger.');
  if(!v.npcEligible)hint(s,'Personal counters are player-only. Register a company-owned counter for automatic NPC customers.');
  if(f.layout){const l=panel(p,'Venue layout');if(f.manage)submit(l,f.layout.open===false?'Open establishment':'Close establishment','fixtureOpen',{open:f.layout.open===false});hint(l,f.layout.entrance?'Customer entrance configured.':'Open Establishment > Link furniture, then stand at the entrance and use /propertyentrance.');row(l,'Functional seats',String(f.layout.seats||0));row(l,'Tables',String(f.layout.tables||0));row(l,'Entertainment',String(f.layout.entertainment||0));row(l,'Layout demand multiplier',Number(f.layout.multiplier||1).toFixed(2)+'×')}
  if(hospitality&&h){
   const perf=panel(p,'Last 7 days · venue gross sales');let total=0;for(const q of vals(h.sales)){total+=Number(q.revenue||0);row(perf,window.FrontierLocale?.item(q.item_id)||q.item_id,String(q.units)+' × · '+money(q.revenue))}row(perf,'Total recorded venue sales',money(total));if(h.stationWages!==undefined){row(perf,'Linked station wages',money(h.stationWages));hint(perf,'Recorded wage debits for currently linked stations. Ingredient cost basis is not tracked per dish.')}
   if(h.cashflow){const c=panel(p,'Company cash flow · last 7 days');row(c,'Credits',money(h.cashflow.credits));row(c,'Debits',money(h.cashflow.debits));row(c,'Net cash flow',money(Number(h.cashflow.credits)-Number(h.cashflow.debits)));hint(c,'Company-wide cash flow includes all operations, not just this establishment. It is not profit.')}
   if(vals(h.customers).length){const c=panel(p,'Customer profiles · last 7 days');for(const v of vals(h.customers)){row(c,t(({worker:'Worker',local:'Local',traveler:'Traveler',wealthy:'Wealthy guest',vip:'VIP'})[v.customerType]||v.customerType),String(v.visits)+' '+t('visits')+' · '+money(v.revenue))}}
   if(h.v3?.gaming){const g=h.v3.gaming;const gaming=panel(p,hL('NPC gaming today','NPC-Spielbetrieb heute'));row(gaming,hL('Settled result','Abgerechnetes Ergebnis'),money(g.net));row(gaming,hL('Chip sales','Chipverkäufe'),money(g.sales));row(gaming,hL('Chip redemptions','Chipauszahlungen'),money(g.redemptions));button(gaming,hL('Open gaming reserve','Spielkasse öffnen'),()=>{fixtureTab='gaming';render()});}
   const gaming=panel(p,hL('Historic & player game receipts','Historische & Spieler-Spielbelege'));row(gaming,'Gaming income today',money(vals(h.gaming).reduce((n,t)=>n+Number(t.today||0),0)));row(gaming,'Recorded gaming income',money(vals(h.gaming).reduce((n,t)=>n+Number(t.npcChips||0)+Number(t.playerChips||0),0)));
   let i=0;for(const t of vals(h.gaming)){const card=panel(gaming,(window.FrontierLocale?.t('Card table')||'Card table')+' '+(++i));row(card,'NPC commissions',money(t.npcChips));row(card,'Player commissions',money(t.playerChips));row(card,'Paid NPC sessions',String(t.npcRounds||0));row(card,'NPC patron visits',String(t.npcGuests||0));row(card,'Premium patron visits',String(t.vipVisits||0));row(card,'Player fee events',String(t.playerRounds||0));row(card,'Today',money(t.today))}
   if(!vals(h.gaming).length)empty(gaming,'No new commission payments recorded.');hint(gaming,'Company venue commissions settle directly to the company bank; personal venues use the owner’s chip wallet. Historic NPC commissions are retained for bookkeeping.');
  }
  const historyPanel=panel(p,'Recent purchases');
  for(const v of vals(f.history))row(historyPanel,v.customer+' · '+v.quantity+' × '+(vals(f.products).find(x=>x.item===v.item_id)?.name||v.item_id),money(v.amount)+' · '+v.state+(v.issue?' · '+v.issue:''));
  if(!vals(f.history).length)empty(historyPanel,'No purchases recorded yet.');return
 }
 const s=panel(p,'Stock and menu');
 if(f.manage&&f.layout)submit(s,f.layout.open===false?'Open establishment':'Close establishment','fixtureOpen',{open:f.layout.open===false});
 if(f.access)submit(s,'Open stock inventory','fixtureStock',{});
 if(f.manage&&f.kind==='counter'){
  if(f.registered.owner_type!=='company')hint(s,'NPCs only purchase from company-owned counters. Personal counters support player purchases.');
  const items=vals(f.available);const search=field(s,'Find stock item','search');const list=el('div',undefined,s,'counter-items');
  const paint=()=>{list.replaceChildren();for(const v of items.filter(x=>(window.FrontierLocale?.matches(x.name,search.value)??String(x.name).toLowerCase().includes(search.value.toLowerCase())))){
   const r=el('article',undefined,list,'fixture-stock-card');el('h3',v.name,r);el('p',v.quantity+' in stock · '+(v.price>0?money(v.price):'Not on menu'),r,'hint');
   const state=f.market?.[v.item];if(state)hint(r,(v.price>0?(counterReasons[state.code]||state.code)+' · ':'')+(state.ceiling?'NPC max '+money(state.ceiling):'No NPC valuation'));
   let pricing=el('div',undefined,r,'fixture-price-controls');let price=field(pricing,'Unit price (USD)','number',v.price?(v.price/100).toFixed(2):state?.reference?(state.reference/100).toFixed(2):'');
   submit(pricing,v.price?'Update price':'Add to menu','fixturePrice',()=>({item:v.item,price:amount(price)}));
   if(v.price)submit(pricing,'Remove from menu','fixturePrice',{item:v.item,price:0});
   if(f.commerceReady&&v.price){const old=vals(f.products).find(x=>x.item===v.item)||{};let advanced=el('details',undefined,r,'fw-action-fold');el('summary','Edit menu name & description',advanced);let editor=el('div',undefined,advanced,'fixture-menu-editor');let title=field(editor,'Menu name','text',old.title||v.name),description=field(editor,'Menu description','text',old.description||'');submit(editor,'Save menu entry','fixtureMenu',()=>({item:v.item,title:title.value,description:description.value}))}
  }if(!items.length)empty(list,'Put goods in this counter first.');};search.oninput=paint;paint();
 }
 if(f.unregister){const danger=el('details',undefined,p,'fw-danger-zone');el('summary','Unregister empty fixture',danger);hint(danger,'Unregister only if you no longer want to operate this fixture.');submit(danger,'Unregister empty fixture','fixtureRemove',{}, {cls:'danger'})}
}

window.addEventListener('message',e=>{let d=e.data;if(d.type==='view'){const wasHidden=document.body.hidden;const oldMode=mode;state=d.data;if(wasHidden||oldMode!==(state.fixture?'fixture':'management')){tab='overview';menuCategory='all';const f=state.fixture,h=f?.hospitality;fixtureTab=f&&!f.tableOrder?(f.manage&&f.canLink&&!f.layout?.configured?'venue':h&&(f.manage||f.access)?'hospitality':h?.role==='waiter'?'orders':['cook','bartender'].includes(h?.role)?'kitchen':h?.role==='supplier'?'supplies':h?.canServe?'orders':'shop'):'shop'}if(d.openLicenses){companyId='';tab='licenses'}document.body.hidden=false;render()}else if(d.type==='close'){document.body.hidden=true;release()}else if(d.type==='notice'){if(!pending)status(d.message)}else if(d.type==='result'){const r=d.data;if(pending?.request===r.request){release();status(r.message,r.ok?'ok':'error')}}});
function close(){document.body.hidden=true;release();post('close').catch(()=>{})}
$('close').onclick=close;$('refresh').onclick=()=>{if(!pending){status('Refreshing…','pending');post('refresh').then(r=>{if(!r.ok)status('Refresh unavailable.','error');else setTimeout(()=>{if($('status').textContent==='Refreshing…')status('Refresh requested.');},1500)}).catch(()=>status('Refresh unavailable.','error'))}};
document.addEventListener('keydown',e=>{if(e.key==='Escape')close()});

function renderHospitality(p,f,h){
 const layout=f.layout||{},items=vals(f.products),orders=vals(h.orders),active=orders.filter(o=>o.profile==='hospitality:waiting'&&o.state==='pay'&&Number(o.remaining)>0);
 const t=x=>window.FrontierLocale?.t(x)||x;
 const itemName=id=>items.find(x=>x.item===id)?.title||items.find(x=>x.item===id)?.name||window.FrontierLocale?.item(id)||id;
 const kitchen=vals(h.stations);
 const openStation=s=>post('hospitalityStation',{sid:f.property,fid:s.id});
 if(fixtureTab==='hospitality'){
  const management=f.manage||f.canLink;
  if(f.canLink)submit(p,hL('Enter furniture editing mode','Möbel-Bearbeitungsmodus starten'),'fixtureFurnitureMode',{});
  const s=panel(p,'Venue operations');const m=el('div',undefined,s,'metrics');
  metric(m,'Venue status',layout.open?'Open':'Closed');metric(m,'Waiting orders',String(active.length));metric(m,'Functional seats',String(layout.seats||0));metric(m,'Today’s gross sales',money(Number(f.summary?.npcRevenue||0)+Number(f.summary?.playerRevenue||0)));
  const actionRow=actions(s);
  if(f.manage){submit(actionRow,layout.open?'Close establishment':'Open establishment','fixtureOpen',{open:!layout.open},{cls:'primary'});}
  button(actionRow,'Refresh',()=>post('refresh'));
  hospitalityDutyCard(s,h);
  if(f.registered?.owner_type!=='company')hint(s,'Personal counters are player-only. Register a company-owned counter for NPC service.');
  const jump=k=>{fixtureTab=k;render()};
  // Recommendations only, not extra rules or gameplay gates.
  if(management){const steps=[
   ['Configure the establishment',!!layout.configured,'Choose saloon, restaurant or café.','venue',f.canLink],
   ['Set the customer entrance',!!layout.entrance,'Link furniture in world and mark the entrance.','venue',f.canLink],
   ['Connect dining furniture',Number(layout.seats)>0,'Link seats beside dining tables for physical guests.','venue',f.canLink],
   ['Add items to the menu',items.some(x=>Number(x.price)>0),'Stock the counter and set menu prices.','manage',f.manage],
   [hL('Prepare food and drinks','Speisen und Getränke vorbereiten'),vals(h.v3?.items).length>0,hL('Link a kitchen pickup chest and prepare the menu items.','Eine Ausgabe-Truhe verknüpfen und Gerichte vorbereiten.'),'supplies',f.manage],
   ['Open for customers',layout.open!==false,'Open the establishment when you are ready.','hospitality',f.manage]
  ].filter(x=>x[4]);
  const incomplete=steps.filter(x=>!x[1]);
  if(incomplete.length){const checklist=panel(p,'Get your venue ready');checklist.classList.add('venue-checklist');hint(checklist,'These are recommended setup steps, not mandatory conditions for every sale.');for(const [title,done,description,k] of steps){const line=el('div',undefined,checklist,'venue-step'+(done?' complete':''));el('span',done?'✓':'○',line,'venue-step-icon');const body=el('div',undefined,line);el('strong',title,body);if(!done){el('p',description,body);if(k!=='hospitality')button(line,'Open',()=>jump(k));else submit(line,'Open establishment','fixtureOpen',{open:true})}}}}
  if(active.length&&(h.canServe||f.access)){const warning=panel(p,'Orders waiting for service');warning.classList.add('fw-priority');row(warning,String(active.length)+' · '+t('Waiting orders'),'');button(warning,'View waiting orders',()=>jump('orders'))}
  const quick=panel(p,'Daily work');const shortcuts=el('div',undefined,quick,'fw-work-grid');
  for(const [k,title,description,allowed] of [['orders','Serve customers','Check waiting tickets and deliver orders.',h.canServe||f.access],['kitchen','Prepare food & drinks','Open linked workstations and view recipes.',true],['supplies','Check supplies','Check counter stock and linked pantry storage.',true],['manage','Edit the menu','Set prices, names and descriptions.',f.manage||f.access],['sales','Review sales','See revenue and sales history.',f.manage||f.access],['venue','Manage the venue','Change layout, entrance and gambling setup.',f.canLink]]){if(!allowed)continue;const card=el('article',undefined,shortcuts,'fw-work-card');el('h3',title,card);el('p',description,card);button(card,'Open',()=>jump(k))}
  if(f.manage&&h.v3)hospitalitySettings(p,h.v3);
  if(h.events){const rep=panel(p,'Reputation & events');row(rep,'Earned venue reputation',String(h.events.reputation||0)+' / 100');if(h.events.event)row(rep,'Active event',t(h.events.event.state));button(rep,'Events & reputation',()=>{fixtureTab='events';render()})}
  if(h.role)row(quick,'Assigned role',t(({waiter:'Waiter',cook:'Cook',bartender:'Bartender',supplier:'Supplier',general:hL('All-rounder','Allrounder')})[h.role]||h.role));
  return
 }
 if(fixtureTab==='gaming'&&h.v3?.gaming){hospitalityGaming(p,h.v3.gaming);return}
 if(fixtureTab==='events'&&h.events){
   const e=h.events,events=panel(p,'Events & reputation');row(events,'Earned venue reputation',String(e.reputation||0)+' / 100');hint(events,'Reputation comes from completed NPC service, gaming sessions and successful events, not purchased furniture.');
   if(e.event){const v=e.event;row(events,vals(e.types).find(x=>x.id===v.kind)?.name||v.kind,t(v.state));row(events,'Hosting cost',money(v.cost));row(events,'NPC guests admitted',String(v.guests||0));if(Number(v.ends_at)>0)row(events,'Ends',new Date(Number(v.ends_at)*1000).toLocaleTimeString());hint(events,'Visit the venue and use its gaming tables. Admission revenue settles after the event.')}
   else if(e.canHost&&layout.gambling){
    for(const v of vals(e.types)){const card=panel(events,v.name);row(card,'Hosting fee',money(v.cost));row(card,'Duration',String(Math.round(v.duration/60))+' min');row(card,'Requirements',String(v.quality)+'% quality / '+String(v.rep)+' reputation / '+String(v.seats)+' gaming seats');const host=submit(card,'Host event','venueEvent',{kind:v.id},{disabled:!v.available});if(!v.available){const groups=new Map();for(const seat of vals(layout.gameSeats))groups.set(seat.table,(groups.get(seat.table)||0)+1);const usable=[...groups.values()].filter(n=>n>=2).reduce((a,b)=>a+b,0);const reasons=[];if(!layout.open)reasons.push(t('Establishment is closed'));if(!layout.entrance)reasons.push(t('Customer entrance not configured'));if(Number(layout.quality)<v.quality)reasons.push(t('Venue rating')+' '+String(layout.quality||0)+' / '+v.quality);if(Number(e.reputation)<v.rep)reasons.push(t('Earned venue reputation')+' '+String(e.reputation||0)+' / '+v.rep);if(usable<v.seats)reasons.push(t('Gambling seats')+' '+usable+' / '+v.seats);if(!reasons.length)reasons.push(t('Requirements not met'));const reason=reasons.join(' · ');host.title=reason;hint(card,reason)}}
    hint(events,'Hosting fees are charged to the company bank. Actual NPC attendance determines income; no turnout can mean a total loss. Keep the venue open and gaming seats available.');
   }
   for(const v of vals(e.history)){const name=vals(e.types).find(x=>x.id===v.kind)?.name||v.kind;row(events,name,v.state==='failed'?t('Funding failed'):money(Number(v.revenue)-Number(v.cost))+' · '+t('net event result'));}
   return
 }
 if(fixtureTab==='orders'){
  const s=panel(p,'Customer service');button(s,'Refresh',()=>post('refresh'));hospitalityDutyCard(s,h);hint(s,hL('Collect the finished item in your own inventory. Walk to the guest and use G → Serve order.','Nimm das fertige Gericht in dein Inventar. Gehe zum Gast und nutze G → Bestellung servieren.'));
  if(!active.length)empty(s,'No customers waiting for service.');for(const o of active){
   const r=el('article',undefined,s,'fixture-product'),info=el('div',undefined,r,'fixture-product-info');el('strong',itemName(o.item_id)+' · '+t(o.customerType?({worker:'Worker',local:'Local',traveler:'Traveler',wealthy:'Wealthy guest',vip:'VIP'}[o.customerType]||'NPC'):o.source||'NPC'),info);
   el('small',t('Quantity')+' '+o.quantity+' · '+money(o.amount),info);const count=el('small',Math.max(0,Number(o.remaining))+' '+t('seconds left'),info);const timer={node:count,until:Date.now()+Math.max(0,Number(o.remaining))*1000};ticketTimers.push(timer);
   const stock=Number(vals(h.v3?.items).find(x=>x.id===o.item_id)?.count||0);
   el('p',stock>=Number(o.quantity)?t('Ready to serve'):t('Prepare and stock the requested item'),info,'hint');
   if(h.canServe)el('small',hL('Deliver in person','Persönlich servieren'),r,'hint');
   if(!f.tableOrder&&stock<Number(o.quantity))for(const st of kitchen.filter(x=>vals(x.recipes).some(y=>y.output===o.item_id)))button(r,st.name,()=>openStation(st));
  }
  const recent=panel(p,'Recent service results');for(const o of orders.filter(x=>!active.includes(x)))row(recent,itemName(o.item_id)+' · '+money(o.amount),t(o.state==='done'?'Payment settled':o.state==='failed'?'Not completed':o.profile==='hospitality:served'?'Settlement pending':'Customer left before service'));
  if(!orders.length)hint(recent,'Tickets survive resource restarts until their deadline.');return
 }
 if(fixtureTab==='kitchen'){
  const s=panel(p,'Kitchen & bar');hospitalityDutyCard(s,h);hint(s,hL('Open a linked station, use pantry ingredients and set output to the pickup chest. Manual preparation uses the usual QTE.','Öffne eine verknüpfte Station, nutze Vorräte und wähle die Ausgabe-Truhe als Ziel. Manuelles Kochen nutzt das gewohnte QTE.'));
  if(!kitchen.length)empty(s,'No kitchen or bar station linked.');for(const st of kitchen){
   const card=panel(s,st.name);button(card,'Open nearby station',()=>openStation(st));for(const r of vals(st.recipes).filter(x=>x.hospitality)){
    const line=row(card,r.name,t('Output')+' '+r.quantity+' · '+Object.entries(r.inputs||{}).map(([id,q])=>q+' × '+(window.FrontierLocale?.item(id)||id)).join(', '));
    if(f.manage&&!items.some(x=>x.item===r.output)){const price=field(line,'Unit price (USD)','number');submit(line,'Add to menu','fixturePrice',()=>({item:r.output,price:amount(price)}))}
   }
  }return
 }
 if(fixtureTab==='supplies'){
  const s=panel(p,'Preparation stock');if(h.v3){const chest=panel(s,hL('Kitchen pickup','Küchenausgabe'));row(chest,h.v3.pickupName,hL('Collect prepared dishes here using G at the chest.','Fertige Gerichte hier mit G an der Truhe abholen.'));for(const i of vals(h.v3.items))row(chest,hIcon(i.id)+' '+(window.FrontierLocale?.item(i.id)||i.id),String(i.count));if(!vals(h.v3.items).length)empty(chest,hL('No prepared stock','Keine fertigen Speisen'));}if(f.access)submit(s,'Open counter stock','fixtureStock',{});button(s,'Refresh',()=>post('refresh'));
  for(const x of items){const n=Number(x.quantity||0);row(s,x.title||x.name||x.item,String(n)+' · '+t(n===0?'Out of stock':n<3?'Low stock':'In stock'))}
  const pan=panel(p,'Linked pantry storage');for(const v of vals(h.pantry)){const card=panel(pan,v.name);for(const [id,n] of Object.entries(v.items||{}))row(card,window.FrontierLocale?.item(id)||id,String(n));if(!Object.keys(v.items||{}).length)empty(card,'Empty storage')}
  if(!vals(h.pantry).length)empty(pan,'Link registered storage owned by the same company or character.');
  hint(pan,'Use the company Trade tab for supplier contracts or recurring purchases. Collect goods in pantry storage and route station output to the sales counter.');
  button(pan,'Business ledger',()=>post('management'));return
 }
 if(fixtureTab==='staff'){
  const s=panel(p,'Venue staff roles');hint(s,hL('Roles determine the duty HUD. Company rank permissions still control stock and kitchen access.','Rollen bestimmen die Dienstanzeige. Unternehmensränge regeln weiterhin Lager- und Küchenzugriff.'));
  if(!h.staffReady)empty(s,'Staff storage unavailable. Apply the hospitality migration.');
  const names=[['none','No assigned role'],['waiter','Waiter'],['cook','Cook'],['bartender','Bartender'],['supplier','Supplier'],['general',hL('All-rounder','Allrounder')]];
  for(const x of vals(h.staff)){const r=row(s,x.name||x.character_id,x.rank_name||'');const role=select(r,'Assigned role',names,x.role||'none');submit(r,'Save role','hospitalityStaff',()=>({target:x.character_id,role:role.value}))}
  if(!vals(h.staff).length)empty(s,'Hire employees in the business ledger first.');button(s,'Business ledger',()=>post('management'));return
 }
}

function hospitalityDutyCard(p,h){
 const v=h.v3;if(!v?.role)return;
 const s=el('div',undefined,p,'hospitality-duty');s.dataset.noTranslate='1';
 const role=({manager:hL('Manager','Leitung'),waiter:hL('Server','Service'),cook:hL('Cook','Koch'),bartender:hL('Bartender','Barkeeper'),general:hL('All-rounder','Allrounder'),supplier:hL('Supplier','Lager')})[v.role]||v.role;
 row(s,role,v.shift?hL('On duty · order HUD active','Im Dienst · Bestellanzeige aktiv'):hL('Off duty','Außer Dienst'));
 submit(s,v.shift?hL('End shift','Dienst beenden'):hL('Start shift','Dienst beginnen'),'hospitalityDuty',{on:!v.shift});
}
function hospitalitySettings(p,v){
 const s=panel(p,hL('Kitchen & staffing settings','Küche & Personal'));s.dataset.noTranslate='1';
 const pickup=select(s,hL('Kitchen pickup chest','Küchenausgabe-Truhe'),[['',hL('Counter (fallback)','Theke (Ersatz)')],...vals(v.pickups).map(x=>[x.id,x.name])],v.settings?.pickup||'');
 submit(s,hL('Save pickup','Ausgabe speichern'),'hospitalityPickupSet',()=>({id:pickup.value}));
 hint(s,hL('Set each kitchen station output to this registered chest. Staff collect the finished items there.','Lege diese registrierte Truhe als Ausgabe der Küchenstationen fest. Das Personal holt dort fertige Gerichte ab.'));
 if(v.gaming?.finance){
  const cook=select(s,hL('NPC cooks','NPC-Köche'),[['on',hL('Use hired kitchen workers','Angestellte Küchenkräfte einsetzen')],['off',hL('Player cooks only','Nur Spieler-Köche')]],v.settings?.npcCook?'on':'off');
  const server=select(s,hL('NPC service','NPC-Service'),[['off',hL('Player staff only','Nur Spieler-Service')],['on',hL('Paid automatic server','Bezahlter automatischer Service')]],v.settings?.npcServer?'on':'off');
  submit(s,hL('Save staffing','Personal speichern'),'hospitalityAutomation',()=>({cook:cook.value==='on',server:server.value==='on'}));
  hint(s,hL('NPC cooks require a hired station worker, real ingredients and wages. NPC service uses pickup stock and costs $0.02 per ticket.','NPC-Köche brauchen angestellte Stationskräfte, echte Zutaten und Lohn. NPC-Service nutzt den Ausgabe-Bestand und kostet $0,02 pro Bestellung.'));
 }
}
function hospitalityGaming(p,g){
 const s=panel(p,hL('Gambling reserve','Spielkasse'));s.dataset.noTranslate='1';
 const m=el('div',undefined,s,'metrics');
 metric(m,hL('Reserve cash','Kassenbestand'),money(g.balance));metric(m,hL('Outstanding chips','Offene Chipwerte'),money(g.liability));metric(m,hL('Available reserve','Freie Rücklage'),money(g.available));metric(m,hL('Settled result today','Tagesergebnis'),money(g.net));
 hint(s,hL('Chip sales are not profit. Winning guests redeem chips from the reserve; only settled results are earnings.','Chipverkäufe sind kein Gewinn. Gewinner erhalten ihre Auszahlung aus der Spielkasse; nur abgerechnete Ergebnisse sind Ertrag.'));
 row(s,hL('Chip sales / redemptions','Chipverkäufe / Auszahlungen'),money(g.sales)+' / '+money(g.redemptions));row(s,hL('Active guests / rounds today','Aktive Gäste / Runden heute'),g.guests+' / '+g.rounds);
 if(g.finance){const k=field(s,hL('Amount ($)','Betrag ($)'),'number','10');const a=actions(s);
 submit(a,hL('Deposit from company','Aus Firma einzahlen'),'hospitalityGamingFund',()=>({kind:'deposit',amount:amount(k)}),{disabled:!!g.pending});
 submit(a,hL('Withdraw free reserve','Freie Rücklage entnehmen'),'hospitalityGamingFund',()=>({kind:'withdraw',amount:amount(k)}),{disabled:!!g.pending});if(g.pending)hint(s,hL('Bank settlement pending. Refresh shortly.','Bankbuchung läuft. Bitte gleich aktualisieren.'));else if(g.fundingResult==='failed')hint(s,hL('Bank transfer failed. No reserve funds were lost.','Bankbuchung fehlgeschlagen. Keine Rücklagen verloren.'));else if(g.fundingResult==='complete')hint(s,hL('Bank transfer completed.','Bankbuchung abgeschlossen.'))}
 button(s,hL('Refresh','Aktualisieren'),()=>post('refresh'));
 const tables=panel(p,hL('Gaming tables','Spieltische'));tables.dataset.noTranslate='1';
 let i=0;for(const t of vals(g.tables)){const card=panel(tables,hL('Card table','Kartentisch')+' '+(++i));
 const open=select(card,hL('Status','Status'),[['on',hL('Open','Offen')],['off',hL('Closed','Geschlossen')]],t.open?'on':'off');
 const game=select(card,hL('NPC game','NPC-Spiel'),[['house',hL('House game','Hausspiel')],['poker',hL('Poker · 5% pot fee','Poker · 5 % Pottgebühr')]],t.game);
 const min=field(card,hL('Minimum bet ($)','Mindesteinsatz ($)'),'number',(t.min/100).toFixed(2)),max=field(card,hL('Maximum bet ($)','Höchsteinsatz ($)'),'number',(t.max/100).toFixed(2));
 submit(card,hL('Save table rules','Tischregeln speichern'),'hospitalityGamingTable',()=>({id:t.id,open:open.value==='on',game:game.value,min:amount(min),max:amount(max)}));}
 if(!vals(g.tables).length)empty(tables,hL('Link a card table and two chairs first.','Verknüpfe zunächst einen Kartentisch und zwei Stühle.'));
 const history=panel(p,hL('Recent guest settlements','Letzte Gäste-Abrechnungen'));history.dataset.noTranslate='1';
 const profiles={casual:hL('Casual','Gelegenheitsspieler'),regular:hL('Regular','Stammgast'),cautious:hL('Cautious','Vorsichtig'),competitive:hL('Competitive','Ehrgeizig'),impulsive:hL('Quick player','Schnellspieler'),wealthy:hL('Wealthy','Wohlhabend'),high_roller:'High Roller',vip:'VIP'};
 const guests=panel(p,hL('Current guests','Aktuelle Gäste'));guests.dataset.noTranslate='1';for(const v of vals(g.guestList))row(guests,profiles[v.profile]||v.profile,money(v.chips)+' · '+hL('Bought','Gekauft')+' '+money(v.bought)+' · '+v.rounds+' '+hL('rounds','Runden')+(v.served?' · '+hL('Served','Bedient'):''));if(!vals(g.guestList).length)empty(guests,hL('No active guests','Keine aktiven Gäste'));
 for(const v of vals(g.history)){row(history,profiles[v.profile]||v.profile,money(v.buyin)+' → '+money(v.cashout)+' · '+hL('Net','Saldo')+' '+money(v.net))}
 if(!vals(g.history).length)empty(history,hL('No settled guests yet.','Noch keine Abrechnungen.'));
}
