'use strict';
const assert=require('node:assert/strict'),fs=require('node:fs'),vm=require('node:vm');
const ctx={};vm.createContext(ctx);vm.runInContext(fs.readFileSync('html/wiki.js','utf8'),ctx);
const w=ctx.FrontierWiki;assert.equal(w.sections.length,16);assert.equal(new Set(w.sections.map(s=>s[0])).size,16);
assert.equal(w.sections.reduce((n,s)=>n+s[2].length,0),38);
assert(w.search('/medical').some(s=>s[0]==='medical'));assert(w.search('PFERDE').some(s=>s[0]==='transport'));
assert(w.search('ueberraschungsbegriff-9999').length===0);assert(w.search('', 'bank').length===1);assert(w.search('ubERweisen').some(s=>s[0]==='bank'));assert(w.search('ueberweisen').some(s=>s[0]==='bank'));
for(const [id,title,articles] of w.sections){assert(id&&title&&articles.length);for(const a of articles)assert(a.length>1&&a.every(v=>typeof v==='string'&&v.length>0))}
const app=fs.readFileSync('html/app.js','utf8'),client=fs.readFileSync('client.lua','utf8'),index=fs.readFileSync('html/index.html','utf8'),manifest=fs.readFileSync('fxmanifest.lua','utf8');
assert(app.includes("['wiki','Wiki'")&&app.includes('FrontierWiki.render'));assert(client.includes('wiki=true')&&client.includes("target=='wiki'"));assert(index.indexOf('src="wiki.js"')<index.indexOf('src="app.js"'));assert(manifest.includes("'html/wiki.js'"));
console.log('Wiki content, search and integration checks passed');
