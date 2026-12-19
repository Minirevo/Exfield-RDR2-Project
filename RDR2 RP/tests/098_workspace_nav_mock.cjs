const assert=require('node:assert/strict'),path=require('node:path'),fs=require('node:fs'),vm=require('node:vm');
const root='resources/[Frontier]/';
const script=fs.readFileSync(root+'frontier_ui/workspace.js','utf8');
let domTouches=0;
const window={get document(){domTouches++;throw Error('Shared workspace must not access the DOM')}};
vm.runInNewContext(script,{window});assert.equal(domTouches,0);
const ux=require(path.resolve(root+'frontier_ui/workspace.js'));
const entries=[['shop','Shop'],['events','Events'],['orders','Orders'],['unknown','Unknown']];
const groups=ux.group(entries,[['Service',['orders','shop']],['Management',['events','orders']],['No access',['finance']]]);
assert.deepEqual(groups,[['Service',[entries[2],entries[0]]],['Management',[entries[1]]],['Other',[entries[3]]]]);
assert.equal(groups.flatMap(g=>g[1]).length,entries.length);
assert.equal(ux.group([],[]).length,0);
const css=fs.readFileSync(root+'frontier_ui/workspace.css','utf8');
assert(!/!important|\.fw-grouped-nav|\.fw-nav-search|\.fw-side-nav/.test(css));
assert(!/MutationObserver|\.before\(|\.append\(|\.mount\(/.test(script));
const character=fs.readFileSync(root+'frontier_character/html/index.html','utf8');
assert(/<div class="workspace"><nav id="navigation"[^>]*><\/nav><section[^>]*id="paper"/.test(character));
const ccss=fs.readFileSync(root+'frontier_character/html/style.css','utf8');
assert(ccss.includes('grid-template-rows:minmax(0,1fr)'));assert(ccss.includes('#paper{grid-column:2;grid-row:1'));assert(ccss.includes('white-space:nowrap;word-break:normal'));
for(const res of ['business','jobs','property','sheriff','outlaw']){
 const code=fs.readFileSync(root+'frontier_'+res+'/html/app.js','utf8');assert(code.includes('fw-nav-label'),res);
}
assert(fs.readFileSync(root+'frontier_character/html/app.js','utf8').includes('dataset.bookGroup=id'));
assert(!fs.readFileSync(root+'frontier_shops/html/index.html','utf8').includes('workspace.css'));
console.log('PASS: navigation grouping is pure, permission-filtered, ordered and non-mutating; character grid explicitly placed, shops excluded.');
