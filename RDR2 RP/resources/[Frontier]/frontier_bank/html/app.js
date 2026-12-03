'use strict';
const $=id=>document.getElementById(id),rows=x=>Array.isArray(x)?x:Object.values(x||{}),money=n=>'$'+(Number(n||0)/100).toFixed(2),when=n=>new Date(Number(n)*1000).toLocaleString();
let data,tab='accounts',busy=false,timer,recipient=null,transferDraft={number:'',amount:'',reason:''};
function el(tag,t,p,c){const n=document.createElement(tag);if(t!==undefined&&t!==null)n.textContent=String(t);if(c)n.className=c;if(p)p.append(n);return n}
function button(p,t,fn,off=false,c=''){const b=el('button',t,p,c);b.type='button';b.disabled=busy||off;b.onclick=fn;return b}
function post(route,d={}){return fetch('https://'+GetParentResourceName()+'/'+route,{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(d)}).then(r=>r.json())}
function send(op,detail={}){if(busy)return;busy=true;$('status').textContent='Processing request…';for(const b of document.querySelectorAll('#bank button'))b.disabled=true;clearTimeout(timer);timer=setTimeout(()=>{busy=false;$('status').textContent='No confirmation. Refresh the register before retrying.';render()},15000);post('action',{op,...detail}).then(r=>{if(!r.ok){busy=false;render()}}).catch(()=>{busy=false;render()})}
function heading(p,t,d){el('div','FRONTIER NATIONAL BANK',p,'eyebrow');el('h2',t,p);if(d)el('p',d,p,'muted')}
function card(p,t,d){const a=el('article',undefined,p,'card');if(t)el('h3',t,a);if(d)el('p',d,a,'muted');return a}
function metric(p,t,v,d){const a=el('div',undefined,p,'metric');el('small',t,a);el('strong',v,a);if(d)el('small',d,a);return a}
function field(p,t,v='',type='text'){const l=el('label',t,p),n=el(type==='textarea'?'textarea':'input',undefined,l);if(type!=='textarea')n.type=type;n.value=v;return n}
function select(p,t,opts,v){const l=el('label',t,p),n=el('select',undefined,l);for(const [id,label] of opts)el('option',label,n).value=String(id);if(opts.some(x=>String(x[0])===String(v)))n.value=String(v);return n}
function table(p,headers,records){const t=el('table',undefined,p,'table'),head=el('tr',undefined,t);for(const h of headers)el('th',h,head);for(const record of records){const r=el('tr',undefined,t);for(const value of record){const c=el('td',undefined,r);if(typeof value==='function')value(c);else c.textContent=value??''}}return t}
function empty(p,t){el('div',t,p,'empty')}
function choose(next){if(!busy){tab=next;render()}}
function company(){return rows(data.companies).find(b=>b.id===data.company)}
function accounts(p){
 heading(p,'Account overview','Your registered account is accessible at every branch. Account balances are never held in a separate currency system.');
 const m=el('div',undefined,p,'metrics');metric(m,data.company?'Business account':'Personal account',money(data.bank),data.number);metric(m,'Cash on hand',money(data.cash),'Personal cash');metric(m,'Credit standing',data.credit,'Based on repayment history');
 const c=company();if(data.branch&&(!c||c.status==='active')){
  const g=el('div',undefined,p,'grid');for(const [op,title,desc] of [['deposit','Deposit cash','Move cash into this bank account.'],['withdraw','Withdraw cash','Receive bank funds as personal cash.']]){const a=card(g,title,desc),amount=field(a,'Amount ($)','','number');amount.min='.01';amount.step='.01';button(a,title,()=>send(op,{amount:amount.value}),!!c&&!c[op],'primary')}
 }else if(!data.branch)empty(p,'Read-only ledger. Visit a bank branch to move money.')
 el('h3','Account statement',p);const h=rows(data.history);if(h.length)table(p,['Date','Description','Amount','Balance'],h.map(x=>[x.date,x.reason||x.kind,td=>el('span',(x.direction==='credit'?'+':'−')+money(x.amount),td,x.direction),money(x.balance)]));else empty(p,'No transactions recorded.');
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
 const existing=rows(data.loans).some(l=>['active','funding','review'].includes(l.state));
 if(data.branch&&!existing&&lmt>0&&(!data.company||company()?.borrow)){
  const a=card(p,t.label,'Amounts above '+money(t.automatic)+' require a branch manager.');const n=field(a,'Principal ($)','','number');n.min='1';n.max=String(lmt/100);n.step='.01';const purpose=field(a,'Purpose','','textarea');purpose.maxLength=255;const preview=el('p','Enter the principal to see total repayment.',a,'muted');
  n.oninput=()=>{const v=Math.round(Number(n.value)*100);const total=v+Math.ceil(v*t.rate/100);preview.textContent=v>0?'Total '+money(total)+' · '+money(Math.ceil(total/t.days))+' per day (final day adjusted)':'Enter the principal to see total repayment.'};
  button(a,'Submit application',()=>send('apply',{amount:n.value,reason:purpose.value}),false,'primary');
 }
 for(const l of rows(data.loans)){const a=card(p,'Loan '+l.id.slice(0,8),l.reason);el('span',l.display||l.state,a,'pill');el('p',money(l.principal)+' principal · '+l.rate+'% · '+l.days+' days',a,'muted');el('div',money(Number(l.total)-Number(l.paid))+' outstanding',a,'price');const bar=el('div',undefined,a,'track');const i=el('i',undefined,bar);i.style.width=Math.max(0,Math.min(100,Number(l.paid)/Number(l.total)*100))+'%';el('p',money(l.paid)+' repaid of '+money(l.total),a,'muted');
 if(l.state==='active'){el('p','Daily milestone '+money(l.installment)+' · Amount currently overdue '+money(l.due),a,Number(l.due)>0?'warn':'muted');if(data.branch&&(!data.company||company()?.repay)&&!l.payment_id){const n=field(a,'Repay ($)',String(Math.min(Number(l.total)-Number(l.paid),Math.max(Number(l.due||0),Number(l.installment)))/100),'number');n.step='.01';button(a,'Make repayment',()=>send('repay',{id:l.id,amount:n.value}),false,'primary');button(a,'Repay in full',()=>send('repay',{id:l.id,amount:((Number(l.total)-Number(l.paid))/100).toFixed(2)}))}}
 else if(l.state==='review'&&data.branch)button(a,'Cancel application',()=>send('cancelApplication',{id:l.id}),false,'quiet');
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
function staff(p){
 heading(p,'Staff desk','Clerks serve customers; managers may review larger commercial applications. Salaries are paid every ten minutes on duty.');
 const a=card(p,Number(data.staff?.rank_no)===2?'Branch manager':'Bank clerk',data.staff?.branch);button(a,data.duty?'End duty':'Enter duty',()=>send('duty'),!data.branch||data.branch!==data.staff?.branch,'primary');
 if(data.applications){el('h3','Pending applications',p);for(const l of rows(data.applications)){const a=card(p,l.borrower_name||l.applicant_name,'Applicant: '+l.applicant_name);el('p',l.reason,a);el('div',money(l.principal)+' → '+money(l.total),a,'price');el('p',l.days+' days · '+when(l.created),a,'muted');const r=el('div',undefined,a,'row');button(r,'Approve',()=>send('approve',{id:l.id}),false,'primary');button(r,'Decline',()=>send('decline',{id:l.id}))}if(!rows(data.applications).length)empty(p,'No pending applications at this branch.')}
}
function render(){
 if(!data)return;$('title').textContent=data.branch?data.branchName+' Branch':'Account ledger';const h=$('accountHeader');h.replaceChildren();el('small',data.name,h);el('div',data.number,h,'number');
 const nav=$('tabs');nav.replaceChildren();const a=[['accounts','Accounts'],['transfers','Transfers'],['loans','Loans'],['businesses','Businesses'],['vault','Safe deposit']];if(data.staff)a.push(['staff','Staff desk']);if(!a.some(x=>x[0]===tab))tab='accounts';for(const [id,label] of a)button(nav,label,()=>choose(id),false,id===tab?'active':'');
 $('close').disabled=busy;$('refresh').disabled=busy;const p=$('content');p.replaceChildren();({accounts,transfers,loans,businesses,vault,staff})[tab](p)
}
function close(){document.body.hidden=true;data=null;busy=false;recipient=null;clearTimeout(timer);post('close').catch(()=>{})}
$('close').onclick=close;$('refresh').onclick=()=>send('refresh');document.addEventListener('keydown',e=>{if(e.key==='Escape'&&data&&!busy)close()});
window.addEventListener('message',e=>{const m=e.data;if(m.type==='view'){if(!data){tab='accounts';transferDraft={number:'',amount:'',reason:''};$('status').textContent=''}data=m.data;recipient=null;busy=false;clearTimeout(timer);document.body.hidden=false;render()}else if(m.type==='recipient'){recipient=m.data;transferDraft.number=m.data.number;busy=false;clearTimeout(timer);$('status').textContent='Recipient verified. Confirm the amount.';render()}else if(m.type==='notice'){$('status').textContent=m.message;busy=false;clearTimeout(timer);render()}else if(m.type==='close'){document.body.hidden=true;data=null;busy=false;recipient=null;clearTimeout(timer)}});
