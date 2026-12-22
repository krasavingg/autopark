// Fixed seat IDs keep each HQ, squad and log associated with the same commander.
const CALLSIGNS=['Вы','Барс','Буран','Искра'];
const ROTATION=[[[0,1],[2,3]],[[0,2],[3,1]],[[0,3],[1,2]]];
let fields=[],viewIndex=0;
function playerUnits(){
  return s.board.flatMap((u,i)=>u?[{...u,pos:i+15}]:[]);
}
function prepareTable(){
  viewIndex=0;
  if(isAsyncMode()){s.enemy=opponentForRound(s.round);if(!s.shop.length)rollShop();return}
  const t=s.table??={hp:[s.hp,HQ_MAX,HQ_MAX,HQ_MAX],squads:[[],[],[],[]],log:[],out:[]};
  t.hp[0]=s.hp;
  const live=[1,2,3].filter(id=>t.hp[id]>0);
  if(!t.bots){
    const choices=PLANS.map((_,i)=>i);
    t.bots=[null,...[1,2,3].map(id=>createBot(id,choices.splice(Math.floor(Math.random()*choices.length),1)[0]))];
  }
  // Reserve the visible (including frozen) shop while bots shop in rotating order.
  if(!s.shop.length)rollShop();
  const stock=tableStock(s.shop);
  const pivot=(s.round-1)%live.length;
  for(const id of [...live.slice(pivot),...live.slice(0,pivot)]){
    t.squads[id]=botSquad(t.bots[id],s.round,t.hp[id],stock);
  }
  // One eliminated seat is a frozen sparring partner, never a second live player.
  t.ghost=live.length===2?t.hp.findIndex(hp=>hp===0):-1;
  t.pairs=live.length===1?[[0,live[0]]]:ROTATION[(s.round-1)%3].map(pair=>[...pair]);
  for(const pair of t.pairs)if(pair[0]===t.ghost)pair.reverse();
  s.enemy=t.squads[t.pairs[0][1]];
  s.enemyHP=t.hp[t.pairs[0][1]];
}
function fieldTeams(i){
  if(i===0)return [playerUnits(),s.enemy];
  const [a,b]=s.table.pairs[i];
  return [s.table.squads[a].map(u=>({...u,pos:29-u.pos})),s.table.squads[b]];
}
function seatLabel(id){
  return id===s.table?.ghost?'Тень · '+CALLSIGNS[id]:CALLSIGNS[id];
}
function fieldNames(i){
  return s.table?s.table.pairs[i].map(seatLabel):['Вы','Соперник'];
}
function fieldHP(i){
  return s.table?s.table.pairs[i].map(id=>s.table.hp[id]):[s.hp,s.enemyHP];
}
function aliveUnits(b,team){
  return b.fighters.filter(u=>u.team===team&&!u.aux&&u.hp>0);
}
function outcome(b,i){
  const stars=b.draw?[]:aliveUnits(b,b.win?0:1).map(u=>u.star);
  const power=stars.reduce((sum,n)=>sum+n,0);
  const hp=fieldHP(i);
  const lost=[b.win?0:Math.min(hp[0],power),b.win?Math.min(hp[1],power):0];
  return {names:fieldNames(i),stars,power,lost,draw:b.draw,win:b.win,
    damage:b.fighters.filter(u=>!u.aux).map(u=>({team:u.team,id:u.id,star:u.star,hp:Math.round(u.damageDone)})),
    time:Math.round(b.time),casts:b.castCount.slice(),events:b.notes||[]};
}
function outcomeText(r){
  const [a,b]=r.names;
  if(r.draw)return `${a} · ${b} — ничья, без урона`;
  const target=r.win?1:0;
  return `${r.names[1-target]} → ${r.names[target]} · ${r.lost[target]?'−'+r.lost[target]+' HP':'тень побеждена'}`;
}
function damageDetail(r){
  if(!r||r.draw)return 'Ничья · штабы не пострадали';
  const power=r.stars.length>1?' = '+r.power:'';
  return `${r.stars.map(n=>n+'★').join(' + ')}${power} · ${outcomeText(r)}`;
}
function roundLog(b){
  const lost=b.fighters.filter(u=>!u.aux&&u.hp<=0&&!u.noted);
  const messages=b.events.filter(e=>e.kind==='cast').map(e=>[e.team,e.unit+' · '+e.name]);
  for(const u of lost){
    u.noted=true;
    messages.push([u.team,DB[u.id].name+' уничтожен']);
  }
  for(const [team,text] of messages){
    b.notes.push(`${Math.floor(b.time)} с · ${b.names[team]} · ${text}`);
  }
  if(b.notes.length>6)b.notes.splice(0,b.notes.length-6);
}
function startBattle(force=false){
  if(!prep()||(!force&&!placed().length))return;
  stopPrepClock();closeModal();shopOpen=false;selected=null;viewIndex=0;save();
  recordSnapshot(playerUnits());
  fields=(s.table?.pairs||[[0,1]]).map((pair,i)=>{
    const b=makeBattle(...fieldTeams(i));
    return Object.assign(b,{names:fieldNames(i),notes:[],complete:false});
  });
  battle=fields[0];
  advanceTutorial('battle');s.phase='battle';render();createFightLayer();
  let last=performance.now(),acc=0;
  timer=setInterval(()=>{
    if(!battle||s.phase!=='battle')return;
    const now=performance.now(),events=fields.map(()=>[]);
    acc+=Math.min(.25,(now-last)/1000)*s.speed;last=now;
    while(acc>=.1){
      fields.forEach((b,i)=>{
        if(b.done)return;
        for(const u of b.fighters){u.prevX=u.x;u.prevY=u.y}
        stepBattle(b);roundLog(b);events[i].push(...b.events);
      });
      acc-=.1;
    }
    fields.forEach((b,i)=>{
      if(b.complete||!b.done)return;
      if(b.strikeStarted==null)beginHQStrike(now,b);
      events[i].push(...strikeEvents(now,b));
      if(now>=b.strikeEnd)b.complete=true;
    });
    paintBattle(events[viewIndex],acc/.1);
    updateFieldStatus();
    if(fields.some(b=>b.complete))advanceFields();
  },16);
}
function stopBattle(){
  clearInterval(timer);timer=null;battle=null;fields=[];viewIndex=0;traces=[];
}
function skipBattle(){
  if(!battle||s.phase!=='battle')return;
  const b=fields[viewIndex];
  if(b.complete)return;
  while(!b.done){stepBattle(b);roundLog(b)}
  b.complete=true;
  advanceFields();
}
function advanceFields(){
  if(fields.every(b=>b.complete)){finishBattle();return}
  const b=fields[viewIndex];
  if(!b.complete||$('skipBattle').disabled)return;
  $('battleFeed').textContent=outcomeText(outcome(b,viewIndex));
  $('battleFeed').classList.toggle('foe-cast',!b.draw&&!b.win);
  $('skipBattle').disabled=true;
  $('skipBattle').textContent='Бой завершён';
  $('fightStatus').textContent='Ждём вторую пару';
}
function finishBattle(){
  if(!battle||s.phase!=='battle'||!fields.length||!fields.every(b=>b.complete))return;
  const results=fields.map(outcome);
  const mine=results[0],{win,draw,allies,foes,total,castCount}=battle;
  const [damage,enemyDamage]=mine.lost,bonus=interest();
  if(s.table){
    const t=s.table;
    t.hp[0]=s.hp;
    results.forEach((r,i)=>{
      t.pairs[i].forEach((seat,team)=>{
        if(seat===t.ghost)return;
        if(seat){
          t.bots[seat].won=!r.draw&&r.win===(team===0);
          t.bots[seat].draw=r.draw;
        }
        t.hp[seat]-=r.lost[team];
        if(!t.hp[seat])t.out.push({seat,round:s.round});
      });
    });
    t.log.unshift({round:s.round,results});
    t.log.length=Math.min(8,t.log.length);
    [s.hp,s.enemyHP]=fieldHP(0);
  }else{
    s.hp-=damage;s.enemyHP-=enemyDamage;
  }
  const end=!s.hp||(s.table?s.table.hp.slice(1).every(hp=>!hp):!s.enemyHP);
  if(s.table&&end)s.table.place=1+s.table.hp.slice(1).filter(hp=>hp>0).length;
  const xpAward=!end&&s.level<8?1:0;
  s.result={win,draw,allies,foes,total,damage,enemyDamage,interest:bonus,xpAward,casts:castCount[0],enemyCasts:castCount[1],results};
  s.history.push({win,draw,round:s.round,damage,enemyDamage,casts:castCount[0]});
  if(!end){Object.assign(s.result,payRound(s,win,draw));addXP(1)}
  stopBattle();closeModal();
  s.phase=end?'end':'result';
  if(end)onOperationEnd();
  save();render();
  if(end)showEnd();else showRoundReward();
}
function nextRound(){
  if(s.phase!=='result')return;
  s.round++;s.prepRemainingMs=prepDuration(s.round)*1000;shopOpen=true;
  if(!s.frozen)s.shop=[];
  s.frozen=false;prepareTable();s.phase='prep';s.result=null;
  advanceTutorial('next');selected=inspect=null;saveRender();startPrepClock();
  if(s.tutorial===6)toast('Следующий раунд: деньги и опыт уже начислены.');
}
