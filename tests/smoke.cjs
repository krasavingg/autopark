// Headless game-logic regression checks with a minimal DOM/Canvas mock. Not a real browser layout test.
const fs=require('fs'),vm=require('vm'),assert=require('assert'),path=require('path');
const html=fs.readFileSync(path.join(__dirname,'..','tank-autobattler.html'),'utf8'),js=html.match(/<script>([\s\S]*)<\/script>/)[1];
let now=1000,perf=1000,mainEl=null;const callbacks=new Map();let seq=0;const canvas={setTransform(){},clearRect(){},beginPath(){},moveTo(){},lineTo(){},stroke(){},arc(){},fill(){},fillRect(){}};
function el(){const e={hidden:false,innerHTML:'',textContent:'',style:{setProperty(){}},dataset:{},classes:new Set(),classList:{add(c){e.classes.add(c)},remove(c){e.classes.delete(c)},toggle(c,v){if(v===undefined)v=!e.classes.has(c);if(v)e.classes.add(c);else e.classes.delete(c)}},addEventListener(){},setAttribute(){},append(){},querySelector(){return el()},getBoundingClientRect(){return{left:10,top:10,width:400,height:400}},getContext(){return canvas},clientWidth:400,clientHeight:400,focus(){},select(){}};return e}const elems=new Map(),storage=new Map();const get=id=>{if(!elems.has(id))elems.set(id,el());return elems.get(id)};const FakeDate=class extends Date{static now(){return now}};const ctx=vm.createContext({console,Math,Date:FakeDate,performance:{now:()=>perf},devicePixelRatio:1,TextEncoder,TextDecoder,atob,btoa,Uint8Array,document:{hidden:false,getElementById:get,createElement(){return el()},querySelectorAll(){return[]},querySelector(){return el()},addEventListener(){}},window:{scrollTo(){},addEventListener(){}},navigator:{clipboard:{writeText:async()=>{}}},localStorage:{getItem:k=>storage.get(k)||null,setItem:(k,v)=>storage.set(k,v)},setTimeout:()=>0,clearTimeout(){},setInterval:f=>{let k=++seq;callbacks.set(k,f);return k},clearInterval:k=>callbacks.delete(k),assert,tick:(id,ms)=>{now+=ms;perf+=ms;callbacks.get(id)?.()},advancePerf:ms=>{perf+=ms;return perf}});vm.runInContext(js,ctx);
vm.runInContext(`
function clearFields(){while(s.phase==='battle'){watchField(fields.findIndex(b=>!b.complete));skipBattle()}}
function setWinner(b,team){
  for(const u of b.fighters)if(u.team!==team)u.hp=0;
  b.done=true;b.win=team===0;b.draw=false;
  b.allies=aliveUnits(b,0).length;b.foes=aliveUnits(b,1).length;
}
assert($('menu').innerHTML.includes('Рейтинговая игра'));
startNew(true);tick(prepTimer,1000);assert.equal(s.prepRemainingMs,30000);
assert(shopOpen);buy(0);assert(!shopOpen);clickSlot('bench',0);clickSlot('board',2);
assert(shopOpen);buy(1);assert(!shopOpen);clickSlot('bench',0);clickSlot('board',1);
assert.equal(placed().length,2);assert.equal(s.tutorial,4);assert(!shopOpen);
assert($('arena').innerHTML.includes('hqArt0'));assert($('arena').innerHTML.includes('hqArt1'));
startBattle();assert.equal(s.phase,'battle');assert.equal(profile.snapshots.length,1);
assert.equal(fields.length,2);assert.deepEqual(s.table.pairs,[[0,1],[2,3]]);
while(!battle.done)stepBattle(battle);
beginHQStrike(1000);assert(battle.strikeEnd-1000>=2950);
assert.deepEqual(strikeEvents(1400),[]);
const ev=strikeEvents(3700);
assert.equal(ev.length,3*aliveUnits(battle,battle.win?0:1).length);
assert.equal(strikeEvents(4000).length,0);
assert(ev.every(e=>e.kind==='hq-shot'&&e.hqTeam===(battle.win?1:0)));
paintBattle(ev);
assert.equal(s.enemyHP,50);assert.equal(s.hp,50);
skipBattle();assert.equal(s.phase,'battle');assert.equal(viewIndex,0);assert.equal(s.history.length,0);
skipBattle();assert.equal(viewIndex,0);assert(!fields[1].complete);
watchField(1);watchField(0);assert.equal(viewIndex,0);watchField(1);
finishBattle();assert.equal(s.phase,'battle');skipBattle();
assert.equal(s.phase,'result');assert($('modal').innerHTML.includes('Монеты'));
assert($('modal').innerHTML.includes('Опыт'));assert(s.enemyHP<50||s.hp<50);
assert.equal(s.table.log[0].results.length,2);assert.equal(s.history.length,1);
nextRound();assert.equal(s.round,2);assert.equal(s.prepRemainingMs,33000);
assert.deepEqual(s.table.pairs,[[0,2],[3,1]]);
s.tutorial=-1;tick(prepTimer,1000);assert.equal(s.prepRemainingMs,32000);
setShopOpen(false);assert(!shopOpen);setShopOpen(true);assert(shopOpen);
const hpAt2=s.table.hp.slice();showMenu();resume();assert.deepEqual(s.table.hp,hpAt2);
assert.equal(s.table.log.length,1);
startBattle();clearFields();nextRound();assert.deepEqual(s.table.pairs,[[0,3],[1,2]]);
console.log('PASS tutorial, alternating pairs, waiting for both fields, once-only reward, save and resume');

assert.deepEqual(Array.from({length:13},(_,i)=>prepDuration(i+1)),[30,33,36,39,42,45,48,51,54,57,60,60,60]);
startNew(false);tick(prepTimer,900);document.hidden=true;tick(prepTimer,10000);document.hidden=false;
assert.equal(s.prepRemainingMs,29100);showMenu();resume();assert.equal(s.prepRemainingMs,29100);
s.bench[0]=makeUnit('t55');s.prepRemainingMs=100;watchField(1);tick(prepTimer,200);
assert.equal(s.phase,'battle');assert.equal(viewIndex,0);assert.equal(placed().length,1);clearFields();
startNew(false);s.enemy=[{id:'m48',uid:-1,pos:7,star:1},{id:'m60',uid:-2,pos:6,star:1}];s.prepRemainingMs=100;tick(prepTimer,200);
while(!battle.done)stepBattle(battle);assert(!battle.win);beginHQStrike(5000);
const lossEvents=strikeEvents(7600);
assert(lossEvents.length>0&&lossEvents.every(e=>e.hqTeam===0&&e.team===1));
paintBattle(lossEvents);assert.equal(s.hp,50);clearFields();assert.equal(s.hp,48);
console.log('PASS clock, hidden tab, automatic deployment while scouting, empty field');

startNew(false);s.board[0]=makeUnit('t55');s.enemy=[{id:'m48',uid:-1,pos:7,star:1}];startBattle();
setWinner(battle,1);
battle.fighters.push({...battle.fighters[1],star:3,aux:true});
assert.equal(outcome(battle,0).power,1);
setWinner(fields[1],0);tick(timer,1);
tick(timer,460);assert(traces.some(e=>e.kind==='hq-shot'));
tick(timer,500);assert(traces.some(e=>e.hit));assert.equal(s.hp,50);
tick(timer,1550);assert.equal(s.phase,'battle');assert.equal(s.hp,50);
tick(timer,1100);assert.equal(s.phase,'result');assert.equal(s.hp,49);
assert.equal(s.history.length,1);finishBattle();assert.equal(s.history.length,1);
startNew(false);s.board[0]=makeUnit('t55');startBattle();
for(const b of fields){b.done=true;b.win=false;b.draw=true;b.allies=1;b.foes=2}
tick(timer,1);assert(fields.every(b=>b.strikers.length===0));tick(timer,400);
assert.deepEqual(s.table.hp,[50,50,50,50]);assert.equal(s.phase,'result');assert.equal(s.coins,12);
startNew(false);for(let i=0;i<5;i++)s.board[i]=makeUnit('m48',i===0?1:3);
startBattle();setWinner(battle,0);clearFields();assert.equal(s.enemyHP,37);assert(s.table.log[0].results[0].damage.length>=5);
console.log('PASS lone 1-star hit, auxiliary excluded, 13 damage without cap, draw without damage or salvo');

startNew(false);s.table.hp[1]=1;prepareTable();s.board[0]=makeUnit('t55',2);
startBattle();setWinner(battle,0);clearFields();
assert.equal(s.phase,'result');assert.equal(s.enemyHP,0);assert.equal(s.result.enemyDamage,1);
const ghostSquad=JSON.stringify(s.table.squads[1]);nextRound();assert.equal(s.table.ghost,1);
assert.equal(JSON.stringify(s.table.squads[1]),ghostSquad);
startBattle();setWinner(battle,0);setWinner(fields[1],0);clearFields();
assert.equal(s.table.hp[1],0);assert.equal(s.table.out.length,1);
s.table.hp[3]=0;nextRound();assert.deepEqual(s.table.pairs,[[0,2]]);
s.table.hp[2]=1;prepareTable();startBattle();setWinner(battle,0);clearFields();
assert.equal(s.phase,'end');assert.equal(s.table.place,1);
startNew(false);s.hp=1;prepareTable();startBattle(true);clearFields();assert.equal(s.phase,'end');
assert.equal(s.table.place,4);
startNew(false);s.round=12;s.phase='result';nextRound();assert.equal(s.round,13);
assert.equal(s.prepRemainingMs,60000);assert(s.enemy.length>=4&&s.enemy.length<=8);
console.log('PASS elimination, frozen ghost, final duel, last HQ, place and late game');

for(const odds of Object.values(SHOP_ODDS))assert.equal(odds.reduce((a,b)=>a+b),100);
// Force five identical rolls, including the two-model tier, without changing rarity.
const originalRandom=Math.random;
try{
  let offset=0;
  SHOP_ODDS[8].forEach((weight,i)=>{
    const roll=(offset+weight/2)/100;
    offset+=weight;
    for(const pick of [0,.999999]){
      let draws=0;
      Math.random=()=>draws++%2===0?roll:pick;
      const shop=offers(8);
      assert.equal(shop.length,5);
      assert(shop.every(id=>DB[id].cost===i+1));
      assert.equal(shop.filter(id=>id===shop[0]).length,3);
      assert.deepEqual(offers(8),shop);
    }
  });
  const sequence=[0,0,0,.2,0,.2,0,.2,0,.2];
  Math.random=()=>sequence.shift();
  const bmpShop=offers(2);
  assert.deepEqual(bmpShop.slice(0,4),['t55','bmp1','bmp1','bmp1']);
  assert.notEqual(bmpShop[4],'bmp1');
}finally{Math.random=originalRandom}
console.log('PASS three-copy shop limit, all five rarities, fresh rolls, BMP-1 regression');
assert.deepEqual([7,8,15,16,24,80].map(n=>interest(n)),[0,1,1,2,3,3]);
startNew(false);reroll();assert.equal(s.coins,5);s.coins=1;reroll();assert.equal(s.coins,1);
let before=JSON.stringify(s.table.bots);prepareTable();assert.equal(JSON.stringify(s.table.bots),before);
// Copies are derived from ownership, including reserves, never from combat snapshots.
startNew(false);
for(const bot of s.table.bots.slice(1))bot.units=[];
s.shop=['bmp1','bmp1','bmp1',null,null];
assert.equal(tableStock().bmp1,24);assert.equal(tableStock(s.shop).bmp1,21);
buy(0);buy(1);buy(2);assert.equal(s.bench[0].star,2);
assert.equal(tableStock().bmp1,21);
s.table.bots[1].units=[makeUnit('bmp1',3)];
s.table.bots[2].units=[makeUnit('bmp1',2)];
assert.equal(tableStock().bmp1,9);
selected={where:'bench',index:0};sell();assert.equal(tableStock().bmp1,12);
s.table.hp[1]=0;prepareTable();assert.equal(tableStock().bmp1,21);
s.table.hp[1]=50;
s.table.bots[1].units=[makeUnit('bmp1',3),makeUnit('bmp1',3),makeUnit('bmp1',2)];
s.table.bots[2].units=[makeUnit('bmp1',1)];
s.shop=['bmp1','bmp1',null,null,null];
freeze();s.phase='result';nextRound();
assert.equal(tableStock().bmp1,2);assert.equal(tableStock(s.shop).bmp1,0);
assert.equal(s.shop[0],'bmp1');assert.equal(s.shop[1],'bmp1');
showMenu();resume();assert.equal(tableStock(s.shop).bmp1,0);
const depleted=tableStock(s.shop);
for(let n=0;n<100;n++)assert(!offers(2,depleted).includes('bmp1'));
const limited={...depleted,bmp1:1};
for(const d of roster)if(d.id!=='bmp1'&&d.cost===1)limited[d.id]=0;
try{
  Math.random=()=>0;
  const shop=offers(2,limited);
  assert.equal(shop.filter(id=>id==='bmp1').length,1);
  assert(shop.slice(1).every(id=>DB[id].cost===2));
  // Same rarity and model roll. Owning nine BMPs reduces their draw weight.
  const rollFirst=stock=>{
    let n=0;Math.random=()=>n++%2===0?0:.31;
    return offers(2,stock)[0];
  };
  assert.equal(rollFirst(stockFor([])),'bmp1');
  assert.notEqual(rollFirst(stockFor([makeUnit('bmp1',3)])),'bmp1');
}finally{Math.random=originalRandom}
console.log('PASS shared supply, merge, sale, elimination, freeze, exhaustion, save and weighted draws');

startNew(false);
for(const [i,bonus] of [0,1,1,2,2,3,3].entries()){
  s.enemy=[{id:'m48',star:1,uid:-1,pos:7}];
  const coins=s.coins,base=5+interest();
  startBattle(true);setWinner(battle,1);clearFields();
  assert.equal(s.losses,i+1);assert.equal(s.result.recovery,bonus);
  assert.equal(s.coins,coins+base+bonus);assert.equal(s.result.payout,base+bonus);
  if(i===2){showMenu();resume();assert.equal(s.losses,3)}
  nextRound();
}
startBattle(true);battle.done=true;battle.win=false;battle.draw=true;clearFields();
assert.equal(s.losses,0);assert.equal(s.result.recovery,0);
const bot=createBot(3,2);
assert.equal(payRound(bot,false,false).recovery,0);
assert.equal(payRound(bot,false,false).recovery,1);
assert.equal(payRound(bot,true,false).losses,0);
assert.equal(payRound(bot,false,false).recovery,0);
console.log('PASS shared loss streak, rewards, cap, reset after win or draw and resume');

startNew(false);
s.board[0]=makeUnit('t55');
for(let n=1;n<=3*2+1;n++){
  const before=s.coins,base=6+interest(),extra=Number(n%3===0);
  startBattle();setWinner(battle,0);clearFields();
  assert.equal(s.winStreak,n);assert.equal(s.result.winBonus,extra);
  assert.equal(s.result.recovery,0);assert.equal(s.result.payout,base+extra);
  assert.equal(s.coins,before+base+extra);
  if(extra){
    assert($('modal').innerHTML.includes('Побед подряд · '+n));
    assert($('battleControls').innerHTML.includes('Серия побед +1'));
  }
  if(n===3-1){
    showMenu();resume();assert.equal(s.winStreak,n);assert.equal(s.coins,before+base+extra);
  }
  nextRound();
}
startBattle();battle.done=true;battle.win=false;battle.draw=true;clearFields();
assert.equal(s.winStreak,0);assert.equal(s.result.winBonus,0);
const winner=createBot(2,1);
for(let n=1;n<=3;n++)assert.equal(payRound(winner,true,false).winBonus,Number(n===3));
assert.equal(payRound(winner,false,false).winStreak,0);
assert.equal(payRound(winner,true,false).winBonus,0);
assert.equal(winner.losses,0);
console.log('PASS win milestones, accumulated interest, player and bots, draw, defeat and save/restore');

for(const d of roster){
  const u=[{id:d.id,uid:1,star:1,pos:17},{id:'m48',uid:2,star:1,pos:16}];
  const v=[{id:'t72',uid:-1,star:3,pos:12},{id:'t55',uid:-2,star:3,pos:11}];
  const b=makeBattle(u,v,1,true),actor=b.fighters[0];
  const mirror=makeBattle(u,u);
  assert.equal(mirror.fighters[0].maxHp,mirror.fighters[2].maxHp);
  assert.equal(mirror.fighters[0].damage,mirror.fighters[2].damage);
  actor.rage=100;actor.hp*=.5;b.fighters[1].hp*=.6;
  assert(castAbility(b,actor,b.fighters[2]),d.id);
  const event=b.events.find(e=>e.kind==='cast');
  assert.equal(event.model,d.id);
  if(['bmp1','t55','m113','brem','m48','type59','m60','t72','type96'].includes(d.id))assert.equal(event.targets.length,1,d.id);
  if(['t90','isu','m109','type99','wz','plz','abrams'].includes(d.id))assert.equal(event.targets.length,2,d.id);
  if(d.id==='bradley')assert.equal(event.targets.length,3);
  assert.equal(actor.rage,0);
}
console.log('PASS all 18 abilities emit their own model and actual targets');
// Export a real archive under one local identity; import as a separate user.
profile.name='Tester A';profile.rating=1030;profile.snapshots=[{round:1,units:[{id:'t55',star:1,pos:17},{id:'bmp1',star:1,pos:18}]},{round:4,units:[{id:'t72',star:2,pos:25}]}];let code=shareCode();let orig=profile.id;assert(code.startsWith(CODE_PREFIX));assert.throws(()=>decodeCode(code));profile={id:'testerB123',name:'Tester B',rating:1000,rankGames:0,rankWins:0,snapshots:[],friends:[]};let imported=decodeCode(code);assert.equal(imported.id,orig);assert.equal(imported.snapshots.length,2);profile.friends.push(imported);assert.equal(findRankedOpponent().id,orig);s.phase='end';save();launchAsync(imported,'ranked');assert.equal(s.mode,'ranked');assert.equal(s.enemy[0].pos,12);assert.equal(s.enemy[0].id,'t55');assert.equal(s.enemy.length,2);let vs=makeBattle([{id:'t55',uid:1,star:1,pos:17}],[{id:'t55',uid:-1,star:1,pos:12}],1,true);assert.equal(vs.fighters[0].maxHp,vs.fighters[1].maxHp);s.round=4;s.enemy=opponentForRound(4);assert.equal(s.enemy[0].id,'t72');assert.equal(s.enemy[0].star,2);s.hp=40;s.enemyHP=2;s.board[0]=makeUnit('t55',2);startBattle();assert.equal(fields.length,1);setWinner(battle,0);skipBattle();assert.equal(s.phase,'end');assert(profile.rating>1000);assert.equal(profile.rankGames,1);let after=profile.rating;onOperationEnd();assert.equal(profile.rating,after);console.log('PASS exchange codes, mirrored async archived squads, fair units, local Elo once');`,ctx);
console.log('PASS entire v0.7.1 smoke test');
