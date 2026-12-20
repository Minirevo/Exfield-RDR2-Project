(()=>{'use strict';
const L=(en,de)=>window.FrontierLocale?.language==='en'?en:de;
const arr=v=>Array.isArray(v)?v:Object.values(v||{});
const labels={medical:['Medical invoices','Arztrechnungen'],fine:['Fines','Bußgelder'],commercial:['Commercial invoices','Geschäftliche Rechnungen'],loan:['Bank loans','Bankkredite']};
const states={pending:['Unpaid','Offen'],reported:['Referred to police','An Polizei gemeldet'],paying:['Processing payment','Zahlung wird verarbeitet'],paid:['Paid','Bezahlt'],waived:['Waived','Erlassen'],cancelled:['Cancelled','Storniert'],declined:['Declined','Abgelehnt'],active:['Active','Aktiv'],funding:['Funding','Auszahlung läuft'],review:['Under review','In Prüfung']};
const payable=(g,r)=>g!=='loan'&&(['pending','reported'].includes(r.status));
const open=(g,r)=>g==='loan'?['active','funding','review'].includes(r.status):payable(g,r)||r.status==='paying';
let busy=false;
function render(root,d,h){
 const groups=arr(d.groups);
 const panel=h.create('div',root,undefined,'book-billing');panel.dataset.noTranslate='1';
 const rows=groups.filter(g=>g.key!=='loan').flatMap(g=>arr(g.rows).map(r=>({g:g.key,r})));
 const total=rows.filter(x=>open(x.g,x.r)).reduce((n,x)=>n+Number(x.r.amount||0),0);
 const summary=h.create('div',panel,undefined,'book-panel');
 h.create('h3',summary,L('Personal payments','Persönliche Zahlungen'));
 h.create('strong',summary,L('Unpaid / processing: ','Offen / in Bearbeitung: ')+h.money(total)+(groups.some(g=>g.key!=='loan'&&(g.unavailable||g.more))?L(' (shown records only)',' (nur angezeigte Einträge)'):''));
 h.create('p',summary,L('Payments use your personal bank account. Loans are repaid at a bank.','Zahlungen erfolgen vom persönlichen Bankkonto. Kredite werden bei einer Bank getilgt.'));
 let armed=null;
 function section(g,items,parent){
  if(!items.length)return;
  const list=h.create('div',parent,undefined,'book-bill-list');
  for(const r of items){const card=h.create('article',list,undefined,'book-bill'),left=h.create('div',card);
   h.create('strong',left,r.title||r.id);const details=[r.detail,r.created?new Date(Number(r.created)*1000).toLocaleDateString():null,r.due_at?L('Due: ','Fällig: ')+new Date(Number(r.due_at)*1000).toLocaleDateString():null].filter(Boolean).join(' · ');
   if(details)h.create('small',left,details);
   const v=h.create('div',card,undefined,'book-bill-amount');h.create('strong',v,h.money(r.amount));h.create('small',v,states[r.status]?L(...states[r.status]):r.status);
   if(payable(g.key,r)){
    const b=h.create('button',card,L('Pay','Bezahlen'),'frontier-button');b.disabled=busy;
    b.onclick=async()=>{
     if(busy)return;
     if(armed!==b){if(armed)armed.textContent=L('Pay','Bezahlen');armed=b;b.textContent=L('Confirm ','Bestätigen ')+h.money(r.amount);return}
     armed=null;busy=true;panel.querySelectorAll('button').forEach(e=>e.disabled=true);b.textContent=L('Processing…','Wird verarbeitet…');
     let result;try{result=await h.post('billPay',{kind:g.key,id:String(r.id)})}catch{}
     busy=false;
     h.notice(result?.ok?(result.code==='paid'?L('Payment confirmed.','Zahlung bestätigt.'):L('Payment submitted; check status.','Zahlung eingeleitet; Status prüfen.')):L('Payment not confirmed. Check your bank funds and refresh.','Zahlung nicht bestätigt. Prüfe dein Bankguthaben und aktualisiere.'));
     if(h.isCurrent())setTimeout(()=>{if(h.isCurrent())h.select('billing')},300);
    };
   }
  }
 }
 for(const g of groups){const box=h.create('section',panel,undefined,'group');h.create('h3',box,L(...(labels[g.key]||[g.key,g.key])));
  if(g.unavailable){h.create('p',box,L('Registry temporarily unavailable.','Register vorübergehend nicht verfügbar.'));continue}
  const items=arr(g.rows),due=items.filter(r=>open(g.key,r)),history=items.filter(r=>!open(g.key,r));
  if(!due.length)h.create('p',box,L('Nothing outstanding.','Nichts ausstehend.'),'empty');
  section(g,due,box);
  if(g.key==='loan'&&due.length){const b=h.create('button',box,L('Open bank','Bank öffnen'),'frontier-button');b.dataset.questTarget='action:bank';b.disabled=!h.available.bank;b.onclick=()=>h.launch('bank')}
  if(history.length){const details=h.create('details',box);h.create('summary',details,L('History','Verlauf')+' ('+history.length+')');section(g,history,details)}
  if(g.more)h.create('small',box,L('Showing the latest 60 records, open items first.','Die letzten 60 Einträge, offene zuerst.'));
 }
}
window.FrontierBillingUI={render};
})();
