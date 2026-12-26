'use strict';
const status=document.getElementById('status'),container=document.getElementById('reports');
const cell=(tag,text)=>{const el=document.createElement(tag);el.textContent=text;return el;};
async function load(){
  status.textContent='Загрузка…';
  try{
    const response=await fetch('/admin/api/reports',{cache:'no-store'});if(!response.ok)throw Error('HTTP '+response.status);
    const rows=await response.json();container.replaceChildren();status.textContent=rows.length?'Открытых жалоб: '+rows.length:'Нет открытых жалоб.';
    for(const row of rows){
      const card=document.createElement('article');card.append(cell('h2',({name:'Позывной',direct:'Личное сообщение',match:'Чат матча'})[row.kind]||row.kind));
      card.append(cell('p',row.evidence),cell('p','Игрок: '+row.target+' · '+new Date(row.created_at).toLocaleString('ru-RU')));
      const actions=[['resolve','Закрыть'],['mute','Ограничить общение'],['unmute','Снять ограничение']];if(row.kind==='name')actions.push(['rename','Обязательная смена позывного']);if(row.kind==='direct')actions.push(['remove','Удалить сообщение']);
      for(const [action,label] of actions){
        const b=cell('button',label);b.addEventListener('click',async()=>{if(action==='mute'&&!confirm('Ограничить чат и реакции игрока?'))return;b.disabled=true;
          try{const r=await fetch('/admin/api/reports/'+encodeURIComponent(row.id),{method:'POST',headers:{'Content-Type':'application/json','X-Moderation-Action':'1'},body:JSON.stringify({action})});if(!r.ok)throw Error('HTTP '+r.status);await load();}catch(e){status.textContent='Ошибка: '+e.message;b.disabled=false;}
        });card.append(b);
      }container.append(card);
    }
  }catch(e){status.textContent='Ошибка: '+e.message;}
}
document.getElementById('refresh').addEventListener('click',load);load();
