// Fixed-seed four-way tournaments. Rotate seats and the side acting first.
// Run from the repository root with node tests/balance.cjs [matches] [seed] [live|off|tiered|every3|every4].
const fs=require('node:fs'),assert=require('node:assert/strict');
const read=name=>fs.readFileSync('src/'+name+'.js','utf8');
const models=read('game').split('function bindShopCard')[0];
const count=Number(process.argv[2]||120);
const math=Object.create(Math);
const initialSeed=Number(process.argv[3]||127);
let seed=initialSeed;
function resetMatch(n){seed=(initialSeed+Math.imul(n,0x9e3779b9))>>>0}
math.random=()=>((seed=(Math.imul(seed,1664525)+1013904223)>>>0)/4294967296);
// The comparison policies only replace the streak payout in this simulation.
const variants={
  off:()=>0,
  tiered:wins=>Math.min(3,Math.floor(wins/2)),
  every3:wins=>Number(wins>0&&wins%3===0),
  every4:wins=>Number(wins>0&&wins%4===0)
};
const variant=process.argv[4]||'live';
assert(variant==='live'||Object.hasOwn(variants,variant));
const run=new Function('Math','assert','count','resetMatch','override',[
  models,read('economy'),read('match'), 'if(override)winStreakBonus=override;',
  simulate.toString(),'simulate()'
].join('\n'));
console.log({variant,initialSeed});
run(math,assert,count,resetMatch,variants[variant]);

function simulate(){
  const stats=PLANS.map(plan=>({core:plan.slice(0,4).join('/'),first:0,battles:0,wins:0,round12:0,
    level:0,stars:0,pair3:0,damage:0,artillery:0}));
  const lengths=[];
  const opening=[0,0,0],champions=[0,0,0];
  for(let n=0;n<count;n++){
    resetMatch(n);
    const start=[0,0,0,0];
    const bag=PLANS.map((_,i)=>i);
    const bots=PLANS.map((_,i)=>createBot(i,bag.splice(Math.floor(Math.random()*bag.length),1)[0]));
    let live=[0,1,2,3],ghost=-1;
    const hp=live.map(()=>HQ_MAX),teams=[];
    for(let round=1;round<=80;round++){
      const stock=stockFor(live.flatMap(i=>bots[i].units));
      const pivot=(round-1)%live.length;
      for(const i of [...live.slice(pivot),...live.slice(0,pivot)]){
        const bot=bots[i],team=teams[i]=botSquad(bot,round,hp[i],stock);
        assert(bot.coins>=0&&team.length>0&&team.length<=bot.level&&bot.units.length<=bot.level+8);
        assert.equal(new Set(team.map(u=>u.pos)).size,team.length);
        if(round===12){
          const x=stats[bot.style];
          x.round12++;x.level+=bot.level;x.stars+=team.reduce((v,u)=>v+u.star,0);
          x.pair3+=Number(team.filter(u=>u.star===3&&DB[u.id].role==='artillery').length>=2);
        }
      }
      const held=live.flatMap(i=>bots[i].units);
      for(const d of roster){
        const used=held.reduce((n,u)=>n+(u.id===d.id?COPIES[u.star]:0),0);
        assert.equal(stock[d.id]+used,POOL_SIZE[d.cost]);
      }
      const pairs=live.length===2?[live]:ROTATION[(round-1)%3];
      for(const [a,b] of pairs){
        const fight=makeBattle(teams[a].map(u=>({...u,pos:29-u.pos})),teams[b]);
        while(!fight.done)stepBattle(fight);
        for(const [team,i] of [a,b].entries()){
          if(i===ghost)continue;
          const x=stats[bots[i].style];
          bots[i].draw=fight.draw;bots[i].won=!fight.draw&&fight.win===(team===0);
          if(round<=2&&!fight.draw)start[i]+=bots[i].won?1:-1;
          if(!fight.draw&&!bots[i].won)hp[i]=Math.max(0,hp[i]-aliveUnits(fight,1-team).reduce((v,u)=>v+u.star,0));
          if(a===ghost||b===ghost)continue;
          x.battles++;x.wins+=Number(bots[i].won);
          for(const u of fight.fighters.filter(u=>u.team===team)){
            x.damage+=u.damageDone;
            if(u.role==='artillery')x.artillery+=u.damageDone;
          }
        }
      }
      live=live.filter(i=>hp[i]>0);
      if(live.length===3)ghost=hp.indexOf(0);
      if(live.length===1){
        const winner=live[0];
        for(let i=0;i<4;i++){
          const group=start[i]===2?2:start[i]===-2?0:1;
          opening[group]++;
          if(i===winner)champions[group]++;
        }
        stats[bots[winner].style].first++;lengths.push(round);break;
      }
    }
  }
  assert.equal(lengths.length,count);
  lengths.sort((a,b)=>a-b);
  console.log({matches:count,min:lengths[0],median:lengths[Math.floor(count/2)],max:lengths.at(-1)});
  const pct=(n,total)=>total?(n*100/total).toFixed(1)+'%':'—';
  console.table(['two losses','other','two wins'].map((start,i)=>({
    start,players:opening[i],champions:champions[i],first:pct(champions[i],opening[i])
  })));
  console.table(stats.map(x=>({core:x.core,first:pct(x.first,count),battle:pct(x.wins,x.battles),
    artDamage:pct(x.artillery,x.damage),level12:(x.level/x.round12).toFixed(1),stars12:(x.stars/x.round12).toFixed(1),two3StarGuns12:x.pair3})));
}
