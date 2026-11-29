// Exercise the actual client UI handlers without changing server requests.
const assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
function fixture(html,js){
 const ids=new Map(),events={},requests=[];
 class Node{
  constructor(tag='div'){this.tagName=tag;this.children=[];this.dataset={};this.style={};this.attrs={};this.hidden=false;this.disabled=false;this.value='';this.textContent='';this.className='';this.handlers={};}
  set id(v){ids.set(v,this);this._id=v} get id(){return this._id}
  get classList(){const n=this;return{contains(c){return n.className.split(' ').includes(c)},add(c){if(!this.contains(c))n.className+=' '+c},remove(c){n.className=n.className.split(' ').filter(x=>x!==c).join(' ')},toggle(c,v){if(v===undefined)v=!this.contains(c);if(v)this.add(c);else this.remove(c)}}}
  append(...xs){this.children.push(...xs);if(this.tagName==='select'&&this.children.length===xs.length)this.value=xs[0]?.value||''}
  replaceChildren(...xs){this.children=[];this.append(...xs)}
  add(x){this.append(x)}
  get options(){return this.children}
  get lastChild(){return this.children.at(-1)}
  setAttribute(k,v){this.attrs[k]=v}
  addEventListener(k,f){(this.handlers[k]??=[]).push(f)}
  querySelectorAll(q){return this.children.flatMap(n=>[...(q.startsWith('.')?n.classList.contains(q.slice(1))? [n]:[]:n.tagName===q?[n]:[]),...n.querySelectorAll(q)])}
  querySelector(q){if(q==='[value=npc]')return this.children.find(n=>n.value==='npc');return this.querySelectorAll(q)[0]}
  click(){if(!this.disabled)this.onclick?.({target:this})}
 }
 for(const m of html.matchAll(/<([\w-]+)[^>]*\bid="([^"]+)"/g))new Node(m[1]).id=m[2];
 const main=new Node('main'),body=new Node('body'),get=k=>ids.get(k);
 function Option(t,v){const n=new Node('option');n.textContent=t;n.value=v;return n}
 if(get('st-mode')){get('st-mode').append(new Option('Manual','manual'),new Option('NPC','npc'));get('st-batches').value='1';for(const name of ['craft','orders','maintenance','management']){const t=new Node('button');t.dataset.page=name;get('st-tabs').append(t)}}
 const document={body,createElement:t=>new Node(t),getElementById:get,querySelector:()=>main,addEventListener(){}};
 const window={addEventListener:(k,f)=>(events[k]??=[]).push(f)};
 const fetch=async(url,o)=>{requests.push({url,body:JSON.parse(o.body)});return{json:async()=>({ok:true,seq:1})}};
 new Function('document','window','Option','fetch','GetParentResourceName','cancelAnimationFrame','setTimeout','clearTimeout',js)(document,window,Option,fetch,()=> 'test',()=>{},()=>0,()=>{});
 return {get,main,requests,emit:d=>events.message.forEach(f=>f({data:d}))};
}
function testProduction(html,js){
 const f=fixture(html,js),g=f.get;
 const basic={id:'saw',name:'Saw planks',inputs:{wood:2},output:'wooden_planks',quantity:3,rounds:2,npc:90,difficulty:'Basic'};
 const snapshot={station:{kind:'sawmill',name:'Sawmill',plot:'Ranch',ownerType:'character'},skill:5,recipes:[basic],bag:{wood:4},maxBatches:10,stocks:[],companies:[],jobs:[],canNpc:false};
 f.emit({type:'stationOpen',snapshot});
 assert.equal(g('station-ui').dataset.station,'timber');assert.equal(g('st-start').disabled,false);
 assert.equal(g('st-preview').querySelectorAll('.materialRow').length,1);
 assert.equal(g('st-preview').querySelectorAll('.st-metric').length,5);
 g('st-batches').value='3';g('st-batches').handlers.input[0]();assert.equal(g('st-start').disabled,true);
 g('st-batches').value='1';g('st-batches').handlers.input[0]();g('st-start').click();
 assert.equal(f.requests.at(-1).body.action,'start');assert.equal(f.requests.at(-1).body.data.recipe,'saw');
 const materials={iron:{name:'Iron',item:'iron_ingot',durability:85,reload:100,handling:100,service:115,weight:100},steel:{name:'Steel',item:'gather_steel',durability:125,reload:100,handling:95,service:95,weight:108}};
 const gun={...basic,id:'craft_revolver',name:'Revolver',output:'weapon_revolver',manualOnly:true,quality:'weapon',rounds:7,difficulty:'Master',designMaterials:materials,designSlots:['body','balance','finish'],designSlotLabels:{body:'Body',balance:'Balance',finish:'Finish'},cosmetics:{barrel:[{label:'Gold',hash:123}]}};
 f.emit({type:'stationOpen',snapshot:{...snapshot,station:{...snapshot.station,kind:'gunsmith'},recipes:[gun],bag:{wood:4,iron_ingot:3,gather_steel:3}}});
 assert.equal(g('station-ui').dataset.station,'gun');assert.equal(g('st-gun-stats-grid').children.length,5);
 const card=g('st-design').querySelectorAll('.gun-material-card')[0],s=card.querySelectorAll('select')[0];
 s.value='steel';s.onchange();assert(g('st-gun-stats-grid').children.some(n=>n.children.some(x=>x.textContent.includes('pts vs prior design'))));
 assert.equal(g('st-batches').disabled,true);
 g('st-start').click();assert.equal(f.requests.at(-1).body.data.design.materials.body,'steel');
}
function testFarm(html,js){
 const f=fixture(html,js),g=f.get;
 const common={stockAvailable:true,storage:'chest',stocks:[{id:'chest',name:'Barn chest'}],ownerType:'character',owner:'Tester',counts:{farm_water:10,farm_fertilizer:10},building:{id:'field1',kind:'field',size:'small'}};
 const data={facilities:[{...common,state:{crop:'wheat',soil:80,growth:.5,water:0,fertilized:false}}],tools:{water:true,fork:true,sickle:true,hoe:true},capacity:{small:25},crops:{wheat:{hours:4}},species:{}};
 f.emit({type:'menu',data});
 assert.equal(g('farm-title').textContent,'Field ledger');
 assert.equal(g('content').querySelectorAll('.metric').length,5);
 const shortcut=g('content').querySelectorAll('.farm-attention')[0].children[0];assert.equal(shortcut.children[0].textContent,'Water & fertilizer');shortcut.click();
 assert.equal(g('pages').children[2].attrs['aria-pressed'],'true');
 const chicken={...common,building:{id:'coop1',kind:'chicken',size:'small'},state:{species:'chicken',female:20,male:3,young:0,health:90,feed:86400,water:86400,products:14,manure:4}};
 f.emit({type:'menu',data:{...data,facilities:[chicken],species:{chicken:{capacity:{small:30},feed:'farm_wheat',product:'farm_egg',mature:24}}}});
 assert.equal(g('farm-title').textContent,'Livestock ledger');
 const cards=g('content').querySelectorAll('.metric');
 assert(cards.some(n=>n.children[0].textContent==='Females'&&String(n.children[1].textContent)==='20'));
 const ready=g('content').querySelectorAll('.farm-attention')[0].children.find(n=>n.children[0].textContent==='Collect products');ready.click();
 assert.equal(g('pages').children[4].attrs['aria-pressed'],'true');
 const egg=g('content').querySelectorAll('.action-panel').find(n=>n.children[0].textContent==='Collect eggs');egg.children.at(-1).click();
 assert.equal(f.requests.at(-1).body.action,'collect');assert.equal(f.requests.at(-1).body.data.id,'coop1');
}
module.exports={testProduction,testFarm};
if(require.main===module){const root=path.resolve(__dirname,'../..');for(const [resource,js,fn] of [['frontier_production','stations.js',testProduction],['frontier_farming','app.js',testFarm]]){const dir=path.join(root,resource,'html');fn(fs.readFileSync(path.join(dir,'index.html'),'utf8'),fs.readFileSync(path.join(dir,js),'utf8'));console.log(resource+' UI contract passed')}}
