/* Shared navigation descriptors. Rendering belongs to each resource. */
(function(root,factory){const api=factory();if(typeof module==='object'&&module.exports)module.exports=api;if(root)root.FrontierWorkspace=api})(typeof window!=='undefined'?window:null,function(){
 'use strict';
 function group(items,sections){
  const remaining=new Map(items.map(item=>[item[0],item])),result=[];
  for(const [title,keys] of sections){const list=[];for(const key of keys){if(remaining.has(key)){list.push(remaining.get(key));remaining.delete(key)}}if(list.length)result.push([title,list])}
  if(remaining.size)result.push(['Other',Array.from(remaining.values())]);return result
 }
 return {group};
});
