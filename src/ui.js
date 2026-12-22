const icons = /* ICON_DATA */{};
function icon(name){
  const cls=['wordmark','insignia'].includes(name)?name:'icon';
  return icons[name].replace('<svg ',`<svg class="${cls}" aria-hidden="true" `).replace('#fff','currentColor');
}
const insignia=icon('insignia'),wordmark=icon('wordmark');
function showMenu(){
  if(s?.phase==='battle'){toast('Сначала завершите сражение.');return}
  stopPrepClock();save();closeModal();
  $('game').hidden=true;$('menu').hidden=false;
  const has=readSave(), ongoing=has&&has.s.phase!=='end';
  $('menu').innerHTML=`
    <div class="menu-top">${insignia}<span>V 0.7.1</span><div class="actions">${audioButtons()}</div></div>
    <h1 aria-label="Танкобатлер">${wordmark}</h1>
    <div class="subtitle">Тактический автобатлер</div>
    <div class="embers" aria-hidden="true">${Array.from({length:16},(_,i)=>`<i style="left:${(i*37)%99}%;animation-delay:-${i*.73}s;animation-duration:${4+i%5}s"></i>`).join('')}</div>
    <div class="menu-buttons">
      ${ongoing?`<button class="primary launch" id="continueBtn">${icon('cross')}Продолжить <small>Раунд ${has.s.round}</small>${icon('arrow')}</button>`:''}
      <button class="launch ${ongoing?'':'primary'}" id="newBtn">${icon('cross')}Новая операция <small>PvE</small>${icon('arrow')}</button>
      <button id="rankedBtn">${icon('trophy')}Рейтинговая игра</button>
      <button id="friendsBtn">${icon('friends')}Друзья <span class="menu-count">${profile.friends.length}</span></button>
      <button class="quiet" id="tutorialBtn">${icon('school')}Обучение</button>
      <button class="quiet" id="rulesBtn">${icon('book')}Как играть</button>
    </div>`;
  $('continueBtn')?.addEventListener('click',resume);
  $('newBtn').onclick=()=>requestNew(!has);
  $('tutorialBtn').onclick=()=>requestNew(true);
  $('rankedBtn').onclick=openRanked;
  $('friendsBtn').onclick=openFriends;$('rulesBtn').onclick=rules;
  window.scrollTo(0,0);
}
function renderStats(){
  const req=XP_REQ[s.level]||1;
  $('roundLabel').innerHTML=`${insignia}<div>Раунд ${String(s.round).padStart(2,'0')}<small>${isAsyncMode()?(s.mode==='ranked'?'Рейтинг · локально':'Дуэль'):'PvE · 4 участника'}</small></div>`;
  $('stats').innerHTML=`
    <div class="stat"><label>${icon('coin')}Монеты</label><strong class="gold">${s.coins}</strong>
      <span class="detail">+${interest()} накопл.</span><div class="bar"><i style="width:${interest()/3*100}%"></i></div></div>
    <div class="stat"><label>${icon('level')}Уровень</label><strong>${s.level}</strong>
      <span class="detail">${s.level===8?'Максимум':`${s.xp}/${req} опыта`}</span><div class="bar"><i style="width:${s.level===8?100:s.xp/req*100}%"></i></div></div>
    <div class="stat prep-clock" id="clockStat"><label>${icon('timer')}${prep()?'До боя':'Фаза'}</label>
      <strong id="clockLabel">${s.phase==='battle'?'Бой':'Итог'}</strong><span class="detail" id="clockDetail"></span>
      <div class="bar"><i id="clockBar"></i></div></div>`;
  const recent=s.history.slice(-10);
  $('rail').hidden=!recent.length;
  $('rail').innerHTML=`<span>Последние бои</span>${recent.map(r=>`<i class="${r.draw?'draw':r.win?'past':'lost'}" title="Раунд ${r.round}: ${r.draw?'ничья':r.win?'победа':'поражение'}"></i>`).join('')}`;
  updateClockUI();
}

function stockPanel(){
  if(!s.table)return '';
  const stock=tableStock(s.shop);
  return `<details class="stock"><summary>Общий пул · остатки техники</summary>
    <p>Показаны свободные копии. Из запаса вычтены взводы, резервы и ваш магазин. При обновлении непроданные карточки возвращаются в пул. Одна машина 2★ занимает 3 копии, 3★ — 9.</p>
    <div>${roster.slice().sort((a,b)=>a.cost-b.cost).map(d=>
      `<span class="t${d.cost}" data-stock="${d.id}">${d.name}<b>${stock[d.id]} / ${POOL_SIZE[d.cost]}</b></span>`).join('')}</div>
    </details>`;
}
const MARKS=[
  'M4 13L12 6L20 13M4 19L12 12L20 19',
  'M5 18L9 6M10 19L14 5M15 18L19 6',
  'M4 9H14C19 9 19 4 15 4M3 13H18C22 13 22 9 20 9M6 17H12C17 17 17 21 13 21',
  'M14 3L5 14H11L10 21L19 10H13Z'
];
function renderFields(){
  const nav=$('fields'),t=s.table;
  nav.hidden=!t;
  $('journalBtn').hidden=!t;
  $('backToField').hidden=!prep();
  $('game').classList.toggle('watching',viewIndex!==0);
  if(!t){nav.innerHTML='';return}
  // Keep the two participants in each fight together. Eliminated seats go last.
  const order=[...new Set([...t.pairs.flat(),0,1,2,3])];
  order.sort((a,b)=>Number(!t.hp[a])-Number(!t.hp[b]));
  nav.innerHTML=order.map(id=>{
    const i=t.pairs.findIndex(pair=>pair.includes(id));
    const foe=t.pairs[i]?.find(seat=>seat!==id);
    const out=t.hp[id]===0;
    const opponent=foe===t.ghost?'Тень':CALLSIGNS[foe];
    const label=out?'Выбыл':`Противник — ${opponent}`;
    return `<button class="commander seat${id}" data-seat="${id}" ${out?'disabled':`data-field="${i}"`}
      aria-pressed="${!out&&viewIndex===i}" aria-label="${CALLSIGNS[id]}, ${t.hp[id]} HP. ${label}">
      <svg class="crest" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linejoin="round" stroke-linecap="round" aria-hidden="true"><path d="${MARKS[id]}"/></svg>
      <span class="call">${CALLSIGNS[id]}${out?'':`<b>${t.hp[id]}</b>`}</span>
      <i><i style="width:${100*t.hp[id]/HQ_MAX}%"></i></i>
      <small>${out?'Выбыл':icon('cross')+opponent}</small>
      ${out?'':`<span class="duel-state" id="state${id}"></span>`}
    </button>`;
  }).join('');
  document.querySelectorAll('[data-field]').forEach(el=>el.onclick=()=>watchField(+el.dataset.field));
  $('journalBtn').onclick=openJournal;
  updateFieldStatus();
}
function updateFieldStatus(){
  if(!s.table)return;
  s.table.pairs.forEach((pair,i)=>{
    const b=fields[i];
    const count=b?[aliveUnits(b,0).length,aliveUnits(b,1).length]:[];
    pair.forEach((id,side)=>{
      const status=$('state'+id);
      if(!status)return;
      const text=!b?(s.result?'Итог':'Подготовка'):b.done?(b.draw?'Ничья':!b.complete?'Залп':b.win===(side===0)?'Победа':'Поражение'):
        'Бой · '+count[side]+' : '+count[1-side];
      if(status.textContent!==text)status.textContent=text;
    });
  });
  const panel=$('journalLive');
  if(panel&&s.phase==='battle'){
    const content=journalLive();
    if(panel.innerHTML!==content)panel.innerHTML=content;
  }
}
function watchField(i){
  if(!s.table?.pairs[i]||i===viewIndex)return;
  viewIndex=i;traces=[];
  renderFields();renderField();syncShop();
  if(s.result)renderControls();
  if(s.phase==='battle'){
    $('battleFeed').textContent=fieldNames(i).join(' · ');
    $('battleFeed').classList.remove('foe-cast');
    $('skipBattle').textContent='Пропустить бой';
    createFightLayer();
    $('skipBattle').disabled=false;
    if(fields[i].complete)advanceFields();
    else if(fields[i].done)displayStrike(fields[i]);
  }
}
function journalLive(){
  return fields.map((b,i)=>`<section class="log-row">
    <strong>${b.names.join(' · ')}</strong>
    <span>${b.complete?outcomeText(outcome(b,i)):b.done?b.draw?'Ничья':'Залп по штабу':`В строю ${aliveUnits(b,0).length} : ${aliveUnits(b,1).length}`}</span>
    ${b.notes.slice(-3).map(note=>`<small>${note}</small>`).join('')}
  </section>`).join('');
}
function standings(){
  const t=s.table;
  return `<div class="standings">${[0,1,2,3].sort((a,b)=>t.hp[b]-t.hp[a]).map(id=>
    `<div class="${!t.hp[id]?'out':''}"><b>${CALLSIGNS[id]}</b><span>${t.hp[id]?t.hp[id]+' HP':'Выбыл'}</span>
    <i style="width:${100*t.hp[id]/HQ_MAX}%"></i></div>`).join('')}</div>`;
}
function damageLog(r){
  if(!r.damage)return '';
  return '<details><summary>Урон по технике</summary>'+r.names.map((name,i)=>{
    const rows=r.damage.filter(u=>u.team===i).sort((a,b)=>b.hp-a.hp);
    const total=rows.reduce((n,u)=>n+u.hp,0);
    return `<small><b>${name} · ${total}</b></small>`+rows.map(u=>
      `<small>${DB[u.id].name} ${'★'.repeat(u.star)} · ${u.hp} HP · ${Math.round(u.hp*100/(total||1))}%</small>`).join('');
  }).join('')+'</details>';
}
function openJournal(){
  const t=s.table;
  modal('Журнал боёв',standings()+
    (t.ghost>=0?'<p>Тень повторяет последний взвод выбывшего командира. Её штаб не получает урон.</p>':'')+
    `<div id="journalLive">${journalLive()}</div>`+
    (t.log.length?t.log.map(row=>`<h3>Раунд ${row.round}</h3>${row.results.map(r=>
      `<div class="log-row"><strong>${outcomeText(r)}</strong>
      <small>${r.time} с · Навыки ${r.names[0]} ${r.casts[0]} / ${r.names[1]} ${r.casts[1]}</small>
      ${damageLog(r)}${r.events.length?`<details><summary>События боя</summary>${r.events.map(msg=>`<small>${msg}</small>`).join('')}</details>`:''}</div>`).join('')}`).join(''):
    '<p class="muted">Здесь появятся итоги обоих боёв.</p>'),[{text:'К полю',fn:closeModal}]);
}
function resultSummary(){
  const results=s.result?.results;
  if(!results)return '';
  return `<div class="round-summary">${results.map((r,i)=>`<div>${i?outcomeText(r):damageDetail(r)}</div>`).join('')}</div>`;
}
function showTableEnd(){
  const place=s.table.place;
  modal(place===1?'Победа в операции!':place+'-е место из 4',
    `<p>${place===1?'Ваш штаб остался последним.':'Ваш штаб разрушен.'} Раундов сыграно — ${s.round}.</p>
    ${standings()}${resultSummary()}
    <p>Побед — ${s.history.filter(r=>r.win).length} · Улучшений — ${s.merges}</p>`,
    [{text:'Новая операция',primary:true,fn:()=>startNew(false)},{text:'Журнал боёв',fn:openJournal},
    {text:'Главное меню',fn:showMenu},{text:'Посмотреть поля',fn:closeModal}]);
  rewardStyle(place===1?'reward-win':'reward-loss');
}
