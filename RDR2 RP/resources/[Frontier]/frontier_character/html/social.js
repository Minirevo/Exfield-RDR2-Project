(()=>{'use strict';
const array=v=>Array.isArray(v)?v:Object.values(v||{});
const L=(en,de)=>window.FrontierLocale?.language==='en'?en:de;
const ranks={11:'J',12:'Q',13:'K',14:'A'},suits=['♣','♦','♥','♠'];
let busy=false,choice=new Set(),trialTimer;
function card(p,c,h,click){const b=h.create('button',p,(ranks[c.rank]||c.rank)+suits[c.suit-1],'social-card');b.type='button';b.classList.toggle('red',c.suit===2||c.suit===3);b.disabled=!click;if(click)b.onclick=()=>click(b);return b}
function render(root,d,h){
 clearTimeout(trialTimer);
 const g=h.group(d.name||L('Social tables','Gesellschaftsspiele'));
 h.create('p',g,L('Play chips are free, session-only and cannot be exchanged for Frontier dollars or real money.','Spielchips sind kostenlos, nur für diese Sitzung und nicht gegen Frontier-Dollar oder Echtgeld eintauschbar.'));
 h.row(g,L('Your chips','Deine Chips'),null,String(d.chips??100));
 if(!d.venue){h.create('p',g,L('Visit a public saloon or a placed card table.','Besuche einen öffentlichen Saloon oder einen platzierten Kartentisch.'));return}
 async function act(payload){if(busy)return;busy=true;try{const r=await h.post('socialAction',payload);if(r.ok){choice.clear();h.update(r.result)}else h.notice(String(r.result||L('Request failed.','Anfrage fehlgeschlagen.')))}catch{h.notice(L('Connection failed.','Verbindung fehlgeschlagen.'))}finally{busy=false}}
 const input=h.create('input',g);input.type='number';input.min=1;input.max=25;input.value=5;input.setAttribute('aria-label',L('Stake in chips','Einsatz in Chips'));
 const n=()=>Number(input.value);
 const button=(p,title,fn,disabled=false)=>{const b=h.create('button',p,title,'frontier-button');b.disabled=disabled;b.onclick=fn;return b};
 const bj=h.group(L('Blackjack · dealer','Blackjack · Geber'));
 const s=d.blackjack;
 if(s){h.create('p',bj,L('Your hand','Deine Hand')+' · '+s.value);const hand=h.create('div',bj,undefined,'social-cards');for(const c of array(s.hand))card(hand,c,h);h.create('p',bj,L('Dealer','Geber'));const dealer=h.create('div',bj,undefined,'social-cards');for(const c of array(s.dealer))card(dealer,c,h);if(!s.done)h.create('span',dealer,'▧','social-card');if(s.done)h.create('p',bj,L('Result','Ergebnis')+': '+h.nice(s.outcome));else{button(bj,L('Hit','Karte ziehen'),()=>act({op:'hit'}));button(bj,L('Stand','Halten'),()=>act({op:'stand'}))}}
 if(!s||s.done)button(bj,L('Deal cards','Karten geben'),()=>act({op:'blackjack',stake:n()}));
 const dice=h.group(L('Dice against the house','Würfel gegen das Haus'));button(dice,L('Roll two dice','Zwei Würfel werfen'),()=>act({op:'diceNPC',stake:n()}));if(d.result?.kind==='dice')h.create('p',dice,(d.result.you!=null?L('You: ','Du: ')+d.result.you+' · '+L('House: ','Haus: ')+d.result.npc+' · ':'')+h.nice(d.result.outcome));
 const table=h.group(L('Multiplayer table','Mehrspielertisch'));const t=d.table;
 if(!t){button(table,L('Create five-card draw poker','Five-Card-Draw-Poker eröffnen'),()=>act({op:'createTable',kind:'poker',stake:n()}));button(table,L('Create dice table','Würfeltisch eröffnen'),()=>act({op:'createTable',kind:'dice',stake:n()}))}
 else{h.row(table,t.kind==='poker'?'Five-card draw poker':L('Dice','Würfel'),L('Stake: ','Einsatz: ')+t.stake,L('Pot: ','Topf: ')+t.pot);for(const p of array(t.people)){h.row(table,p.name,[p.host?L('Host','Gastgeber'):'',p.folded?L('Folded','Ausgestiegen'):'',p.ready?L('Ready','Bereit'):''].filter(Boolean).join(' · '),p.winner?L('Winner','Gewinner'):p.roll??'');if(t.state==='done'&&p.hand){const x=h.create('div',table,undefined,'social-cards');for(const c of p.hand)card(x,c,h)}}if(t.state==='lobby'&&!t.joined)button(table,L('Join table','Tisch beitreten'),()=>act({op:'join'}));if(t.state==='lobby'&&t.host)button(table,L('Start game','Spiel starten'),()=>act({op:'startTable'}),t.people.length<2);
 if(t.state==='draw'&&t.joined&&t.hand){h.create('p',table,L('Choose up to three cards to discard, or stand pat.','Bis zu drei Karten zum Tauschen wählen oder behalten.'));const x=h.create('div',table,undefined,'social-cards');for(const [i,c] of t.hand.entries())card(x,c,h,t.drawn?null:b=>{const k=i+1;if(choice.has(k))choice.delete(k);else if(choice.size<3)choice.add(k);b.classList.toggle('selected',choice.has(k))});if(!t.drawn)button(table,L('Confirm draw','Tausch bestätigen'),()=>act({op:'draw',indices:[...choice]}));else h.create('p',table,L('Waiting for other players. Refresh to see the result.','Warte auf andere Spieler. Aktualisieren für das Ergebnis.'))}
 if(t.joined)button(table,t.state==='done'?L('Leave table','Tisch verlassen'):L('Leave / fold','Verlassen / aussteigen'),()=>act({op:'leave'}));button(table,L('Refresh table','Tisch aktualisieren'),()=>h.select('social'))}
 const race=h.group(L('Virtual horse race betting','Virtuelle Pferdewetten'));const r=d.race;
 if(r){h.row(race,L('Pool','Topf'),L('Next result / round: ','Nächster Lauf / Ergebnis: ')+new Date(r.ends*1000).toLocaleTimeString(),r.pot);for(const [i,name] of r.names.entries()){const row=h.create('div',race,undefined,'row');h.create('span',row,name);if(r.winner===i+1)h.create('strong',row,L('Winner','Gewinner'));else if(!r.winner&&!r.bet)button(row,L('Bet','Wetten'),()=>act({op:'bet',horse:i+1,stake:n()}));else if(r.bet?.horse===i+1)h.create('small',row,L('Your bet','Deine Wette')+' '+r.bet.amount)}button(race,L('Refresh race','Rennen aktualisieren'),()=>h.select('social'))}
 const target=h.group(L('Target reaction competition','Ziel-Reaktionswettbewerb'));h.create('p',target,L('Free five-round reaction challenge. Click when the target appears; no firearm or cash prize.','Kostenloser Reaktionstest mit fünf Runden. Klicke, sobald das Ziel erscheint; keine Schusswaffe oder Geldprämie.'));
 const q=d.range;if(!q||q.done){if(q)h.row(target,L('Your score','Deine Punkte'),null,q.score);button(target,L('Start challenge','Wettbewerb starten'),()=>act({op:'rangeStart'}))}else{
 h.row(target,L('Round','Runde')+' '+Math.min(q.round,5)+'/5',null,q.score);
 const hit=button(target,L('Wait for target…','Auf Ziel warten …'),()=>act({op:'rangeHit'}),true);
 if(q.wait!=null){trialTimer=setTimeout(()=>{if(!hit.isConnected)return;hit.textContent='◎ '+L('Hit target','Ziel treffen');hit.disabled=false;setTimeout(()=>{if(hit.isConnected){hit.disabled=true;hit.textContent=L('Target closed','Ziel geschlossen')}},Math.max(0,q.window-q.wait))},q.wait)}
 button(target,L('Refresh challenge','Wettbewerb aktualisieren'),()=>h.select('social'));
 }
 for(const [i,p] of (array(d.leaders)).entries())h.row(target,(i+1)+'. '+p.name,null,p.score);
}
window.FrontierSocialUI={render};
})();
