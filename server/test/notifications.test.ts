import test from 'node:test';
import assert from 'node:assert/strict';
import {generateKeyPairSync} from 'node:crypto';
import {MemoryStore} from '../src/store';
import {dispatchPush,FcmTransport,payload} from '../src/push';
const device=(installation:string,token:string,social=true,system=true)=>({installation,token,social,system});
test('private inbox, read state, duplicate friendship and device preferences',async()=>{
  const store=new MemoryStore();
  const a=(await store.guest('Alice')).profile,b=(await store.guest('Bob')).profile;
  assert.equal((await store.changeFriend(a.id,b.name,false,b.id)).kind,'friend_request');
  assert.equal((await store.changeFriend(a.id,b.name,false,b.id)).kind,undefined);
  assert.equal((await store.changeFriend(b.id,a.name,false,a.id)).kind,'friend_accepted');
  const dm=await store.addNotice(b.id,{kind:'direct_message',title:'Private',body:'private text',target:a.id});
  const news=await store.addNotice(b.id,{kind:'system',title:'News',body:'Update'});
  await store.putDevice(b.id,device('b','token-B',true,false));
  await store.putDevice(a.id,device('a','token-A'));
  assert.equal((await store.notices(a.id)).unread,0);
  await store.readNotices(a.id,dm.id);
  assert.equal((await store.notices(b.id)).unread,2);
  const sent:string[]=[];
  await dispatchPush(store,{send:async(n,d)=>{sent.push(n.id+':'+d.token);return 'sent';}});
  assert.deepEqual(sent,[dm.id+':token-B']);
  assert.equal((await store.pendingPush(12)).length,0);
  await store.readNotices(b.id,dm.id);
  assert.equal((await store.notices(b.id)).unread,1);
  assert.equal((await store.notices(b.id)).items.find(n=>n.id===news.id)?.read,false);
  const expired=await store.addNotice(b.id,{kind:'party_invite',title:'Invite',body:'Expires',expires:Date.now()-1});
  assert(!(await store.notices(b.id)).items.some(n=>n.id===expired.id));
  await store.readNotices(b.id);
  assert.equal((await store.notices(b.id)).unread,0);
});
test('FCM HTTP v1 OAuth JWT, privacy, click route and expired-token removal',async()=>{
  const store=new MemoryStore(), a=(await store.guest('Commander A')).profile;
  const n=await store.addNotice(a.id,{kind:'direct_message',title:'New message',body:'do not expose',target:'sender'});
  const notice={...n,owner:a.id},d=device('a','test-token');
  assert.equal(payload(notice,d).message.android.notification.channel_id,'tankobattler');
  assert(!JSON.stringify(payload(notice,d)).includes(n.body));
  const {privateKey}=generateKeyPairSync('rsa',{modulusLength:2048,privateKeyEncoding:{type:'pkcs8',format:'pem'},publicKeyEncoding:{type:'spki',format:'pem'}});
  let requests=0;
  const http:typeof fetch=async(url,init)=>{
    requests++;
    if(String(url).includes('oauth2.googleapis.com')){
      const body=init?.body as URLSearchParams;
      const jwt=body.get('assertion')!.split('.');
      const claims=JSON.parse(Buffer.from(jwt[1],'base64url').toString());
      assert.equal(claims.scope,'https://www.googleapis.com/auth/firebase.messaging');
      assert.equal(claims.aud,'https://oauth2.googleapis.com/token');
      return Response.json({access_token:'test-access',expires_in:3600});
    }
    assert.equal(String(url),'https://fcm.googleapis.com/v1/projects/test-project/messages:send');
    assert.equal((init!.headers as Record<string,string>).Authorization,'Bearer test-access');
    assert.equal(JSON.parse(init!.body as string).message.data.noticeId,n.id);
    return Response.json({error:{details:[{errorCode:'UNREGISTERED'}]}},{status:404});
  };
  const fcm=new FcmTransport({project_id:'test-project',client_email:'test@example.invalid',private_key:privateKey},http);
  await store.putDevice(a.id,d);
  await dispatchPush(store,fcm);
  assert.equal(requests,2);assert.equal((await store.devices(a.id)).length,0);
});
