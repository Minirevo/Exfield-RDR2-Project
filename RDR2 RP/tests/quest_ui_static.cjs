const fs=require('fs'),vm=require('vm'),assert=require('assert'),path=require('path');
const base=process.argv[2]||path.resolve(__dirname,'../resources/[Frontier]/frontier_character');
class Element{
 constructor(tag,parent,t,cls){this.tagName=tag;this.textContent=t===undefined?'':String(t);this.children=[];this.dataset={};this.style={setProperty(){}};this.className=cls||'';this.attrs={};this.classList={toggle:(c,on)=>{if(on)this.className+=' '+c},remove(){},add(){}};if(parent)parent.children.push(this)}
 setAttribute(k,v){this.attrs[k]=v}
}
let language='en',calls=[],notices=[],renderCount=0;
const window={FrontierLocale:{get language(){return language}}};
vm.runInNewContext(fs.readFileSync(path.join(base,'html/quests.js'),'utf8'),{window,console});
const fixture=()=>({ready:true,completed:{},claimed:{},prefs:{tracked:'start',hints:true,animations:true},groups:[
{id:'start',icon:'✦',title:['Getting started','Erste Schritte'],reward:100,steps:[{id:'one',title:['Visit shop','Laden besuchen'],hint:['Use the prompt','Interagieren'],frames:[{icon:'G',caption:['Interact','Interagieren']},{icon:'→',caption:['Open shop','Laden öffnen']},{icon:'✓',caption:['Done','Fertig']}],route:'general',action:'inventory'},{id:'two',title:['Eat','Essen'],hint:['Use food','Essen benutzen'],frames:[{icon:'F6',caption:['Inventory','Inventar']},{icon:'🍞',caption:['Food','Essen']},{icon:'✓',caption:['Use','Benutzen']}]}]},
{id:'jobs',icon:'▤',title:['Employment','Arbeit'],reward:125,steps:[{id:'job',title:['Work','Arbeiten'],hint:['Select job','Stelle wählen'],frames:[{icon:'G',caption:['Interact','Interagieren']},{icon:'→',caption:['Start','Beginnen']},{icon:'✓',caption:['Work','Arbeiten']}]}]}]});
let data=fixture(),root;
const helper={create:(...a)=>new Element(...a),post:async(route,payload)=>{calls.push({route,payload});return {ok:true,code:'paid'}},notice:s=>notices.push(s),select:s=>calls.push({select:s}),launch:s=>calls.push({launch:s}),available:{inventory:true},rerender:()=>{renderCount++;draw()}};
function draw(){root=new Element('root');window.FrontierQuestUI.render(root,data,helper)}
function nodes(e=root){return [e,...e.children.flatMap(n=>nodes(n))]}
function label(t){return nodes().find(e=>e.tagName==='button'&&e.textContent===t)}
function contains(t){return nodes().some(e=>e.textContent===t)}
(async()=>{
draw();assert(contains('Getting started'));assert(contains('Quest HUD'));const hudToggle=nodes().find(e=>e.tagName==='label'&&e.children.some(c=>c.textContent==='Quest HUD')).children[0];hudToggle.checked=false;await hudToggle.onchange();assert.deepEqual(calls.at(-1),{route:'questPreference',payload:{key:'hud',value:false}});assert(contains('Visit shop'));assert(contains('Laden besuchen')===false);
assert(label('Claim reward').disabled);assert(!label('Stop tracking').disabled);
await label('Mark nearest location').onclick();assert.deepEqual(calls.at(-1),{route:'questRoute',payload:{step:'one'}});
label('Open relevant menu').onclick();assert.equal(calls.at(-1).launch,'inventory');
await label('Stop tracking').onclick();assert.equal(calls.at(-1).payload.group,'');
data.completed.one=true;draw();assert(contains('Use food')); // auto advances to next step
language='de';draw();assert(contains('Erste Schritte'));assert(contains('Essen benutzen'));assert(!contains('Use food'));
data.completed.two=true;draw();assert(!label('Belohnung abholen').disabled);await label('Belohnung abholen').onclick();assert.equal(calls.at(-1).route,'questClaim');
data.claimed.start=true;draw();assert(label('Abgeholt').disabled);
data.prefs.animations=false;draw();assert(label('Wiederholen ▶').disabled);
assert(nodes().find(n=>n.className.startsWith('quest-view')).dataset.noTranslate==='1');
console.log('Quest UI PASS: bilingual render, next step, track/untrack request, waypoint, menu launch, reward gating, animation preference.');
})().catch(e=>{console.error(e);process.exit(1)});
