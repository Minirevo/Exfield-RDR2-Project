const fs=require('fs'),vm=require('vm'),assert=require('assert'),path=require('path');
class El{constructor(tag){this.tagName=tag;this.textContent='';this.children=[];this.dataset={};this.style={};this.className='';this.classList={add(){},remove(){}};this.disabled=false;this.value='';}append(...x){this.children.push(...x)}replaceChildren(...x){this.children=x}setAttribute(){}}
const elements=Object.fromEntries(['content','nav','context','status','close','refresh'].map(k=>[k,new El(k)]));
const doc={body:{hidden:true},createElement:t=>new El(t),getElementById:id=>elements[id],querySelectorAll:()=>[],addEventListener(){}};
let receive,calls=[];
const window={FrontierWorkspace:require(path.resolve("resources/[Frontier]/frontier_ui/workspace.js")),addEventListener(n,f){if(n==='message')receive=f},FrontierLocale:{t:s=>s,item:s=>s,matches:()=>true}};
const sandbox={document:doc,window,console,GetParentResourceName:()=> 'frontier_business',fetch:async(url,opt)=>{calls.push({url,data:JSON.parse(opt.body)});return {json:async()=>({ok:true})}},setTimeout:()=>0,setInterval:()=>0,clearTimeout(){}};
vm.createContext(sandbox);vm.runInContext(fs.readFileSync('resources/[Frontier]/frontier_business/html/app.js','utf8'),sandbox);
const fixture={id:'c',property:'p',registered:{name:'Test Café',owner_type:'company'},kind:'counter',layout:{kind:'cafe',configured:true,open:true,gambling:true,gamingTables:[{id:'g'}],gameSeats:[{table:'g'},{table:'g'}],gamblingSession:{active:2,maxPatrons:8,limit:3500,remaining:3450,eligible:true},serviceMode:'manual',seats:4,links:[{id:'door',name:'Wooden entrance door',active:true}],entrance:{x:1,y:2,z:3}},manage:true,access:true,canLink:true,summary:{npcRevenue:120,playerRevenue:80},products:[{item:'saloon_coffee',name:'Coffee',quantity:1,price:50}],available:[],history:[],hospitality:{role:'waiter',canServe:true,canStaff:true,staffReady:true,orders:[{id:'1',item_id:'saloon_coffee',profile:'hospitality:waiting',state:'pay',quantity:1,amount:50,remaining:100},{id:'2',item_id:'saloon_apple_tart',profile:'hospitality:waiting',state:'pay',quantity:1,amount:90,remaining:80}],staff:[{character_id:'char',name:'Test Worker',role:'waiter'}],stations:[{id:'s',name:'Coffee station',recipes:[{name:'Coffee',output:'saloon_coffee',quantity:2,inputs:{water:1},hospitality:true}]}],pantry:[{name:'Pantry',items:{water:2}}],sales:[{item_id:'saloon_coffee',units:3,revenue:150}],cashflow:{credits:500,debits:200},gaming:{t:{today:2,npcChips:4,playerChips:1,npcGuests:4,npcRounds:2,playerRounds:1}}}};
function nodes(el){return [el,...el.children.flatMap(nodes)]}
function find(t,root=elements.content){return nodes(root).find(x=>x.textContent===t)}
function navigate(t){const b=find(t,elements.nav);assert(b,'missing tab '+t);b.onclick();}
fixture.hospitality.events={reputation:32,canHost:true,types:[{id:'dice',name:'Dice evening',cost:300,duration:420,quality:25,rep:0,seats:2,available:true},{id:'grand',name:'Grand gambling tournament',cost:5000,duration:1200,quality:80,rep:60,seats:8,available:false}],history:[]};
receive({data:{type:'view',data:{fixture}}});
assert(find('Venue operations'));assert(find('Waiting orders'));assert(find('Orders waiting for service'));assert(!find('Dice evening'));navigate('Events & reputation');assert(find('Dice evening'));assert(find('Grand gambling tournament'));let eventButtons=nodes(elements.content).filter(x=>x.textContent==='Host event');assert.equal(eventButtons.length,2);assert.equal(eventButtons[0].disabled,false);assert.equal(eventButtons[1].disabled,true);navigate('Venue overview');assert(find('Venue operations'));
navigate('Service orders');assert(find('Customer service'));assert(find('Ready to serve'));assert(find('Prepare and stock the requested item'));
let serve=nodes(elements.content).filter(x=>x.textContent==='Serve order');assert.equal(serve.length,2);assert.equal(serve[0].disabled,false);assert.equal(serve[1].disabled,true);
navigate('Kitchen & bar');assert(find('Open nearby station'));
navigate('Pantry & suppliers');assert(find('Pantry'));
navigate('Staff roles');assert(find('Test Worker'));assert(find('Save role'));
navigate('Sales & finances');assert(find('Persistent gambling receipts'));assert(find('Recorded gaming income'));assert(find('NPC patron visits'));
navigate('Establishment');assert(find('Linked furniture'));assert(find('Gambling income'));assert(find('Ready gaming tables'));assert(find('Active NPC gamblers'));assert(find('NPC earnings allowance remaining today'));
navigate('Food & drinks');assert(find('Coffee'));
receive({data:{type:'close'}});receive({data:{type:'view',data:{fixture:{...fixture,tableOrder:true,manage:false,access:false,canLink:false,hospitality:{canServe:true,orders:fixture.hospitality.orders}}}}});
assert(find('Coffee'));navigate('Service orders');assert(find('Serve order'));assert(!find('Staff roles',elements.nav));assert(!find('Kitchen & bar',elements.nav));
receive({data:{type:'close'}});receive({data:{type:'view',data:{fixture:{...fixture,layout:{...fixture.layout,entrance:null,seats:0,open:false},products:[]}}}});
assert(find('Get your venue ready'));assert(find('Set the customer entrance'));assert(find('Connect dining furniture'));assert(find('Add items to the menu'));
const ready=nodes(elements.content).filter(x=>x.textContent==='Open establishment');assert(ready.length>=1);
console.log('PASS: café dashboard, seven management views, prepared/unprepared tickets, table service and owner-only menus render in a mock DOM.');
