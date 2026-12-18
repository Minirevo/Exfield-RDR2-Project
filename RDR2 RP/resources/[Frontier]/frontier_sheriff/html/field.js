'use strict';
(()=>{
const root=document.getElementById('quickDesk'),body=document.getElementById('qBody'),notice=document.getElementById('qNotice');
let d=null,busy=false,timer=null,form=null,search=null,records=null;
const el=(tag,text,p,cls)=>{const n=document.createElement(tag);if(text!=null)n.textContent=String(text);if(cls)n.className=cls;if(p)p.append(n);return n};
const list=x=>Array.isArray(x)?x:Object.values(x||{});
function btn(p,label,fn,disabled=false,cls=''){const b=el('button',label,p,cls);b.type='button';b.disabled=busy||disabled;b.onclick=fn;return b}
function post(route,payload={}){return fetch('https://'+GetParentResourceName()+'/'+route,{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(payload)}).catch(()=>{})}
function act(op,extra={}){if(!d||busy)return;busy=true;notice.textContent='Processing…';clearTimeout(timer);timer=setTimeout(()=>{busy=false;notice.textContent='No confirmation. Refresh before retrying.';render()},10000);post('quickAction',{op,revision:d.revision,...extra});render()}
function input(p,label,type,value){const l=el('label',label,p),n=el('input',null,l);n.type=type;n.value=value||'';n.maxLength=255;return n}
function showForm(op){form=op;search=null;render()}
function render(){
 if(!d)return;
 document.getElementById('qName').textContent=d.identity;
 const held=d.status==='cuffed'||d.status==='arrested',deputy=Number(d.rank)>=2;
 document.getElementById('qState').textContent=(d.identified?'ID verified':d.idState||'Not identified')+' · '+Number(d.distance).toFixed(1)+' m · '+({free:'Free',cuffed:'Detained',arrested:'Arrested',jailed:'Imprisoned'}[d.status]||d.status);
 body.replaceChildren();
 if(form){
  el('h3',({cuff:'Detain person',arrest:'Formal arrest',jail:'Book into prison',warning:'Issue warning',fine:'Issue fine'}[form]),body);
  const reason=input(body,'Reason','text',form==='cuff'?'Temporary detention; investigation pending':'');reason.disabled=busy;
  let amount,minutes;
  if(form==='fine'){amount=input(body,'Fine ($)','number','1');amount.min='.01';amount.max=String(d.fineMax/100);amount.step='.01'}
  if(form==='jail'){minutes=input(body,'Sentence (online minutes)','number','10');minutes.min='1';minutes.max=String(d.maxJail)}
  const op=form;btn(body,'Confirm',()=>{const r=reason.value.trim();if(r.length<3){notice.textContent='Enter a reason.';return}const extra={reason:r};if(amount)extra.amount=Math.round(Number(amount.value)*100);if(minutes)extra.minutes=Number(minutes.value);form=null;act(op,extra)},false,'primary');btn(body,'Back',()=>{form=null;render()});return
 }
 if(search){
  el('h3','Search inventory',body);el('p','Items are read-only unless confiscated into evidence.',body,'muted');
  const reason=input(body,'Reason for confiscation','text','');
  for(const item of list(search)){const a=el('div',null,body,'q-item');el('strong',item.name+' × '+item.quantity,a);el('small',({p:'Satchel',e:'Equipment',b:'Toolbelt'}[item.container]||item.container),a);const count=input(a,'Quantity','number','1');count.min='1';count.max=String(item.quantity);btn(a,'Confiscate',()=>{if(reason.value.trim().length<3){notice.textContent='Enter a reason for confiscation.';return}const extra={container:item.container,slot:item.slot,item:item.item,instance:item.instance,revision:item.revision,quantity:Number(count.value),reason:reason.value.trim()};search=null;act('seize',extra)},!!item.department||!held||!deputy,'danger')}
  if(!list(search).length)el('p','No items found.',body);btn(body,'Back',()=>{search=null;render()});return
 }
 if(!d.identified){btn(body,d.idState==='Requested'?'Request sent · refresh':'Request identification',()=>act('identify'),d.idState==='Requested');if(held&&deputy&&d.atOffice)btn(body,'Verify identity at booking',()=>act('verifyDetained'),false,'primary')}
 else btn(body,'Check warrants & fines',()=>act('warrants'));
 if(records&&d.identified){const a=el('div',null,body,'q-record');for(const r of list(records.crimeReports).filter(r=>!Number(r.identified)&&r.identified!==true)){const x=el('div',null,a,'q-item');el('p','★'.repeat(Number(r.stars))+' '+r.department+' · '+r.description,x);btn(x,'Match this report to verified ID',()=>act('matchReport',{case:r.case_id}));}el('strong',list(records.warrants).length+' active warrants',a);for(const w of list(records.warrants))el('p',w.kind+' · '+w.reason,a);el('p','Outstanding fines: $'+(Number(records.fines||0)/100).toFixed(2),a)}
 if(d.status==='free')btn(body,'Detain / handcuff',()=>showForm('cuff'),false,'primary');
 if(held&&d.transport){el('p','Transport: '+d.transport,body,'muted');btn(body,'Unload prisoner',()=>act('unload'),!d.canUnload,'primary')}
 if(held&&!d.transport){btn(body,'Remove handcuffs',()=>act('uncuff'));btn(body,d.escort?'Stop escort':'Escort person',()=>act('escort'),d.otherEscort);btn(body,'Search inventory',()=>act('search'),!deputy);btn(body,'Load into prison wagon',()=>act('loadWagon'),!d.hasWagon);btn(body,'Load onto horse',()=>act('loadHorse'));if(d.status==='cuffed')btn(body,'Place under arrest',()=>showForm('arrest'),false,'primary');if(d.status==='arrested')btn(body,'Book into prison',()=>showForm('jail'),!deputy||!d.atOffice,'primary');if(!d.atOffice)el('p','Bring the arrested person to a sheriff office for booking.',body,'muted')}
 if(d.status!=='jailed'){btn(body,'Issue fine',()=>showForm('fine'),!deputy);btn(body,'Issue warning',()=>showForm('warning'))}
 btn(body,'Refresh status',()=>act('refresh'),false,'quiet');
}
function done(){busy=false;clearTimeout(timer);if(notice.textContent==='Processing…')notice.textContent=''}
function close(){root.hidden=true;d=null;form=null;search=null;records=null;done();post('quickClose')}
document.getElementById('qClose').onclick=close;
document.addEventListener('keydown',e=>{if(!root.hidden&&(e.key==='Escape'||(e.key.toLowerCase()==='h'&&!['INPUT','TEXTAREA'].includes(document.activeElement?.tagName)))){e.preventDefault();close()}});
window.addEventListener('message',e=>{const m=e.data;if(m.type==='quickView'){if(!d||d.ticket!==m.data.ticket){form=null;search=null;records=null;notice.textContent=''}d=m.data;if(d.warrants)records={warrants:d.warrants,fines:d.fines,crimeReports:d.crimeReports};done();root.hidden=false;render()}else if(m.type==='quickSearch'&&d){done();d.revision=m.revision;search=m.rows||[];form=null;render()}else if(m.type==='quickNotice'&&d){done();notice.textContent=m.message;render()}else if(m.type==='quickClose'){root.hidden=true;d=null;form=null;search=null;records=null;done()}else if(m.type==='idRequest'){document.getElementById('idPrompt').hidden=!m.active}});
})();
