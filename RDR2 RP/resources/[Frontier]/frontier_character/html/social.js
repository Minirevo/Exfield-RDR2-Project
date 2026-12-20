(()=>{'use strict';
const L=(en,de)=>window.FrontierLocale?.language==='en'?en:de;
const array=v=>Array.isArray(v)?v:Object.values(v||{});
const names={cashier:['Cashier','Kasse'],blackjack:['Blackjack','Blackjack'],dice:['Dice','Würfel'],poker:['Poker','Poker'],race:['Horse betting','Pferdewetten'],target:['Target competition','Zielwettbewerb']};
const ranks={11:'J',12:'Q',13:'K',14:'A'},suits=['♣','♦','♥','♠'],faces=['','⚀','⚁','⚂','⚃','⚄','⚅'];
let tab='cashier',busy=false,choice=new Set(),timer,auto,arena,lastToken,stake=5,challenge=false,drawnResult='',poll,session=0;
function close(){session++;clearTimeout(poll);clearTimeout(timer);clearTimeout(auto);if(arena)arena.remove();arena=null;lastToken=null;challenge=false}
function render(root,d,h){
 clearTimeout(auto);clearTimeout(poll);const generation=++session;root.replaceChildren();root.classList.add('saloon-root');
 const make=(tag,p,text,cls)=>h.create(tag,p,text,cls);
 const btn=(p,label,fn,disabled=false,cls='saloon-button')=>{const b=make('button',p,label,cls);b.type='button';b.disabled=disabled;b.onclick=fn;return b};
 const heading=make('div',root,undefined,'saloon-heading');
 const brand=make('div',heading);make('small',brand,'FRONTIER · SALOON');make('h2',brand,d.name||L('Social club','Gesellschaftsspiele'));
 const wallet=make('div',heading,undefined,'saloon-wallet');make('small',wallet,L('YOUR CHIPS','DEINE CHIPS'));make('strong',wallet,String(d.chips??0));make('small',wallet,h.money(d.chips??0));
 if(!d.venue){make('p',root,L('Visit a public saloon or a placed card table.','Besuche einen öffentlichen Saloon oder einen platzierten Kartentisch.'));return}
 const nav=make('div',root,undefined,'saloon-tabs');
 for(const [key,label]of Object.entries(names))btn(nav,L(...label),()=>{tab=key;choice.clear();render(root,d,h)},false,'saloon-tab'+(tab===key?' selected':'')).dataset.questTarget=key==='target'?'range-tab':'';
 const panel=make('section',root,undefined,'saloon-felt');
 const tools=make('div',root,undefined,'saloon-tools');
 let input;
 if(!['cashier','target'].includes(tab)){
  const label=make('label',tools,L('Stake','Einsatz')+' · '+L('chips','Chips'));
  input=make('input',label);input.type='number';input.min=1;input.max=25;input.value=stake;input.onchange=()=>stake=Math.max(1,Math.min(25,Math.round(Number(input.value)||1)));
 }
 const n=()=>Math.max(1,Math.min(25,Math.round(Number(input?.value)||stake)));
 async function act(payload){
  if(busy||generation!==session)return;busy=true;
  if(['join','startTable','draw','leave'].includes(payload.op))payload.round=d.table?.id;
  try{const res=await h.post('socialAction',payload);if(generation!==session)return;if(res.ok){if(payload.op!=='rangeHit')choice.clear();h.update(res.result)}else{h.notice(String(res.result||L('Request failed.','Anfrage fehlgeschlagen.')));if(challenge){lastToken=null;h.select('social')}}}
  catch{if(generation===session)h.notice(L('Connection failed.','Verbindung fehlgeschlagen.'))}finally{busy=false}
 }
 function cards(p,hand,click){const list=make('div',p,undefined,'saloon-cards');for(const [i,c]of array(hand).entries()){const e=btn(list,(ranks[c.rank]||c.rank)+suits[c.suit-1],()=>click?.(i,e),!click,'saloon-card'+((c.suit===2||c.suit===3)?' red':'')+(choice.has(i+1)?' chosen':''));e.dataset.noTranslate='1'}return list}
 function dice(p,values){const row=make('div',p,undefined,'saloon-dice');for(const v of values){const el=make('span',row,faces[v]||'⚄','die');el.setAttribute('aria-label',String(v));el.dataset.noTranslate='1'}}
 const pokerRank=v=>L(...([['High card','Höchste Karte'],['One pair','Ein Paar'],['Two pair','Zwei Paare'],['Three of a kind','Drilling'],['Straight','Straße'],['Flush','Flush'],['Full house','Full House'],['Four of a kind','Vierling'],['Straight flush','Straight Flush']][v]||['—','—']));
 const outcome=v=>({win:L('WIN','GEWONNEN'),lose:L('LOSS','VERLOREN'),draw:L('DRAW','UNENTSCHIEDEN')})[v]||'';
 if(tab==='cashier'){
  make('h3',panel,L('Chip exchange','Chipwechsel'));make('p',panel,L('100 chips = $1.00. Universal balance. Frontier game currency only.','100 Chips = $1,00. Überall gültig. Nur Frontier-Spielgeld.'));
  const field=make('input',panel);field.type='number';field.min=1;field.max=10000;field.value=100;
  const amount=()=>Math.max(1,Math.min(10000,Math.floor(Number(field.value)||1)));
  const cost=make('strong',panel,h.money(amount()));field.oninput=()=>cost.textContent=h.money(amount());
  const actions=make('div',panel,undefined,'saloon-actions');
  btn(actions,L('Buy chips','Chips kaufen'),()=>act({op:'buyChips',amount:amount()}),!d.cashReady);
  btn(actions,L('Cash out','Chips auszahlen'),()=>act({op:'sellChips',amount:amount()}),!d.cashReady);
 }else if(tab==='blackjack'){
  const s=d.blackjack;
  make('h3',panel,L('Dealer','Geber'));
  cards(panel,s?.dealer||[]);if(s&&!s.done)make('span',panel,'▧','saloon-card back-card');
  make('div',panel,L('BLACKJACK · 21','BLACKJACK · 21'),'felt-label');
  make('h3',panel,L('Your hand','Deine Hand')+(s?' · '+s.value:''));
  cards(panel,s?.hand||[]);
  if(s?.done)make('div',panel,outcome(s.outcome),'saloon-outcome');
  if(!s||s.done)btn(tools,L('Deal cards','Karten geben'),()=>act({op:'blackjack',stake:n()}));else{btn(tools,L('Hit','Ziehen'),()=>act({op:'hit'}));btn(tools,L('Stand','Halten'),()=>act({op:'stand'}))}
 }else if(tab==='dice'){
  make('h3',panel,L('Dice against the house','Würfel gegen das Haus'));
  const r=d.result?.kind==='dice'&&d.result?.mode==='npc'?d.result:null;
  make('p',panel,L('Two dice each. Higher total wins twice the stake; equal totals return the stake.','Je zwei Würfel. Die höhere Summe gewinnt den doppelten Einsatz; bei Gleichstand erhältst du den Einsatz zurück.'));
  const grid=make('div',panel,undefined,'dice-match');
  const player=make('div',grid,undefined,'dice-player');make('small',player,L('YOU','DU'));dice(player,array(r?.yourDice));make('strong',player,r?.you??'—');
  const versus=make('div',grid,'VS','dice-versus');
  const dealer=make('div',grid,undefined,'dice-player');make('small',dealer,L('HOUSE','HAUS'));dice(dealer,array(r?.houseDice));make('strong',dealer,r?.npc??'—');
  if(r)make('div',panel,outcome(r.outcome),'saloon-outcome');
  btn(tools,L('Roll dice','Würfeln'),()=>act({op:'diceNPC',stake:n()}),!!d.table?.joined);
  multiplayer(panel,tools,'dice');
 }else if(tab==='poker'){make('h3',panel,L('Five-card draw poker','Five-Card-Draw-Poker'));make('p',panel,L('2–4 players. Everyone pays the same stake. The host deals five cards; exchange up to three or keep all five. The best hand wins the pot, minus 5% commission.','2–4 Spieler. Jeder zahlt denselben Einsatz. Der Gastgeber teilt fünf Karten aus. Tausche bis zu drei oder behalte alle fünf. Die beste Hand gewinnt den Topf abzüglich 5 % Provision.'));multiplayer(panel,tools,'poker')}
 else if(tab==='race'){
  const r=d.race;
  make('h3',panel,L('Virtual horse races','Virtuelle Pferderennen'));
  if(r){make('p',panel,L('Pool','Topf')+' · '+r.pot+' '+L('chips','Chips')+'  |  '+new Date(r.ends*1000).toLocaleTimeString());
   for(const [i,name]of array(r.names).entries()){const lane=make('div',panel,undefined,'race-lane');make('span',lane,String(i+1),'race-number');make('strong',lane,name).dataset.noTranslate='1';const track=make('div',lane,undefined,'race-track');const horse=make('span',track,'♞','race-horse');horse.style.left=(r.winner===i+1?85:r.winner?50+i*7:6)+'%';if(r.winner===i+1)make('b',lane,L('Winner','Gewinner'));else if(!r.winner&&!r.bet)btn(lane,L('Bet','Wetten'),()=>act({op:'bet',horse:i+1,stake:n()}));else if(r.bet?.horse===i+1)make('b',lane,L('Your bet','Deine Wette')+' '+r.bet.amount)}
  }
  btn(tools,L('Refresh race','Rennen aktualisieren'),()=>h.select('social'));
 }else if(tab==='target'){
  make('h3',panel,L('Target competition','Zielwettbewerb'));
  make('p',panel,L('Aim for the bullseye. Speed and precision decide your score.','Triff die Mitte. Geschwindigkeit und Präzision bestimmen deine Punkte.'));
  const q=d.range;
  if(q&&!q.done){challenge=true;showArena(q)}
  else{
   if(challenge){clearTimeout(timer);clearTimeout(auto);if(arena)arena.remove();arena=null;lastToken=null;challenge=false}
   if(q){make('div',panel,String(q.score),'target-final');make('p',panel,L('Hits','Treffer')+': '+q.hits+'/'+q.count+' · '+L('Accuracy','Genauigkeit')+': '+q.accuracy+'%');for(const p of [{name:L('You','Du'),score:q.score},...array(q.npcs)].sort((a,b)=>b.score-a.score)){const row=make('div',panel,undefined,'target-rank');make('span',row,p.name+(p.npc?' (NPC)':''));make('strong',row,p.score)}}
   const diff=make('select',panel);for(const [id,en,de]of [['easy','Easy · 5','Leicht · 5'],['normal','Normal · 7','Normal · 7'],['hard','Hard · 10','Schwer · 10'],['expert','Expert · 10','Experte · 10']]){const o=make('option',diff,L(en,de));o.value=id}diff.value=q?.difficulty||'normal';
   btn(tools,L('Free practice','Kostenlos üben'),()=>{challenge=true;act({op:'rangeStart',difficulty:diff.value,paid:false})}).dataset.questTarget='range-practice';
   btn(tools,L('Paid tournament · 25 chips','Turnier · 25 Chips'),()=>{challenge=true;act({op:'rangeStart',difficulty:diff.value,paid:true})},!d.paidTargets);
   if(!d.paidTargets)make('small',panel,L('Paid tournaments require staff activation after live testing.','Bezahlte Turniere müssen nach dem Live-Test aktiviert werden.'));
   if(d.tournament){make('p',panel,L('Tournament pool','Turniertopf')+' · '+d.tournament.pot);for(const p of array(d.tournament.players)){const row=make('div',panel,undefined,'target-rank');make('span',row,p.name);make('strong',row,p.completed?p.score:'…')}}
  }
 }
 function multiplayer(p,controls,kind){
  const t=d.table;const sub=make('section',p,undefined,'saloon-multi');
  make('h3',sub,L('Multiplayer table','Mehrspielertisch'));
  if(!t){make('p',sub,L('Create a lobby or wait for another player to host.','Eröffne eine Runde oder warte auf einen Gastgeber.'));btn(sub,L('Host table','Tisch eröffnen'),()=>act({op:'createTable',kind,stake:n()}));return}
  if(t.kind!==kind){make('p',sub,L('Another game is active at this venue.','An diesem Ort läuft ein anderes Spiel.'));btn(sub,L(...names[t.kind]),()=>{tab=t.kind;choice.clear();render(root,d,h)});return}
  make('p',sub,t.state==='lobby'?L('Waiting for players · host starts at two or more','Warte auf Spieler · Gastgeber startet ab zwei Teilnehmern'):t.state==='draw'?L('Choose cards, then confirm. Waiting for all players.','Karten auswählen, dann bestätigen. Warte auf alle Spieler.'):L('Round finished · leave to start a new round.','Runde beendet · verlassen, um eine neue Runde zu starten.'));
  make('div',sub,L('POT','TOPF')+' · '+t.pot,'felt-label');
  make('p',sub,L('Entry stake','Teilnahmeeinsatz')+': '+t.stake+' '+L('chips','Chips')+' · '+L('Net prize pool','Netto-Gewinntopf')+': '+(t.pot-Math.floor(t.pot*.05)));
  if(t.state==='done'&&t.joined)make('div',sub,L('Your payout','Deine Auszahlung')+': '+(t.payout??0)+' '+L('chips','Chips'),'saloon-outcome');
  if(t.state==='draw'&&t.drawn)make('p',sub,L('Your cards are confirmed. Waiting for the other players.','Deine Karten wurden bestätigt. Warte auf die anderen Spieler.'));
  const people=make('div',sub,undefined,'saloon-seats');
  for(const p of array(t.people)){const seat=make('div',people,undefined,'saloon-seat');make('b',seat,p.name).dataset.noTranslate='1';make('small',seat,p.winner?L('Winner','Gewinner'):p.folded?L('Folded','Ausgestiegen'):p.ready?L('Ready','Bereit'):p.host?L('Host','Gastgeber'):'');if(p.roll!=null){dice(seat,array(p.dice));make('strong',seat,p.roll)}if(p.hand){cards(seat,p.hand);make('small',seat,pokerRank(p.rank))}}
  if(t.state==='lobby'&&!t.joined)btn(controls,L('Join table','Tisch beitreten')+' · '+t.stake,()=>act({op:'join'}));
  if(t.state==='lobby'&&t.host)btn(controls,L('Start game','Spiel starten'),()=>act({op:'startTable'}),array(t.people).length<2);
  if(t.state==='draw'&&t.joined&&t.hand){make('p',sub,L('Select up to 3 cards to exchange.','Bis zu 3 Karten zum Tauschen wählen.'));make('p',sub,L('Your hand: ','Deine Hand: ')+pokerRank(t.rank));cards(sub,t.hand,t.drawn?null:(i,b)=>{if(choice.has(i+1))choice.delete(i+1);else if(choice.size<3)choice.add(i+1);b.classList.toggle('chosen',choice.has(i+1))});if(!t.drawn)btn(controls,L('Confirm draw','Tausch bestätigen'),()=>act({op:'draw',indices:[...choice]}))}
  if(t.joined)btn(controls,t.state==='draw'?L('Fold (forfeit stake)','Aussteigen (Einsatz verfällt)'):L('Leave table','Tisch verlassen'),()=>act({op:'leave'}));
  btn(controls,L('Refresh table','Tisch aktualisieren'),()=>refreshTable());
 }
 async function refreshTable(){if(generation!==session)return;if(busy){poll=setTimeout(refreshTable,1000);return}busy=true;try{const res=await h.post('socialAction',{op:'snapshot'});if(generation===session&&res.ok&&JSON.stringify([res.result.table,res.result.result,res.result.chips,res.result.venue])!==JSON.stringify([d.table,d.result,d.chips,d.venue])){h.update(res.result);return}}catch{}finally{busy=false}if(generation===session)poll=setTimeout(refreshTable,2000)}
 if(tab==='dice'||tab==='poker')poll=setTimeout(refreshTable,2000);
 function showArena(q){
  if(arena&&lastToken===q.token){if((q.window||0)<=0)auto=setTimeout(()=>h.select('social'),450);return;}
  if(arena)arena.remove();clearTimeout(timer);lastToken=q.token;
  arena=document.createElement('section');arena.id='target-arena';document.body.append(arena);
  const header=make('div',arena,undefined,'arena-header');make('strong',header,L('TARGET','ZIEL')+' '+Math.min(q.round,q.count)+' / '+q.count);make('strong',header,L('SCORE','PUNKTE')+' '+q.score);btn(header,L('Exit','Verlassen'),()=>{close();h.select('character')});
  const field=make('div',arena,undefined,'arena-field');
  const countdown=make('div',field,'','arena-countdown');let sent=false;
  const initial=performance.now();const wait=q.wait||0;const until=q.window||0;
  const target=make('button',field,undefined,'arena-target');target.style.left=(q.x*100)+'%';target.style.top=(q.y*100)+'%';target.style.width=(q.radius*200)+'%';target.hidden=true;target.setAttribute('aria-label',L('Target','Ziel'));
  function click(e){if(sent||target.hidden)return;sent=true;const box=field.getBoundingClientRect();const x=(e.clientX-box.left-field.clientLeft)/field.clientWidth,y=(e.clientY-box.top-field.clientTop)/field.clientHeight;target.hidden=true;act({op:'rangeHit',token:q.token,x,y})}
  target.addEventListener('click',click);field.addEventListener('click',e=>{if(e.target===field&&!sent&&!target.hidden){sent=true;target.hidden=true;act({op:'rangeMiss',token:q.token})}});
  function tick(){if(!arena||lastToken!==q.token)return;const elapsed=performance.now()-initial;if(elapsed<wait){countdown.textContent=String(Math.max(1,Math.ceil((wait-elapsed)/1000)));timer=setTimeout(tick,35);return}countdown.textContent='';target.hidden=sent;
   if(elapsed>=until){target.hidden=true;if(!sent){sent=true;auto=setTimeout(()=>h.select('social'),450)}return}timer=setTimeout(tick,35)}
  tick();
 }
}
window.FrontierSocialUI={render,setTab(v){if(names[v]){tab=v;choice.clear()}},close};
})();
