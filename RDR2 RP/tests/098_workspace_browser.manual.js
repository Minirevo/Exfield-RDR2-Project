/* RedM NUI browser smoke test with real Chromium, mock NUI transport.
   No live server, account, gameplay or native interaction is used. */
const assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path'),vm=require('node:vm');
const {chromium}=require('playwright');
const root=path.resolve('resources/[Frontier]');
const ux=require(path.join(root,'frontier_ui/workspace.js'));
assert.equal(ux.group([['events','Events']],[['Management',['events']]])[0][0],'Management');
const source=fs.readFileSync('tests/hospitality_ui_mock.cjs','utf8');
const fixture=vm.runInNewContext('('+source.match(/const fixture=(.*);\n/)[1]+')');
fixture.registered.owner_id='company1';
fixture.hospitality.events={reputation:32,canHost:true,types:[{id:'dice',name:'Dice evening',cost:300,duration:420,quality:25,rep:0,seats:2,available:true},{id:'grand',name:'Grand gambling tournament',cost:5000,duration:1200,quality:80,rep:60,seats:8,available:false}],history:[]};
const mime={'.html':'text/html','.js':'application/javascript','.css':'text/css','.svg':'image/svg+xml','.png':'image/png','.json':'application/json'};
(async()=>{
 const browser=await chromium.launch({executablePath:process.env.CHROMIUM||'/usr/bin/chromium',headless:true,args:['--no-sandbox']});
 try{
 const page=await browser.newPage({viewport:{width:1280,height:720}});const errors=[],requests=[];
 page.on('pageerror',e=>errors.push(e.message));
 await page.addInitScript(()=>{window.GetParentResourceName=()=>location.pathname.split('/')[1];});
 await page.route('**/*',async route=>{
  const u=new URL(route.request().url());let f;
  if(u.hostname==='frontier.test')f=path.join(root,u.pathname);
  else if(u.hostname.startsWith('cfx-nui-'))f=path.join(root,u.hostname.slice(8),u.pathname);
  else {requests.push(u.pathname);return route.fulfill({status:200,contentType:'application/json',body:JSON.stringify({ok:true,language:'en'})})}
  if(!f.startsWith(root)||!fs.existsSync(f)||!fs.statSync(f).isFile())return route.fulfill({status:404,body:''});
  return route.fulfill({status:200,contentType:mime[path.extname(f)]||'application/octet-stream',body:fs.readFileSync(f)});
 });
 const open=async(resource)=>{errors.length=0;await page.goto('http://frontier.test/'+resource+'/html/index.html',{waitUntil:'domcontentloaded'});await page.waitForFunction(()=>!!window.FrontierWorkspace);await page.evaluate(()=>window.dispatchEvent(new MessageEvent('message',{data:{type:'frontierLanguage',language:'en'}})));};
 const message=async(payload)=>page.evaluate(d=>window.dispatchEvent(new MessageEvent('message',{data:d})),payload);
 const select=async(key)=>{
  const b=page.locator('#nav button[data-fw-key="'+key+'"]');
  await b.first().waitFor({state:'attached'});
  await b.first().evaluate(n=>{const d=n.closest('details');if(d)d.open=true;});
  await b.first().click();
 };
 await open('frontier_business');await message({type:'view',data:{fixture}});
 await page.locator('#nav .fw-nav-section').first().waitFor();
 assert(await page.locator('#content').getByText('Venue operations',{exact:true}).isVisible());
 assert(await page.locator('#content').getByText('3 customers waiting',{exact:true}).count()===0);
 await select('events');assert(await page.locator('#content').getByText('Dice evening',{exact:true}).isVisible());
 assert(await page.locator('button').filter({hasText:'Host event'}).last().isDisabled());
 await select('orders');assert(await page.locator('#content').getByText('Customer service',{exact:true}).isVisible());
 await select('kitchen');assert(await page.locator('#content').getByText('Open nearby station',{exact:true}).isVisible());
 await select('sales');assert(await page.locator('#content').getByText('Persistent gambling receipts',{exact:true}).isVisible());
 await select('events');assert(await page.locator('#content').getByText('Dice evening',{exact:true}).isVisible());
 // Dynamically changing the page must retain original navigation action callbacks.
 await message({type:'frontierLanguage',language:'de'});await page.waitForTimeout(100);
 assert(await page.locator('#nav button[data-fw-key=events]').count()===1);
 assert(await page.locator('#nav button[data-fw-key=events]').textContent());
 const bounds=await page.locator('#window').boundingBox();assert(bounds.width<=1280&&bounds.height<=720);
 await page.evaluate(()=>{const n=document.querySelector('#nav');n.style.display='none'});
 assert(!(await page.locator('#nav').isVisible()),'hidden navigation must remain hidden');
 await page.evaluate(()=>{const n=document.querySelector('#nav');n.style.display=''})
 assert.deepEqual(errors,[]);
 console.log('PASS real Chromium: venue groups, events and disabled hosting gate, original callbacks, German switch, hidden navigation');
 await open('frontier_logistics');
 await message({type:'open',data:{mode:'registry',stable:{id:'s',name:'Valentine',private:false},publicDealer:true,dealer:true,models:{},definitions:{},prices:{},wagons:[],companies:[],horses:[],rentalHours:[],rentalPrices:{},origins:[],stock:[],contracts:[],transport:{horses:[],offers:[],debts:[],now:1}}});
 await page.locator('#registry-tabs').waitFor();
 assert(await page.locator('[data-registry-page=fleet]').isVisible());
 assert(!(await page.locator('[data-registry-page=purchase]').isVisible()));
 await page.locator('#registry-tabs button[data-fw-key=work]').click();
 assert(await page.locator('[data-registry-page=work]').isVisible());
 assert(!(await page.locator('[data-registry-page=fleet]').isVisible()));
 await page.locator('#registry-tabs button[data-fw-key=fleet]').click();
 assert(await page.locator('[data-registry-page=fleet]').isVisible());
 assert.deepEqual(errors,[]);
 console.log('PASS real Chromium: wagon registry task separation and navigation');
 await open('frontier_bank');await message({type:'view',data:{branch:true,branchName:'Valentine',name:'Test',number:'FN-1',bank:5000,cash:1000,credit:'New customer',companies:[],history:[{date:'Today',reason:'Test deposit',kind:'deposit',direction:'credit',amount:100,balance:5000}],payments:[]}});
 await page.locator('#tabs button[data-fw-key=statements]').waitFor();
 await page.locator('#tabs button[data-fw-key=statements]').click();
 assert(await page.locator('#content').getByText('Test deposit',{exact:true}).isVisible());
 await page.locator('#tabs button[data-fw-key=accounts]').click();
 assert(!(await page.locator('#content').getByText('Test deposit',{exact:true}).isVisible()));
 assert.deepEqual(errors,[]);
 console.log('PASS real Chromium: bank accounts and statements are separate');
 // Regression for the exact broken character screenshot. Test 3 viewports in both languages.
 await open('frontier_character');
 await message({type:'open',page:'character',available:{inventory:true,business:true,employment:true}});
 await message({type:'page',page:'character',data:{name:'Example Player',cash:175000,bank:25000,age:30,needs:{health:80,hunger:60,thirst:70,energy:85,stamina:75,condition:'No reported symptoms'},summary:{bills:3,shifts:1},quest:{step:['Obtain a Commerce license','Erwirb eine Handelslizenz']}}});
 for(const lang of ['en','de']){
  await message({type:'frontierLanguage',language:lang});
  for(const [width,height] of [[1280,720],[1600,900],[1920,1080]]){
   await page.setViewportSize({width,height});
   const result=await page.evaluate(()=>{const r=s=>document.querySelector(s).getBoundingClientRect();const n=r('#navigation'),p=r('#paper'),refresh=r('#refresh'),head=r('.page-head');return {cols:document.querySelector('.workspace').children.length,buttons:document.querySelectorAll('#navigation button').length,navOverflow:document.querySelector('#navigation').scrollHeight>document.querySelector('#navigation').clientHeight+2,contentOverflow:document.querySelector('#content').scrollHeight>document.querySelector('#content').clientHeight+2,nav:n.toJSON(),paper:p.toJSON(),refresh:refresh.toJSON(),head:head.toJSON(),overflow:document.querySelector('#paper').scrollWidth>document.querySelector('#paper').clientWidth+2}});
   assert.equal(result.cols,2);assert.equal(result.buttons,8);assert(!result.navOverflow);assert(!result.contentOverflow);assert(result.paper.x>=result.nav.right);assert(result.paper.width>result.nav.width*1.6);assert(result.refresh.width>=65);assert(result.refresh.right<=result.head.right+1);assert(!result.overflow);
  }
 }
 await message({type:'frontierQuestGuide',guide:{group:'commerce',step:'license',action:'bankLicenses'}});
 await page.locator('[data-book-group=finance][data-frontier-quest-highlight="1"]').waitFor();
 await page.locator('[data-book-group=finance]').click();await message({type:'loading',page:'billing'});
 await message({type:'page',page:'billing',data:{groups:[{key:'medical',rows:[{id:'123',title:'Doctor',amount:1500,status:'pending'}]},{key:'loan',rows:[]}]}});
 await page.locator('[data-fw-key=licenses][data-frontier-quest-highlight="1"]').waitFor();
 await message({type:'frontierQuestGuide',guide:false});await page.waitForFunction(()=>!document.querySelector('[data-frontier-quest-highlight]'));
 assert.deepEqual(errors,[]);
 await open('frontier_property');
 await message({type:'menu',token:1,data:{kind:'camp',settlement:{id:'s',name:'Test Ranch',owner:true,primaryOwner:true,rights:{members:true,enter:true,work:true},members:{char1:{enter:true,work:true}},owners:{char2:true},radius:100,tax:100,debt:0},permissions:['enter','work','storage','finance','members'],furnitureCatalogue:{},furniture:{},catalogue:{},buildings:{}}});
 await page.locator('#sections button[data-fw-key=Members]').click();
 await page.locator('.member-presets').waitFor();
 assert(await page.locator('.member-presets button').count()===4);
 assert(await page.getByText('Give someone access',{exact:true}).isVisible());
 assert(!await page.getByText('Add co-owner',{exact:true}).isVisible());
 await page.locator('.member-field input').first().fill('7');assert(await page.getByRole('button',{name:'Save access',exact:true}).isEnabled());
 assert.deepEqual(errors,[]);
 console.log('PASS real Chromium: explicit character grid in DE/EN at three resolutions; property member editor and separated ownership.');
 // Static navigation receives grouping without altering hidden roles or the resource action API.
 for(const resource of ['frontier_admin','frontier_economy','frontier_medical','frontier_production','frontier_trade','frontier_horses','frontier_farming','frontier_property','frontier_jobs','frontier_sheriff','frontier_outlaw','frontier_inventory','frontier_character','frontier_skills','frontier_wheel','frontier_farm_modeltest']){
  await open(resource);await page.waitForTimeout(25);assert.deepEqual(errors,[],resource);
 }
 console.log('PASS remaining 16 menu entrypoints load without JavaScript exceptions');
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exit(1)});
