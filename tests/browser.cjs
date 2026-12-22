// Optional real browser checks. Run from the repository root with Playwright available.
const {chromium}=require("playwright"),assert=require('node:assert/strict');
(async()=>{
const browser=await chromium.launch({executablePath:process.env.CHROMIUM,args:['--no-sandbox']});
try {
const p=await browser.newPage({viewport:{width:390,height:844},hasTouch:true,isMobile:true});
p.setDefaultTimeout(12000);
let issues=[];
p.on('pageerror',e=>issues.push(e.message));
p.on('request',req=>{if(req.url().startsWith('http'))issues.push('external request')});
const click=s=>p.locator(s).first().tap();
await p.addInitScript(()=>{
 window.clips=[];
 const start=AudioBufferSourceNode.prototype.start;
 AudioBufferSourceNode.prototype.start=function(...args){window.clips.push([this.buffer.duration,this.loop]);return start.apply(this,args)};
});
await p.goto(require('node:url').pathToFileURL('tank-autobattler.html').href);
await click('#newBtn');
await p.waitForFunction(()=>Object.keys(buffers).length===4&&audioCtx.state==='running');
assert.equal(await p.textContent('#clockLabel'),'30 с');
await click('#game [data-audio=music]');await p.waitForTimeout(300);
assert(await p.evaluate(()=>musicGain.gain.value<.001&&fxGain.gain.value>.3));
await click('#game [data-audio=music]');
await click('[data-buy="0"]');await click('#bench button');await click('.cell.ally:nth-child(18)');
await click('[data-buy="1"]');await click('#bench button');await click('.cell.ally:nth-child(17)');
await click('#fightBtn');
await p.waitForFunction(()=>battle?.strikeStarted!=null);
await p.waitForFunction(()=>traces.some(e=>e.kind==='hq-shot'&&e.hit));
await p.waitForFunction(()=>s.phase==='result');
let audio=await p.evaluate(()=>window.clips);
for(const expected of [40,.84,1.22,1.46])assert(audio.some(a=>Math.abs(a[0]-expected)<.09),'missing '+expected);
assert(audio[0][1]);await click('.modal .primary');
await click('#skipTutorial');assert.equal(await p.textContent('#clockLabel'),'33 с');
await click('#game [data-audio=sound]');await click('#menuBtn');await p.reload();
assert.equal(await p.getAttribute('#menu [data-audio=sound]','aria-pressed'),'false');
await click('#friendsBtn');await click('.modal-actions button');await click('#rankedBtn');await click('.modal-actions button:last-child');await click('#continueBtn');
await click('#closeShopBtn');await click('#enemyBtn');await click('.enemy-chip');await click('#closeSheet');
await click('#synergyBtn');await click('#closeSheet');await click('#helpBtn');await click('.modal-actions button');
await click('#fightBtn');await click('#skipBattle');assert.equal(await p.evaluate('s.phase'),'result');
for(const [width,height] of [[320,568],[360,640],[375,667],[390,844],[430,932],[1280,800]]){
  await p.setViewportSize({width,height});
  for(const action of ['showMenu()','startNew(true)','startNew(false)','setShopOpen(false);s.board[4]=makeUnit("t55");s.bench[0]=makeUnit("type63");clickSlot("bench",0)']){
    await p.evaluate(action);await p.waitForTimeout(225);
    const bad=await p.evaluate(()=>[...document.querySelectorAll('main, .stat, .stage, #bench, .menu-buttons, .shop-card, .prep-actions, button')].filter(e=>{
      const r=e.getBoundingClientRect();
      if(!r.width)return false;
      return r.bottom>innerHeight+1||r.top< -1||r.left< -1||r.right>innerWidth+1||e.scrollWidth>e.clientWidth+3;
    }).map(e=>[e.id||e.className,e.scrollWidth,e.clientWidth]));
    if(bad.length)issues.push([width,action,bad]);
  }
}
assert.deepEqual(issues,[]);
console.log('PASS mobile tutorial, HQ hits, audio playback and preferences, panels, skip, six viewport sizes');
}finally{await browser.close()}})();
