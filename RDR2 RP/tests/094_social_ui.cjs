const fs=require('fs'),vm=require('vm'),assert=require('assert/strict');
const root='resources/[Frontier]/frontier_character/html/social.js';
class E{constructor(tag,text){this.tagName=tag;this.textContent=text;this.children=[];this.dataset={};this.style={};this.classList={add(){},toggle(){}};}
 append(e){this.children.push(e)} replaceChildren(){this.children=[]}setAttribute(){}remove(){}}
const page=new E('main');
const window={FrontierLocale:{language:'en'}};
const sandbox={window,setTimeout:()=>1,clearTimeout(){},console,document:{createElement:t=>new E(t),body:new E('body')}};
vm.runInNewContext(fs.readFileSync(root,'utf8'),sandbox);
const UI=window.FrontierSocialUI,buttons=(e)=>[...(e.tagName==='button'?[e]:[]),...e.children.flatMap(buttons)];
let calls=[],updates=[],resolve;
const h={create(t,p,txt){let e=new E(t,txt);p?.append(e);return e;},money:n=>'$'+n/100,
 post:(route,payload)=>{calls.push(payload);return new Promise(r=>resolve=r)},update:d=>updates.push(d),notice:()=>{},select:()=>{}};
const d={venue:'town_valentine',name:'Valentine',chips:30,table:{id:'r-12',kind:'poker',state:'lobby',stake:5,pot:5,people:[{name:'Owner',host:true}],joined:false}};
(async()=>{
 UI.setTab('poker');UI.render(page,d,h);
 let join=buttons(page).find(b=>String(b.textContent).startsWith('Join table'));
 assert(join);let promise=join.onclick();assert.equal(calls[0].op,'join');assert.equal(calls[0].round,'r-12');
 UI.close();resolve({ok:true,result:{...d,chips:25}});await promise;assert.equal(updates.length,0);
 UI.setTab('dice');UI.render(page,{...d,table:null},h);let roll=buttons(page).find(b=>b.textContent==='Roll dice');assert(roll&&!roll.disabled);
 promise=roll.onclick();resolve({ok:true,result:{...d,table:null,chips:35}});await promise;assert.equal(updates.length,1);
 UI.render(page,{...d,table:null,chips:35},h);roll=buttons(page).find(b=>b.textContent==='Roll dice');assert(roll&&!roll.disabled);
 console.log('0.9.4 social UI: correct round token, stale NUI reply ignored, repeated dice action enabled PASS');
})().catch(e=>{console.error(e);process.exitCode=1});
