// Run after building server: node Tests/ranked_recovery.cjs
// Feed real Match snapshots through a local socket with controlled gaps.
const {WebSocketServer}=require('../server/node_modules/ws');
const {Match,botsFor}=require('../server/dist/src/game/match');
const {RULES_VERSION}=require('../server/dist/src/game/catalog');
const {spawn}=require('node:child_process');
const {mkdtempSync,rmSync}=require('node:fs');
const {join}=require('node:path');
const {tmpdir}=require('node:os');
const player={id:'test',name:'Tester',bot:false,rating:1000,games:0,wins:0};
const m=new Match([player,...botsFor([player])],0,123);
let now=m.deadline;
m.tick(now);
while(m.battles.some(b=>b.result===null))m.tick(now+=100);
const battle=m.view(player.id,Math.max(...m.strikeUntil)-1);
while(m.phase==='battle')m.tick(now+=100);
const result=m.view(player.id,m.deadline-1);
m.tick(m.deadline);
const prep=m.view(player.id,m.deadline-1);
const server=new WebSocketServer({host:'127.0.0.1',port:0});
let connections=0,requests=0;
server.on('connection',socket=>{
  const number=++connections;
  const send=(type,data)=>socket.send(JSON.stringify({type,data}));
  send('hello',{rulesVersion:RULES_VERSION});
  socket.on('message',raw=>{
    const {type}=JSON.parse(raw);
    if(type==='auth'){
      send('authenticated',player);
      send('match',number===1?battle:prep);
    }
    if(type==='sync'){
      requests++;
      // Recover the missing result, then silently drop the next reply.
      // After reconnect the expired preparation leads to a missing room.
      if(number===1&&requests===1)send('match',result);
      if(number===2)send('queue',null);
    }
  });
});
server.on('listening',()=>{
  const home=mkdtempSync(join(tmpdir(),'tank-ranked-'));
  const child=spawn('godot',['--headless','--path','Tankobattler','--script','../Tests/ranked_recovery.gd'],{
    cwd:join(__dirname,'..'),stdio:'inherit',timeout:25000,
    env:{...process.env,XDG_DATA_HOME:home,TANK_API_URL:'http://127.0.0.1:'+server.address().port}
  });
  child.on('exit',code=>{
    server.close();
    rmSync(home,{recursive:true,force:true});
    console.log({connections,requests});
    process.exitCode=code===0&&connections===2&&requests===3?0:1;
  });
});
