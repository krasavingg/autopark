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
    <div class="menu-top">${insignia}<span>V 0.6.1</span><div class="actions">${audioButtons()}</div></div>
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

function renderFields(){
  const tabs=$('fields');
  tabs.hidden=!s.table;
  $('backToField').hidden=!prep();
  $('game').classList.toggle('watching',viewIndex!==0);
  if(!s.table)return;
  tabs.innerHTML=s.table.pairs.map((pair,i)=>`
    <button class="field-tab" data-field="${i}" aria-pressed="${viewIndex===i}">
      <span>${fieldNames(i).join(' · ')}</span><small id="state${i}"></small>
    </button>`).join('')+'<button id="journalBtn">Журнал</button>';
  document.querySelectorAll('[data-field]').forEach(el=>el.onclick=()=>watchField(+el.dataset.field));
  $('journalBtn').onclick=openJournal;
  updateFieldStatus();
}
function updateFieldStatus(){
  if(!s.table)return;
  s.table.pairs.forEach((pair,i)=>{
    const b=fields[i],status=$('state'+i);
    const text=b?(b.complete?'Завершён':b.done?b.draw?'Ничья':'Залп':aliveUnits(b,0).length+' : '+aliveUnits(b,1).length):
      pair.map(id=>id===s.table.ghost?'Тень':s.table.hp[id]).join('  /  ')+' HP';
    if(status&&status.textContent!==text)status.textContent=text;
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
    $('speedBtn').disabled=false;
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
