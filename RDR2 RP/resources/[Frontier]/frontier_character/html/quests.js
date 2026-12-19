(()=>{'use strict';
const L=(en,de)=>window.FrontierLocale?.language==='en'?en:de;
const tr=a=>Array.isArray(a)?L(a[0],a[1]):'';
const arr=a=>Array.isArray(a)?a:Object.values(a||{});
let category='',selected='',busy=false,previous={},character='';
const codes={paid:['Reward paid in cash.','Belohnung bar ausgezahlt.'],busy:['Please wait a moment.','Bitte kurz warten.'],claimed:['Reward already collected.','Belohnung bereits abgeholt.'],incomplete:['Complete every objective first.','Schließe zuerst alle Aufgaben ab.'],unavailable:['Could not confirm. Refresh and retry safely.','Keine Bestätigung. Aktualisieren und erneut versuchen.']};
function render(root,d,h){
 const groups=arr(d.groups),complete=d.completed||{},claimed=d.claimed||{},prefs=d.prefs||{};
 const el=(tag,parent,value,cls)=>h.create(tag,parent,value,cls);
 const view=el('div',root,undefined,'quest-view');view.dataset.noTranslate='1';
 const button=(parent,label,fn,cls='quest-button')=>{const b=el('button',parent,label,cls);b.type='button';b.onclick=fn;return b};
 const note=(en,de)=>h.notice(L(en,de));
 const call=async(route,payload)=>{try{return await h.post(route,payload)}catch{return {ok:false,code:'unavailable'}}};
 const meter=(parent,n,total)=>{const a=el('div',parent,undefined,'quest-meter');el('i',a).style.width=(total?100*n/total:0)+'%';a.setAttribute('role','progressbar');a.setAttribute('aria-valuenow',String(n));a.setAttribute('aria-valuemin','0');a.setAttribute('aria-valuemax',String(total));return a};
 if(!d.ready||!groups.length){el('p',view,L('Quest registry is not ready. Refresh to retry.','Das Questregister ist noch nicht bereit. Aktualisiere das Menü.'),'quest-empty');return}
 if(!groups.some(g=>g.id===category))category=groups.find(g=>g.id===prefs.tracked)?.id||groups[0].id;
 const group=groups.find(g=>g.id===category),steps=arr(group.steps),n=steps.filter(s=>complete[s.id]).length;
 if(!steps.some(s=>s.id===selected)||(selected&&complete[selected]&&!previous[selected]))selected=steps.find(s=>!complete[s.id])?.id||steps[0].id;
 const step=steps.find(s=>s.id===selected);previous={...complete};
 const top=el('div',view,undefined,'quest-top'),summary=el('div',top);
 el('strong',summary,L('Your Frontier journey','Deine Reise durch Frontier'));
 const all=groups.flatMap(g=>arr(g.steps));el('small',summary,all.filter(s=>complete[s.id]).length+' / '+all.length+' '+L('objectives','Aufgaben'));
 const opts=el('div',top,undefined,'quest-prefs');
 for(const [key,label] of [['hud',L('Quest HUD','Quest-HUD')],['menu',L('Menu guidance','Menühilfe')],['hints',L('Completion hints','Abschlusshinweise')],['animations',L('Animations','Animationen')]]){
  const lab=el('label',opts),chk=el('input',lab);chk.type='checkbox';chk.checked=prefs[key]!==false;el('span',lab,label);
  chk.onchange=async()=>{const r=await call('questPreference',{key,value:chk.checked});if(!r.ok){chk.checked=!chk.checked;note('Setting unavailable.','Einstellung nicht verfügbar.')}};
 }
 const layout=el('div',view,undefined,'quest-layout'),categories=el('div',layout,undefined,'quest-categories');
 for(const g of groups){
  const cnt=arr(g.steps).filter(x=>complete[x.id]).length,total=arr(g.steps).length;
  const b=button(categories,undefined,()=>{category=g.id;selected='';h.rerender()},'quest-category');
  b.dataset.questGroup=g.id;b.setAttribute('aria-pressed',String(g.id===category));
  el('span',b,g.icon,'quest-category-icon');const body=el('div',b);el('strong',body,tr(g.title));const sub=el('div',body,undefined,'quest-category-sub');el('span',sub,cnt+'/'+total);if(prefs.tracked===g.id)el('span',sub,'◈ '+L('Tracked','Verfolgt'));else if(claimed[g.id])el('span',sub,'✓');
  meter(body,cnt,total);
 }
 const main=el('div',layout,undefined,'quest-main'),head=el('div',main,undefined,'quest-head');
 const title=el('div',head);el('h3',title,tr(group.title));el('small',title,n+' / '+steps.length+' '+L('complete','abgeschlossen'));
 const tracked=prefs.tracked===group.id;
 const track=button(head,tracked?L('Stop tracking','Nicht mehr verfolgen'):L('Track on HUD','Im HUD verfolgen'),async()=>{const r=await call('questTrack',{group:tracked?'':group.id});if(!r.ok)note('Tracking unavailable.','Verfolgung nicht verfügbar.')},'quest-button primary');
 track.setAttribute('aria-pressed',String(tracked));meter(main,n,steps.length);
 const line=el('div',main,undefined,'quest-step-list');
 for(const [i,s] of steps.entries()){
  const b=button(line,undefined,()=>{selected=s.id;h.rerender()},'quest-step');b.dataset.questStep=s.id;b.setAttribute('aria-pressed',String(s.id===selected));b.classList.toggle('done',!!complete[s.id]);
  el('span',b,complete[s.id]?'✓':String(i+1),'quest-step-num');el('span',b,tr(s.title),'quest-step-title');
  if(!complete[s.id]&&s.id===steps.find(x=>!complete[x.id])?.id)el('small',b,L('Next','Als Nächstes'),'quest-next');
 }
 const demo=el('section',main,undefined,'quest-demo');
 const demoHead=el('div',demo,undefined,'quest-demo-head');el('h4',demoHead,tr(step.title));
 const replay=button(demoHead,L('Replay ▶','Wiederholen ▶'),()=>{animation.classList.remove('play');void animation.offsetWidth;animation.classList.add('play')},'quest-button mini');
 const animation=el('div',demo,undefined,'quest-frames'+(prefs.animations!==false?' play':''));
 replay.disabled=prefs.animations===false;
 for(const [i,f] of arr(step.frames).entries()){
  if(i)el('span',animation,'➜','quest-arrow');
  const box=el('div',animation,undefined,'quest-frame');box.style.setProperty('--frame',i);
  const glyph=el('span',box,f.icon,'quest-diagram-icon');if(['G','F6','TAB'].includes(f.icon))glyph.classList.add('quest-keycap');if(f.icon==='◇')glyph.classList.add('quest-ghost');if(f.icon==='✓')glyph.classList.add('quest-check');if(f.icon==='📍')glyph.classList.add('quest-pin');el('span',box,tr(f.caption),'quest-frame-caption');
  if(f.icon==='◎'){const timing=el('div',box,undefined,'quest-timing');el('i',timing,undefined,'quest-target');el('i',timing,undefined,'quest-needle')}
 }
 el('p',demo,tr(step.hint),'quest-instruction');
 const ac=el('div',demo,undefined,'quest-actions');ac.dataset.questDetail=step.id;
 if(step.route){const route=button(ac,L('Mark nearest location','Nächsten Ort markieren'),async()=>{const r=await call('questRoute',{step:step.id});note(r.ok?'Route marked.':'Location unavailable. Choose a location in the relevant menu.',r.ok?'Route markiert.':'Ort nicht verfügbar. Wähle einen Ort im passenden Menü.')});route.dataset.questTarget='quest-route'}
 if(step.action){
  const b=button(ac,L('Open relevant menu','Passendes Menü öffnen'),()=>{if(['social','post'].includes(step.action))h.select(step.action);else h.launch(step.action)});
  b.dataset.questTarget='quest-open';b.disabled=!['social','post'].includes(step.action)&&!h.available[step.action];
 }
 if(complete[step.id])el('span',ac,L('✓ Completed','✓ Abgeschlossen'),'quest-done');
 const reward=el('div',main,undefined,'quest-reward'),text=el('div',reward);
 el('strong',text,L('One-time reward','Einmalige Belohnung')+' · $'+(Number(group.reward)/100).toFixed(2));
 el('small',text,claimed[group.id]?L('Collected','Abgeholt'):n===steps.length?L('Ready to collect','Abholbereit'):L('Finish all objectives','Alle Aufgaben abschließen'));
 const claim=button(reward,claimed[group.id]?L('Collected','Abgeholt'):L('Claim reward','Belohnung abholen'),async()=>{
  if(busy)return;busy=true;claim.disabled=true;
  const r=await call('questClaim',{group:group.id});busy=false;
  h.notice(tr(codes[r.code]||codes.unavailable));if(!r.ok&&!claimed[group.id])claim.disabled=false;h.rerender();
 },'quest-button primary');claim.dataset.questClaim=group.id;claim.disabled=busy||!!claimed[group.id]||n!==steps.length;
}
window.FrontierQuestUI={render,L};
})();
