'use strict';
const status=document.getElementById('status'),container=document.getElementById('channels'),save=document.getElementById('save');
const names={rustore:'RuStore',google_play:'Google Play'},fields={};let current=null;
function element(tag,text){const node=document.createElement(tag);if(text!==undefined)node.textContent=text;return node;}
async function api(path,body){const options=body===undefined?{cache:'no-store'}:{method:'POST',headers:{'Content-Type':'application/json','X-Update-Action':'1'},body:JSON.stringify(body)};const response=await fetch('/admin/api/updates'+path,options);if(!response.ok)throw Error('Ошибка '+response.status);return response.json();}
function render(data){
  current=data;container.replaceChildren();save.disabled=false;
  for(const [key,name] of Object.entries(names)){
    const article=element('article');article.append(element('h2',name));
    const a=element('a','Открыть страницу магазина');a.href=data.links[key];a.target='_blank';a.rel='noopener noreferrer';article.append(a);
    const row=data.channels[key];fields[key]={};
    for(const [field,title,type] of [['latest','Последний опубликованный versionCode','number'],['minimum','Минимальный versionCode','number'],['version','Версия для игрока (например 0.6.3)','text'],['notes','Описание изменений','textarea']]){
      const group=element('p'),label=element('label',title),input=element(type==='textarea'?'textarea':'input');input.id=key+'-'+field;label.htmlFor=input.id;
      if(type!=='textarea')input.type=type;if(type==='number'){input.min='0';input.max='2100000000';input.step='1';}else input.maxLength=field==='notes'?500:32;
      input.value=row[field];fields[key][field]=input;group.append(label,element('br'),input);article.append(group);
    }
    const push=element('button','Отправить push об обновлении');push.type='button';push.disabled=!data.pushReady||!row.latest;
    push.addEventListener('click',async()=>{if(!confirm('Отправить уведомление об опубликованной версии '+row.version+' в '+name+'? Только известные устаревшие установки с разрешёнными системными уведомлениями.'))return;push.disabled=true;try{const result=await api('/announce',{channel:key,code:row.latest});status.textContent='Уведомления поставлены в очередь: '+result.queued;}catch(e){status.textContent=e.message;}finally{push.disabled=false;}});
    article.append(push);container.append(article);
  }
  document.getElementById('push-info').textContent=data.pushReady?'FCM включён. Повторная рассылка этой же версии не дублирует уведомления.':'FCM не настроен: доступны уведомления внутри игры.';
}
async function load(){save.disabled=true;try{render(await api(''));status.textContent='Настройки загружены';}catch(e){status.textContent=e.message;}}
save.addEventListener('click',async()=>{const result={};for(const key of Object.keys(names)){const f=fields[key];if(!f.latest.checkValidity()||!f.minimum.checkValidity()||f.latest.value===''||f.minimum.value===''||Number(f.minimum.value)>Number(f.latest.value)||(Number(f.latest.value)>0&&!f.version.value.trim())){status.textContent='Проверьте код и название версии';return;}result[key]={latest:Number(f.latest.value),minimum:Number(f.minimum.value),version:f.version.value,notes:f.notes.value};}
  if(!confirm('Подтвердите, что указанные версии уже доступны в соответствующих магазинах.'))return;save.disabled=true;try{render(await api('',result));status.textContent='Настройки сохранены';}catch(e){status.textContent=e.message;save.disabled=false;}});
document.getElementById('reload').addEventListener('click',load);load();
