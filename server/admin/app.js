'use strict';
const $=id=>document.getElementById(id);
const fmt=new Intl.NumberFormat('ru-RU');
const n=v=>v==null?'—':fmt.format(Number(v));
const date=v=>v?new Date(v).toLocaleString('ru-RU',{timeZone:'UTC',dateStyle:'short',timeStyle:'short'}):'—';
const duration=v=>v==null?'—':v<60?Math.round(v)+' с':v<3600?Math.round(v/60)+' мин':(v/3600).toFixed(1)+' ч';
const modes={menu:'Меню',offline:'Оффлайн-матч',tutorial:'Обучение',ranked:'Рейтинговый матч',queue:'Поиск матча',background:'В фоне',unknown:'Подключён · старый клиент'};
const kinds={offline_win:'Оффлайн: победа',offline_loss:'Оффлайн: поражение',course_start:'Начали обучение',course_complete:'Завершили обучение',course_leave:'Вышли из обучения',ranked_leave:'Досрочно покинули рейтинг'};
const phases={prep:'Подготовка',battle:'Бой',result:'Итоги'};
let activeTab='overview',snapshot=null,page=0,query='',busy=false,playerRequest=0;
function element(tag,text,cls){const e=document.createElement(tag);if(text!=null)e.textContent=String(text);if(cls)e.className=cls;return e;}
function append(parent,...children){parent.append(...children);return parent;}
function empty(parent,text){parent.replaceChildren(element('div',text,'empty'));}
function stat(label,value){return append(element('div',null,'stat'),element('span',label),element('strong',value));}
function metric(label,value,sub='',primary=false){return append(element('div',null,'metric'+(primary?' primary':'')),element('small',label),element('strong',value),element('em',sub));}
function metrics(id,items){$(id).replaceChildren(...items.map(a=>metric(...a)));}
async function api(url){const result=await fetch('/admin/api/'+url,{cache:'no-store',credentials:'same-origin'});if(!result.ok)throw Error('HTTP '+result.status);return result.json();}
function chart(rows){
 const root=$('chart');if(!rows?.length){empty(root,'Пока нет собранных данных');return;}
 const max=Math.max(1,...rows.flatMap(d=>[d.active,d.new]));
 root.replaceChildren(...rows.map(d=>{
   const bars=element('div',null,'bars');for(const [v,cls] of [[d.active,'bar'],[d.new,'bar new']]){const bar=element('div',null,cls);bar.style.height=(100*v/max)+'%';bar.title=v==null?'До начала измерения':n(v);bars.append(bar);}
   const day=append(element('div',null,'day'),element('small',n(d.active)),bars,element('small',d.day.slice(8)+'.'+d.day.slice(5,7)));day.title=d.day+': '+n(d.active)+' активных, '+n(d.new)+' новых';return day;
 }));
}
function overview(){
 const {data:d,live:l,system:s}=snapshot;
 metrics('metrics',[
 ['Аккаунты',n(d.registered),'+'+n(d.new_today)+' за сегодня',false],
 ['Игроки онлайн',n(l.online),'Пик за сегодня: '+n(Math.max(l.online,d.peak_today||0))+' · WS '+n(l.connected.length),true],
 ['Активные матчи',n(l.matches.length),'Рейтинговые, включая ботов',true],
 ['Матчи сегодня',n(d.matches_today),'Всего: '+n(d.matches_total)],
 ['DAU',n(d.dau),'Уникальные за сегодня'],['WAU',n(d.wau),'Последние 7 дней'],['MAU',n(d.mau),'Последние 30 дней'],['Средняя сессия',duration(d.session_seconds),'Оценка · последние 7 дней']]);
 chart(d.daily);
 const counts={};for(const p of l.connected)counts[p.mode]=(counts[p.mode]||0)+1;
 const presence=$('presence');presence.replaceChildren();
 for(const [key,label] of Object.entries(modes)){
   const count=counts[key]||0;const progress=element('progress');progress.max=Math.max(1,l.connected.length);progress.value=count;progress.setAttribute('aria-label',label);
   presence.append(stat(label,n(count)),append(element('div',null,'meter'),progress));
 }
 const retention=$('retention');retention.replaceChildren(...[1,7].map(day=>{
   const item=(d.retention||[]).find(r=>r.n===day);return stat('D'+day,item?.eligible?Math.round(100*item.returned/item.eligible)+'% · '+item.returned+'/'+item.eligible:'Недостаточно данных');
 }));
 const events=$('events');events.replaceChildren(...Object.entries(kinds).map(([k,label])=>stat(label,n(d.events?.[k]||0))),stat('Средний рейтинговый матч',duration(d.match_seconds)));
 $('tracking').textContent='Начало сбора: '+date(d.tracking_since)+'. История активности и оффлайн-событий — до 90 дней; рейтинговые матчи и аккаунты — за всё время. Старые APK дают приблизительный онлайн по WebSocket.';
 metrics('system-metrics',[['CPU API',n(s.cpuPercent)+'%','100% = одно ядро'],['RAM API',n(s.rssMB)+' МБ','RSS'],['Игровой тик p95',n(l.tickP95)+' мс','Бюджет: 100 мс',true],['WebSocket',n(l.connections)+' / 512','Все подключения']]);
 $('system-details').replaceChildren(stat('Время работы',duration(s.uptime)),stat('JS heap',n(s.heapMB)+' МБ'),stat('Задержка event loop p95',n(s.eventLoopP95)+' мс'),stat('Обновлено',date(snapshot.at)));
 const list=$('match-list');if(!l.matches.length)empty(list,'Нет активных рейтинговых матчей');else list.replaceChildren(...l.matches.map(m=>{
   const box=element('article',null,'match');
   box.append(append(element('div',null,'section-title'),element('h2','Раунд '+n(m.round)),element('span',phases[m.phase]||m.phase,'pill live')),element('p','Создан '+date(m.createdAt),'hint'));
   for(const p of m.players)box.append(stat(p.name+(p.bot?' · бот':p.connected?' · онлайн':' · нет связи'),n(p.hp)+' HP'));
   return box;
 }));
}
async function loadPlayers(){
 const request=++playerRequest;
 try{
   const result=await api('players?page='+page+'&q='+encodeURIComponent(query));if(request!==playerRequest)return;
   $('player-count').textContent='· '+n(result.total);$('page-label').textContent=(page+1)+' / '+Math.max(1,Math.ceil(result.total/50));
   $('prev').disabled=page===0;$('next').disabled=(page+1)*50>=result.total;
   const live=new Map((snapshot?.live.connected||[]).map(p=>[p.id,p]));
   const rows=result.items.map(p=>{
     const player=element('button',p.name,'name-button');player.addEventListener('click',()=>detail(p.id));
     const mode=live.get(p.id)?.mode;
     return append(element('tr'),append(element('td'),player),append(element('td'),element('span',mode?modes[mode]||mode:'Не в сети','pill'+(mode&&mode!=='background'?' live':''))),...([n(p.rating),n(p.games),n(p.wins),n(p.offline_games),duration(p.seconds),live.get(p.id)?.version||p.version||'—',date(p.last_seen)].map(v=>element('td',v))));
   });
   if(!rows.length){const td=element('td','Игроки не найдены','empty');td.colSpan=9;rows.push(append(element('tr'),td));}
   $('player-rows').replaceChildren(...rows);
 }catch(e){if(request===playerRequest)showError(e);}
}
async function detail(id){
 $('detail-name').textContent='Игрок';empty($('detail-content'),'Загрузка…');if(!$('detail').open)$('detail').showModal();
 try{
   const d=await api('players/'+encodeURIComponent(id));if(!$('detail').open)return;
   $('detail-name').textContent=d.player.name;
   const activity=element('div'),matches=element('div'),events=element('div');
   activity.append(element('h3','Последняя активность'));
   (d.activity||[]).forEach(a=>activity.append(stat(a.day+' · '+(modes[a.mode]||a.mode),duration(a.seconds))));
   if(!d.activity?.length)activity.append(element('p','Нет измеренных сессий','hint'));
   matches.append(element('h3','История рейтинга'));
   (d.matches||[]).forEach(m=>matches.append(stat(date(m.finished_at)+' · '+n(m.place)+' место', (m.rating_delta>0?'+':'')+n(m.rating_delta))));
   if(!d.matches?.length)matches.append(element('p','Нет завершённых матчей','hint'));
   events.append(element('h3','Игровые события'));
   (d.events||[]).forEach(e=>events.append(stat(kinds[e.kind]||e.kind,date(e.at))));
   if(!d.events?.length)events.append(element('p','Нет событий','hint'));
   $('detail-content').replaceChildren(stat('Регистрация',date(d.player.created_at)),stat('Рейтинг',n(d.player.rating)),stat('Рейтинговые матчи / победы',n(d.player.games)+' / '+n(d.player.wins)),append(element('div',null,'detail-grid'),activity,matches),events);
 }catch(e){empty($('detail-content'),'Не удалось загрузить: '+e.message);}
}
function showError(e){$('error').hidden=false;$('error').textContent='Не удалось обновить данные: '+e.message;$('status').textContent='Нет связи · показаны последние данные';}
async function refresh(){
 if(busy)return;busy=true;$('refresh').disabled=true;
 try{snapshot=await api('overview');overview();$('status').textContent='● Обновлено '+new Date(snapshot.at).toLocaleTimeString('ru-RU',{timeZone:'UTC'});$('error').hidden=true;if(activeTab==='players')await loadPlayers();}
 catch(e){showError(e);}finally{busy=false;$('refresh').disabled=false;}
}
const titles={overview:['Мониторинг','Активность и статистика игроков'],players:['Игроки','Аккаунты, рейтинг и история активности'],matches:['Активные матчи','Рейтинговые операции на сервере'],system:['Сервер','Производительность процесса API']};
for(const button of document.querySelectorAll('nav button'))button.addEventListener('click',()=>{
 activeTab=button.dataset.tab;for(const b of document.querySelectorAll('nav button'))b.classList.toggle('selected',b===button);
 for(const view of document.querySelectorAll('.view'))view.hidden=view.id!==activeTab;
 $('page-title').textContent=titles[activeTab][0];$('subtitle').textContent=titles[activeTab][1];
 if(activeTab==='players')void loadPlayers();
});
$('search-form').addEventListener('submit',e=>{e.preventDefault();query=$('search').value.trim();page=0;void loadPlayers();});
$('prev').addEventListener('click',()=>{if(page>0){page--;void loadPlayers();}});$('next').addEventListener('click',()=>{page++;void loadPlayers();});
$('close-detail').addEventListener('click',()=>$('detail').close());
$('refresh').addEventListener('click',refresh);void refresh();setInterval(()=>{if(!document.hidden)void refresh();},15000);
