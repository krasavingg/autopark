// Run after npm run build with node dist/test/doctrine-balance.js.
// Paired trials use identical boards and combat RNG for each intervention.
import {Battle} from '../src/game/battle';
import {RNG,Slot} from '../src/game/catalog';
const rng=new RNG(24322);
function board(){
  const slots:Slot[]=Array(23).fill(null);
  const cells=Array.from({length:15},(_,i)=>i);
  for(let j=0;j<6;j++)slots[cells.splice(rng.int(cells.length),1)[0]]={i:rng.int(18),star:1+rng.int(2)};
  return slots;
}
const score=Array(11).fill(0),changes=score.slice();
const trials=1000;
for(let i=0;i<trials;i++){
  const a=board(),b=board(),seed=rng.int(2**32);
  let base=0;
  for(let j=0;j<11;j++){
    const f=new Battle(new RNG(seed),a,b);
    if(j>0)f.doctrines(0,j===10?[0,1,2]:[j-1]);
    while(f.result===null)f.step();
    const r=Math.sign(f.result);
    if(!j)base=r;
    changes[j]+=Number(r!==base);
    score[j]+=(1+r)/2;
  }
}
console.table(score.map((n,i)=>({id:i===0?'base':i===10?'0+1+2':i-1,winPct:n*100/trials,changed:changes[i]})));
