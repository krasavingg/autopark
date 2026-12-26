import test from 'node:test';
import assert from 'node:assert/strict';
import {MemoryStore,nickname} from '../src/store';
import {mergeCareer,emptyCareer,legendEarned,allowedStyles} from '../src/career';
import {rate} from '../src/game/rating';

test('profanity, obfuscation, legacy masking and mandatory rename notification',async()=>{
  for(const name of ['кака','хуесос','хуй','Х у Й','xуeсос','п.i.z.d.а','пидор','f.u.c.k','ＦＵＣＫ'])assert.equal(nickname(name),null,name);
  for(const name of ['Барс','Тайфун','Yulia','degrando','Т-90_17','Командир77','Пехота'])assert.equal(nickname(name),name);
  const store=new MemoryStore(),u=await store.guest('Legitimate');
  const raw=store.players.get(u.profile.id)!;raw.name='хуесос';raw.rating=1234;
  const leaderboard=await store.leaderboard();
  assert.equal(leaderboard[0].renameRequired,true);
  assert.match(leaderboard[0].name,/^Командир-[a-f0-9]{8}$/);
  const auth=await store.authenticate(u.token);
  assert.equal(auth?.name,leaderboard[0].name);
  await store.authenticate(u.token);
  assert.equal((await store.notices(raw.id)).items.filter(n=>n.target==='nickname-policy-v1').length,1);
  assert.equal(await store.rename(raw.id,auth!.name,'хуй'),null);
  const renamed=await store.rename(raw.id,auth!.name,'Сталь');
  assert.equal(renamed?.rating,1234);assert.equal(renamed?.name,'Сталь');
  assert.equal((await store.authenticate(u.token))?.renameRequired,undefined);
});

test('server tracks ranked goals once, saves preferences and unlocks; rejects counterfeit ranked counts',async()=>{
  const store=new MemoryStore(),u=await store.guest('Tester');
  const id=u.profile.id;
  const first=await store.syncCareer(id,{models:{5:{rounds:20,legend:true}},ranked_goals:{rank_wins:999,rank_lv6:999},active_legend_goal:[5,1]},0);
  assert.equal(first.data.models[5].legend,false);assert.equal(first.ranked.rank_wins,undefined);
  assert.deepEqual(first.data.active_legend_goal,[5,1]);
  const standings=rate([{...u.profile,place:1,bot:false,hp:50},{id:'bot',name:'bot',rating:1000,place:2,bot:true,hp:0}]);
  for(let i=0;i<5;i++){
    const m={id:'match-'+i,createdAt:1,finishedAt:2,rounds:8,standings,career:{[id]:{rank_lv6:true}}};
    await store.complete(m);await store.complete(m);
  }
  const career=await store.career(id);
  assert.equal(career.ranked.rank_wins,5);assert.equal(career.ranked.rank_lv6,5);
  assert(legendEarned(career,5));assert.equal(allowedStyles(career,[0,0,0,0,0,20])?.[5],20);
  const equipped=await store.syncCareer(id,{models:{5:{legend:true,rounds:1}},active_legend_goal:[11,0]},first.revision);
  assert.equal(equipped.data.models[5].rounds,20);assert.equal(equipped.data.models[5].legend,true);
  const stale=await store.syncCareer(id,{models:{5:{legend:false,rounds:2}},active_legend_goal:[5,0]},0);
  assert.equal(stale.data.models[5].legend,true);assert.deepEqual(stale.data.active_legend_goal,[11,0]);
  const other=await store.guest('Other');assert.deepEqual((await store.career(other.profile.id)).ranked,{});
});
test('existing skin and statistics migrate only once',()=>{
  let state=mergeCareer(emptyCareer(true),{models:{5:{rounds:20,kills:12,wins:8,legend:true}},ranked_goals:{rank_wins:2}},0);
  assert(legendEarned(state,5));assert.equal(state.data.models[5].legend,true);
  state=mergeCareer(state,{ranked_goals:{rank_wins:100}},state.revision);
  assert.equal(state.ranked.rank_wins,2);assert.equal(state.legacyAllowed,false);
});
