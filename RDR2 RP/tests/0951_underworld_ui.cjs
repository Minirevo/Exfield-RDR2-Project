const fs=require('fs'),vm=require('vm'),assert=require('assert/strict');
class E{constructor(tag){this.tagName=tag;this.textContent='';this.children=[];this.style={};this.hidden=false;this.disabled=false;this.dataset={};}append(...e){this.children.push(...e)}replaceChildren(...e){this.children=e}}
function ui(resource){
 const elements={},handlers=[],calls=[];
 const get=id=>id==='pocketGame'?null:elements[id]??(elements[id]=new E(id));
 const sandbox={document:{createElement:t=>new E(t),getElementById:get,querySelectorAll:()=>[],addEventListener(){}},window:{addEventListener(n,f){if(n==='message')handlers.push(f)}},GetParentResourceName:()=>resource,fetch:async(url,opt)=>{calls.push({url,data:JSON.parse(opt.body)});return {json:async()=>({ok:true})}},setTimeout:()=>0,clearTimeout(){},console};
 vm.runInNewContext(fs.readFileSync('resources/[Frontier]/'+resource+'/html/app.js','utf8'),sandbox);
 const nodes=e=>[e,...e.children.flatMap(nodes)],find=(id,label)=>nodes(get(id)).find(e=>e.textContent===label);
 return {get,find,calls,receive:d=>handlers.forEach(fn=>fn({data:d}))};
}
const outlaw=ui('frontier_outlaw');
outlaw.receive({type:'view',data:{now:1,police:0,majorPolice:1,rail:{rail_emerald:{id:'rail_emerald',name:'Emerald Ranch depot',x:1,y:2,z:3,near:true}},observation:false}});
outlaw.find('tabs','Operations').onclick();
assert(outlaw.find('content','Freight depot raids'));
assert(outlaw.find('content','Raid freight cargo'));
outlaw.find('content','Track freight depot').onclick();
assert(outlaw.calls[0].data.id==='rail_emerald');
outlaw.find('tabs','Witness reports').onclick();
assert(outlaw.find('content','No active illicit workshop is observable from here.'));
outlaw.receive({type:'operation',data:{phase:'escape',destination:'Valentine underworld contact',remaining:100,name:'Bank'}});
outlaw.receive({type:'operationTimer',remaining:95,distance:0,near:true});
assert.equal(outlaw.get('raidName').textContent,'Valentine underworld contact');
assert.equal(outlaw.get('raidHint').textContent,'G — Deliver stolen cargo (or /underworldready).');
const sheriff=ui('frontier_sheriff');
sheriff.receive({type:'view',data:{name:'Field operations',mode:'field',initialTab:'properties',duty:{rank:2},now:10,propertyCases:[{plot:'abc',plot_name:'Ranch',town:'valentine',suspicion:75,witnesses:1,inspected:true,canWarrant:true,near:false,warrant_until:0,distance:35}]}});
assert(sheriff.find('tabs','Property investigations'));assert(sheriff.find('content','Ranch'));
assert(sheriff.find('content','Issue warrant').disabled);assert(sheriff.find('content','Inspect observed activity').disabled);
sheriff.find('content','Mark reported workstation').onclick();assert.deepEqual(sheriff.calls[0].data,{op:'propertyMark',id:'abc'});
console.log('0.9.5.1 UI: named freight route, clear witness entry, objective HUD and sheriff property permissions PASS');
