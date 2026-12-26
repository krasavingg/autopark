import test from 'node:test';
import assert from 'node:assert/strict';
import {spawn} from 'node:child_process';
import {once} from 'node:events';
import {createServer} from 'node:net';
import {WebSocket} from 'ws';
import {RULES_VERSION} from '../src/game/catalog';
const pause=(ms:number)=>new Promise(r=>setTimeout(r,ms));
async function start(password:string){
  const sock=createServer();await new Promise<void>(r=>sock.listen(0,'127.0.0.1',r));
  const port=(sock.address() as {port:number}).port;await new Promise<void>(r=>sock.close(()=>r()));
  const proc=spawn('node',['dist/src/main.js'],{env:{...process.env,NODE_ENV:'test',STORE:'memory',ALLOW_GUEST_LOGIN:'true',ADMIN_PASSWORD:password,PORT:String(port),HOST:'127.0.0.1'},stdio:'ignore'});
  const base='http://127.0.0.1:'+port;
  for(let i=0;i<100;i++){try{if((await fetch(base+'/health')).ok)return {base,proc};}catch{}await pause(50);}
  proc.kill();throw Error('server not ready');
}
test('admin disabled by default; guest token cannot access monitoring',{timeout:10000},async()=>{
  const {base,proc}=await start('');
  try{for(const path of ['/admin','/admin/app.js','/admin/style.css','/admin/api/overview','/admin/api/players'])assert.equal((await fetch(base+path)).status,404);}
  finally{proc.kill();await once(proc,'exit');}
});
test('authenticated, private dashboard and telemetry; legacy-compatible, ACKed events',{timeout:10000},async()=>{
  const password='test-secret-'.repeat(4),{base,proc}=await start(password);
  const headers={Authorization:'Basic '+Buffer.from('admin:'+password).toString('base64')};
  let ws:WebSocket|undefined;
  try{
    assert.equal((await fetch(base+'/admin/api/overview')).status,401);
    const page=await fetch(base+'/admin',{headers});
    assert.equal(page.status,200);assert.equal(page.headers.get('cache-control'),'no-store');assert.match(await page.text(),/Мониторинг/);
    const script=await fetch(base+'/admin/app.js',{headers});assert.equal(script.status,200);
    const guest=await (await fetch(base+'/auth/guest',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({name:'<test player>'})})).json() as {token:string;profile:{id:string}};
    assert.equal((await fetch(base+'/admin/api/players',{headers:{Authorization:'Bearer '+guest.token}})).status,401);
    ws=new WebSocket(base.replace('http','ws')+'/ws');const inbox:any[]=[];ws.on('message',raw=>inbox.push(JSON.parse(raw.toString())));
    const wait=async(type:string)=>{for(let i=0;i<100;i++){const idx=inbox.findIndex(v=>v.type===type);if(idx>=0)return inbox.splice(idx,1)[0].data;await pause(20);}throw Error('missing '+type);};
    await once(ws,'open');assert.equal((await wait('hello')).telemetry,true);
    ws.send(JSON.stringify({type:'auth',token:guest.token,rulesVersion:RULES_VERSION,telemetry:true}));await wait('authenticated');
    ws.send(JSON.stringify({type:'activity',mode:'offline',version:'0.5.6'}));
    ws.send(JSON.stringify({type:'activity_event',operation:'123.5-73',kind:'offline_win'}));
    assert.deepEqual(await wait('activity_event_ack'),{operation:'123.5-73',kind:'offline_win'});
    const overview=await (await fetch(base+'/admin/api/overview',{headers})).json() as any;
    assert.equal(overview.data.registered,1);assert.equal(overview.live.online,1);assert.equal(overview.live.connected[0].mode,'offline');assert.equal(overview.live.connected[0].version,'0.5.6');
    assert(!JSON.stringify(overview).includes(guest.token));
    const players=await (await fetch(base+'/admin/api/players?q=test',{headers})).json() as any;
    assert.equal(players.total,1);assert.equal(players.items[0].name,'<test player>');
    assert.equal((await fetch(base+'/admin/api/players/'+guest.profile.id,{headers})).status,200);
    assert.equal((await fetch(base+'/admin/api/players/invalid',{headers})).status,404);
  }finally{ws?.terminate();proc.kill();await once(proc,'exit');}
});

test('PostgreSQL admin migration, activity, peaks and idempotent events',{skip:!process.env.TEST_DATABASE_URL},async()=>{
  const {PgStore}=await import('../src/store');
  const {randomUUID}=await import('node:crypto');
  const store=new PgStore(process.env.TEST_DATABASE_URL!);
  await store.init();
  try{
    const name='Stats '+randomUUID().slice(0,8),{profile}=await store.guest(name);
    await store.analytics.pulse(profile.id,{mode:'menu',version:'0.5.6'});
    await store.analytics.pulse(profile.id,{mode:'offline',version:'0.5.6'});
    await store.analytics.event(profile.id,'123-456','offline_win');
    await store.analytics.event(profile.id,'123-456','offline_win');
    await store.analytics.sample(10);await store.analytics.sample(2);
    const overview=await store.analytics.overview() as any;
    assert(overview.registered>=1&&overview.dau>=1&&overview.peak_today>=10);
    assert.equal(overview.daily.length,14);
    const rows=await store.analytics.players(name,0) as any;
    assert.equal(rows.total,1);assert.equal(rows.items[0].offline_games,1);
    assert.equal(rows.items[0].mode,'offline');assert.equal(rows.items[0].version,'0.5.6');
    const detail=await store.analytics.detail(profile.id) as any;
    assert.equal(detail.events.length,1);assert.equal(detail.activity.length,1);
  }finally{await store.close();}
});
