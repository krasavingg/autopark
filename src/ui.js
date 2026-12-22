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
    <div class="menu-top">${insignia}<span>V 0.5</span><div class="actions">${audioButtons()}</div></div>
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
  $('roundLabel').innerHTML=`${insignia}<div>Раунд ${String(s.round).padStart(2,'0')}<small>${isAsyncMode()?(s.mode==='ranked'?'Рейтинг · локально':'Дуэль'):(s.round%4===0?'Элитный бой':'Операция PvE')}</small></div>`;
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
