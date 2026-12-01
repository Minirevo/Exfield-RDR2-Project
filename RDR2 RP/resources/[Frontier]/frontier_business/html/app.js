'use strict';
const $=id=>document.getElementById(id),vals=o=>Object.values(o||{}),money=n=>'$'+(Number(n||0)/100).toFixed(2);
let state=null,companyId=null,tab='overview',tradeTab='market',fixtureTab='shop',pending=null,sequence=0,timeout=null,mode='management',propertySelection={};
const decode=v=>{if(typeof v!=='string')return v||{};try{return JSON.parse(v)||{}}catch{return {}}};
const names={stock:'Storage access',deposit:'Deposit stock',retrieve:'Withdraw stock',retail:'Retail sales',farm:'Farming',production:'Production',trade:'Trade contracts',hire:'Hire & dismiss',ranks:'Manage ranks',finance:'View finances',withdraw:'Withdraw funds',licenses:'Manage licenses',locations:'Manage locations',logs:'View logs'};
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
function submit(p,t,a,d,opts={}){return button(p,t,()=>act(a,typeof d==='function'?d():d),{...opts,action:true})}
function csubmit(p,t,b,a,d={},opts={}){return submit(p,t,a,()=>({company:b.id,...(typeof d==='function'?d():d)}),opts)}
function tabs(p,items,current,change){let n=el('div',undefined,p,'subnav');for(const [k,t] of items)button(n,t,()=>change(k),{cls:k===current?'active':''});return n}
function company(){return vals(state?.companies).find(b=>b.id===companyId)}
function rights(b,k){return b.status==='active'&&(b.owner||!!b.rights?.[k])}
function setTab(k){tab=k;render();const b=company();if(!b||pending)return;const data={trade:b.trade,stock:b.stock,history:b.logs,workplaces:b.workplaces};const perm={trade:'trade',stock:'stock',history:'logs',workplaces:'ranks'}[k];if(perm&&(b.owner||rights(b,perm))&&data[k]===undefined)act('ledgerSection',{company:b.id,section:k})}
function render(){
 if(!state)return;const root=$('content'),nav=$('nav'),ctx=$('context');root.replaceChildren();nav.replaceChildren();ctx.replaceChildren();
 if(state.fixture){mode='fixture';renderFixture(root,state.fixture,nav,ctx);lock();return}
 mode='management';const companies=vals(state.companies);
 if(companyId===null||(companyId!==''&&!companies.some(b=>b.id===companyId)))companyId=companies[0]?.id||'';
 const b=company();const options=[['','Personal'],...companies.map(c=>[c.id,c.name+(c.status==='active'?'':' · '+c.status)])];
 const picker=select(ctx,'Working as',options,companyId);picker.onchange=()=>{companyId=picker.value;tab='overview';render()};
 let pages=b?[['overview','Overview'],['finance','Finances'],['employees','Employees & ranks'],['recruitment','Employment & recruitment'],['ownership','Ownership & votes'],['property','Properties'],...(b.owner?[['workplaces','Workplaces & assignments']]:[]),['stock','Storage'],['trade','Trade'],['licenses','Licenses'],['receipts','Receipts'],['history','Activity log']]:[['overview','Personal overview'],['licenses','Personal licenses'],['receipts','Personal receipts'],['orders','Purchases']];
 pages.push(['inbox','Invitations'],['registry','Government registry']);
 if(!pages.some(([k])=>k===tab))tab='overview';
 const groups=b?[
 ['Company',['overview','finance','employees','recruitment','ownership']],
 ['Operations',['property','workplaces','stock','trade']],
 ['Records',['licenses','receipts','history']],
 ['Registry',['inbox','registry']]
 ]:[['Personal',['overview','licenses','receipts','orders']],['Registry',['inbox','registry']]];
 for(const [label,keys] of groups){const group=el('section',undefined,nav,'ledger-nav-group');el('small',label,group);for(const k of keys){const item=pages.find(p=>p[0]===k);if(item)button(group,item[1],()=>setTab(k),{cls:k===tab?'active':''})}}
 const handlers={overview:overview,finance:finance,employees:employees,recruitment:recruitment,ownership:ownership,property:property,workplaces:workplaces,stock:stock,trade:trade,licenses:licenses,receipts:receipts,history:history,orders:orders,inbox:inbox,registry:registry};
 handlers[tab](root,b);lock();
}
function overview(p,b){
 intro(p,b?b.name:'Personal ledger',b?b.description:'Manage your personal licenses, invitations and purchases.');
 const m=el('div',undefined,p,'metrics');
 if(b){metric(m,'Company status',b.status);metric(m,'Bank balance',b.balance===undefined?'Private':money(b.balance));metric(m,'Employees',vals(b.employees).length);metric(m,'Registered locations',vals(b.locations).length);
 let s=panel(p,'Company shortcuts');const shortcuts=actions(s);for(const [k,t] of [['finance','Finances'],['property','Property rights'],['stock','Storage'],['employees','Employees'],['recruitment','Employment & recruitment'],['trade','Trade']])button(shortcuts,t,()=>setTab(k));
 hint(s,'Registration and licenses are available at a government registry. Property rights and stock ownership are separate.');
 if(b.status==='liquidating')hint(s,'Recovery ends '+new Date(Number(b.liquidate_until)*1000).toLocaleString()+'.');}
 else{metric(m,'Companies',vals(state.companies).length);metric(m,'Licenses',vals(state.personal).length);metric(m,'Invitations',vals(state.invites).length+vals(state.offers).length);metric(m,'Paid purchases',vals(state.orders).length)}
}
function finance(p,b){intro(p,'Finances','Manage the company bank account, taxes and dividend policies.');const m=el('div',undefined,p,'metrics');metric(m,'Bank balance',b.balance===undefined?'Private':money(b.balance));metric(m,'Base tax debt',money(b.debt));metric(m,'Withdrawal limit',money(b.withdrawal_limit));metric(m,'Daily withdrawals allowed',b.daily_limit);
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
function trade(p,b){intro(p,'Trade','Buy and sell through the existing Frontier market using company funds and physical stock.');const t=b.trade;if(!t){if(b.owner||rights(b,'trade'))csubmit(panel(p,'Market data'),'Load trade market',b,'ledgerSection',{section:'trade'});else empty(p,'Trade is unavailable or your rank does not have access.');return}tabs(p,[['market','Market'],['contracts','Contracts'],['collections','Collections'],['specialty','NPC specialty']],tradeTab,k=>{tradeTab=k;render()});if(tradeTab==='specialty'){specialty(p,b);return}let s=panel(p,'Stock locations'),fs=vals(b.tradeFixtures),src=select(s,'Source (for sales and deliveries)',fs.filter(x=>x.retrieve).map(x=>[x.id,x.name])),dst=select(s,'Destination (for purchases)',fs.filter(x=>x.deposit).map(x=>[x.id,x.name]));const send=(p,t,operation,d,opts={})=>csubmit(p,t,b,'trade',()=>({operation,...(typeof d==='function'?d():d)}),opts);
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
function licenses(p,b){intro(p,b?'Company licenses':'Personal licenses','Commercial licenses are purchased at a registry office and incur weekly taxes.');let s=panel(p,'Registered licenses');let list=vals(b?b.licenses:state.personal);for(const l of list)row(s,label(l.category),(Number(l.active)?'Active':'Inactive')+' · Tax debt '+money(l.debt));if(!list.length)empty(s,'No registered licenses.');s=panel(p,'Purchase license');if(!state.office){hint(s,'Visit a government registry to purchase licenses.');return}if(b&&!rights(b,'licenses')){hint(s,'Your rank cannot purchase company licenses.');return}const l=select(s,'License category',Object.entries(state.licenses).map(([k,v])=>[k,label(k)+' · '+money(v.fee)+' / '+money(v.tax)+' weekly']));submit(s,'Purchase license','license',()=>({category:l.value,...(b?{company:b.id}:{})}))}
function receipts(p,b){intro(p,'Receipts','Completed purchases and sales. Hiding a receipt does not erase the underlying transaction.');let s=panel(p,'Receipt book'),list=vals(b?b.receipts:state.receipts);for(const v of list){let d=decode(v.detail),r=row(s,(d.quantity||'')+' × '+(d.item||'Transaction'),money(d.total)+' · '+v.reference_id);submit(r,'Hide','hideReceipt',{id:v.id,...(b?{company:b.id}:{})},{cls:'secondary'})}if(!list.length)empty(s,'No visible receipts.')}
function history(p,b){intro(p,'Activity log','Company actions, storage movements and government confiscation records.');if(b.logs===undefined){if(b.owner||rights(b,'logs'))csubmit(panel(p,'History data'),'Load activity log',b,'ledgerSection',{section:'history'});else empty(p,'Your rank does not have log access.');return}for(const [title,list] of [['Company activity',b.logs],['Stock movements',b.storageAudit],['Confiscations',b.confiscations]]){let s=panel(p,title);for(const v of vals(list)){let r=row(s,label(v.action||v.status),v.created?new Date(Number(v.created)*1000).toLocaleString():'');detail(r,decode(v.detail||v.snapshot))}if(!vals(list).length)empty(s,'No available records.')}}
function orders(p){intro(p,'Paid purchases','Retail purchases are delivered automatically. Only paid purchases requiring recovery appear here. Collect at the counter, or at the registry if it has closed.');let s=panel(p,'Awaiting collection');for(const v of vals(state.orders)){let r=row(s,v.quantity+' × '+v.item_id,money(v.price));submit(r,'Collect','claimRetail',{id:v.id})}if(!vals(state.orders).length)empty(s,'No purchases awaiting collection.')}
function inbox(p){intro(p,'Invitations','Employment invitations and shareholder offers.');let s=panel(p,'Employment');for(const v of vals(state.invites)){let r=row(s,'Employment offer',money(v.wage)+' every 10 minutes');submit(r,'Accept','accept',{id:v.id})}if(!vals(state.invites).length)empty(s,'No employment invitations.');s=panel(p,'Share offers');for(const v of vals(state.offers)){let d=decode(v.payload),r=row(s,(Number(d.units)/100)+'% ownership',money(d.amount));submit(r,'Accept','vote',{company:v.company_id,id:v.id})}if(!vals(state.offers).length)empty(s,'No share offers.');if(state.employed)submit(panel(p,'Current employment'),'Resign','resign',{}, {cls:'danger'})}
function registry(p){intro(p,'Government registry','Register companies and purchase personal or company licenses at the registry office.');let s=panel(p,'Company registration');if(!state.office){hint(s,'You must be within the registry office interaction radius.');return}let n=field(s,'Company name'),d=field(s,'Description');submit(s,'Register company','register',()=>({name:n.value,description:d.value}));button(actions(s),'Personal licenses',()=>{companyId='';tab='licenses';render()})}
function renderFixture(p,f,nav,ctx){el('strong',f.registered?.name||f.kind,ctx);let tabsList=[['shop',f.kind==='counter'?'Shop':'Storage'],['manage','Manage fixture']];for(const [k,t] of tabsList)button(nav,t,()=>{fixtureTab=k;render()},{cls:fixtureTab===k?'active':''});button(nav,'Business ledger',()=>post('management'));intro(p,f.registered?.name||'Unregistered '+f.kind,'Physical property furniture · '+f.kind);
 if(!f.registered){let s=panel(p,'Register fixture');if(!f.setup){hint(s,'The property owner must register this furniture first.');return}let n=field(s,'Fixture name'),co=select(s,'Stock ownership',[['','Personal'],...vals(f.companies).map(b=>[b.id,b.name])]);submit(s,'Register','fixtureSetup',()=>({name:n.value,company:co.value}));return}
 if(fixtureTab==='shop'){let s=panel(p,f.kind==='counter'?'Products':'Stock access');if(f.access)submit(s,'Open stock inventory','fixtureStock',{});for(const v of vals(f.products)){let r=row(s,v.item,v.quantity+' available · '+money(v.price)),q=field(r,'Quantity','number','1');submit(r,'Buy','fixtureBuy',()=>({item:v.item,quantity:number(q)}),{disabled:Number(v.quantity)<=0})}if(f.kind==='counter'&&!vals(f.products).length)empty(s,'No products available.');}
 else{let s=panel(p,'Stock and prices');if(f.access)submit(s,'Open stock inventory','fixtureStock',{});if(f.manage&&f.kind==='counter'){let i=field(s,'Item ID'),price=field(s,'Unit price (USD); zero removes listing','number');submit(s,'Save price','fixturePrice',()=>({item:i.value,price:amount(price)}))}if(f.unregister)submit(s,'Unregister empty fixture','fixtureRemove',{}, {cls:'danger'});}
}
window.addEventListener('message',e=>{let d=e.data;if(d.type==='view'){const wasHidden=document.body.hidden;const oldMode=mode;state=d.data;if(wasHidden||oldMode!==(state.fixture?'fixture':'management')){tab='overview';fixtureTab='shop'}document.body.hidden=false;render()}else if(d.type==='close'){document.body.hidden=true;release()}else if(d.type==='notice'){if(!pending)status(d.message)}else if(d.type==='result'){const r=d.data;if(pending?.request===r.request){release();status(r.message,r.ok?'ok':'error')}}});
function close(){document.body.hidden=true;release();post('close').catch(()=>{})}
$('close').onclick=close;$('refresh').onclick=()=>{if(!pending){status('Refreshing…','pending');post('refresh').then(r=>{if(!r.ok)status('Refresh unavailable.','error');else setTimeout(()=>{if($('status').textContent==='Refreshing…')status('Refresh requested.');},1500)}).catch(()=>status('Refresh unavailable.','error'))}};
document.addEventListener('keydown',e=>{if(e.key==='Escape')close()});
