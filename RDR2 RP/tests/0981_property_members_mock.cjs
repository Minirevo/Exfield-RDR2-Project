const assert=require('node:assert/strict'),fs=require('node:fs'),vm=require('node:vm');
class El{
 constructor(tag){this.tagName=tag;this.children=[];this.parentElement=null;this.dataset={};this.style={};this.attributes={};this._text='';this._cls=new Set();this.disabled=false;this.checked=false;this.hidden=false;this.value='';this.classList={toggle:(x,on)=>on?this._cls.add(x):this._cls.delete(x)}}
 set className(v){this._cls=new Set(v.split(/\s+/))}get className(){return [...this._cls].join(' ')}
 set textContent(v){this._text=String(v);this.replaceChildren()}get textContent(){return this._text+this.children.map(x=>x.textContent).join('')}
 append(...children){for(const x of children){x.parentElement=this;this.children.push(x)}}
 replaceChildren(...children){this.children=[];this.append(...children)}
 remove(){const p=this.parentElement;if(p)p.children=p.children.filter(x=>x!==this)}
 setAttribute(k,v){this.attributes[k]=String(v)} getAttribute(k){return this.attributes[k]??null}
 querySelectorAll(q){return this.children.flatMap(x=>[...(q.startsWith('.')?x._cls.has(q.slice(1))?[x]:[]:x.tagName===q?[x]:[]),...x.querySelectorAll(q)])}
 querySelector(q){return this.querySelectorAll(q)[0]||null} scrollIntoView(){}
 click(){if(!this.disabled)this.onclick?.()}
}
const elements=Object.fromEntries(['content','sections','title','close','status'].map(k=>[k,new El(k)]));
const doc={body:{hidden:true,dataset:{}},createElement:t=>new El(t),getElementById:id=>elements[id],addEventListener(){}};
let receive,calls=[];
const window={addEventListener(n,f){if(n==='message')receive=f},FrontierLocale:{t:s=>s,matches:()=>true}};
vm.runInNewContext(fs.readFileSync('resources/[Frontier]/frontier_property/html/app.js','utf8'),{document:doc,window,console,GetParentResourceName:()=> 'frontier_property',fetch:async(url,opt)=>{calls.push(JSON.parse(opt.body));return {json:async()=>({ok:true})}}});
const permissions=['enter','storage','deliver','work','build','furnish','move','demolish','expand','members','finance','sale'];
const nodes=e=>[e,...e.children.flatMap(nodes)],find=(t,root=elements.content)=>nodes(root).find(x=>x._text===t);
const members={alice:{enter:true,work:true},bob:{enter:true,finance:true}};
const show=(rights,owner,primaryOwner)=>{receive({data:{type:'menu',token:1,data:{kind:'camp',settlement:{id:'ranch',name:'Ranch',owner,primaryOwner,rights,members,owners:{primary:true},radius:100,tax:100,debt:0},permissions,furnitureCatalogue:{},furniture:{},catalogue:{},buildings:{}}}});assert(!doc.body.hidden);find('Members',elements.sections).click()};
show(Object.fromEntries(permissions.map(k=>[k,true])),true,true);
const editor=find('Give someone access').parentElement;
let id=nodes(editor).find(x=>x.tagName==='input'&&x.type==='number'),save=find('Save access',editor);
assert(save.disabled);id.value='12';id.oninput();assert(!save.disabled);save.click();assert.equal(calls.at(-1).action,'member');assert.equal(calls.at(-1).data.target,12);assert.deepEqual(Object.keys(calls.at(-1).data.rights).filter(k=>calls.at(-1).data.rights[k]),['enter']);
find('Worker',editor).parentElement.click();save.click();assert.deepEqual(Object.keys(calls.at(-1).data.rights).filter(k=>calls.at(-1).data.rights[k]),['enter','deliver','work']);
const record=elements.content.querySelectorAll('.member-record')[0];find('Edit access',record).click();assert(find('Edit member access'));assert(id.parentElement.hidden);save.click();assert.equal(calls.at(-1).data.character,'alice');assert.equal(calls.at(-1).data.target,undefined);assert.equal(calls.at(-1).data.rights.work,true);
let before=calls.length;find('Remove member',record).click();assert.equal(calls.length,before);find('Confirm',record).click();assert.equal(calls.at(-1).data.remove,true);
assert(!find('Relinquish own co-ownership'));assert(find('Add co-owner'));assert(find('Add co-owner').disabled);
show({enter:true,members:true,work:true,deliver:false},false,false);
const editor2=find('Give someone access').parentElement;let worker=find('Worker',editor2).parentElement;worker.click();
id=nodes(editor2).find(x=>x.tagName==='input'&&x.type==='number');id.value='9';id.oninput();find('Save access',editor2).click();assert.equal(calls.at(-1).data.rights.deliver,false);
const bob=elements.content.querySelectorAll('.member-record')[1];assert(find('Edit access',bob).disabled);assert(find('Remove member',bob).disabled);assert(!find('Add co-owner'));
show(Object.fromEntries(permissions.map(k=>[k,true])),true,false);
assert(find('Relinquish own co-ownership'));assert(!find('Add co-owner'));
console.log('PASS member invitation, minimum rights, worker preset, offline member edit, confirmation, grantor rights and co-owner actions.');
