const assert=require('node:assert/strict'),path=require('node:path'),fs=require('node:fs');
const ux=require(path.resolve('resources/[Frontier]/frontier_ui/workspace.js'));
class E{
 constructor(tag,doc){this.tagName=tag.toUpperCase();this.doc=doc;this.children=[];this.dataset={};this.attributes={};this._text='';this._cls=new Set();this.hidden=false;this.disabled=false;this.open=false;this.title='';this.value='';this.handlers={};this.parentElement=null;
 this.classList={add:(...xs)=>xs.forEach(x=>this._cls.add(x)),remove:x=>this._cls.delete(x),contains:x=>this._cls.has(x),toggle:(x,on)=>{let b=on===undefined?!this._cls.has(x):!!on;b?this._cls.add(x):this._cls.delete(x);return b}};
 }
 set className(v){this._cls=new Set(v.split(/\s+/).filter(Boolean))}
 get className(){return [...this._cls].join(' ')}
 get textContent(){return this._text+this.children.map(n=>n.textContent).join('')}
 set textContent(t){this._text=String(t);this.replaceChildren()}
 append(...nodes){for(const node of nodes){if(node.tagName==='#FRAGMENT'){this.append(...[...node.children]);continue}if(node.parentElement){let ar=node.parentElement.children;ar.splice(ar.indexOf(node),1)}node.parentElement=this;this.children.push(node)}}
 before(n){const p=this.parentElement;assert(p);n.parentElement=p;p.children.splice(p.children.indexOf(this),0,n)}
 replaceChildren(...nodes){for(const c of this.children)c.parentElement=null;this.children=[];this.append(...nodes)}
 setAttribute(k,v){this.attributes[k]=String(v)}
 getAttribute(k){return this.attributes[k]??null}
 hasAttribute(k){return k in this.attributes}
 addEventListener(k,fn){(this.handlers[k]??=[]).push(fn)}
 fire(k,e={}){for(const fn of this.handlers[k]||[])fn({target:this,stopPropagation(){},preventDefault(){},...e})}
 click(){if(!this.disabled){this.onclick?.();this.fire('click')}}
 matches(selector){return selector.startsWith('.')?this._cls.has(selector.slice(1)):selector.toUpperCase()===this.tagName}
 closest(selector){for(let n=this;n;n=n.parentElement)if(n.matches(selector))return n;return null}
 querySelectorAll(selector){assert(!selector.includes(':'),'test selector '+selector);return this.children.flatMap(n=>[...(n.matches(selector)?[n]:[]),...n.querySelectorAll(selector)])}
}
const doc={createElement:t=>new E(t,doc),createDocumentFragment:()=>new E('#fragment',doc)};
const sidebar=doc.createElement('aside'),nav=doc.createElement('nav');sidebar.append(nav);
const entries=['hospitality','orders','shop','kitchen','manage','supplies','staff','events','sales','venue','ledger'];
let clicks=0;
function fresh(){const buttons=entries.map(k=>{const b=doc.createElement('button');b.dataset.fwKey=k;b.textContent=k;b.onclick=()=>clicks++;b.disabled=k==='events';if(k==='hospitality')b.className='active';return b});nav.replaceChildren(...buttons);return buttons}
let buttons=fresh();ux.decorate(nav,'venue',true,doc);ux.sync(nav);
assert.equal(nav.querySelectorAll('button').length,entries.length);
assert.deepEqual(nav.children.map(g=>g.dataset.group),['Service','Management','Records & setup']);
assert.equal(nav.children[0].open,true);assert.equal(nav.children[1].open,false);
assert.equal(nav.querySelectorAll('button').find(b=>b.dataset.fwKey==='events'),buttons[7]);
assert.equal(buttons[7].disabled,true);buttons[7].click();buttons[1].click();assert.equal(clicks,1);
const search=nav._fwSearch;assert(search);search.input.value='events';search.input.fire('input');
assert.equal(nav.querySelectorAll('button').filter(b=>!b.classList.contains('fw-nav-filtered')).length,1);
assert.equal(nav.children[1].open,true);
search.input.value='';search.input.fire('input');
buttons[0].classList.remove('active');buttons[8].setAttribute('aria-pressed','true');ux.sync(nav);assert.equal(nav.children[2].open,true);
for(const b of buttons.filter(b=>['sales','venue','ledger'].includes(b.dataset.fwKey)))b.hidden=true;
ux.sync(nav);assert.equal(nav.children[2].hidden,true);
buttons=fresh();ux.decorate(nav,'venue',true,doc);ux.sync(nav);assert.equal(nav.querySelectorAll('button').length,entries.length);assert.equal(sidebar.querySelectorAll('.fw-nav-search').length,1);
assert.equal(ux.plan('jobs',[{key:'manage'},{key:'applications'},{key:'mine'},{key:'unknown'}]).length,3);
for(const res of ['admin','bank','business','character','economy','farm_modeltest','farming','horses','inventory','jobs','logistics','medical','outlaw','production','property','sheriff','skills','trade','wheel']){
 const html=fs.readFileSync('resources/[Frontier]/frontier_'+res+'/html/index.html','utf8');assert(html.includes('workspace.css'),res);assert(html.includes('data-fw-workspace="'+res+'"'),res);
}
assert(!fs.readFileSync('resources/[Frontier]/frontier_shops/html/index.html','utf8').includes('workspace.css'));
console.log('PASS grouped navigation preserves original actions, disabled/hidden states, role visibility, search, active group, dynamic redraw and 19 opt-in menus; shops unchanged');
