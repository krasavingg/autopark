import test from 'node:test';
import assert from 'node:assert/strict';
import {MemoryStore} from '../src/store';
import {clientRelease,emptyUpdatePolicy,parseUpdatePolicy,updateRequired,STORE_URLS,updateUrl} from '../src/updates';
import {dispatchPush} from '../src/push';
import {spawn} from 'node:child_process';
import {once} from 'node:events';
import {createServer} from 'node:net';
import {WebSocket} from 'ws';
import {RULES_VERSION} from '../src/game/catalog';
const pause=(ms:number)=>new Promise(r=>setTimeout(r,ms));
test('separate store policies, validation, unknown legacy fallback',()=>{
  const policy=emptyUpdatePolicy();
  policy.rustore={latest:30,minimum:29,version:'0.6.3',notes:'Fixes'};
  assert(!updateRequired(policy,clientRelease('google_play',27)));
  assert(updateRequired(policy,clientRelease('rustore',28)));
  assert(!updateRequired(policy,clientRelease('rustore',29)));
  assert(!updateRequired(policy,clientRelease(null,null)));
  policy.google_play={latest:29,minimum:29,version:'0.6.2',notes:''};
  assert(updateRequired(policy,clientRelease(null,null)));
  assert(!updateRequired(policy,clientRelease(null,29)));
  assert.deepEqual(parseUpdatePolicy(policy),policy);
  assert.equal(parseUpdatePolicy({...policy,rustore:{...policy.rustore,minimum:31}}),null);
});
test('release destinations accept HTTPS pages and reject ambiguous or non-web targets',()=>{
  for(const bad of ['http://example.org','javascript:alert(1)','file:///app','https://login@host.com',
    'https://a.b:8080/','https://localhost','https://127.0.0.1/','https://bad.example\\@other.org','https://foo.aa/\n','https://x.com/'+'a'.repeat(1024)]){
    assert.equal(updateUrl(bad),null,bad);
  }
  assert.equal(updateUrl('https://Updates.example.org/release?a=b#c'),'https://updates.example.org/release?a=b#c');
});
test('release announcement only queues matching outdated opted-in installs once',async()=>{
  const s=new MemoryStore(),a=(await s.guest('Commander One')).profile,b=(await s.guest('Commander Two')).profile;
  const device=(installation:string,channel:'rustore'|'google_play',versionCode:number,system=true)=>({installation,token:'token-'+installation,channel,versionCode,social:true,system});
  await s.putDevice(a.id,device('old','rustore',29));await s.putDevice(a.id,device('new','rustore',30));await s.putDevice(a.id,device('play','google_play',20));
  await s.putDevice(b.id,device('off','rustore',29,false));
  assert.equal(await s.announceUpdate('rustore',30,'0.6.3'),1);
  assert.equal(await s.announceUpdate('rustore',30,'0.6.3'),0);
  const sent:string[]=[];await dispatchPush(s,{send:async(_n,d)=>{sent.push(d.installation);return 'sent';}});
  assert.deepEqual(sent,['old']);
  assert.equal((await s.notices(b.id)).unread,0);
});
test('public update policy, protected admin save and actual ranked gate', {timeout:20000},async()=>{
  const sock=createServer();await new Promise<void>(r=>sock.listen(0,'127.0.0.1',r));const port=(sock.address() as {port:number}).port;await new Promise<void>(r=>sock.close(()=>r()));
  const password='test-update-admin-'+'x'.repeat(24);
  const proc=spawn('node',['dist/src/main.js'],{env:{...process.env,NODE_ENV:'test',REQUIRE_TERMS:'false',STORE:'memory',ALLOW_GUEST_LOGIN:'true',ADMIN_PASSWORD:password,PORT:String(port),HOST:'127.0.0.1'},stdio:'ignore'});const sockets:WebSocket[]=[];
  const base='http://127.0.0.1:'+port,headers={'Content-Type':'application/json','Authorization':'Basic '+Buffer.from('admin:'+password).toString('base64'),'X-Update-Action':'1'};
  try{
    let ready=false;for(let i=0;i<100;i++){try{ready=(await fetch(base+'/health')).ok;if(ready)break;}catch{}await pause(50);}assert(ready);
    assert.deepEqual((await (await fetch(base+'/updates')).json() as any).channels,emptyUpdatePolicy());
    const policy=emptyUpdatePolicy();policy.rustore={latest:30,minimum:30,version:'0.6.3',notes:'Fixes'};
    assert.equal((await fetch(base+'/admin/api/updates',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(policy)})).status,401);
    assert.equal((await fetch(base+'/admin/api/updates',{method:'POST',headers,body:JSON.stringify(policy)})).status,201);
    assert.deepEqual((await (await fetch(base+'/updates')).json() as any).channels,policy);
    assert.equal((await fetch(base+'/admin/updates',{headers})).status,200);
    const save=(url?:string)=>fetch(base+'/admin/api/updates',{method:'POST',headers,
      body:JSON.stringify({...policy,rustore:{...policy.rustore,url}})});
    const custom='https://updates.example.org/android?v=30';
    const result:any=await (await save(custom)).json();
    assert.deepEqual(result.defaults,STORE_URLS);
    assert.equal(result.links.rustore,custom);
    assert.equal((await save('javascript:bad')).status,400);
    assert.equal((await save()).status,201); // old admin tab without a URL field
    const current:any=await (await fetch(base+'/updates')).json();
    assert.deepEqual(current.channels,policy);
    assert.deepEqual(current.links,{...STORE_URLS,rustore:custom});
    assert.equal((await save(STORE_URLS.rustore)).status,201);
    assert.deepEqual((await (await fetch(base+'/admin/api/updates',{headers})).json() as any).links,STORE_URLS);
    for(const [index,channel,code,blocked] of [[1,'rustore',29,true],[2,'google_play',29,false],[3,'rustore',30,false]] as const){
      const guest:any=await (await fetch(base+'/auth/guest',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({name:'Tester '+index})})).json();
      const ws=new WebSocket('ws://127.0.0.1:'+port+'/ws');sockets.push(ws);const inbox:any[]=[];ws.on('message',raw=>inbox.push(JSON.parse(raw.toString())));await once(ws,'open');
      const wait=async(type:string,predicate=(d:any)=>true)=>{for(let i=0;i<150;i++){const j=inbox.findIndex(m=>m.type===type&&predicate(m.data));if(j>=0)return inbox.splice(j,1)[0].data;await pause(20);}throw Error('Missing '+type);};
      ws.send(JSON.stringify({type:'auth',token:guest.token,rulesVersion:RULES_VERSION,channel,versionCode:code}));await wait('authenticated');
      ws.send(JSON.stringify({type:'join'}));
      if(blocked)assert.equal((await wait('error')).code,'UPDATE_REQUIRED');else assert((await wait('queue',q=>q?.found>0)).found>0);
    }
  }finally{for(const socket of sockets)socket.terminate();proc.kill('SIGTERM');await once(proc,'exit');}
});
