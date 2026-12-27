import test from 'node:test';
import assert from 'node:assert/strict';
import {Queue} from '../src/game/queue';
import {Match,Identity,botsFor} from '../src/game/match';
import {Battle} from '../src/game/battle';
import {C,RNG,Slot,RULES_VERSION} from '../src/game/catalog';
import {rate} from '../src/game/rating';
import {MemoryStore} from '../src/store';
const human=(n:number,rating=1000):Identity=>({id:'player-'+n,name:'Player '+n,rating,bot:false});
const four=()=>Array.from({length:4},(_,i)=>human(i));
const slot=(i:number,star=1):Slot[]=>[{i,star},...Array<Slot>(22).fill(null)];
test('queue immediately starts with four humans; no duplicate seats',()=>{
  const q=new Queue();for(const p of four())q.join(p,0);q.join(human(0),100);
  const groups=q.drain(100);assert.equal(groups.length,1);assert.equal(groups[0].length,4);
  assert(groups[0].every(p=>!p.bot));assert.equal(q.drain(30000).length,0);
});
test('queue fills exactly at 30 seconds; cancellation and rating expansion',()=>{
  const q=new Queue();q.join(human(0),0);q.join(human(1,1300),1);q.join(human(2),2);q.cancel('player-2');
  assert.equal(q.status('player-0',100)?.found,1);assert.equal(q.status('player-0',20000)?.found,2);
  assert.equal(q.drain(29999).length,0);const [group]=q.drain(30000);
  assert.equal(group.filter(p=>p.bot).length,2);assert.equal(group.filter(p=>!p.bot).length,2);
});
test('server validates purchase, moves, stale actions, and only starts when ready',()=>{
  const m=new Match(four(),1000,1234),p=m.players[0];
  const cmd=(type:string,data:object={})=>({...data,type,turn:m.turn,revision:p.revision});
  const coins=p.coins,i=p.shop[0];m.action(p.id,cmd('buy',{slot:0}),1001);
  assert.equal(p.coins,coins-C.roster[i].cost);assert.equal(p.shop[0],-1);
  assert.throws(()=>m.action(p.id,cmd('buy',{slot:0}),1001),/NOT_AVAILABLE/);
  assert.throws(()=>m.action(p.id,{type:'xp',turn:1,revision:p.revision-1},1001),/STALE_STATE/);
  assert.throws(()=>m.action(p.id,cmd('move',{from:15,to:99}),1001),/BAD_SLOT/);
  m.action(p.id,cmd('move',{from:15,to:0}),1001);m.action(p.id,cmd('ready'),1001);
  assert.equal(m.phase,'prep');assert.throws(()=>m.action(p.id,cmd('roll'),1001),/PHASE_LOCKED/);
  const view=m.view(p.id,1001);assert.equal(view.rulesVersion,RULES_VERSION);
  assert(view.players.slice(1).every(q=>!('coins'in q)&&!('shop'in q)));
  m.tick(m.deadline);assert.equal(m.phase,'battle');assert.equal(m.battles.length,2);
});
test('shared stock includes offers and copies; freeze and automatic placement',()=>{
  const m=new Match(four(),0,17),p=m.players[0],stock=m.stock(),i=p.shop[0];
  m.action(p.id,{type:'buy',slot:0,turn:1,revision:p.revision},1);
  assert.equal(m.stock()[i],stock[i]); // offer reservation converts into owned copy
  m.action(p.id,{type:'freeze',turn:1,revision:p.revision},2);
  const shop=[...p.shop];m.tick(m.deadline);
  assert.equal(p.slots.slice(0,15).filter(Boolean).length,1);
  for(let n=30100;n<80000;n+=100){m.tick(n);if(m.phase==='prep'&&m.turn===2)break;}
  if(m.players[0].hp>0&&m.turn===2)assert.deepEqual(p.shop,shop);
});
test('battle is deterministic, bounded, and supports all 36 abilities',()=>{
  for(let i=0;i<C.roster.length;i++){
    const cast=new Battle(new RNG(7),slot(i),slot(0));
    cast.units[0].rage=100;cast.units[0].hp*=.5;cast.units[1].p={x:cast.units[0].p.x,y:cast.units[0].p.y-1};
    cast.step();assert(cast.casts.some(e=>e.id===C.roster[i].id),'ability '+C.roster[i].id);
    const a=new Battle(new RNG(7),slot(i),slot(0)),b=new Battle(new RNG(7),slot(i),slot(0));
    for(let n=0;n<350;n++){a.step();b.step();}
    assert.notEqual(a.result,null);assert.deepEqual(a.snapshot(),b.snapshot());
    for(const u of a.units)assert(Number.isFinite(u.hp)&&u.hp>=0);
  }
  const empty=new Battle(new RNG(7),Array(23).fill(null),Array(23).fill(null));empty.step();assert.equal(empty.result,0);
});
test('one-human match with bots reaches end; placements and capped rating',()=>{
  const player=human(0),m=new Match([player,...botsFor([player])],0,123);
  let now=0;
  // No client decisions: timeouts run every round and only bot opponents purchase.
  for(let n=0;n<100000&&m.phase!=='end';n++){now+=100;m.tick(now);}
  assert.equal(m.phase,'end');const standings=rate(m.placements());
  assert.equal(standings.length,4);assert(Math.abs(standings[0].delta)<=2);assert(standings.slice(1).every(p=>p.delta===0));
  assert(m.turn<=100);
});
test('four-human rating and persistence are idempotent',async()=>{
  const store=new MemoryStore();const players=await Promise.all(four().map(p=>store.guest(p.name)));
  const standings=rate(players.map((p,i)=>({...p.profile,bot:false,place:i+1,hp:50-i})));
  assert.equal(standings.reduce((sum,p)=>sum+p.delta,0),0);
  const now=Date.now(),m={id:'match',rounds:9,createdAt:now,finishedAt:now+1000,standings};
  await store.complete(m);await store.complete(m);
  const p=await store.authenticate(players[0].token);
  assert.equal(p?.games,1);assert.equal(p?.rating,1000+standings[0].delta);
  assert.equal((await store.history(players[0].profile.id)).length,1);
});

test('simultaneous elimination shares a place; bot fill does not fake humans',()=>{
  const m=new Match(four(),0,1);
  m.players[0].hp=0;m.players[0].eliminatedRound=7;
  m.players[1].hp=0;m.players[1].eliminatedRound=7;
  m.players[2].hp=0;m.players[2].eliminatedRound=8;
  assert.deepEqual(m.placements().map(p=>p.place),[3,3,2,1]);
  assert(botsFor([human(0)]).every(p=>p.bot&&p.id.startsWith('bot-')));
});
test('HQ barrage waits 1.45 seconds after the last combat tick',()=>{
  const m=new Match(four(),0,17);
  for(const p of m.players){p.slots[2]={i:p.rating===1000?0:1,star:1};p.ready=true;}
  m.tick(m.deadline);
  let now=m.deadline||30000;
  for(let n=0;n<400;n++){
    now+=100;m.tick(now);
    if(m.battles[0].result!==null){
      const b=m.view(m.players[0].id,now).battle!;
      assert(b.strikeStartAt-now>=1400);
      assert(b.strikeUntil>=b.strikeStartAt);
      assert.equal(m.phase,'battle');
      return;
    }
  }
  assert.fail('Battle did not finish');
});

test('surrender during preparation releases stock, re-pairs survivors, preserves economy and ranks sequential exits',()=>{
  const m=new Match(four(),1000,1234),[a,b,c,d]=m.players;
  const stock=m.stock(),reserved=[...a.shop],shop=[...b.shop],deadline=m.deadline;
  m.surrender(a.id,1100);
  assert.equal(a.hp,0);assert.equal(a.eliminatedRound,1);assert(a.ready);
  assert.equal(m.phase,'prep');assert.equal(m.deadline,deadline);
  assert.deepEqual(b.shop,shop);assert.equal(b.coins,7);
  assert(!m.pairs.flat().includes(0));assert(!m.bye.includes(0));
  for(let i=0;i<stock.length;i++)assert.equal(m.stock()[i],stock[i]+reserved.filter(x=>x===i).length);
  assert.throws(()=>m.action(a.id,{type:'roll',turn:1,revision:a.revision},1101),/PHASE_LOCKED/);
  const revision=a.revision;m.surrender(a.id,1102);assert.equal(a.revision,revision);
  m.surrender(b.id,1103);assert.deepEqual(m.pairs,[[2,3]]);
  m.surrender(c.id,1104);assert.equal(m.phase,'end');assert.equal(m.finishedAt,1104);
  assert.deepEqual(m.placements().map(p=>p.place),[4,3,2,1]);
  m.surrender(d.id,1105);assert.equal(d.hp,50,'winner leaving does not forfeit completed result');
  assert(rate(m.placements())[0].delta<0);
});

test('surrender mid-battle does not award income or re-eliminate after the committed fight',()=>{
  const m=new Match(four(),0,17),[a,b]=m.players;
  for(const p of m.players)p.slots[2]={i:0,star:1};
  m.tick(m.deadline);assert.equal(m.phase,'battle');
  const coins=a.coins;
  m.surrender(a.id,30100);const order=a.eliminationOrder;
  assert.equal(m.phase,'battle');assert.equal(a.hp,0);
  for(let now=30200;now<80000&&m.phase==='battle';now+=100)m.tick(now);
  assert.equal(m.phase,'result');assert.equal(a.coins,coins);assert.equal(a.income,0);
  assert.equal(a.eliminationOrder,order);assert(b.income>0||b.hp===0);
  // Leaving an already defeated player's room cannot change their placement.
  const place=m.placements()[0].place;const round=a.eliminatedRound;
  m.surrender(a.id,80001);assert.equal(a.eliminatedRound,round);assert.equal(m.placements()[0].place,place);
});

test('a lone human can surrender to bots, and an unobserved bot-only remainder can close',()=>{
  const humanPlayer=human(0),m=new Match([humanPlayer,...botsFor([humanPlayer])],0,123);
  m.surrender(humanPlayer.id,10);m.finishUnobserved(11);
  assert.equal(m.phase,'end');assert.equal(m.placements()[0].place,4);
  assert(rate(m.placements())[0].delta<0);
});

test('draft is shared, private choices lock once; defaults, reconnect and report work',()=>{
  const m=new Match(four(),0,991);
  let now=0;
  const seen=new Set<number>();
  for(let round=1;round<=15;round++){
    assert.equal(m.phase,'prep');
    const p=m.players[0],q=m.players[1];
    const state=m.view(p.id,now);
    const options=state.choices;
    assert.equal(options.length,[4,9,15].includes(round)?3:0);
    assert.deepEqual(options,m.view(q.id,now).choices);
    const choose=(slot:number)=>m.action(p.id,{turn:m.turn,revision:p.revision,type:'doctrine',slot},now);
    if(options.length){
      for(const id of options){assert.ok(!seen.has(id));seen.add(id);}
      assert.throws(()=>choose(99),/BAD_SLOT/);
      choose(options[1]);
      assert.throws(()=>choose(options[2]),/BAD_SLOT/);
      assert.deepEqual(m.view(p.id,now).choices,[]);
      assert.equal(m.view(p.id,now).orders.at(-1),options[1]);
      assert.deepEqual(m.view(q.id,now).choices,options);
    }else assert.throws(()=>choose(0),/BAD_SLOT/);
    for(const player of m.players)player.slots=slot(0);
    m.tick(now=m.deadline);
    if(options.length)assert.equal(m.view(q.id,now).orders.at(-1),options[0]);
    for(let j=0;j<100&&String(m.phase)==='battle';j++)m.tick(now+=500);
    const result=m.view(p.id,now,1);
    assert.equal(result.report?.length,2);
    assert.ok(result.report!.some(r=>r.fired>0));
    const [a,b]=result.report!;
    assert.equal(a.dealt,b.taken);
    assert.equal(a.taken,b.dealt);
    m.tick(now=m.deadline);
  }
  assert.equal(seen.size,9);
});

test('names, invitations, identity after rename, distinct recent human opponents',async()=>{
  const store=new MemoryStore();
  const a=await store.guest('Л ёд'), b=await store.guest('Байкал');
  const id=a.profile.id, other=b.profile.id;
  await assert.rejects(store.guest('л   е\u0308д'),/NAME_TAKEN/);
  await assert.rejects(store.rename(other,'Байкал','Л ЁД'),/NAME_TAKEN/);
  assert.equal(await store.friend(id,'Л ёд',false),'SELF');
  assert.equal(await store.friend(id,'БАЙКАЛ',false),'OK');
  assert.equal((await store.social(other)).incoming[0].id,id);
  await store.friend(other,'Л ёд',false,id);
  await store.rename(id,'Л ёд','Барс');
  assert.equal((await store.social(other)).friends[0].name,'Барс');
  assert.equal((await store.authenticate(a.token))?.name,'Барс');
  await store.friend(id,'Байкал',true,other);
  assert.equal((await store.social(other)).friends.length,0);
  const standings=rate([a,b].map((x,i)=>({...x.profile,place:i+1,bot:false,hp:50-i})));
  for(const key of ['m1','m2'])await store.complete({id:key,createdAt:1,finishedAt:2,rounds:1,standings});
  assert.deepEqual((await store.social(other)).recent.map(p=>p.name),['Барс']);
});

test('sales refund base plus two per promotion and release every merged copy',()=>{
  const seen=new Set<string>();
  for(let seed=0;seed<200;seed++){
    const m=new Match(four(),0,seed),p=m.players[0];
    const active=m.armies.slice().sort();
    seen.add(active.join('/'));
    assert.equal(new Set(active).size,3);
    assert.deepEqual(m.view(p.id,1).armies,m.armies);
    for(const q of m.players)for(const i of q.shop)assert(active.includes(C.roster[i].nation));
    for(const [i,d] of C.roster.entries()){
      if(!active.includes(d.nation)){assert.equal(m.stock()[i],0);continue;}
      for(const star of [1,2,3]){
        const before=m.stock()[i],coins=p.coins;
        if(before<[0,1,3,9][star])continue;
        p.slots[15]={i,star};
        assert.equal(m.stock()[i],before-[0,1,3,9][star]);
        m.action(p.id,{type:'sell',turn:m.turn,revision:p.revision,slot:15},100);
        assert.equal(p.coins-coins,d.cost+2*(star-1));
        assert.equal(m.stock()[i],before);
      }
    }
  }
  assert.equal(seen.size,20);
});

test('combined formation uses two different partner models on the field only',()=>{
  for(let n=0;n<6;n++){
    const offset=((n+1)%6)*6,army=C.NATIONS[C.roster[n*6].nation as keyof typeof C.NATIONS];
    for(const [partner,slotIndex,eligible] of [[offset+1,7,true],[offset,7,false],[offset+1,15,false],[(offset+6)%36,7,false]] as const){
      const team=Array<Slot>(23).fill(null);
      for(let j=0;j<6;j++)team[j]={i:6*n+j,star:1};
      team[6]={i:offset,star:1};team[slotIndex]={i:partner,star:1};
      const battle=new Battle(new RNG(117),team,slot(1));
      assert.equal(battle.units[0].synergy,eligible?army.combined:army.values[2]);
    }
  }
});

test('battle frames reproduce full views for each field without private state',()=>{
  const m=new Match(four(),0,456);
  const start=m.deadline;
  m.tick(start);
  for(const field of [0,1]){
    const snapshots=four().map(p=>m.view(p.id,start,field));
    m.tick(start+100*(field+1));
    const frame=m.battleFrame(field,start+100*(field+1));
    const wire=JSON.parse(m.encodeFrame(field,frame.serverTime)).data;
    wire.battle.units=wire.battle.units.map(([uid,i,star,side,x,y,hp,maxhp,angle,cast_at,rage,shield,aux,dealt]:any[])=>({uid,i,star,side,p:{x,y},hp,maxhp,angle,cast_at,rage,shield,aux,dealt}));
    assert.deepEqual(wire,JSON.parse(JSON.stringify(frame)));
    assert.deepEqual(Object.keys(frame).sort(),['battle','battleStatuses','id','round','serverTime','watch']);
    for(const [i,base] of snapshots.entries()){
      assert.deepEqual({...base,...frame},m.view('player-'+i,frame.serverTime,field));
    }
  }
});
