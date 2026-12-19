const assert=require('node:assert/strict'),path=require('node:path');
const guide=require(path.resolve('resources/[Frontier]/frontier_ui/quest-guide.js'));
function element({disabled=false,selected=false,hidden=false,visible=true}={}){
 return {tagName:'BUTTON',disabled,getAttribute:n=>n==='aria-current'&&selected?'page':null,classList:{contains:()=>false},closest:()=>hidden?{}:null,getClientRects:()=>visible?[{}]:[]};
}
global.getComputedStyle=()=>({display:'block',visibility:'visible',opacity:'1'});
function doc(page,items){return {body:{dataset:{bookPage:page}},querySelectorAll:s=>items[s]||[]}}
const finance=element(),license=element(),action=element(),disabled=element({disabled:true});
const g={step:'license',group:'commerce',action:'bankLicenses'};
assert.deepEqual(guide.choose('frontier_character',g,doc('character',{'[data-book-group="finance"]':[finance]})),[finance]);
assert.deepEqual(guide.choose('frontier_character',g,doc('billing',{'[data-fw-key="licenses"]':[license]})),[license]);
assert.deepEqual(guide.choose('frontier_character',g,doc('licenses',{'[data-quest-target="action:bankLicenses"]':[action],'[data-fw-key="licenses"]':[element({selected:true})]})),[action]);
assert.deepEqual(guide.choose('frontier_bank',g,doc('',{'[data-quest-target="commerce-license"]':[disabled],'[data-fw-key="licenses"]':[license]})),[license]);
assert.deepEqual(guide.choose('frontier_bank',g,doc('',{'[data-quest-target="commerce-license"]':[action],'[data-fw-key="licenses"]':[element({selected:true})]})),[action]);
assert.deepEqual(guide.choose('frontier_bank',null,doc('',{'[data-quest-target="commerce-license"]':[action]})),[]);
assert.deepEqual(guide.choose('frontier_bank',g,doc('',{'[data-quest-target="commerce-license"]':[element({hidden:true})],'[data-fw-key="licenses"]':[element({selected:true})]})),[]);
const food=element();assert.deepEqual(guide.choose('frontier_inventory',{group:'start',step:'eat',action:'inventory'},doc('',{'[data-quest-target="use-food"]':[food]})),[food]);
assert.deepEqual(guide.choose('frontier_inventory',{group:'start',step:'drink',action:'inventory'},doc('',{'[data-quest-target="use-food"]':[food]})),[]);
const otherGroup=element();assert.deepEqual(guide.choose('frontier_character',g,doc('quests',{'[data-quest-group="commerce"]':[otherGroup]})),[otherGroup]);
assert.deepEqual(guide.choose('frontier_character',{group:'commerce',step:'claim_reward'},doc('quests',{'[data-quest-claim="commerce"]':[action]})),[action]);
assert.deepEqual(guide.choose('frontier_character',{group:'craft',step:'craft_manual'},doc('character',{'[data-book-group="journal"]':[finance]})),[finance]);
assert.deepEqual(guide.choose('frontier_character',{group:'bad"]',step:'license'},doc('character',{})),[]);
console.log('PASS quest menu guidance: group -> local tab -> action, disabled/hidden controls skipped, correct tracked group and consumable, reward and clearing.');
