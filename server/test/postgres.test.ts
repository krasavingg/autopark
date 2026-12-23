import test from 'node:test';
import assert from 'node:assert/strict';
import {randomUUID} from 'node:crypto';
import {PgStore} from '../src/store';
import {rate} from '../src/game/rating';
const url=process.env.TEST_DATABASE_URL;
test('PostgreSQL migration, token lookup, history and idempotent finalization', {skip:!url},async()=>{
  // Run only against a disposable test database, never the live database.
  const store=new PgStore(url!);await store.init();
  try{
    const users=await Promise.all([0,1,2,3].map(i=>store.guest('PG test '+i)));
    const standings=rate(users.map((u,i)=>({...u.profile,bot:false,place:i+1,hp:50-i})));
    const now=Date.now(),m={id:randomUUID(),createdAt:now,finishedAt:now+1000,rounds:5,standings};
    await store.complete(m);await store.complete(m);
    const p=await store.authenticate(users[0].token);
    assert.equal(p?.games,1);assert.equal(p?.rating,1000+standings[0].delta);
    assert.equal((await store.history(users[0].profile.id)).length,1);
  }finally{await store.close();}
});
