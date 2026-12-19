const fs=require('fs'),vm=require('vm'),assert=require('assert');
class El {
 constructor(tag){this.tagName=tag;this.textContent='';this.children=[];this.dataset={};this.style={};this.disabled=false;this.value='';this.className='';this.hidden=false}
 append(...x){this.children.push(...x);if(this.tagName==='select'&&this.children.length===1)this.value=this.children[0].value}
 replaceChildren(...x){this.children=x}
 setAttribute(){}
}
const elements=Object.fromEntries(['content','sections','title','close','status'].map(k=>[k,new El(k)]));
const doc={body:{hidden:true},createElement:t=>new El(t),getElementById:id=>elements[id],addEventListener(){}};
let receive,calls=[];
const window={addEventListener(n,f){if(n==='message')receive=f},FrontierLocale:{matches:(s,q)=>String(s).toLowerCase().includes(q.toLowerCase())}};
const sandbox={document:doc,window,console,GetParentResourceName:()=> 'frontier_property',fetch:async(url,opt)=>{calls.push(JSON.parse(opt.body));return {json:async()=>({ok:true})}}};
vm.createContext(sandbox);vm.runInContext(fs.readFileSync('resources/[Frontier]/frontier_property/html/app.js','utf8'),sandbox);
function nodes(el){return [el,...el.children.flatMap(nodes)]}
function find(t,root=elements.content){return nodes(root).find(x=>x.textContent===t)}
function show(data){receive({data:{type:'menu',token:1,data}});assert.equal(doc.body.hidden,false)}
show({kind:'furnitureEdit',settlement:{id:'plot',name:'Ranch'},target:{id:'chair',name:'Bistro chair'}});
assert(find('Move furniture'));find('Move furniture').onclick();assert.equal(calls.at(-1).action,'moveFurniture');assert.equal(calls.at(-1).data.fid,'chair');
find('Pick up furniture').onclick();assert.equal(calls.at(-1).action,'moveFurniture','first click must not pick up');find('Confirm Pick up furniture').onclick();assert.equal(calls.at(-1).action,'removeFurniture');
show({kind:'furnitureEdit',settlement:{id:'plot',name:'Ranch'},target:{id:'counter',name:'Counter',blocked:'Unregister and empty functional furniture before moving or picking it up.'}});
assert(!find('Move furniture')&&!find('Pick up furniture'));assert(find('Unregister and empty functional furniture before moving or picking it up.'));
show({kind:'camp',settlement:{id:'plot',name:'Ranch',rights:{furnish:true},owner:false,radius:100},furniture:{near:{item:'chair',name:'Near chair',distance:2,nearby:true},far:{item:'chair',name:'Far chair',distance:70,nearby:false}},furnitureCatalogue:{},buildings:{},catalogue:{}});
const tab=find('Furniture',elements.sections);assert(tab);tab.onclick();
find('Manage furniture').onclick();assert.equal(calls.at(-1).action,'furnitureEdit');assert.equal(calls.at(-1).data.fid,'near');
find('Mark on map').onclick();assert.equal(calls.at(-1).action,'furnitureMark');assert.equal(calls.at(-1).data.fid,'far');
const search=nodes(elements.content).find(x=>x.placeholder==='Search placed furniture');search.value='Far';search.oninput();assert(!find('Near chair')&&find('Far chair'));
console.log('0.9.6.1 property UI: direct move, confirmed pickup, protected fixture, nearby edit and distant route, placed search PASS');
