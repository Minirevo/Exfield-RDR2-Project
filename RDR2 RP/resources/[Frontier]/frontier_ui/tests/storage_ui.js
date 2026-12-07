// Minimal DOM contract tests for the two NUI scripts. No server mutation.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
function test(kind, html, source, viewport={width:1600,height:900}) {
 const ids=new Map(), listeners={}, requests=[];
 class Node {
  constructor(tag='div'){this.tagName=tag;this.children=[];this.dataset={};this.style={};this.attrs={};this.hidden=false;this.disabled=false;this.value='';this.scrollTop=0;this.textContent='';this.className='';this.handlers={};}
  get classList(){const n=this;return {add(...a){n.className=[...new Set([...n.className.split(' ').filter(Boolean),...a])].join(' ')},remove(...a){n.className=n.className.split(' ').filter(c=>!a.includes(c)).join(' ')},toggle(c,on){if(on)this.add(c);else this.remove(c)},contains(c){return n.className.split(' ').includes(c)}}}
  append(...a){this.children.push(...a);for(const x of a)if(x&&typeof x==='object')x.parent=this;}
  replaceChildren(...a){this.children=[];this.append(...a);if(this.tagName==='select')this.value=a[0]?.value||'';}
  add(a){this.append(a);if(this.children.length===1)this.value=a.value}
  addEventListener(k,f){(this.handlers[k]??=[]).push(f)}
  setAttribute(k,v){this.attrs[k]=v}
  focus(){}
  contains(x){return x===this||this.children.some(n=>n?.contains?.(x))}
  remove(){}
  querySelectorAll(q){return this.children.flatMap(n=>n instanceof Node?[...(matches(n,q)?[n]:[]),...n.querySelectorAll(q)]:[])}
  get options(){return this.children}
 }
 function matches(n,q){return q.split(',').some(x=>x.trim().startsWith('.')&&n.classList.contains(x.trim().slice(1)))}
 for(const m of html.matchAll(/<([\w-]+)[^>]*\bid="([^"]+)"/g)){assert(!ids.has(m[2]),'duplicate id '+m[2]);ids.set(m[2],new Node(m[1]))}
 const actions=[...html.matchAll(/data-action="([^"]+)"/g)].map(m=>{const n=new Node('button');n.dataset.action=m[1];return n});
 const main=new Node('main'),body=new Node('body');
 const document={body,createElement:t=>new Node(t),getElementById:k=>ids.get(k)||null,querySelector:q=>q==='main'?main:null,querySelectorAll:q=>q==='[data-action]'?actions:[],addEventListener(){}};
 const window={addEventListener:(k,f)=>{listeners[k]=f},innerWidth:viewport.width,innerHeight:viewport.height};
 function Option(t,v){const n=new Node('option');n.textContent=t;n.value=v;return n}
 const fetch=async(url,o)=>{requests.push({url,data:JSON.parse(o.body)});return {ok:true,json:async()=>({ok:true,seq:1})}};
 new Function('document','window','Option','fetch','GetParentResourceName','AbortController','setTimeout','clearTimeout','cancelAnimationFrame',source)(document,window,Option,fetch,()=>kind,AbortController,()=>0,()=>{},()=>{});
 const emit=d=>listeners.message({data:d});
 const item={slot:1,item:'wood',name:'Wood',quantity:5,grams:100,metadata:'{}',maxStack:100,store:true,transfer:true,category:'Materials'};
 const gun={slot:2,item:'rifle',name:'Rifle',quantity:1,grams:500,metadata:JSON.stringify({crafted:true,quality:87,condition:92,dirt:12,loaded:5,craftStats:{durability:125,reload:105,handling:96,service:110,weight:108},materials:{body:'steel'},cosmetics:{barrel:'Gold'},stageQuality:{'Design inspection':80},manufacturer:'Workshop',shotsFired:20,serviceCount:3}),maxStack:1,classification:'longgun',instance:'gun'};
 const box=(slots,capacity=12)=>({slots,capacity,available:capacity-slots.length,weight:500,weightLimit:100000,revision:7});
 if(kind==='inventory'){
  emit({type:'open',data:{player:box([item,gun]),belt:box([],6),equipment:box([],4),storage:box([],100),chestHeader:{name:'Chest',owner:'Personal storage',options:[{id:'company',name:'Company'}]}}});
  assert.equal(ids.get('player-slots').children.length,12);
  const pageSize=(viewport.width<900?4:viewport.width<1200?5:6)*(viewport.height<650?4:viewport.height<800?5:7);
  assert.equal(ids.get('storage-slots').children.length,pageSize);
  assert.equal(ids.get('storage-pages').children[1].textContent,'Page 1 / '+Math.ceil(100/pageSize));
  ids.get('player-slots').children[0].handlers.click.forEach(f=>f({}));
  ids.get('storage-pages').children[2].handlers.click[0]();
  assert.equal(ids.get('storage-slots').children[0].dataset.slot,String(pageSize+1));
  ids.get('storage-slots').children[0].handlers.click.forEach(f=>f({}));
  const storeOrder=requests.at(-1).data;
  assert.equal(storeOrder.action,'store');assert.equal(storeOrder.data.slot,1);assert.equal(storeOrder.data.target,pageSize+1);assert.equal(storeOrder.data.storageRevision,7);
  emit({type:'result',sequence:storeOrder.sequence,ok:true});
  assert.equal(ids.get('equipment-slots').children.length,4);
  assert.equal(ids.get('belt-slots').children.length,6);
  assert.equal(ids.get('title').textContent,'Storage inventory');
  assert.equal(ids.get('chest-header').hidden,false);
  ids.get('player-slots').children[1].handlers.click.forEach(f=>f({}));
  assert.equal(ids.get('item').textContent,'Rifle');
  const values=ids.get('details').querySelectorAll('.weapon-metric');
  assert.equal(values.length,4);assert.equal(values[0].children[1].textContent,'87/100');
  const extra=ids.get('weapon-extra');
  assert.equal(extra.hidden,false);
  assert.equal(extra.querySelectorAll('.weapon-stat').length,5);
  assert(extra.querySelectorAll('.weapon-group').some(x=>x.children[0].textContent==='Appearance'));
  assert(extra.querySelectorAll('.weapon-group').some(x=>x.children[0].textContent==='Workmanship'));
  assert.equal(actions.find(x=>x.dataset.action==='weaponClean').hidden,false);
  assert(ids.get('player-slots').children[1].children.some(n=>n.src?.endsWith('/longgun.svg')),'rifle uses SVG illustration');
  assert.equal(actions.find(x=>x.dataset.action==='equipmentStore').hidden,false);
  actions.find(x=>x.dataset.action==='equipmentStore').handlers.click[0]();
  const order=requests.at(-1).data;
  assert.equal(order.action,'equipmentStore');assert.equal(order.data.target,1);assert.equal(order.data.slot,2);assert.equal(order.data.equipmentRevision,7);
  emit({type:'close'});assert(body.hidden);
 }else{
  emit({type:'open',data:{mode:'cargo',route:'wagon',wagon:{name:'Supply wagon',id:'w',condition_value:100,quality:50},inventories:[{id:'wagon',name:'Wagon',deposit:true,retrieve:true,box:box([],100)},{id:'satchel',name:'Satchel',deposit:true,retrieve:true,box:box([item])}]}});
  const content=ids.get('content');
  assert.equal(content.querySelectorAll('.cargo-grid').length,2);
  const pageSize=(viewport.width<900?4:viewport.width<1200?5:6)*(viewport.height<650?4:viewport.height<800?5:7);
  assert.equal(content.querySelectorAll('.cargo-slot').length,12+pageSize);
  assert.equal(content.querySelectorAll('.cargo-tabs')[0].children.length,2,'ordinary wagon has no contracts tab');
  const pager=content.querySelectorAll('.slot-pages')[1];pager.children[2].onclick();
  const wagonGrid=content.querySelectorAll('.cargo-grid').find(g=>g.dataset.inventory==='wagon');
  assert.equal(wagonGrid.children[0].children[0].textContent,String(pageSize+1));
  content.querySelectorAll('.cargo-slot').find(x=>x.classList.contains('filled')).onclick({shiftKey:true});
  const dock=content.querySelectorAll('.cargo-dock')[0];
  assert.equal(dock.querySelectorAll('.plan').length,1);
  assert.equal(content.querySelectorAll('.cargo-tabs')[0].children[1].disabled,true);
  dock.children.find(x=>x.textContent==='Confirm cargo transfers').onclick();
  const order=requests.at(-1).data;
  assert.equal(order.action,'load');assert.deepEqual(order.data.lines,[{from:'satchel',to:'wagon',slot:1,quantity:5}]);assert.equal(order.data.revisions.wagon,7);
  const wagon={name:'Supply wagon',id:'w',condition_value:100,quality:50};
  const inventories=[{id:'wagon',name:'Wagon',deposit:true,retrieve:true,box:box([],100)},{id:'satchel',name:'Satchel',deposit:true,retrieve:true,box:box([item])}];
  emit({type:'open',data:{mode:'cargo',route:'wagon',wagon,inventories,contracts:[{id:'assigned',wagon:'w',carrier:true,state:'pickup',origin:'A',destination:'B',grams:100,reward:100}]}});
  const delivery=content.querySelectorAll('.cargo-tabs')[0].children.find(x=>x.textContent==='Active deliveries');
  assert(delivery,'assigned freight must retain delivery controls');delivery.onclick();
  assert(content.querySelectorAll('.card')[0].children.some(x=>x.textContent==='Collect at origin'));
  emit({type:'open',data:{mode:'cargo',route:'wagon',wagon,inventories,manage:true,dispatch:{licensed:true,active:false,open:1},contracts:[{id:'available',canAccept:true,state:'open',origin:'A',destination:'B',grams:100,reward:100}]}});
  assert.equal(content.querySelectorAll('.cargo-tabs')[0].children.length,3);
  const work=content.querySelectorAll('.cargo-tabs')[0].children.find(x=>x.textContent==='Freight work');
  assert(work,'eligible new freight remains accessible');work.onclick();
  assert(content.querySelectorAll('.card').some(card=>card.children.some(x=>x.textContent==='Accept contract')));
  emit({type:'close'});assert(body.hidden);
 }
}
function run(root){for(const [kind,resource] of [['inventory','frontier_inventory'],['logistics','frontier_logistics']]){
 const dir=path.join(root,resource,'html');
 const app=fs.readFileSync(path.join(dir,'app.js'),'utf8');
 // Match the actual HTML script loading order; the visual slot layout is
 // a required dependency, not a server-side inventory mutation.
 const source=kind==='inventory'?fs.readFileSync(path.join(dir,'layout.js'),'utf8')+'\n'+app:app;
 for(const viewport of [{width:1600,height:900},{width:1024,height:720},{width:800,height:600}])test(kind,fs.readFileSync(path.join(dir,'index.html'),'utf8'),source,viewport);
 console.log(kind+' UI contract passed')
}}
module.exports={test};
if(require.main===module)run(path.resolve(__dirname,'../..'));
