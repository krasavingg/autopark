import test from 'node:test';
import assert from 'node:assert/strict';
import {MemoryStore} from '../src/store';
import {rate} from '../src/game/rating';
import {randomUUID} from 'node:crypto';
import {spawn} from 'node:child_process';
import {createServer} from 'node:net';
import {once} from 'node:events';
import {WebSocket} from 'ws';
import {RULES_VERSION} from '../src/game/catalog';
const pause=(ms:number)=>new Promise(r=>setTimeout(r,ms));
test('recovery, terms, verified abuse evidence, blocking and irreversible erasure',async()=>{
  const s=new MemoryStore(),a=await s.guest('Alpha'),b=await s.guest('Bravo'),id=a.profile.id,other=b.profile.id;
  assert.equal((await s.safety(id)).terms,0);await s.acceptTerms(id);assert.equal((await s.safety(id)).terms,1);
  await s.friend(id,b.profile.name,false,other);await s.friend(other,a.profile.name,false,id);
  const msg=await s.directSend(id,other,'message');assert(msg);
  assert.equal(await s.reportDirect(other,id,randomUUID()),false);
  assert(await s.reportDirect(other,id,msg.id));const report=(await s.pendingReports())[0];assert.equal(report.evidence,'message');
  assert(await s.moderate(report.id,'mute'));assert((await s.safety(id)).muted);
  assert(await s.setBlock(other,id,true));assert.equal(await s.directSend(id,other,'blocked'),null);
  assert.equal((await s.social(other)).friends.length,0);
  assert(await s.setBlock(other,id,false));assert.equal(await s.areFriends(id,other),false);
  const prior=await s.issueRecovery(id),code=await s.issueRecovery(id);assert.notEqual(prior,code);assert.equal(await s.recover(prior),null);
  await s.syncCareer(id,{xp:90},0);const restored=await s.recover(code);assert(restored);assert.equal(restored.profile.id,id);assert.equal(await s.authenticate(a.token),null);assert.equal((await s.career(id)).data.xp,90);
  const standings=rate([a,b].map((p,i)=>({...p.profile,place:i+1,bot:false,hp:50-i})));
  await s.complete({id:randomUUID(),createdAt:1,finishedAt:2,rounds:5,standings});
  assert(await s.deleteAccount(id));assert.equal(await s.authenticate(restored.token),null);assert.equal(await s.findRecovery(code),null);
  assert.equal(await s.profile(id),null);assert.equal(await s.profile(other)!==null,true);
  const history=await s.history(other);assert(history[0].standings.every(p=>p.id!==id&&p.name!==a.profile.name));
});
test('production-style HTTP rules, recovery, web and in-app erasure', {timeout:15000},async()=>{
  const sock=createServer();await new Promise<void>(r=>sock.listen(0,'127.0.0.1',r));const port=(sock.address() as {port:number}).port;await new Promise<void>(r=>sock.close(()=>r()));
  const proc=spawn('node',['dist/src/main.js'],{env:{...process.env,NODE_ENV:'test',REQUIRE_TERMS:'true',STORE:'memory',ALLOW_GUEST_LOGIN:'true',PORT:String(port),HOST:'127.0.0.1'},stdio:'ignore'});let ws:WebSocket|undefined;
  const base='http://127.0.0.1:'+port,post=(path:string,data:unknown,token?:string)=>fetch(base+path,{method:'POST',headers:{'Content-Type':'application/json',...(token?{Authorization:'Bearer '+token}:{})},body:JSON.stringify(data)});
  try{
    let ready=false;for(let i=0;i<100;i++){try{ready=(await fetch(base+'/health')).ok;if(ready)break;}catch{}await pause(50);}assert(ready);
    assert.equal((await fetch(base+'/privacy')).status,200);assert.equal((await fetch(base+'/terms')).status,200);assert.equal((await fetch(base+'/delete-account')).status,200);
    for(const termsVersion of [undefined,0,2]){
      const denied=await post('/auth/guest',{name:'No consent',termsVersion});
      assert.equal(denied.status,428);
      assert.deepEqual(await denied.json(),{statusCode:428,message:'TERMS_REQUIRED'});
    }
    assert.equal((await post('/auth/guest',{name:'Командир',termsVersion:1})).status,400);
    const response=await post('/auth/guest',{name:'Release tester',termsVersion:1});assert.equal(response.status,201);const u:any=await response.json();
    ws=new WebSocket('ws://127.0.0.1:'+port+'/ws');const inbox:any[]=[];ws.on('message',raw=>inbox.push(JSON.parse(raw.toString())));await once(ws,'open');
    const next=async(type:string)=>{for(let i=0;i<100;i++){const j=inbox.findIndex(m=>m.type===type);if(j>=0)return inbox.splice(j,1)[0].data;await pause(20);}throw Error('missing '+type);};
    ws.send(JSON.stringify({type:'auth',token:u.token,rulesVersion:RULES_VERSION}));await next('authenticated');assert.equal((await next('safety')).terms,1);
    ws.send(JSON.stringify({type:'recovery_issue'}));const code=(await next('recovery_code')).code;
    const recovery=await post('/auth/recover',{code});assert.equal(recovery.status,201);const restored:any=await recovery.json();assert.equal(restored.profile.id,u.profile.id);
    assert.equal((await fetch(base+'/me',{headers:{Authorization:'Bearer '+u.token}})).status,401);
    assert.equal((await post('/me/delete',{confirmation:'wrong'},restored.token)).status,400);
    const deleted=await fetch(base+'/delete-account',{method:'POST',headers:{'Content-Type':'application/x-www-form-urlencoded'},body:new URLSearchParams({code,confirmation:'УДАЛИТЬ'})});assert.equal(deleted.status,200);
    assert.equal((await fetch(base+'/me',{headers:{Authorization:'Bearer '+restored.token}})).status,401);
    assert.equal((await post('/auth/recover',{code})).status,401);
  }finally{ws?.terminate();proc.kill('SIGTERM');await once(proc,'exit');}
});
