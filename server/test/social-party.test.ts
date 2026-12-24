import test from 'node:test';
import assert from 'node:assert/strict';
import {createServer} from 'node:http';
import {once} from 'node:events';
import {WebSocket} from 'ws';
import {MemoryStore} from '../src/store';
import {Lobby} from '../src/lobby';
import {Queue,WAIT_MS} from '../src/game/queue';
import {RULES_VERSION} from '../src/game/catalog';

const pause=(n:number)=>new Promise(resolve=>setTimeout(resolve,n));
test('queue keeps parties together, cancels entire tickets, fills with bots',()=>{
  const q=new Queue();
  const p=(n:number)=>({id:'p'+n,name:'P'+n,rating:1000,bot:false});
  assert(q.joinGroup([p(0),p(1),p(2)],0));
  assert(q.joinGroup([p(3),p(4)],1));
  assert.equal(q.status('p0',2)?.found,3);
  assert.deepEqual(q.drain(2),[]);
  q.join(p(5),3);
  const [first]=q.drain(3);
  assert.deepEqual(first.map(p=>p.id),['p0','p1','p2','p5']);
  assert.deepEqual(q.cancel('p4'),['p3','p4']);
  assert(!q.has('p3'));
  q.joinGroup([p(0),p(1)],100);
  const [filled]=q.drain(100+WAIT_MS);
  assert.equal(filled.filter(p=>!p.bot).length,2);
  assert(filled.some(p=>p.id==='p0')&&filled.some(p=>p.id==='p1'));
});

test('friend notes, private history, invited group search and cancellation over WebSocket',{timeout:15000},async()=>{
  const store=new MemoryStore(),lobby=new Lobby(store),server=createServer(),sockets:WebSocket[]=[];
  lobby.attach(server);
  server.listen(0,'127.0.0.1');await once(server,'listening');
  const port=(server.address() as {port:number}).port;
  const users=await Promise.all([0,1,2,3].map(i=>store.guest('Friend '+i)));
  const ids=users.map(u=>u.profile.id);
  try{
    const c=await Promise.all(users.map(async u=>{
      const ws=new WebSocket('ws://127.0.0.1:'+port+'/ws');sockets.push(ws);
      const inbox:any[]=[];ws.on('message',raw=>inbox.push(JSON.parse(raw.toString())));
      const send=(msg:object)=>ws.send(JSON.stringify(msg));
      const wait=async(type:string,predicate=(d:any)=>true)=>{
        for(let i=0;i<200;i++){
          const idx=inbox.findIndex(m=>m.type===type&&predicate(m.data));
          if(idx>=0)return inbox.splice(idx,1)[0].data;
          await pause(15);
        }throw Error('timeout '+type+' '+JSON.stringify(inbox).slice(0,600));
      };
      await once(ws,'open');await wait('hello');send({type:'auth',token:u.token,rulesVersion:RULES_VERSION});await wait('authenticated');
      send({type:'presence',available:true});await wait('party');
      return {ws,inbox,send,wait};
    }));
    c[0].send({type:'direct_send',target:ids[1],text:'no friendship'});
    assert.equal((await c[0].wait('direct_error')).code,'FRIEND_REQUIRED');
    c[0].send({type:'party',action:'invite',target:ids[1]});
    await c[0].wait('party',d=>d.status==='FRIEND_REQUIRED');
    for(const n of [1,2]){
      c[0].send({type:'social',action:'add',name:users[n].profile.name,target:ids[n]});
      await c[0].wait('social',d=>d.status==='OK');
      const request=await c[n].wait('notification',d=>d.kind==='friend_request');
      assert.equal(request.target,ids[0]);
      c[n].send({type:'notification_read',id:request.id});
      await c[n].wait('notifications',d=>d.items.some((x:any)=>x.id===request.id&&x.read));
      c[n].send({type:'social',action:'add',name:users[0].profile.name,target:ids[0]});
      await c[n].wait('social',d=>d.friends.some((p:any)=>p.id===ids[0]));
    }
    c[0].send({type:'note',target:ids[1],note:'С работы'});
    const noted=await c[0].wait('social',d=>d.status==='NOTE_SAVED');
    assert.equal(noted.friends.find((p:any)=>p.id===ids[1]).note,'С работы');
    c[1].send({type:'social'});
    assert.equal((await c[1].wait('social')).friends[0].note,'');
    await pause(850);
    c[0].send({type:'direct_send',target:ids[1],text:'Привет!',sender:ids[2]});
    const message=(await c[0].wait('direct_message')).message;
    assert.equal(message.sender,ids[0]);
    assert.deepEqual((await c[1].wait('direct_message')).message,message);
    assert.equal((await c[1].wait('notification',d=>d.kind==='direct_message')).target,ids[0]);
    assert(!c[2].inbox.some(m=>m.type==='direct_message'));
    c[1].send({type:'direct_history',target:ids[0]});
    assert.deepEqual((await c[1].wait('direct_history')).messages,[message]);
    for(const n of [1,2]){
      c[0].send({type:'party',action:'invite',target:ids[n]});
      await c[n].wait('party',d=>d.invite?.id===ids[0]);
      assert.equal((await c[n].wait('notification',d=>d.kind==='party_invite')).target,ids[0]);
      c[n].send({type:'party',action:'accept',target:ids[0]});
      await c[0].wait('party',d=>d.members.length===n+1);
    }
    c[1].send({type:'join'});assert.equal((await c[1].wait('error')).code,'PARTY_LEADER');
    c[0].send({type:'join'});
    await Promise.all(c.slice(0,3).map(p=>p.wait('queue',q=>q?.found===3)));
    c[2].send({type:'cancel'});
    await Promise.all(c.slice(0,3).map(p=>{p.send({type:'sync'});return p.wait('queue',q=>q===null)}));
    c[0].send({type:'join'});await c[0].wait('queue',q=>q?.found===3);
    c[3].send({type:'join'});
    const matches=await Promise.all(c.map(p=>p.wait('match')));
    assert(matches.every(m=>m.id===matches[0].id&&m.players.every((p:any)=>!p.bot)));
    c[0].send({type:'social',action:'remove',name:users[1].profile.name,target:ids[1]});
    await c[0].wait('social',d=>d.status==='OK'&&!d.friends.some((p:any)=>p.id===ids[1]));
    c[1].send({type:'direct_history',target:ids[0]});
    await c[1].wait('direct_error',d=>d.code==='FRIEND_REQUIRED');
  }finally{for(const ws of sockets)ws.terminate();lobby.close();await new Promise<void>(r=>server.close(()=>r()));}
});
