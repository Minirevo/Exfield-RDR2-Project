/* Shared skill browser: no requests or state mutations beyond local UI. */
(()=>{'use strict';
const make=(tag,parent,text,cls)=>{const n=document.createElement(tag);if(cls)n.className=cls;if(text!==undefined)n.textContent=String(text);if(parent)parent.append(n);return n};
const num=n=>Number(n||0).toLocaleString('en-US',{maximumFractionDigits:0});
const stat=(b,n)=>{const v=Math.abs(n)<.00001?0:n;const formatted=Number(v.toFixed(2)).toLocaleString('en-US',{maximumFractionDigits:2});return (b.kind==='bonus'?'+':'')+formatted+b.unit};
const states={active:'Active',xp_only:'XP only',unlinked:'Not linked'};
const categories=['All','Gathering','Manufacturing','Agriculture','Medicine','Construction','Logistics'];
const rank=n=>n>=100?'Master':n>=75?'Expert':n>=50?'Journeyman':n>=25?'Apprentice':'Novice';
function progress(parent,s){const p=make('div',parent,undefined,'fp-progress');p.setAttribute('role','progressbar');p.setAttribute('aria-valuemin','0');p.setAttribute('aria-valuemax','100');const val=Math.max(0,Math.min(100,Number(s.progress||0)*100));p.setAttribute('aria-valuenow',String(Math.round(val)));make('i',p).style.width=val+'%';return p}
function chip(parent,s){make('span',parent,states[s.status]||'Unknown','fp-chip fp-'+(s.status||'unknown'))}
function render(root,rows,state={}) {
 const all=Array.isArray(rows)?rows:Object.values(rows||{});root.replaceChildren();root.classList.add('fp-root');
 const chosen=all.find(s=>s.id===state.selected);
 const redraw=()=>render(root,all,state);
 const button=(parent,label,fn,cls='frontier-button')=>{const b=make('button',parent,label,cls);b.type='button';b.onclick=fn;return b};
 if(chosen){
  const s=chosen;button(root,'← All professions',()=>{state.selected=null;redraw()});
  const hero=make('section',root,undefined,'fp-hero frontier-leather');const left=make('div',hero);make('small',left,(s.category||'Profession').toUpperCase()+' · '+rank(s.level));make('h3',left,s.name);make('p',left,s.description||'Description unavailable.');chip(left,s);const mark=make('div',hero,undefined,'fp-level');make('small',mark,'LEVEL');make('strong',mark,s.level);make('small',mark,'OF 100');
  const prog=make('section',root,undefined,'fp-block');make('h4',prog,'Progression');const counts=make('div',prog,undefined,'fp-counts');make('strong',counts,num(s.xp)+' total XP');make('span',counts,s.level===100?'Maximum level':num(s.remaining)+' XP to level '+s.nextLevel);progress(prog,s);make('p',prog,s.level===100?'You have reached mastery.':num(s.xp-s.levelStart)+' / '+num(s.nextThreshold-s.levelStart)+' XP within this level.','fp-muted');
  const training=make('section',root,undefined,'fp-block');make('h4',training,'How to gain experience');make('p',training,s.training||'No training information available.');make('p',training,s.xpSource||'XP source unknown.','fp-xp');
  const perks=make('section',root,undefined,'fp-block');make('h4',perks,'Level benefits');
  if((s.benefits||[]).length){const table=make('table',perks,undefined,'fp-table'),head=make('thead',table),tr=make('tr',head);for(const label of ['Effect','Current',s.level===100?'Max level':'Level '+s.nextLevel,'Level 100'])make('th',tr,label);const body=make('tbody',table);for(const b of s.benefits){const r=make('tr',body);const name=make('td',r);make('strong',name,b.label);make('small',name,b.description);make('td',r,stat(b,b.current));make('td',r,stat(b,b.next),'fp-next');make('td',r,stat(b,b.maximum))}}
  else make('p',perks,s.status==='xp_only'?'XP is recorded, but levels do not currently modify gameplay.':s.status==='unlinked'?'This profession has no linked XP or level benefits yet.':'No verified level bonuses.','fp-muted');
  if(s.note)make('p',perks,s.note,'fp-muted');
  if(s.status==='active')make('p',perks,'Bonuses grow gradually with level. No separate level-gated recipe or perk unlocks are implemented here.','fp-muted');
  return;
 }
 const top=make('div',root,undefined,'fp-intro');make('div',top,'Choose a profession to examine its training, current benefits and future progression.');make('small',top,all.filter(s=>s.status==='active'||s.status==='xp_only').length+' trainable · '+all.length+' recorded professions');
 const trained=all.filter(s=>Number(s.xp)>0).sort((a,b)=>Number(b.level)-Number(a.level)||Number(b.xp)-Number(a.xp));
 if(trained.length){const summary=make('div',root,undefined,'fp-summary');const progressCard=make('section',summary,undefined,'fp-block');make('small',progressCard,'Professions practiced');make('strong',progressCard,String(trained.length)+' / '+String(all.length));const best=make('section',summary,undefined,'fp-block');make('small',best,'Highest profession');make('strong',best,trained[0].name+' · '+String(trained[0].level));button(best,'View profession',()=>{state.selected=trained[0].id;redraw()});}
 const filters=make('div',root,undefined,'fp-filters');const search=make('input',filters);search.type='search';search.placeholder='Search professions…';search.setAttribute('aria-label','Search professions');search.value=state.query||'';const cat=make('select',filters);cat.setAttribute('aria-label','Profession category');for(const c of categories){const o=make('option',cat,c);o.value=c}cat.value=categories.includes(state.category)?state.category:'All';const grid=make('div',root,undefined,'fp-grid');
 function cards(){grid.replaceChildren();const q=(state.query||'').toLowerCase().trim();const found=all.filter(s=>(!state.category||state.category==='All'||s.category===state.category)&&(!q||(window.FrontierLocale?.matches(s.name,q)||window.FrontierLocale?.matches(s.category,q)||(s.name+' '+s.category).toLowerCase().includes(q))));for(const s of found){const card=button(grid,'',()=>{state.selected=s.id;redraw()},'fp-card');const header=make('div',card,undefined,'fp-card-head');make('strong',header,s.name);make('span',header,'Lv '+s.level,'fp-lv');make('small',card,s.category||'Profession');progress(card,s);const meta=make('div',card,undefined,'fp-counts');make('span',meta,num(s.xp)+' XP');chip(meta,s);make('span',card,'View details →','fp-link')}if(!found.length)make('p',grid,'No matching professions.','fp-muted')}
 search.oninput=()=>{state.query=search.value;cards()};cat.onchange=()=>{state.category=cat.value;cards()};cards();
}
window.FrontierProfessions={render};
})();
