'use strict';
const form=document.querySelector('#releases');
const statusLine=document.querySelector('#status');
const channels=document.querySelector('#channels');
const save=document.querySelector('#save');
const reloadButton=document.querySelector('#reload');
const names={rustore:'RuStore',google_play:'Google Play'};
const cards=new Map();
let busy=false;
const apkFile=document.querySelector('#apk-file');
const apkUpload=document.querySelector('#apk-upload');
const apkStatus=document.querySelector('#apk-status');
const apkProgress=document.querySelector('#apk-progress');
const apkSelect=document.querySelector('#apk-select');
const apkCopy=document.querySelector('#apk-copy');
const apkLink=document.querySelector('#apk-link');
let builds=[];
const selectedBuild=()=>builds.find(b=>String(b.code)===apkSelect.value);

function apkMessage(text,error=false){
  apkStatus.textContent=text;
  apkStatus.classList.toggle('error',error);
}

function listBuilds(items,code){
  builds=items;
  apkSelect.replaceChildren(...items.map(b=>new Option(
    b.version+'  ·  код '+b.code+'  ·  '+(b.bytes/1048576).toFixed(1)+' МБ',String(b.code))));
  if(code)apkSelect.value=String(code);
  document.querySelector('#apk-builds').hidden=!items.length;
  sync();
}

apkSelect.onchange=()=>{apkMessage('');sync();};
apkCopy.onclick=async()=>{
  const link=selectedBuild().url;
  try{await navigator.clipboard.writeText(link);apkMessage('Ссылка скопирована');}
  catch{apkMessage(link);}
};
apkUpload.onclick=()=>apkFile.click();
apkFile.onchange=async()=>{
  const file=apkFile.files[0];
  apkFile.value='';
  if(!file||busy)return;
  if(!/\.apk$/i.test(file.name)||!file.size||file.size>256*1048576){
    apkMessage('Выберите APK до 256 МБ.',true);return;
  }
  busy=true;
  sync();
  apkProgress.hidden=false;
  apkProgress.value=0;
  apkMessage('Загружаем '+file.name);
  try{
    const build=await new Promise((resolve,reject)=>{
      const xhr=new XMLHttpRequest();
      xhr.open('POST','/admin/api/updates/apk');
      xhr.setRequestHeader('Content-Type','application/vnd.android.package-archive');
      xhr.setRequestHeader('X-Update-Action','1');
      xhr.responseType='json';
      xhr.upload.onprogress=e=>{
        if(e.lengthComputable)apkProgress.value=Math.round(e.loaded*100/e.total);
        if(e.loaded===file.size)apkMessage('Проверяем подпись и версию…');
      };
      xhr.onerror=()=>reject(Error('Нет связи с сервером. Проверьте сеть и лимит загрузки Nginx.'));
      xhr.onload=()=>{
        if(xhr.status===201&&xhr.response?.url){resolve(xhr.response);return;}
        const errors={
          UPLOAD_BUSY:'Дождитесь завершения предыдущей загрузки.',
          WRONG_SIGNER:'Подпись отличается от предыдущих сборок. Проверьте ключ релиза.',
          INVALID_RELEASE_APK:'Нужен подписанный релиз com.krasavingg.tankobattler с версией вида 0.6.4. Проверьте APK и подпись.',
          VERSION_CODE_TAKEN:'Этот код уже занят другой сборкой. Увеличьте versionCode.',
          APK_TOOLS_MISSING:'Пересоберите контейнер API с apksigner и aapt.',
          APK_ORIGIN_INVALID:'Проверьте APK_PUBLIC_ORIGIN на сервере.',
          DISK_FULL:'На сервере закончилось место.'
        };
        reject(Error(xhr.status===413?'Лимит загрузки превышен. Проверьте client_max_body_size для APK в Nginx.':
          errors[xhr.response?.message]||'Не удалось загрузить APK. Код '+xhr.status));
      };
      xhr.send(file);
    });
    listBuilds([build,...builds.filter(b=>b.code!==build.code)],build.code);
    apkMessage('Сборка доступна по ссылке. Выберите «Взять APK» в нужном канале и сохраните настройки.');
  }catch(error){apkMessage(error.message,true);}
  finally{apkProgress.hidden=true;busy=false;sync();}
};

function message(text,error=false){
  statusLine.textContent=text;
  statusLine.classList.toggle('error',error);
}

async function api(path='',body){
  const options={cache:'no-store'};
  if(body!==undefined){
    options.method='POST';
    options.headers={'Content-Type':'application/json','X-Update-Action':'1'};
    options.body=JSON.stringify(body);
  }
  const res=await fetch('/admin/api/updates'+path,options);
  if(!res.ok)throw Error(res.status===400?'Проверьте данные и адреса источников.':'Ошибка сервера '+res.status);
  return res.json();
}

function destination(value){
  if(value.length>1024||!/^[\x21-\x7e]+$/.test(value)||value.includes('\\'))return null;
  const host=/^https:\/\/([a-z0-9.-]+)(?:[/?#]|$)/i.exec(value)?.[1];
  if(!value.startsWith('https://')||!host||!/\.[a-z]{2,63}$/i.test(host)||host.length>253)return null;
  if(host.split('.').some(label=>!/^[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?$/i.test(label)))return null;
  try{
    const parsed=new URL(value);
    return parsed.hostname===host.toLowerCase()&&parsed.href.length<=1024?parsed.href:null;
  }catch{return null;}
}

function read(f){
  return {latest:f.latest.valueAsNumber,minimum:f.minimum.valueAsNumber,
    version:f.version.value.trim(),url:f.url.value.trim(),notes:f.notes.value.trim()};
}

function changed(){
  return [...cards.values()].some(({fields,saved})=>JSON.stringify(read(fields))!==saved);
}

function sync(){
  const dirty=changed();
  apkUpload.disabled=busy||!cards.size;
  apkSelect.disabled=busy;
  const build=selectedBuild();
  if(build){
    apkLink.href=build.url;
    document.querySelector('#apk-details').textContent=build.url+'\nSHA-256  '+build.sha256;
  }
  save.disabled=busy||!dirty;
  reloadButton.disabled=busy;
  for(const {card,fields:f,initial,canPush} of cards.values()){
    const row=read(f);
    const link=destination(row.url);
    const preview=card.querySelector('a');
    if(link)preview.href=link;
    else preview.removeAttribute('href');
    f.url.setCustomValidity(link?'':'Укажите HTTPS-ссылку с доменным именем без логина, пароля и порта.');
    const hosted=builds.find(b=>b.url===row.url);
    if(hosted&&(row.latest!==hosted.code||row.version!==hosted.version)){
      f.url.setCustomValidity('Код и версия не совпадают с APK. Выберите сборку и нажмите «Взять APK».');
    }
    const use=card.querySelector('.use-apk');
    use.hidden=!build;
    use.disabled=busy;
    if(build)use.textContent='Взять APK · '+build.code;
    f.minimum.setCustomValidity(row.minimum>row.latest?'Минимум не может быть выше опубликованного кода.':'');
    f.version.setCustomValidity(row.latest>0&&!row.version?'Укажите версию для игрока.':'');
    const valid=Object.values(f).every(input=>input.validity.valid);
    const pill=card.querySelector('.pill');
    pill.className='pill';
    pill.textContent=!valid?'Проверьте поля':!row.latest?'Отключено':row.minimum?'Есть минимум':'Добровольно';
    if(valid&&row.latest)pill.classList.add(row.minimum?'required':'live');
    const info=card.querySelector('.audience');
    info.textContent=!valid?'Исправьте данные для публикации.':!row.latest?'Игроки не получат предложение обновиться.':
      'Предложение для сборок ниже '+row.latest+'. '+(row.minimum?'Рейтинг закрыт для сборок ниже '+row.minimum+'.':'Рейтинг доступен всем версиям.');
    card.querySelector('.reset').disabled=busy||initial===row.url;
    card.querySelector('.announce').disabled=busy||dirty||!canPush;
    for(const input of Object.values(f))input.readOnly=busy;
  }
}

function render(data){
  cards.clear();
  channels.replaceChildren();
  for(const [key,name] of Object.entries(names)){
    const card=document.querySelector('#release-card').content.firstElementChild.cloneNode(true);
    card.querySelector('h2').textContent=name;
    const row=data.channels[key];
    const initial=data.defaults[key];
    const fields={};
    for(const input of card.querySelectorAll('[name]')){
      input.id=key+'-'+input.name;
      input.value=input.name==='url'?data.links[key]:row[input.name];
      fields[input.name]=input;
    }
    card.querySelector('.use-apk').onclick=()=>{
      const b=selectedBuild();
      if(busy||!b)return;
      fields.latest.value=b.code;
      fields.version.value=b.version;
      fields.url.value=b.url;
      fields.url.dispatchEvent(new Event('input',{bubbles:true}));
      message('APK выбран для '+name+'. Проверьте минимальный код и сохраните настройки.');
    };
    card.querySelector('.reset').onclick=()=>{
      fields.url.value=initial;
      fields.url.dispatchEvent(new Event('input',{bubbles:true}));
    };
    const push=card.querySelector('.announce');
    push.textContent=row.latest?'Отправить push · '+name+' · '+row.latest:'Отправить push · '+name;
    push.onclick=()=>{
      if(busy||changed()||!confirm('Отправить push об обновлении '+row.version+' для '+name+'?'))return;
      execute(async()=>{
        const result=await api('/announce',{channel:key,code:row.latest});
        message('Уведомлений в очереди — '+result.queued);
      });
    };
    cards.set(key,{card,fields,initial,canPush:data.pushReady&&row.latest>0,saved:JSON.stringify(read(fields))});
    channels.append(card);
  }
  document.querySelector('#push-info').textContent=data.pushReady?
    'FCM включён. Повторная рассылка одной сборки не дублируется.':
    'FCM отключён. Предложения в игре работают без push.';
}

async function execute(action){
  if(busy)return;
  busy=true;
  sync();
  try{await action();}
  catch(error){message(error.message,true);}
  finally{busy=false;sync();}
}

form.oninput=()=>{
  sync();
  message(changed()?'Есть несохранённые изменения':'Настройки загружены');
};
form.onsubmit=event=>{
  event.preventDefault();
  if(busy||!changed()||!form.reportValidity())return;
  const body=Object.fromEntries([...cards].map(([key,{fields}])=>[key,read(fields)]));
  if(!confirm('Сохранить настройки для обоих каналов? Проверьте доступность указанных сборок. Push не будет отправлен.'))return;
  execute(async()=>{
    render(await api('',body));
    message('Настройки сохранены');
  });
};
reloadButton.onclick=()=>{
  if(changed()&&!confirm('Загрузить настройки с сервера и сбросить несохранённые изменения?'))return;
  execute(async()=>{
    render(await api());
    try{listBuilds(await api('/apk'));apkMessage('');}
    catch{apkMessage('Не удалось загрузить список APK. Проверьте версию API и хранилище.',true);}
    message('Настройки загружены');
  });
};
reloadButton.click();
