'use strict';
const $=id=>document.getElementById(id),rows=x=>Array.isArray(x)?x:Object.values(x||{}),money=n=>'$'+(Number(n||0)/100).toFixed(2),when=n=>new Date(Number(n)*1000).toLocaleString();
let licenseScope='',licenseConfirm='';
let data,tab='accounts',busy=false,timer,recipient=null,transferDraft={number:'',amount:'',reason:''};
function el(tag,t,p,c){const n=document.createElement(tag);if(t!==undefined&&t!==null)n.textContent=String(t);if(c)n.className=c;if(p)p.append(n);return n}
function button(p,t,fn,off=false,c=''){const b=el('button',t,p,c);b.type='button';b.disabled=busy||off;b.onclick=fn;return b}
function post(route,d={}){return fetch('https://'+GetParentResourceName()+'/'+route,{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(d)}).then(r=>r.json())}
function send(op,detail={}){if(busy)return;busy=true;$('status').textContent='Processing request…';for(const b of document.querySelectorAll('#bank button'))b.disabled=true;clearTimeout(timer);timer=setTimeout(()=>{busy=false;$('status').textContent='No confirmation. Refresh the register before retrying.';render()},15000);post('action',{op,...detail}).then(r=>{if(!r.ok){busy=false;clearTimeout(timer);$('status').textContent='Request was not accepted. Reopen the bank if necessary.';render()}}).catch(()=>{busy=false;clearTimeout(timer);$('status').textContent='Connection failed. Refresh before retrying.';render()})}
function heading(p,t,d){el('div','FRONTIER NATIONAL BANK',p,'eyebrow');el('h2',t,p);if(d)el('p',d,p,'muted')}
function card(p,t,d){const a=el('article',undefined,p,'card');if(t)el('h3',t,a);if(d)el('p',d,a,'muted');return a}
function metric(p,t,v,d){const a=el('div',undefined,p,'metric');el('small',t,a);el('strong',v,a);if(d)el('small',d,a);return a}
function field(p,t,v='',type='text'){const l=el('label',t,p),n=el(type==='textarea'?'textarea':'input',undefined,l);if(type!=='textarea')n.type=type;n.value=v;return n}
function select(p,t,opts,v){const l=el('label',t,p),n=el('select',undefined,l);for(const [id,label] of opts)el('option',label,n).value=String(id);if(opts.some(x=>String(x[0])===String(v)))n.value=String(v);return n}
function table(p,headers,records){const t=el('table',undefined,p,'table'),head=el('tr',undefined,t);for(const h of headers)el('th',h,head);for(const record of records){const r=el('tr',undefined,t);for(const value of record){const c=el('td',undefined,r);if(typeof value==='function')value(c);else c.textContent=value??''}}return t}
function empty(p,t){el('div',t,p,'empty')}
function choose(next){if(!busy){tab=next;licenseConfirm='';render()}}
function company(){return rows(data.companies).find(b=>b.id===data.company)}
function accounts(p){
 heading(p,'Account overview','Your registered account is accessible at every branch. Account balances are never held in a separate currency system.');
 const m=el('div',undefined,p,'metrics');metric(m,data.company?'Business account':'Personal account',money(data.bank),data.number);metric(m,'Cash on hand',money(data.cash),'Personal cash');metric(m,'Credit standing',data.credit,'Savings and repayment history');
 const c=company();if(data.branch&&(!c||c.status==='active')){
  const g=el('div',undefined,p,'grid');for(const [op,title,desc] of [['deposit','Deposit cash','Move cash into this bank account.'],['withdraw','Withdraw cash','Receive bank funds as personal cash.']]){const a=card(g,title,desc),amount=field(a,'Amount ($)','','number');amount.min='.01';amount.step='.01';button(a,title,()=>send(op,{amount:amount.value}),!!c&&!c[op],'primary').dataset.questTarget=op}
 }else if(!data.branch)empty(p,'Read-only ledger. Visit a bank branch to move money.')
 const quick=card(p,'What would you like to do?');const taskGrid=el('div',undefined,quick,'fw-work-grid');for(const [id,title,desc] of [['transfers','Send money','Transfer funds to another registered account.'],['loans','Borrow money','Check credit, available loans and repayments.'],['statements','Review transactions','Read account statements and payments.'],['licenses','Manage licenses','Review and purchase permits.'],['businesses','Manage business accounts','Open accounts for your companies.'],['vault','Safe deposit','Manage your safe deposit storage.']]){const task=el('article',undefined,taskGrid,'fw-work-card');el('h3',title,task);el('p',desc,task);button(task,'Open',()=>choose(id))}
}
function statements(p){
 heading(p,'Account statements','Review your transactions and recent payment orders.');
 const h=rows(data.history);if(h.length)table(p,['Date','Description','Amount','Balance'],h.map(x=>[x.date,x.reason||x.kind,td=>el('span',(x.direction==='credit'?'+':'−')+money(x.amount),td,x.direction),money(x.balance)]));else empty(p,'No transactions recorded.');
 const j=rows(data.payments);if(j.length){el('h3','Recent payment orders',p);table(p,['Date','Type','Amount','Status','Receipt'],j.map(x=>[when(x.created),x.kind,money(x.amount),x.state,x.receipt||'—']))}
}
function transfers(p){
 heading(p,'Account transfers','Transfer to registered personal or business bank accounts, even when the recipient is offline.');
 if(!data.branch)return empty(p,'Visit a branch to make a transfer.');
 const a=card(p,'Payment instruction');el('p','From '+data.name+' · '+data.number,a,'muted');
 const n=field(a,'Recipient account number',transferDraft.number);n.placeholder='FN-00000000';n.oninput=()=>{transferDraft.number=n.value;recipient=null;const b=$('transferConfirm');if(b)b.disabled=true};
 const r=el('div',undefined,a,'row');button(r,'Verify account',()=>{transferDraft.number=n.value;send('lookup',{number:n.value})},false,'primary');
 if(recipient){const b=card(a,'Verified recipient');el('p',recipient.name,b);el('small',recipient.number,b)}
 const amount=field(a,'Amount ($)',transferDraft.amount,'number');amount.step='.01';amount.min='.01';amount.oninput=()=>transferDraft.amount=amount.value;
 const reason=field(a,'Payment reference',transferDraft.reason);reason.maxLength=150;reason.oninput=()=>transferDraft.reason=reason.value;
 const b=button(a,'Confirm transfer',()=>send('transfer',{number:recipient.number,amount:amount.value,reason:reason.value}),!recipient||recipient.number===data.number||!!company()&&!company().withdraw,'primary');b.id='transferConfirm';
}
function loans(p){
 heading(p,'Loans & credit','Fixed-interest loans with daily repayment milestones. Early repayment has no additional fee.');
 const t=data.loanTypes[data.company?'commercial':'personal'],lmt=Math.floor(t.max*data.creditFactor);
 const m=el('div',undefined,p,'metrics');metric(m,'Credit standing',data.credit);metric(m,'Current borrowing limit',money(lmt));metric(m,'Term interest',t.rate+'%',t.days+' real days');
 const q=data.creditProgress;
 if(q){
  const de=window.FrontierLocale?.language!=='en',L=(en,ger)=>de?ger:en;
  const labels={Restricted:L('Restricted','Eingeschränkt'),'New customer':L('New customer','Neukunde'),Saver:L('Saver','Sparer'),Reliable:L('Reliable','Zuverlässig'),Established:L('Established','Etabliert')};
  const info=card(p,L('Improve your credit standing','Bonität verbessern'),L('Savings and timely repayments both count. Overdue installments block new loans until caught up.','Ersparnisse und pünktliche Rückzahlungen zählen. Überfällige Raten sperren neue Kredite bis zum Ausgleich.'));
  el('p',L('On-time loans repaid: ','Pünktlich getilgte Kredite: ')+q.good+' · '+L('Overdue loans: ','Überfällige Kredite: ')+q.bad,info);
  el('p',labels.Saver+': '+money(q.saver)+' · '+labels.Reliable+': '+money(q.reliable)+' / '+L('1 on-time loan','1 pünktlicher Kredit')+' · '+labels.Established+': '+money(q.established)+' / '+L('3 on-time loans','3 pünktliche Kredite'),info,'muted');
 }
 const existing=rows(data.loans).some(l=>['active','funding'].includes(l.state));
 if(data.branch&&!existing&&lmt>0&&(!data.company||company()?.borrow)){
  const a=card(p,t.label,'Automatically approved within your current credit limit.');const n=field(a,'Principal ($)','','number');n.min='1';n.max=String(lmt/100);n.step='.01';const purpose=field(a,'Purpose','','textarea');purpose.maxLength=255;const preview=el('p','Enter the principal to see total repayment.',a,'muted');
  n.oninput=()=>{const v=Math.round(Number(n.value)*100);const total=v+Math.ceil(v*t.rate/100);preview.textContent=v>0?'Total '+money(total)+' · '+money(Math.ceil(total/t.days))+' per day (final day adjusted)':'Enter the principal to see total repayment.'};
  button(a,'Take out loan',()=>send('apply',{amount:n.value,reason:purpose.value}),false,'primary');
 }
 for(const l of rows(data.loans)){const a=card(p,'Loan '+l.id.slice(0,8),l.reason);el('span',l.display||l.state,a,'pill');el('p',money(l.principal)+' principal · '+l.rate+'% · '+l.days+' days',a,'muted');el('div',money(Number(l.total)-Number(l.paid))+' outstanding',a,'price');const bar=el('div',undefined,a,'track');const i=el('i',undefined,bar);i.style.width=Math.max(0,Math.min(100,Number(l.paid)/Number(l.total)*100))+'%';el('p',money(l.paid)+' repaid of '+money(l.total),a,'muted');
 if(l.state==='active'){el('p','Daily milestone '+money(l.installment)+' · Amount currently overdue '+money(l.due),a,Number(l.due)>0?'warn':'muted');if(data.branch&&(!data.company||company()?.repay)&&!l.payment_id){const n=field(a,'Repay ($)',String(Math.min(Number(l.total)-Number(l.paid),Math.max(Number(l.due||0),Number(l.installment)))/100),'number');n.step='.01';button(a,'Make repayment',()=>send('repay',{id:l.id,amount:n.value}),false,'primary');button(a,'Repay in full',()=>send('repay',{id:l.id,amount:((Number(l.total)-Number(l.paid))/100).toFixed(2)}))}}
 }
 if(!rows(data.loans).length&&!data.branch)empty(p,'No loan history. Visit a branch to apply.');
}
function businesses(p){
 heading(p,'Business banking','Select a company account according to your existing finance permissions. Owners can apply for commercial loans.');
 const a=card(p,'Personal account');button(a,'Switch to personal',()=>{recipient=null;send('account',{company:''})},!data.company,'primary');
 for(const b of rows(data.companies)){const c=card(p,b.name,b.number+' · '+b.status);el('p',[b.deposit?'Deposit':null,b.withdraw?'Withdraw & transfer':null,b.borrow?'Borrow':null,b.repay?'Repay':null].filter(Boolean).join(' · ')||'View only',c,'muted');button(c,b.id===data.company?'Selected account':'Open account',()=>{recipient=null;send('account',{company:b.id})},b.id===data.company,'primary')}
 if(!rows(data.companies).length)empty(p,'No company accounts available.');
}
function vault(p){
 heading(p,'Safe deposit boxes','Private, branch-specific item storage. Expired rent locks access but never deletes contents.');
 const here=rows(data.boxes).find(x=>x.branch===data.branch);
 if(data.branch&&!here){const g=el('div',undefined,p,'grid');for(const [id,t] of Object.entries(data.boxTypes)){const a=card(g,t.label+' box',t.slots+' slots · '+(t.grams/1000)+' kg');el('div',money(t.rent)+' / week',a,'price');button(a,'Rent box',()=>send('rentBox',{tier:id}),false,'primary')}}
 for(const b of rows(data.boxes)){const t=data.boxTypes[b.tier],a=card(p,t.label+' box · '+b.branch,t.slots+' slots · '+money(t.rent)+' per week');el('span',Number(b.paid_until)>data.now&&b.state==='active'?'Rent current':'Locked / unpaid',a,'pill');if(b.paid_until>0)el('p','Paid through '+when(b.paid_until),a,'muted');if(data.branch===b.branch){button(a,'Renew one week',()=>send('renewBox'),!!b.payment_id);button(a,'Open secure storage',()=>send('openBox'),Number(b.paid_until)<=data.now||b.state!=='active','primary')}}
 if(!data.branch)empty(p,'Visit the branch holding your box to open or renew it.');
}
function licenses(p){
 heading(p,'Licenses & permits','Choose the holder. Fees are charged once; weekly taxes are collected automatically from the holder’s bank account.');
 const registry=data.licenseRegistry;if(!registry)return empty(p,'License registry unavailable. Refresh to retry.');
 const scopes=rows(registry.scopes);if(!scopes.length)return empty(p,'No eligible account.');
 if(!scopes.some(x=>x.id===licenseScope))licenseScope='';
 const scope=scopes.find(x=>x.id===licenseScope)||scopes[0];
 const a=card(p,'License holder');const pick=select(a,'Personal or company',scopes.map(x=>[x.id,x.name]),scope.id);pick.onchange=()=>{licenseScope=pick.value;licenseConfirm='';render()};
 metric(a,'Holder bank balance',scope.balance==null?'Unavailable':money(scope.balance));
 if(!data.branch)empty(p,'Read only — visit a bank branch to purchase a license.');
 const descriptions={agriculture:'Sell agricultural products and operate licensed agricultural businesses.',transport:'Carry licensed paid freight contracts.',commerce:'Access licensed commercial and wholesale trading.',manufacturing:'Operate licensed company production stations.',mining:'Mining business permit.',alcohol:'Alcohol business permit.',weapons:'Weapons business permit.'};
 const owned=rows(scope.permits);const grid=el('div',undefined,p,'grid');
 for(const [category,v] of Object.entries(registry.catalog||{})){
  const old=owned.find(x=>x.category===category),active=old&&(old.active===true||Number(old.active)===1),debt=Number(old?.debt||0),enough=scope.balance!=null&&Number(scope.balance)>=Number(v.fee);
  const c=card(grid,category[0].toUpperCase()+category.slice(1),descriptions[category]||'Business permit.');
  el('div',money(v.fee)+' purchase · '+money(v.tax)+' / week',c,'price');
  el('p',active?'Active · next tax '+when(old.next_tax):debt?'Inactive · outstanding tax '+money(debt):'Not currently active',c,'muted');
  if(debt&&active)el('p','Outstanding tax '+money(debt),c,'warn');
  if(!active&&!enough)el('p','Insufficient funds or unavailable account.',c,'warn');
  const armed=licenseConfirm===category;
  button(c,active?'Already active':armed?'Confirm '+money(v.fee):old?'Reissue license':'Purchase license',()=>{if(!armed){licenseConfirm=category;render();return}licenseConfirm='';send('purchaseLicense',{company:scope.id,category})},!data.branch||active||debt>0||!enough,'primary').dataset.questTarget=category==='commerce'&&!scope.id?'commerce-license':'';
  if(armed)button(c,'Cancel',()=>{licenseConfirm='';render()});
 }
}
function render(){
 if(!data)return;$('title').textContent=data.branch?data.branchName+' Branch':'Account ledger';const h=$('accountHeader');h.replaceChildren();el('small',data.name,h);el('div',data.number,h,'number');
 const nav=$('tabs');nav.replaceChildren();const a=[['accounts','Accounts'],['transfers','Transfers'],['loans','Loans'],['statements','Statements'],['businesses','Businesses'],['licenses','Licenses'],['vault','Safe deposit']];if(!a.some(x=>x[0]===tab))tab='accounts';for(const [id,label] of a)button(nav,label,()=>choose(id),false,id===tab?'active':'').dataset.fwKey=id;
 $('close').disabled=busy;$('refresh').disabled=busy;const p=$('content');p.replaceChildren();({accounts,transfers,loans,statements,businesses,licenses,vault})[tab](p)
}
function close(){document.body.hidden=true;data=null;busy=false;recipient=null;clearTimeout(timer);post('close').catch(()=>{})}
$('close').onclick=close;$('refresh').onclick=()=>send('refresh');document.addEventListener('keydown',e=>{if(e.key==='Escape'&&data&&!busy)close()});
window.addEventListener('message',e=>{const m=e.data;if(m.type==='view'){if(!data){tab=m.initialTab==='licenses'?'licenses':'accounts';licenseScope=m.initialScope||'';licenseConfirm='';transferDraft={number:'',amount:'',reason:''};$('status').textContent=''}data=m.data;recipient=null;busy=false;clearTimeout(timer);document.body.hidden=false;render()}else if(m.type==='recipient'){recipient=m.data;transferDraft.number=m.data.number;busy=false;clearTimeout(timer);$('status').textContent='Recipient verified. Confirm the amount.';render()}else if(m.type==='notice'){$('status').textContent=m.message;busy=false;clearTimeout(timer);render()}else if(m.type==='close'){document.body.hidden=true;data=null;busy=false;recipient=null;clearTimeout(timer)}});
