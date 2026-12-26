import test from 'node:test';
import assert from 'node:assert/strict';
import {randomUUID} from 'node:crypto';
import {Pool} from 'pg';
import {PgStore} from '../src/store';
import {rate} from '../src/game/rating';
const url=process.env.TEST_DATABASE_URL;
test('PostgreSQL migration, token lookup, history and idempotent finalization', {skip:!url},async()=>{
  // Run only against a disposable test database, never the live database.
  const store=new PgStore(url!);await store.init();
  try{
    const users=await Promise.all([0,1,2,3].map(i=>store.guest('PG test '+i)));
    const db=new Pool({connectionString:url});
    try{
      const legacy=await store.guest('LegacyCommander'),expired=await store.guest('Expired');
      await db.query("UPDATE sessions SET expires_at=now()+interval '1 day' WHERE player_id=$1",[legacy.profile.id]);
      await db.query("UPDATE sessions SET expires_at=now()-interval '1 day' WHERE player_id=$1",[expired.profile.id]);
      await db.query("UPDATE players SET rating=1267,name='Командир',name_key='командир' WHERE id=$1",[legacy.profile.id]);
      await store.init();
      const masked=await store.profile(legacy.profile.id);
      assert.match(masked!.name,/^Командир #\d+$/);
      await store.init();
      assert.equal((await store.profile(legacy.profile.id))!.name,masked!.name);
      const persistent=await db.query("SELECT player_id FROM sessions WHERE expires_at='infinity' AND player_id IN ($1,$2)",[legacy.profile.id,users[0].profile.id]);
      assert.equal(persistent.rowCount,2);
      assert.equal(await store.authenticate(expired.token),null);
      const renamed=await store.rename(legacy.profile.id,(await store.profile(legacy.profile.id))!.name,'Ангара');
      assert.deepEqual(renamed,{...legacy.profile,name:'Ангара',rating:1267});
      assert.equal(await store.rename(legacy.profile.id,'Командир','Дубль'),null);
      assert.deepEqual(await store.authenticate(legacy.token),renamed);
      const again=await store.rename(legacy.profile.id,'Ангара','Обь');
      assert.deepEqual(again,{...renamed,name:'Обь'});
      const key=randomUUID().replaceAll('-','')+randomUUID().replaceAll('-','');
      const attempts=await Promise.all([store.guest('Повтор',key),store.guest('Повтор',key)]);
      assert.deepEqual(attempts[0],attempts[1]);
      assert.equal((await db.query("SELECT id FROM players WHERE name='Повтор'")).rowCount,1);
    }finally{await db.end();}
    const a=users[0].profile,b=users[1].profile;
    const cloud=await store.syncCareer(a.id,{xp:17,models:{5:{rounds:20}},active_legend_goal:[5,1]},0);
    assert.equal(cloud.data.xp,17);
    await store.init();
    assert.deepEqual((await store.career(a.id)).data.active_legend_goal,[5,1]);

    const alert=await store.addNotice(a.id,{kind:'system',title:'PG test',body:'Persistent notice'});
    await store.putDevice(a.id,{installation:randomUUID(),token:randomUUID(),social:true,system:false});
    await store.init();
    assert.equal((await store.notices(a.id)).items[0].id,alert.id);
    assert.equal((await store.notices(b.id)).unread,0);
    await store.readNotices(b.id,alert.id);
    assert.equal((await store.notices(a.id)).unread,1);
    await store.readNotices(a.id,alert.id);
    assert.equal((await store.notices(a.id)).unread,0);
    assert.equal((await store.devices(a.id))[0].system,false);
    assert.equal(await store.directHistory(a.id,b.id),null);
    await store.friend(a.id,b.name,false,b.id);
    await store.friend(b.id,a.name,false,a.id);
    assert(await store.setNote(a.id,b.id,'Коллега'));
    assert.equal((await store.social(a.id)).friends[0].note,'Коллега');
    assert.equal((await store.social(b.id)).friends[0].note,'');
    const dm=await store.directSend(a.id,b.id,'Привет');
    assert(dm);
    assert.deepEqual(await store.directHistory(b.id,a.id),[dm]);
    await store.init();
    assert.deepEqual(await store.directHistory(a.id,b.id),[dm]);
    await store.friend(a.id,b.name,true,b.id);
    assert.equal(await store.directHistory(a.id,b.id),null);
    const initial=await store.leaderboard();
    const before=await store.rank(users[0].profile.id);
    assert(before&&before.place!==null&&before.place>=1);
    assert(initial.some(p=>p.id===a.id&&p.games===0));
    const standings=rate(users.map((u,i)=>({...u.profile,bot:false,place:i+1,hp:50-i})));
    const now=Date.now(),m={id:randomUUID(),createdAt:now,finishedAt:now+1000,rounds:5,standings};
    await store.complete(m);await store.complete(m);
    const p=await store.authenticate(users[0].token);
    assert.equal(p?.games,1);assert.equal(p?.rating,1000+standings[0].delta);
    assert.equal((await store.history(users[0].profile.id)).length,1);
    const top=await store.leaderboard();
    assert(top.length<=50);
    // The test database contains four ranked players and provisional profiles,
    // including an unplayed legacy user with 1267 points.
    assert(top.slice(0,4).every(p=>p.games>0));
    assert(top.slice(4).every(p=>p.games===0));
    for(let i=0;i<top.length;i++)assert.equal((await store.rank(top[i].id))?.place,i+1);
    await store.acceptTerms(a.id);
    assert.equal((await store.safety(a.id)).terms,1);
    const code=await store.issueRecovery(a.id);
    const recovered=await store.recover(code);assert(recovered);
    assert.equal(await store.authenticate(users[0].token),null);
    assert.equal(recovered.profile.id,a.id);
    assert(await store.setBlock(b.id,a.id,true));
    assert(await store.blocked(a.id,b.id));
    assert(await store.report(b.id,a.id,'name',a.name));
    assert(await store.moderate((await store.pendingReports())[0].id,'mute'));
    assert((await store.safety(a.id)).muted);
    assert(await store.deleteAccount(a.id));
    assert.equal(await store.profile(a.id),null);
    assert.equal(await store.findRecovery(code),null);
    const remaining:any[]=await store.history(b.id);
    assert(remaining[0].standings.every((p:any)=>p.id!==a.id&&p.name!==a.name));
  }finally{await store.close();}
});

