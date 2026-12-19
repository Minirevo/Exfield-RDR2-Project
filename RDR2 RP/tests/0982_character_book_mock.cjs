const assert=require('node:assert/strict'),fs=require('node:fs'),vm=require('node:vm');
const root='resources/[Frontier]/frontier_character/html/';
class Element{
 constructor(tag){this.tagName=tag;this.children=[];this.dataset={};this.style={};this.attrs={};this.className='';this.textContent='';this.hidden=false;this.disabled=false;this.isConnected=true;this.classList={toggle(){},remove(){}}}
 append(...items){this.children.push(...items)}
 replaceChildren(...items){for(const i of this.children)i.isConnected=false;this.children=items}
 setAttribute(k,v){this.attrs[k]=v}removeAttribute(k){delete this.attrs[k]}
 querySelectorAll(s){return walk(this).filter(e=>s==='button'?e.tagName==='button':s==='[data-book-group]'?e.dataset.bookGroup:s==='[data-fw-key]'?e.dataset.fwKey:s==='.hint'?e.className==='hint':false)}
 querySelector(s){return walk(this).find(e=>e.tagName===s)}
}
const walk=e=>[e,...e.children.flatMap(walk)];
const nodes=Object.fromEntries(['navigation','content','name','notice','ledger','title','subtitle','refresh','subnav','close'].map(k=>[k,new Element('div')]));
const body=new Element('body'),events={},requests=[],timers=[];
const window={FrontierLocale:{language:'en'},addEventListener:(k,fn)=>(events[k]||=[]).push(fn)};
const context=vm.createContext({window,document:{body,getElementById:id=>nodes[id],createElement:t=>new Element(t),createElementNS:(_,t)=>new Element(t),addEventListener(){}},GetParentResourceName:()=> 'frontier_character',fetch:async(url,opt)=>{requests.push([url.split('/').pop(),JSON.parse(opt.body)]);return {json:async()=>({ok:true,code:'paid'})}},localStorage:{getItem:()=>null,setItem(){}},setTimeout:fn=>{timers.push(fn);return 1},clearTimeout(){},console});
for(const f of ['billing.js','app.js'])vm.runInContext(fs.readFileSync(root+f,'utf8'),context);
const msg=data=>events.message.forEach(fn=>fn({data}));
const data={name:'Test Character',age:30,cash:2200,bank:25000,needs:{health:90,hunger:80,thirst:70,energy:60,stamina:50},summary:{bills:3,shifts:1},quest:{step:['Obtain Commerce licence','Handelslizenz erwerben']}};
msg({type:'open',page:'character',available:{inventory:true,documents:true,bank:true}});
msg({type:'page',page:'character',data});
assert.equal(nodes.navigation.children.length,8);
assert(nodes.subnav.hidden);
assert(walk(nodes.content).some(e=>e.textContent==='Test Character'));
assert(walk(nodes.content).some(e=>e.textContent==='Stamina'));
assert(!walk(nodes.content).some(e=>/Medical chart|Sheriff office|What would you like/.test(e.textContent)));
nodes.navigation.children.find(n=>n.dataset.bookGroup==='finance').onclick();
assert.equal(requests.at(-1)[1].page,'billing');
msg({type:'loading',page:'billing'});
msg({type:'page',page:'billing',data:{groups:[{key:'medical',rows:[{id:'123',title:'Doctor',amount:1500,status:'pending'},{id:'125',title:'Previous bill',amount:100,status:'paid'}]},{key:'loan',rows:[{id:'loan1',title:'Startup',amount:20000,status:'active'}]}]}});
assert(!nodes.subnav.hidden);assert.deepEqual(nodes.subnav.children.map(e=>e.dataset.fwKey),['billing','licenses']);
const pay=walk(nodes.content).find(e=>e.textContent==='Pay');
assert(pay);pay.onclick();assert.equal(pay.textContent,'Confirm $15.00');
(async()=>{await pay.onclick();assert.equal(requests.at(-1)[0],'billPay');assert.equal(requests.at(-1)[1].id,'123');assert.equal(requests.at(-1)[1].kind,'medical');assert(walk(nodes.content).some(e=>e.textContent==='History (1)'));
msg({type:'open',page:'character',available:{inventory:true,documents:true,bank:true}});msg({type:'page',page:'character',data});
window.FrontierLocale.language='de';for(const f of events.frontierLocaleChanged)f({});assert(walk(nodes.content).some(e=>e.textContent==='Deine Angelegenheiten'));assert(walk(nodes.navigation).some(e=>e.textContent==='Finanzen'));
console.log('PASS character book: eight sections, compact overview, local finance tabs, explicit pay confirmation, payment route, history, German localization.');
})().catch(e=>{console.error(e);process.exit(1)});
