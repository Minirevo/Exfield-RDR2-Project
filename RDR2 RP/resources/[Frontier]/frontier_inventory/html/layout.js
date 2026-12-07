// Pure presentation permutation. Server slot IDs, quantities and revisions
// stay canonical. Moving a complete stack into an empty visual slot changes
// only this permutation, never item ownership or any SQL record.
const FrontierSatchelLayout=(()=>{
 function valid(map,n){
  return Array.isArray(map)&&map.length===n&&map.every(v=>Number.isInteger(v)&&v>=1&&v<=n)&&new Set(map).size===n;
 }
 function make(n,saved){return valid(saved,n)?saved.slice():Array.from({length:n},(_,i)=>i+1)}
 function project(player,map){
  const slots=Object.values(player.slots||{}).map(row=>({...row,slot:map.indexOf(Number(row.slot))+1}));
  return {...player,slots};
 }
 function swap(map,a,b){
  if(!Number.isInteger(a)||!Number.isInteger(b)||a<1||b<1||a>map.length||b>map.length)return false;
  [map[a-1],map[b-1]]=[map[b-1],map[a-1]];return true;
 }
 function sort(player,map){
  const slots=Object.values(player.slots||{}).slice().sort((a,b)=>a.item.localeCompare(b.item)||a.slot-b.slot);
  const used=slots.map(r=>Number(r.slot));
  const set=new Set(used);return used.concat(map.filter(s=>!set.has(s)));
 }
 function translate(action,p,map){
  const out={...p};
  const source=['move','split','give','drop','use','store','beltStore','equipmentStore'].includes(action)||
   (['equip','weaponClean'].includes(action)&&p.side==='player');
  const target=['move','split','retrieve','beltRetrieve','equipmentRetrieve'].includes(action);
  if(source&&Number.isInteger(out.slot))out.slot=map[out.slot-1];
  if(target&&Number.isInteger(out.target))out.target=map[out.target-1];
  return out;
 }
 return {make,project,swap,sort,translate};
})();
if(typeof module!=='undefined'&&module.exports)module.exports=FrontierSatchelLayout;
