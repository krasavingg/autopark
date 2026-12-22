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
assert.equal(await p.locator('#speedBtn').count(),0);
assert.equal(await p.locator('#fields .commander').count(),4);
assert.equal(await p.evaluate('s.speed'),1);
await click('[data-seat="3"]');
assert.equal(await p.evaluate('viewIndex'),1);
await p.waitForFunction(()=>fields.every(b=>b.time>0));
await click('#journalBtn');await click('.modal-actions button');
await click('[data-field="0"]');
await p.waitForFunction(()=>battle?.strikeStarted!=null,null,{timeout:42000});
await p.waitForFunction(()=>traces.some(e=>e.kind==='hq-shot'&&e.hit));
await p.waitForFunction(()=>s.phase==='result');
let audio=await p.evaluate(()=>window.clips);
for(const expected of [72,.84,1.22,1.46])assert(audio.some(a=>Math.abs(a[0]-expected)<.09),'missing '+expected);
assert(audio[0][1]);await click('.modal .primary');
await click('#skipTutorial');assert.equal(await p.textContent('#clockLabel'),'33 с');
await click('#game [data-audio=sound]');await click('#menuBtn');await p.reload();
assert.equal(await p.getAttribute('#menu [data-audio=sound]','aria-pressed'),'false');
await click('#friendsBtn');await click('.modal-actions button');await click('#rankedBtn');await click('.modal-actions button:last-child');await click('#rulesBtn');await click('.modal-actions button:last-child');
assert.equal(await p.locator('[data-preview]').count(),18);
for(const model of await p.evaluate('roster.map(d=>d.id)')){
  await click('[data-preview="'+model+'"]');
  await p.waitForFunction(()=>document.querySelector('#sampleFx').getContext('2d').getImageData(0,0,640,480).data.some(n=>n>0));
  await click('.modal-actions button');
}
await click('.modal-actions button:last-child');
await click('#continueBtn');await click('#shopStatus');
await click('.stock summary');assert.equal(await p.locator('[data-stock]').count(),18);
await click('.modal-actions button');
assert.equal(await p.locator('[data-preview]').count(),18);await click('.modal-actions button:last-child');
await click('[data-field="1"]');await click('#backToField');
await click('#closeShopBtn');await click('#enemyBtn');await click('.enemy-chip');await click('#closeSheet');
await click('#synergyBtn');await click('#closeSheet');await click('#helpBtn');await p.selectOption('#playbackRate','0.5');
assert.equal(await p.evaluate('s.speed'),.5);await click('.modal-actions button');
await click('#fightBtn');await click('#skipBattle');
assert.equal(await p.evaluate('s.phase'),'battle');
assert.equal(await p.evaluate('viewIndex'),0);
assert(await p.locator('#skipBattle').isDisabled());
assert.equal(await p.evaluate('s.history.length'),1);
await click('[data-field="1"]');await click('[data-field="0"]');
assert.equal(await p.evaluate('viewIndex'),0);await click('[data-field="1"]');
await click('#skipBattle');assert.equal(await p.evaluate('s.phase'),'result');
assert.equal(await p.evaluate('s.table.log.length'),2);
for(const [width,height] of [[320,568],[360,640],[375,667],[390,844],[430,932],[1280,800]]){
  await p.setViewportSize({width,height});
  await p.evaluate(()=>{
    startNew(false);s.shop=['m48','isu','t72','bradley','abrams'];s.bench[0]=makeUnit('t55');render();
  });
  assert.deepEqual(await p.locator('.rarity').allTextContents(),['Обычный','Необычный','Редкий','Эпический','Легендарный']);
  await click('.bench-slot');await click('.cell.ally');
  assert(await p.locator('#shopPanel').isVisible());
  assert.equal(await p.evaluate('s.board[0].id'),'t55');
  const seats=await p.locator('#fields .commander').count();
  assert.equal(seats,4);
  await click('[data-seat="2"]');assert.equal(await p.evaluate('viewIndex'),1);
  await click('[data-seat="0"]');assert.equal(await p.evaluate('viewIndex'),0);
  await p.evaluate('s.table.hp[1]=0;prepareTable();render()');
  assert(await p.locator('[data-seat="1"]').isDisabled());
  assert((await p.textContent('[data-seat="1"]')).includes('Выбыл'));
  for(const action of ['showMenu()','startNew(true)','startNew(false)','watchField(1)','watchField(0)','setShopOpen(false);s.board[4]=makeUnit("t55");s.bench[0]=makeUnit("type63");clickSlot("bench",0)']){
    await p.evaluate(action);await p.waitForTimeout(225);
    const bad=await p.evaluate(()=>[...document.querySelectorAll('main, .stat, .stage, #bench, .menu-buttons, .shop-card, .prep-actions, button')].filter(e=>{
      const r=e.getBoundingClientRect();
      if(!r.width)return false;
      return r.bottom>innerHeight+1||r.top< -1||r.left< -1||r.right>innerWidth+1||e.scrollWidth>e.clientWidth+3;
    }).map(e=>[e.id||e.className,e.scrollWidth,e.clientWidth]));
    if(bad.length)issues.push([width,action,bad]);
    if(await p.locator('#fields').isVisible()){
      assert(await p.evaluate(()=>[...document.querySelectorAll('.commander')].every(el=>{
        const r=el.getBoundingClientRect();
        return r.right<=document.querySelector('.cell.ally').getBoundingClientRect().left+1&&
          el.contains(document.elementFromPoint(r.x+r.width/2,r.y+r.height/2));
      })),width+' '+action);
    }
    if(await p.locator('#shopPanel').isVisible()){
      const blocked=await p.evaluate(()=>{
        const cells=[...document.querySelectorAll('.cell.ally,.bench-slot')];
        if(cells.length!==23)return 'incorrect size';
        return cells.filter(el=>{
          const r=el.getBoundingClientRect();
          return r.height<27||!el.contains(document.elementFromPoint(r.x+r.width/2,r.y+r.height/2));
        }).map(el=>el.getAttribute('aria-label'));
      });
      if(blocked.length)issues.push([width,action,blocked]);
    }
  }
}
// Verify the third win breakdown at the smallest supported size.
await p.setViewportSize({width:320,height:568});
await p.evaluate(()=>{
  startNew(false);s.winStreak=2;s.board[2]=makeUnit('t55');s.enemy=[];
  startBattle();skipBattle();watchField(1);skipBattle();
});
assert.equal(await p.textContent('.reward-item strong'),'+7');
assert.match(await p.textContent('.reward-breakdown'),/Побед подряд · 3\+1 ◈/);
await click('.modal .primary');
assert.equal(await p.evaluate('s.winStreak'),3);
assert.deepEqual(issues,[]);
console.log('PASS mobile tutorial, HQ hits, audio playback and preferences, panels, previews, concurrent battles, skip, six viewport sizes');
}finally{await browser.close()}})();
