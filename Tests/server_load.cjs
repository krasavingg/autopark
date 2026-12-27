// Run after server build. Real match ticks and lobby serialization, memory sinks only.
const {Lobby}=require('../server/dist/src/lobby');
const {Match}=require('../server/dist/src/game/match');
const {MemoryStore}=require('../server/dist/src/store');
const rooms=Number(process.argv[2]||100);
function run(frames,count){
  let bytes=0,packets=0;
  const lobby=new Lobby(new MemoryStore());
  lobby.sampleAt=Infinity;
  const ws={readyState:1,bufferedAmount:0,send(data){bytes+=Buffer.byteLength(data);packets++}};
  for(let r=0;r<count;r++){
    const people=Array.from({length:4},(_,i)=>({id:r+'-'+i,name:'Командир '+i,rating:1000,bot:false,styles:Array(36).fill(0)}));
    const m=new Match(people,0,r+1);
    for(const p of m.players){
      for(let i=0;i<8;i++)p.slots[i]={i:i%6,star:2};
      lobby.memberships.set(p.id,m.id);
      lobby.peers.set(p.id,{ws,frames,profile:p});
    }
    m.tick(m.deadline);
    lobby.matches.set(m.id,{match:m,reactionAt:Infinity});
  }
  const times=[];
  for(let tick=1;tick<=100;tick++){
    const start=performance.now();
    lobby.tick(30000+tick*100);
    times.push(performance.now()-start);
  }
  times.sort((a,b)=>a-b);
  return {frames,players:count*4,packets,bytes,p50:times[49],p95:times[94],max:times[99]};
}
run(false,5);run(true,5);
for(const frames of [false,true])console.log(JSON.stringify(run(frames,rooms)));
