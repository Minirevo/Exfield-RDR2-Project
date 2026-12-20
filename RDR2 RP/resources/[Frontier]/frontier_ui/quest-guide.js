(()=>{'use strict';
const tag=v=>'[data-quest-target="'+v+'"]';
const nav=v=>'[data-fw-key="'+v+'"]';
const tab=v=>'[data-tab="'+v+'"]';
const trade=v=>'[data-trade="'+v+'"]';
const prod=v=>'#st-tabs [data-page="'+v+'"]';
const groups={inventory:['possessions','inventory'],employment:['career','employment'],trade:['business','trade'],business:['business','business'],property:['possessions','properties'],propertyMarket:['possessions','properties'],stable:['possessions','transport'],horsecall:['possessions','transport'],logistics:['possessions','transport'],freight:['journal','contracts'],bankLicenses:['finance','licenses'],post:['world','post']};
const maps={
 frontier_bank:{deposit:[tag('deposit'),nav('accounts')],license:[tag('commerce-license'),nav('licenses')]},
 frontier_jobs:{job_hired:[tag('hire'),nav('employers')],job_duty:[tag('duty-start'),nav('employment')],job_paid:[tag('duty-end'),nav('employment')],farm_plant:[tag('farm-start'),nav('employment')],farm_water:[tag('farm-start'),nav('employment')],farm_harvest:[tag('farm-start'),nav('employment')]},
 frontier_property:{plot_build:[tag('choose-building'),nav('Construction')],plot_furnish:[tag('furniture-catalogue'),nav('Furniture')],hospitality_setup:[nav('Furniture')],hospitality_cook:[nav('Furniture')]},
 frontier_horses:{horse_get:[tag('horse-get'),tab('market')+','+tab('rentals')],horse_spawn:[tag('horse-retrieve'),tab('horses')]},
 frontier_business:{company_register:[tag('register'),nav('registry')],company_staff:[tag('hire'),nav('employees')],hospitality_setup:[tag('fixtureType'),tag('fixtureLink'),nav('venue'),nav('venues')],hospitality_serve:[tag('hospitalityServe'),nav('hospitality'),nav('orders'),nav('venues')]},
 frontier_logistics:{freight_accept:[tag('freight-accept'),nav('market'),nav('work')],freight_deliver:[tag('freight-deliver'),tag('freight-deliveries')]},
 frontier_trade:{wholesale_buy:[tag('wholesale-buy'),trade('buy')],wholesale_sell:[tag('wholesale-sell'),trade('buy')]},
 frontier_production:{craft_manual:[tag('craft-manual'),tag('craft-mode'),prod('craft')],craft_output:[tag('craft-collect'),prod('orders')],hospitality_cook:[prod('craft')]},
 frontier_outlaw:{outlaw_trade:[nav('market')],outlaw_raid:[nav('activities')],outlaw_workshop_visit:[nav('workshops')],outlaw_workshop_collect:[tag('workshop-collect'),nav('workshops')]},
 frontier_inventory:{eat:[tag('use-food'),tag('item-food')],drink:[tag('use-drink'),tag('item-drink')]}
};
const valid=s=>typeof s==='string'&&/^[a-zA-Z0-9_-]+$/.test(s);
function selected(e){return e.getAttribute('aria-current')==='page'||e.getAttribute('aria-pressed')==='true'||e.classList.contains('active')||e.classList.contains('chosen')||e.classList.contains('selected')}
function candidates(resource,g,doc){
 if(!g||!valid(g.group)||!valid(g.step))return [];
 if(resource==='frontier_character'){
  const page=doc.body.dataset.bookPage;
  if(page==='social')return g.step==='range_practice'?[tag('range-practice'),tag('range-tab')]:[];
  if(page==='quests'){
   const group='[data-quest-group="'+g.group+'"]',step='[data-quest-step="'+g.step+'"]',detail='[data-quest-detail="'+g.step+'"]';
   if(g.step==='claim_reward')return ['[data-quest-claim="'+g.group+'"]',group];
   // In the quest journal, direct players to the tracked objective, not another viewed objective.
   return [detail+' '+tag('quest-route')+','+detail+' '+tag('quest-open'),step,group];
  }
  const route=groups[g.action];if(route){
   const [group,target]=route;
   return [tag('action:'+g.action),nav(target),'[data-book-group="'+group+'"]'];
  }
  return [nav('quests'),'[data-book-group="journal"]'];
 }
 return maps[resource]?.[g.step]||[];
}
function eligible(e){
 if(!e||e.disabled||e.getAttribute('aria-disabled')==='true'||selected(e)||e.closest('[hidden], [inert], [aria-hidden="true"]'))return false;
 if(e.tagName!=='BUTTON'&&e.tagName!=='A'&&e.tagName!=='SELECT'&&e.getAttribute('role')!=='button')return false;
 if(!e.getClientRects().length)return false;
 const s=getComputedStyle(e);return s.display!=='none'&&s.visibility!=='hidden'&&Number(s.opacity)!==0;
}
function choose(resource,g,doc){
 for(const query of candidates(resource,g,doc)){
  const found=Array.from(doc.querySelectorAll(query)).filter(eligible);
  if(found.length)return found;
 }
 return [];
}
if(typeof module!=='undefined'&&module.exports){module.exports={candidates,choose,maps};return}
if(typeof GetParentResourceName!=='function')return;
const resource=GetParentResourceName();let guide=null,revision=0,frame=0,previous=[];
function refresh(){
 frame=0;const next=choose(resource,guide,document);
 for(const e of previous)if(!next.includes(e))e.removeAttribute('data-frontier-quest-highlight');
 for(const e of next)if(e.getAttribute('data-frontier-quest-highlight')!=='1')e.setAttribute('data-frontier-quest-highlight','1');
 previous=next;
}
function schedule(){if(!frame)frame=requestAnimationFrame(refresh)}
function update(g){guide=g&&typeof g==='object'?g:null;schedule()}
window.addEventListener('message',e=>{if(e.data?.type==='frontierQuestGuide'){revision++;update(e.data.guide)}});
const observer=new MutationObserver(schedule);
observer.observe(document.body,{subtree:true,childList:true,attributes:true,attributeFilter:['hidden','disabled','aria-disabled','aria-hidden','aria-current','aria-pressed','class','style','open','data-book-page','data-fw-key','data-quest-target']});
const rev=revision;fetch('https://'+resource+'/frontierQuestGuide',{method:'POST',headers:{'Content-Type':'application/json'},body:'{}'}).then(r=>r.json()).then(r=>{if(rev===revision&&r.ok)update(r.guide)}).catch(()=>{});
})()
