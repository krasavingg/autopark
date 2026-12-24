import test from 'node:test';
import assert from 'node:assert/strict';
import {MemoryStore} from '../src/store';

test('provisional players appear after established players, rank agrees with top 50',async()=>{
  const store=new MemoryStore();
  const players=await Promise.all(Array.from({length:55},(_,n)=>store.guest('Commander '+n)));
  const ids=players.map(p=>p.profile.id);
  const a=store.players.get(ids[0])!,b=store.players.get(ids[1])!,c=store.players.get(ids[2])!;
  // A defeated established player must outrank a provisional 1000-point profile.
  a.games=1;a.rating=960;b.games=4;b.rating=1200;c.games=2;c.rating=960;
  const top=await store.leaderboard();
  assert.equal(top.length,50);
  assert.deepEqual(top.slice(0,3).map(p=>p.id),[b.id,...[a.id,c.id].sort()]);
  assert(top.slice(3).every(p=>p.games===0&&p.rating===1000));
  const tail=ids.slice(3).sort();
  assert.deepEqual(top.slice(3).map(p=>p.id),tail.slice(0,47));
  for(let i=0;i<top.length;i++)assert.equal((await store.rank(top[i].id))?.place,i+1);
  assert.equal((await store.rank(tail.at(-1)!))?.place,55);
  assert.equal(await store.rank('missing'),null);
  const rookie=store.players.get(tail.at(-1)!)!;
  rookie.games=1;rookie.rating=990;
  assert.equal((await store.rank(rookie.id))?.place,2);
  assert.equal((await store.leaderboard())[1].id,rookie.id);
});
