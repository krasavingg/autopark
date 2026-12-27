// Run after building server: node Tests/fronts.cjs [samples per pairing] [seed]
const {C,RNG}=require('../server/dist/src/game/catalog');
const {Battle}=require('../server/dist/src/game/battle');
const {Match,price}=require('../server/dist/src/game/match');
const ok=require('node:assert/strict');
const samples=Number(process.argv[2]||50),rng=new RNG(Number(process.argv[3]||177));
const roster=C.roster, factions=Object.keys(C.NATIONS), sets=new Map(),casts=new Set();
const players=[0,1,2,3].map(i=>({id:String(i),name:'Seat'+i,bot:i!==0,rating:1000}));
for(let i=0;i<36;i++)for(let star=1;star<=3;star++)ok.equal(price({i,star}),roster[i].cost+2*(star-1));
for(let seed=0;seed<500;seed++){
 const m=new Match(players,0,seed),active=m.armies.slice().sort(),stock=m.stock();
 sets.set(active.join('/'),active.map(a=>factions.indexOf(a)));
 ok.equal(active.length,3);
 ok.deepEqual(m.view('0',0).armies,m.armies);
 const count=[0,0,0,0,0,0];
 for(const [i,u] of roster.entries()){
  if(active.includes(u.nation))count[u.cost]++;
  else ok.equal(stock[i],0);
 }
 ok.deepEqual(count,[0,6,3,3,3,3]);
 for(const p of m.players)for(const i of p.shop.concat(p.slots.filter(Boolean).map(u=>u.i)))if(i>=0)ok(active.includes(roster[i].nation));
}
ok.equal(sets.size,20);
function shuffle(a){for(let i=a.length-1;i>0;i--){let j=rng.int(i+1);[a[i],a[j]]=[a[j],a[i]]}return a}
const scores={};
function pair(a,b,c){
 const mode=c==null?'6':'4+2',label=mode+':'+factions[a]+'-'+factions[b];
 const rec=scores[label]??=[0,0];
 for(let k=0;k<samples;k++){
  const pos=shuffle([...Array(15).keys()]),mix=c==null?[]:shuffle([0,1,2,3,4,5]).slice(0,2);
  const stars=pos.map(()=>1+rng.int(2));
  function board(x){let slots=Array(15).fill(null);for(let j=0;j<6;j++)slots[pos[j]]={i:6*(mix.includes(j)?c:x)+j,star:stars[j]};return slots}
  const seed=rng.int(2**32),orders=shuffle([0,1,2,3,4,5,6,7,8]).slice(0,k%4);
  for(const flip of [false,true]){
   const f=new Battle(new RNG(seed),board(flip?b:a),board(flip?a:b));
   for(const i of [0,1])f.doctrines(i,orders);
   while(f.result===null){f.step();for(const fx of f.casts)casts.add(fx.id);ok(f.tick<=350)}
   ok(f.units.every(u=>Number.isFinite(u.hp)&&u.hp>=0));
   rec[0]+=f.result===0 ? 0.5 : ((f.result>0)!==flip?1:0);rec[1]++;
  }
 }
}
for(let a=0;a<6;a++)for(let b=a+1;b<6;b++)pair(a,b);
for(const set of sets.values())for(const c of set)pair(...set.filter(x=>x!==c),c);
ok.equal(casts.size,36);
for(const mode of ['6','4+2']){
 const totals=Object.fromEntries(factions.map(a=>[a,[0,0]]));
 for(const [key,[w,n]] of Object.entries(scores))if(key.startsWith(mode+':')){
  let [a,b]=key.split(':')[1].split('-');totals[a][0]+=w;totals[b][0]+=n-w;totals[a][1]+=n;totals[b][1]+=n;
  console.log(key,(100*w/n).toFixed(1));
 }
 console.log(mode,JSON.stringify(Object.fromEntries(factions.map(a=>[a,+(100*totals[a][0]/totals[a][1]).toFixed(2)]))));
}
console.log('battles',samples*150,'armies',sets.size,'casts',casts.size);
// Real bot economies through to elimination. Each draft plays ten times.
const counts=new Map();
let rounds=0,cap=0;
for(let seed=10000;counts.size<20||Math.min(...counts.values())<10;seed++){
 ok(seed<20000);
 const m=new Match(players.map(p=>({...p,bot:true})),0,seed);
 const key=m.armies.slice().sort().join('/');
 if(counts.get(key)===10)continue;
 counts.set(key,(counts.get(key)||0)+1);
 let now=0;
 while(m.phase!=='end'){
  if(m.phase==='prep'){
   for(const [i,n] of m.stock().entries()){
    ok(n>=0);
    if(!m.armies.includes(roster[i].nation))ok.equal(n,0);
   }
   rounds++;
  }
  now=m.phase==='battle'?now+500:m.deadline;
  m.tick(now);ok(now<15000000);
 }
 if(m.turn===100)cap++;
}
console.log('bot games', [...counts.values()].reduce((a,b)=>a+b),'rounds',rounds,'turn cap',cap);
// Endgame: full faction + identical support pair from the third army.
// Each pairing uses its own role-based layout and equal upgrade budgets.
const late=Object.fromEntries(factions.map(k=>[k,[0,0]]));
const layout=(x,c,pick,stars)=>{
 const row=Array(15).fill(null);
 const front=shuffle([0,1,2,3,4]),rear=shuffle([10,11,12,13,14]);
 const middle=shuffle([5,6,7,8,9]);
 for(let j=0;j<8;j++){
  const i=j<6?6*x+j:6*c+pick[j-6];
  const role=roster[i].role;
  const slots=['artillery','support'].includes(role)?rear:role==='heavy'||role==='main'?front:middle;
  row[slots.pop()??middle.pop()??rear.pop()??front.pop()]={i,star:stars[j]};
 }
 return row;
};
let fights=0;
for(const set of sets.values())for(const c of set){
 const [a,b]=set.filter(x=>x!==c);
 for(let n=0;n<Math.ceil(samples/3);n++){
  const pick=shuffle([0,1,2,3,4,5]).slice(0,2),stars=Array.from({length:8}).map(()=>1+rng.int(2));
  const A=layout(a,c,pick,stars),B=layout(b,c,pick,stars),seed=rng.int(2**32);
  for(const flip of [false,true]){
   const f=new Battle(new RNG(seed),flip?B:A,flip?A:B);
   while(f.result===null)f.step();
   const w=f.result===0 ? 0.5 : ((f.result>0)!==flip?1:0);
   late[factions[a]][0]+=w;late[factions[b]][0]+=1-w;
   late[factions[a]][1]++;late[factions[b]][1]++;fights++;
  }
 }
}
console.log('6+2',fights,JSON.stringify(Object.fromEntries(factions.map(a=>[a,+(100*late[a][0]/late[a][1]).toFixed(2)]))));
