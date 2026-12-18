(()=>{'use strict';
const array=v=>Array.isArray(v)?v:Object.values(v||{});
const L=(en,de)=>window.FrontierLocale?.language==='en'?en:de;
const labels={employment:['Employment','Arbeit'],trade:['Trade contracts','Handelsverträge'],freight:['Freight contracts','Frachtverträge'],production:['Production orders','Produktionsaufträge'],horseRentals:['Horse rentals','Pferdemieten'],wagonRentals:['Wagon rentals','Wagenmieten'],licenses:['Licenses and taxes','Lizenzen und Steuern'],medical:['Medical bills','Arztrechnungen'],fines:['Fines','Bußgelder'],events:['World events','Weltereignisse'],collections:['Paid goods to collect','Bezahlte Waren zur Abholung']};
function journal(root,d,h){
 const g=h.group(L('Current activities','Aktive Aufgaben'));
 h.row(g,L('Unread post','Ungelesene Post'),null,String(d.unread??0));
 const mail=h.create('button',g,L('Open post','Post öffnen'),'frontier-button');mail.onclick=()=>h.select('post');
 for(const item of array(d.groups)){
  const group=h.group(L(...(labels[item.key]||[item.key,item.key])));
  if(item.unavailable)h.create('p',group,L('Section unavailable.','Bereich nicht verfügbar.'),'muted');
  else if(!item.rows?.length)h.create('p',group,L('Nothing pending.','Nichts ausstehend.'),'muted');
  for(const r of array(item.rows)){
   const detail=[r.detail,r.quantity!=null?L('Quantity: ','Menge: ')+r.quantity:null,r.seconds!=null?Math.floor(Number(r.seconds)/60)+' min':null,r.due>0?new Date(Number(r.due)*1000).toLocaleString():null].filter(Boolean).join(' · ');
   h.row(group,h.nice(r.title),detail,[r.amount!=null?h.money(r.amount):null,r.status!=null?h.nice(r.status):null].filter(Boolean).join(' · '));
  }
  if(item.action&&item.rows?.length)h.actions([[item.action,L('Open related menu','Zugehöriges Menü öffnen')]]);
 }
}
function postView(root,d,h){
 let busy=false,target='';
 const intro=h.group(L('Postal service','Postdienst'));
 h.create('p',intro,d.desk?L('At the post office. Letters take five minutes; telegrams arrive immediately.','Am Postamt. Briefe benötigen fünf Minuten; Telegramme kommen sofort an.'):L('Visit a post office to send or collect physical letters. Telegrams can be read anywhere.','Besuche ein Postamt zum Senden und Abholen von Briefen. Telegramme können überall gelesen werden.'));
 async function act(payload,refresh=true){if(busy)return null;busy=true;try{const r=await h.post('postAction',payload);if(!r.ok){h.notice(String(r.result||L('Request failed.','Anfrage fehlgeschlagen.')));return null}if(refresh){h.notice(String(r.result));h.select('post')}return r.result}catch{h.notice(L('Connection failed.','Verbindung fehlgeschlagen.'));return null}finally{busy=false}}
 if(d.desk){
 const compose=h.group(L('Write a message','Nachricht schreiben'));
 const search=h.create('input',compose);search.placeholder=L('Character name','Charaktername');search.maxLength=96;
 const results=h.create('select',compose);results.disabled=true;
 const lookup=h.create('button',compose,L('Find recipient','Empfänger suchen'),'frontier-button');
 lookup.onclick=async()=>{const rows=await act({op:'lookup',name:search.value},false);results.replaceChildren();target='';for(const r of array(rows)){const o=h.create('option',results,r.name);o.value=r.id}results.disabled=!results.options.length;target=results.value;if(!target)h.notice(L('No matching characters.','Keine passenden Charaktere.'))};results.onchange=()=>target=results.value;
 const kind=h.create('select',compose);for(const [id,title] of [['letter',L('Letter','Brief')+' · '+h.money(d.letterFee)],['telegram',L('Telegram','Telegramm')+' · '+h.money(d.telegramFee)]]){const o=h.create('option',kind,title);o.value=id}
 const subject=h.create('input',compose);subject.placeholder=L('Subject','Betreff');subject.maxLength=80;
 const body=h.create('textarea',compose);body.placeholder=L('Message','Nachricht');body.maxLength=2000;body.rows=5;kind.onchange=()=>body.maxLength=kind.value==='letter'?2000:160;
 const send=h.create('button',compose,L('Pay postage and send','Porto bezahlen und senden'),'frontier-button');send.onclick=()=>{if(!target||!subject.value.trim()||!body.value.trim()){h.notice(L('Complete recipient, subject and message.','Empfänger, Betreff und Nachricht ausfüllen.'));return}act({op:'send',kind:kind.value,recipient:target,subject:subject.value,body:body.value})};
 }
 const inbox=h.group(L('Inbox','Posteingang'));
 for(const m of array(d.inbox)){const card=h.create('article',inbox,undefined,'row');const left=h.create('div',card);const title=h.create('strong',left,m.subject);title.dataset.noTranslate='1';h.create('small',left,m.sender_name+' · '+new Date(Number(m.created)*1000).toLocaleString()).dataset.noTranslate='1';if(m.body!=null){const p=h.create('p',left,m.body);p.dataset.noTranslate='1';p.style.whiteSpace='pre-wrap'}if(!Number(m.read_at)){const b=h.create('button',card,m.kind==='letter'?L('Collect letter','Brief abholen'):L('Mark read','Als gelesen markieren'),'frontier-button');b.disabled=m.kind==='letter'&&!d.desk;b.onclick=()=>act({op:'read',id:m.id})}}
 if(!d.inbox?.length)h.create('p',inbox,L('No delivered mail.','Keine zugestellte Post.'));
 h.records(L('Sent mail','Gesendete Post'),d.sent,(g,m)=>h.row(g,m.subject,m.recipient_name+' · '+new Date(Number(m.deliver_at)*1000).toLocaleString(),h.nice(m.state)));
}
window.FrontierLivingUI={journal,post:postView};
})();
