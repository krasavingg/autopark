import test from 'node:test';
import assert from 'node:assert/strict';
import {spawn} from 'node:child_process';
import {once} from 'node:events';
import {createServer} from 'node:net';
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
    const users=await Promise.all(Array.from({length:4},async(_,i)=>{
      const r=await fetch(base+'/auth/guest',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({name:'Tester '+i})});assert.equal(r.status,201);return r.json() as Promise<{token:string;profile:{id:string}}>;
    }));
    assert.equal((await fetch(base+'/me')).status,401);
    assert.deepEqual(await (await fetch(base+'/leaderboard')).json(),[]);
    assert.equal((await fetch(base+'/me/rank')).status,401);
    const rank=await fetch(base+'/me/rank',{headers:{Authorization:'Bearer '+users[0].token}});
    assert.equal(rank.status,200);
    assert.equal((await rank.json() as {place:number|null}).place,null);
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
    clients.forEach(c=>c.send({type:'join'}));
    const states=await Promise.all(clients.map(c=>c.wait('match')));
    assert(states.every(s=>s.id===states[0].id&&s.players.every((p:any)=>!p.bot)));
    const state=states[0],p=state.players[state.me],c=clients[0];
    c.send({type:'action',action:{type:'buy',slot:0,turn:state.round,revision:p.revision}});
    const updated=await c.wait('match',s=>s.players[s.me].revision>p.revision);
    assert(updated.players[updated.me].coins<p.coins);
    c.send({type:'action',action:{type:'buy',slot:1,turn:state.round,revision:p.revision}});
    assert.equal((await c.wait('error')).code,'STALE_STATE');
  }finally{for(const ws of sockets)ws.terminate();process.kill('SIGTERM');await once(process,'exit');}
});
