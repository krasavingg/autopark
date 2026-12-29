import test from 'node:test';
import assert from 'node:assert/strict';
import {spawn} from 'node:child_process';
import {once} from 'node:events';
import {createServer} from 'node:net';
import {createServer as createHttpServer} from 'node:http';
import {MemoryStore} from '../src/store';
import {Lobby} from '../src/lobby';
import {WebSocket} from 'ws';
import {RULES_VERSION} from '../src/game/catalog';
const pause=(ms:number)=>new Promise(resolve=>setTimeout(resolve,ms));
async function getPort(){const s=createServer();await new Promise<void>(r=>s.listen(0,'127.0.0.1',r));const port=(s.address() as {port:number}).port;await new Promise<void>(r=>s.close(()=>r()));return port;}
test('Nest HTTP guest + authenticated WebSocket + match of four real clients', {timeout:20_000},async()=>{
  const port=await getPort();
  const process=spawn('node',['dist/src/main.js'],{env:{...globalThis.process.env,NODE_ENV:'test',STORE:'memory',ALLOW_GUEST_LOGIN:'true',PORT:String(port),HOST:'127.0.0.1'},stdio:['ignore','pipe','pipe']});
  let logs='';process.stdout.on('data',d=>logs+=d);process.stderr.on('data',d=>logs+=d);
  const sockets:WebSocket[]=[],base='http://127.0.0.1:'+port;
  try{
    let ready=false;
    for(let n=0;n<100;n++){try{ready=(await fetch(base+'/health')).ok;if(ready)break;}catch{}await pause(50);}
    assert(ready,logs);
    for(const name of ['','  ',' КОМАНДИР ','x','a\u200bb','x'.repeat(25)]){
      const response=await fetch(base+'/auth/guest',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({name})});
      assert.equal(response.status,400);
    }
    const register=(signupKey:string)=>fetch(base+'/auth/guest',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({name:'Повтор',signupKey})});
    assert.equal((await register('short')).status,400);
    const replay=await Promise.all([register('a'.repeat(64)),register('a'.repeat(64))]);
    assert.deepEqual(await replay[0].json(),await replay[1].json());
    const users=await Promise.all(Array.from({length:4},async(_,i)=>{
      const r=await fetch(base+'/auth/guest',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({name:'Tester '+i})});assert.equal(r.status,201);return r.json() as Promise<{token:string;profile:{id:string}}>;
    }));
    assert.equal((await fetch(base+'/me')).status,401);
    const board=await (await fetch(base+'/leaderboard')).json() as {id:string;rating:number;games:number}[];
    assert.equal(board.length,5); // four testers and the replayed signup
    assert(board.every(p=>p.games===0&&p.rating===1000));
    assert(users.every(u=>board.some(p=>p.id===u.profile.id)));
    assert.equal((await fetch(base+'/me/rank')).status,401);
    const rank=await fetch(base+'/me/rank',{headers:{Authorization:'Bearer '+users[0].token}});
    assert.equal(rank.status,200);
    assert.equal((await rank.json() as {place:number|null}).place,board.findIndex(p=>p.id===users[0].profile.id)+1);
    const clients=await Promise.all(users.map(async u=>{
      const ws=new WebSocket('ws://127.0.0.1:'+port+'/ws');sockets.push(ws);
      const inbox:any[]=[];ws.on('message',raw=>inbox.push(JSON.parse(raw.toString())));
      const send=(msg:object)=>ws.send(JSON.stringify(msg));
      const wait=async(type:string,predicate=(d:any)=>true)=>{
        for(let i=0;i<200;i++){const index=inbox.findIndex(m=>m.type===type&&predicate(m.data));if(index>=0)return inbox.splice(index,1)[0].data;await pause(20);}
        throw Error('timeout '+type+' '+JSON.stringify(inbox).slice(0,500));
      };
      await once(ws,'open');await wait('hello');send({type:'auth',token:u.token,rulesVersion:RULES_VERSION});await wait('authenticated');
      return {ws,send,wait};
    }));
    const taken=await fetch(base+'/auth/guest',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({name:'TESTER 0'})});
    assert.equal(taken.status,409);
    clients[1].send({type:'set_name',name:'tester 0'});
    assert.equal((await clients[1].wait('error')).code,'NAME_TAKEN');
    const styles=Array.from({length:36},(_,i)=>i===17?24:i===0?19:22);
    clients.forEach(c=>c.send({type:'join',styles}));
    const states=await Promise.all(clients.map(c=>c.wait('match')));
    assert.equal(new Set(states[0].armies).size,3);
    for(const s of states){assert.deepEqual(s.armies,states[0].armies);assert.equal(s.stock.length,36);}
    assert(states.every(s=>s.id===states[0].id&&s.players.every((p:any)=>!p.bot)));
    // Validate model constraints on every peer's copy, including opponents.
    for(const state of states)for(const peer of state.players){
      assert.deepEqual(peer.styles,styles.map((v,i)=>i===0?v:[5,11].includes(i)?v%4:0));
    }
    const state=states[0],p=state.players[state.me],c=clients[0];
    c.send({type:'chat',matchId:'other',text:'wrong room'});
    c.send({type:'chat',matchId:state.id,text:'x'.repeat(161)});
    c.send({type:'chat',matchId:state.id,name:'spoof',text:'  Всем\nпривет!  '});
    c.send({type:'chat',matchId:state.id,text:'too fast'});
    for(const client of clients){
      const msg=await client.wait('chat');assert.equal(msg.matchId,state.id);assert.equal(msg.name,p.name);assert.equal(msg.text,'Всем привет!');assert.equal(msg.sender,users[0].profile.id);assert.match(msg.id,/^[a-f0-9-]{36}$/);
    }
    assert.deepEqual(await c.wait('chat_wait'),{matchId:state.id});
    c.send({type:'reaction',matchId:state.id,reaction:4});
    for(const client of clients){const event=await client.wait('reaction');assert.equal(event.sender,users[0].profile.id);assert.equal(event.reaction,4);}
    c.send({type:'reaction',matchId:state.id,reaction:3});
    assert((await c.wait('reaction_wait')).retryAfterMs>0);
    await pause(3100);
    c.send({type:'reaction',matchId:state.id,reaction:3});
    for(const client of clients){const event=await client.wait('reaction');assert.equal(event.reaction,3);}
    c.send({type:'reaction',matchId:state.id,reaction:2});
    const limited=await c.wait('reaction_wait');
    assert(limited.retryAfterMs>50_000&&limited.retryAfterMs<=60_000);
    clients[2].send({type:'reaction',matchId:state.id,reaction:0});
    for(const client of clients){const event=await client.wait('reaction');assert.equal(event.sender,users[2].profile.id);assert.equal(event.reaction,0);}
    clients[1].send({type:'block',target:users[0].profile.id,block:true});
    assert.equal((await clients[1].wait('safety_result')).ok,true);

    c.send({type:'set_name',name:'Поздно'});
    assert.equal((await c.wait('error')).code,'NAME_LOCKED');
    c.send({type:'action',action:{type:'buy',slot:0,turn:state.round,revision:p.revision}});
    const updated=await c.wait('match',s=>s.players[s.me].revision>p.revision);
    assert(updated.players[updated.me].coins<p.coins);
    c.send({type:'action',action:{type:'buy',slot:1,turn:state.round,revision:p.revision}});
    assert.equal((await c.wait('error')).code,'STALE_STATE');
    // A real user can forfeit during preparation, receive an acknowledgement,
    // start a new search, and retry an old leave without affecting the queue.
    c.send({type:'leave',matchId:state.id});
    assert.equal((await c.wait('match_left')).matchId,state.id);
    const remaining=await clients[1].wait('match',s=>s.players.find((p:any)=>p.id===users[0].profile.id).hp===0);
    assert.equal(remaining.phase,'prep');
    c.send({type:'sync'});await c.wait('queue',q=>q===null);
    c.send({type:'join'});await c.wait('queue',q=>q?.found===1);
    c.send({type:'leave',matchId:state.id});await c.wait('match_left',d=>d.matchId===state.id);
    c.send({type:'sync'});await c.wait('queue',q=>q?.found===1);
    // Finish old match while the first player is already queued. Rating and
    // games must still be persisted once, and the menu receives a profile.
    for(const other of clients.slice(1,3)){
      other.send({type:'leave',matchId:state.id});
      await other.wait('match_left',d=>d.matchId===state.id);
    }
    const final=await clients[3].wait('match',s=>s.phase==='end');
    assert.equal(final.placements.find((p:any)=>p.id===users[0].profile.id).place,4);
    await clients[3].wait('rating',d=>d.matchId===state.id);
    const profile=await c.wait('profile',d=>d.games===1);
    assert(profile.rating<1000);
    const headers={Authorization:'Bearer '+users[0].token};
    const history=await (await fetch(base+'/me/history',{headers})).json() as any[];
    assert.equal(history.length,1);assert.equal(history[0].id,state.id);
    c.send({type:'leave',matchId:state.id});await c.wait('match_left',d=>d.matchId===state.id);
    const after=await (await fetch(base+'/me',{headers})).json() as {games:number};
    assert.equal(after.games,1);

  }finally{for(const ws of sockets)ws.terminate();process.kill('SIGTERM');await once(process,'exit');}
});

for(const requireTerms of [false,true])test('legacy rename, consent='+requireTerms+', same account, locked in queue',{timeout:5000},async t=>{
  const previous=process.env.REQUIRE_TERMS;
  t.after(()=>{if(previous===undefined)delete process.env.REQUIRE_TERMS;else process.env.REQUIRE_TERMS=previous;});
  process.env.REQUIRE_TERMS=String(requireTerms);
  const store=new MemoryStore(),guest=await store.guest('LegacyCommander');
  const player=store.players.get(guest.profile.id)!;
  Object.assign(player,{name:'Командир',rating:1174,games:16,wins:4});
  const http=createHttpServer(),lobby=new Lobby(store);
  lobby.attach(http);
  http.listen(0,'127.0.0.1');await once(http,'listening');
  const ws=new WebSocket('ws://127.0.0.1:'+(http.address() as {port:number}).port+'/ws');
  const inbox:any[]=[];
  ws.on('message',raw=>inbox.push(JSON.parse(raw.toString())));
  async function next(type:string){
    for(let i=0;i<100&&!inbox.some(m=>m.type===type);i++)await pause(10);
    const index=inbox.findIndex(m=>m.type===type);assert(index>=0,'missing '+type);return inbox.splice(index,1)[0].data;
  }
  const send=(msg:object)=>ws.send(JSON.stringify(msg));
  try{
    await next('hello');
    send({type:'auth',token:guest.token,rulesVersion:RULES_VERSION});
    const legacy=await next('authenticated');
    assert.equal(legacy.renameRequired,!requireTerms);
    assert.notEqual(legacy.name,player.name);
    assert.equal((await next('safety')).terms,0);
    await next('queue');
    if(requireTerms){
      send({type:'set_name',name:'Ранний'});
      assert.equal((await next('error')).code,'TERMS_REQUIRED');
      assert.equal(player.name,'Командир');
      assert.equal((await store.profile(player.id))?.renameRequired,true);
      send({type:'terms_accept',version:1});
      assert.equal((await next('safety')).terms,1);
      assert.deepEqual(await next('profile'),{...legacy,renameRequired:true});
    }
    send({type:'join'});assert.equal((await next('error')).code,'NAME_REQUIRED');
    send({type:'career_sync',base:0,data:{xp:17,active_legend_goal:[5,1]}});
    const synced=await next('career');assert.equal(synced.data.xp,17);assert.deepEqual(synced.data.active_legend_goal,[5,1]);
    send({type:'set_name',name:' командир '});assert.equal((await next('error')).code,'NAME_REQUIRED');
    send({type:'set_name',name:' Байкал '});
    const renamed=await next('profile');
    assert.deepEqual(renamed,{...guest.profile,name:'Байкал',rating:1174,games:16,wins:4});
    send({type:'set_name',name:'Другой'});
    assert.deepEqual(await next('profile'),{...renamed,name:'Другой'});
    assert.deepEqual(await store.authenticate(guest.token),{...renamed,name:'Другой'});
    assert.equal(store.players.size,1);
    send({type:'join'});assert.equal((await next('queue')).found,1);
    send({type:'set_name',name:'Поздно'});assert.equal((await next('error')).code,'NAME_LOCKED');
  }finally{ws.terminate();lobby.close();http.close();}
});

