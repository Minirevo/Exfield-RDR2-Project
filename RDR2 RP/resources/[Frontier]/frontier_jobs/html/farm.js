'use strict';
(()=>{
 const root=document.getElementById('farm-work'),$=id=>document.getElementById(id);
 let task=null,step=1,holding=false,anchor=0,pressAt=0,waiting=false,frame=0,retry=false;
 const cash=n=>'$'+(Number(n||0)/100).toFixed(2);
 const post=(route,data={})=>fetch('https://'+GetParentResourceName()+'/'+route,{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(data)}).catch(()=>{});
 function hide(){task=null;waiting=false;holding=false;retry=false;cancelAnimationFrame(frame);root.hidden=true;document.body.classList.remove('farm-running');document.body.hidden=true;}
 function cancel(){if(!task)return;post('farmCancel');hide()}
 $('farm-stop').onclick=cancel;
 function paint(){
  if(!task)return;
  $('farm-keys').replaceChildren(...task.keys.map((key,i)=>{const span=document.createElement('span');span.textContent=key==='SPACE'?'Space':key;if(i<step-1)span.className='done';else if(i===step-1)span.className='next';return span}));
  $('farm-meter').hidden=task.mode==='sequence';
  $('farm-mode').textContent=task.mode==='pressure'?'CONTROLLED POURING':task.mode==='rhythm'?'WORK RHYTHM':'KEY SEQUENCE';
  $('farm-instruction').textContent=task.mode==='pressure'?'Hold Space, release inside the green zone. Repeat for each pour.':task.mode==='rhythm'?'Alternate A / D. Press the highlighted key as the marker enters green.':'Press the highlighted keys in order at a steady pace.';
  $('farm-feedback').textContent=waiting?'Checking…':holding?'Release in the green zone':retry?'Try this step again — progress kept':task.mode==='rhythm'&&step===1?'Press A to start the rhythm':'Step '+Math.min(step,task.keys.length)+' / '+task.keys.length;
 }
 function tick(t){
  if(!task)return;
  const max=task.period||task.target+task.tolerance+500;
  $('farm-zone').style.left=((task.target-task.tolerance)/max*100)+'%';
  $('farm-zone').style.width=(2*task.tolerance/max*100)+'%';
  const elapsed=task.mode==='pressure'?(holding?Math.max(0,t-pressAt):0):Math.max(0,t-anchor)%max;
  $('farm-marker').style.left=Math.min(100,elapsed/max*100)+'%';
  frame=requestAnimationFrame(tick);
 }
 function input(e,edge){
  if(!task)return;
  const key=e.code==='Space'?'SPACE':e.key.toUpperCase();
  if(edge==='down'&&(e.key==='Escape'||e.key==='Backspace')){e.preventDefault();e.stopImmediatePropagation();cancel();return}
  if(!['W','A','S','D','SPACE'].includes(key))return;
  e.preventDefault();e.stopImmediatePropagation();
  if(e.repeat||waiting)return;
  if(task.mode==='pressure'){
   if(key!=='SPACE'||(edge==='up'&&!holding))return;
   if(edge==='down'){if(holding)return;holding=true;pressAt=performance.now()}
   else waiting=true;
  }else{
   if(edge==='up')return;
   waiting=true;
  }
  retry=false;post('farmInput',{id:task.id,step,key,edge});paint();
 }
 document.addEventListener('keydown',e=>input(e,'down'),true);
 document.addEventListener('keyup',e=>input(e,'up'),true);
 window.addEventListener('message',({data:d})=>{
  if(d.type==='farmTask'){
   task=d.data;step=1;holding=false;waiting=false;retry=false;anchor=performance.now();
   document.body.hidden=false;document.body.classList.add('farm-running');root.hidden=false;
   $('farm-title').textContent='General farm worker';$('farm-location').textContent=task.location;$('farm-label').textContent=task.task;
   $('farm-summary').textContent=task.completed+' tasks completed · '+cash(task.earned)+' bonuses'+(task.completed?' · Last +'+cash(task.lastBonus):'');
   paint();cancelAnimationFrame(frame);frame=requestAnimationFrame(tick);
  }else if(d.type==='farmStep'&&task&&task.id===d.data.id){
   if(d.data.holding&&waiting)return; // A release may already be awaiting its own response.
   step=d.data.step;holding=d.data.holding;waiting=false;retry=Boolean(d.data.retry);anchor=performance.now();paint()
  }else if(d.type==='farmClose'){hide()}
 });
})();
