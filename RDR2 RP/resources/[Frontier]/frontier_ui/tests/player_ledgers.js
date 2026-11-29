// Verify UI additions without changing the server-side request contracts.
const assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
function fixture(html,source,hook){
 const ids=new Map(),requests=[],events={};
 class Node{
  constructor(tag='div'){this.tagName=tag;this.children=[];this.dataset={};this.style={};this.hidden=false;this.disabled=false;this._value='';this.textContent='';this.className='';this.attrs={};}
  get value(){return this.tagName==='select'&&!this.children.some(n=>n.value===this._value)?this.children[0]?.value||'':this._value}
  set value(v){this._value=String(v)}
  get options(){return this.children}
  get classList(){const n=this;return{toggle(k,v){const a=new Set(n.className.split(' '));if(v)a.add(k);else a.delete(k);n.className=[...a].join(' ')}}}
  append(...xs){for(const n of xs){this.children.push(n);if(n&&typeof n==='object')n.parentElement=this}}
  replaceChildren(...xs){this.children=[];this.append(...xs)}
  setAttribute(k,v){this.attrs[k]=String(v)}
  addEventListener(){}
  querySelectorAll(q){return this.children.flatMap(n=>n instanceof Node?[...(q[0]==='.'?n.className.split(' ').includes(q.slice(1))?[n]:[]:n.tagName===q?[n]:[]),...n.querySelectorAll(q)]:[])}
 }
 for(const m of html.matchAll(/<([\w-]+)[^>]*\bid="([^"]+)"/g)){assert(!ids.has(m[2]));ids.set(m[2],new Node(m[1]))}
 const get=k=>ids.get(k),body=new Node('body');
 if(get('search'))new Node('div').append(get('search'));
 if(get('tabs'))for(const m of html.matchAll(/data-mode="([^"]+)"/g)){const n=new Node('button');n.dataset.mode=m[1];get('tabs').append(n)}
 const document={body,getElementById:get,createElement:t=>new Node(t),createTextNode:t=>String(t),addEventListener(){},querySelectorAll:()=>[],querySelector:()=>new Node()};
 const window={addEventListener:(k,f)=>events[k]=f};
 const fetch=async(url,o)=>{requests.push({url,body:JSON.parse(o.body)});return {json:async()=>({ok:true})}};
 const api=new Function('document','window','fetch','GetParentResourceName','setTimeout','clearTimeout',source+'\n'+hook)(document,window,fetch,()=> 'test',()=>0,()=>{});
 return {get,body,requests,api,emit:d=>events.message({data:d})}
}
function testShop(html,js){
 const f=fixture(html,js,'return {renderProducts}'),g=f.get;
 const catalog=Array.from({length:26},(_,i)=>({id:'item'+i,name:'Good '+i,category:'Supplies',buy:50+i,sell:20,owned:4,grams:100,maxStack:40,description:'Example'}));
 f.emit({type:'view',data:{ticket:'t',shop:'General store',kind:'general',cash:10000,weight:0,weightLimit:10000,catalog,orders:[],maxQuantity:50}});
 assert.equal(g('products').children.length,12);assert.equal(g('catalog-pages').children[1].textContent,'Page 1 / 3 · 26 goods');
 g('products').children[0].querySelectorAll('button')[0].onclick();
 g('catalog-pages').children[2].onclick();assert.equal(g('products').children[0].querySelectorAll('h3')[0].textContent,'Good 12');
 g('products').children[0].querySelectorAll('button')[0].onclick();
 assert.equal(g('basket').children.length,2);
 g('search').value='Good 25';g('search').oninput();assert.equal(g('products').children.length,1);assert.equal(g('catalog-pages').hidden,true);
 g('checkout').onclick();assert.deepEqual(f.requests.at(-1).body,{mode:'buy',lines:[{id:'item0',quantity:1},{id:'item12',quantity:1}]});
}
function testProperty(html,js){
 const f=fixture(html,js,'return {market(s){state=s;render()}}'),g=f.get;
 f.api.market({kind:'market',market:[{id:'r',name:'Oak Ranch',radius:100,buildings:2,price:50000},{id:'f',name:'Pine Farm',radius:125,buildings:3,price:65000}]});
 const cards=g('content').querySelectorAll('.property-cards')[0];assert.equal(cards.children.length,2);
 const search=g('content').querySelectorAll('input')[0];search.value='pine';search.oninput();assert.equal(cards.children.length,1);
 const buy=cards.children[0].querySelectorAll('button')[0];buy.onclick();buy.onclick();assert.deepEqual(f.requests.at(-1).body,{action:'buySettlement',data:{sid:'f',price:65000}});
}
function testMarkup(root){
 for(const n of ['business','trade','property','horses','jobs','medical','economy','shops','gathering','wheel']){
 const dir=path.join(root,'frontier_'+n,'html'),html=fs.readFileSync(path.join(dir,'index.html'),'utf8');
 assert(html.includes('data-frontier-ui="'+n+'"')&&html.includes('player-ledgers.css'));
 const ids=[...html.matchAll(/\bid="([^"]+)"/g)].map(m=>m[1]);assert.equal(new Set(ids).size,ids.length);
 const js=n==='gathering'?html.match(/<script>([\s\S]*?)<\/script>/)[1]:fs.readFileSync(path.join(dir,'app.js'),'utf8');new Function(js);
 if(n==='shops')testShop(html,js);if(n==='property')testProperty(html,js);
 }
}
module.exports={testShop,testProperty};
if(require.main===module){testMarkup(path.resolve(__dirname,'../..'));console.log('All ten player UI entry points, shop paging/checkout and property search/purchase passed')}
