'use strict';
// Display-only grouping. Never merge IDs, prices, or settlement permissions.
const MarketWorkFilters=(()=>{
 const sort=(a,b)=>String(a).localeCompare(String(b));
 function matching(rows,f){
  return rows.filter(r=>(!f.region||r.region===f.region)&&(!f.town||r.town===f.town)&&(!f.merchant||r.merchant===f.merchant));
 }
 function options(rows,key,label){
  return [...new Map(rows.map(r=>[r[key],r[label]||r[key]])).entries()].sort((a,b)=>sort(a[1],b[1]));
 }
 function groups(rows){
  const employers=new Map();
  for(const r of rows){
   if(!employers.has(r.merchant))employers.set(r.merchant,{merchant:r.merchant,employer:r.employer,town:r.townName,region:r.region,depot:r.depot,depotName:r.depotName,near:r.near,items:new Map(),orders:0});
   const g=employers.get(r.merchant),key=JSON.stringify([r.item_id,Number(r.quote)]);
   if(!g.items.has(key))g.items.set(key,{item:r.item_id,quote:Number(r.quote),total:0,rows:[],owned:Number(r.owned)||0});
   const i=g.items.get(key);i.total+=Number(r.remaining)||0;i.rows.push(r);g.orders++;
  }
  return [...employers.values()].sort((a,b)=>Number(b.near)-Number(a.near)||sort(a.town,b.town)||sort(a.employer,b.employer)).map(g=>({...g,items:[...g.items.values()].sort((a,b)=>sort(a.item,b.item)||b.quote-a.quote)}));
 }
 function maxBatch(item){return Math.max(0,...item.rows.map(r=>Math.min(Number(r.maxBatch)||0,Number(r.owned)||0)));}
 function choose(item,quantity){
  if(!Number.isInteger(quantity)||quantity<1)return null;
  return item.rows.find(r=>r.near&&quantity<=Math.min(Number(r.maxBatch)||0,Number(r.owned)||0))||null;
 }
 return {matching,options,groups,maxBatch,choose};
})();
if(typeof module!=='undefined'&&module.exports)module.exports=MarketWorkFilters;
