import test from 'node:test';
import assert from 'node:assert/strict';
import {randomUUID} from 'node:crypto';
import {MemoryStore} from '../src/store';

test('leaderboard is limited to 50 completed players, sorted with stable ties, and exposes personal rank', async()=>{
  const store=new MemoryStore();
  const users=await Promise.all(Array.from({length:56},(_,i)=>store.guest('Commander '+i)));
  // Seed the same persisted fields as completed matches.
  for(let i=0;i<55;i++){
    const p=store.players.get(users[i].profile.id)!;
    p.games=1;p.rating=2000-Math.floor(i/2);p.wins=i%2;
  }
  const expected=[...store.players.values()].filter(p=>p.games>0)
    .sort((a,b)=>b.rating-a.rating||(a.id<b.id?-1:1));
  const top=await store.leaderboard();
  assert.equal(top.length,50);
  assert.deepEqual(top,expected.slice(0,50));
  assert.equal((await store.rank(expected[0].id))?.place,1);
  assert.equal((await store.rank(expected[49].id))?.place,50);
  assert.equal((await store.rank(expected[54].id))?.place,55);
  assert.equal((await store.rank(users[55].profile.id))?.place,null);
  assert.equal(await store.rank('unknown'),null);
  const newcomer=users[55].profile;
  const now=Date.now();
  await store.complete({id:randomUUID(),createdAt:now,finishedAt:now,rounds:1,
    standings:[{...newcomer,bot:false,place:1,hp:50,delta:2000},{id:'bot',name:'Bot',rating:1000,bot:true,place:2,hp:0,delta:0}]});
  assert.equal((await store.rank(newcomer.id))?.place,1);
  assert.equal((await store.leaderboard())[0].id,newcomer.id);
  assert.equal((await store.leaderboard()).some(p=>p.id==='bot'),false);
});
