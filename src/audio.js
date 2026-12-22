// Buffers are decoded once, after a user gesture. Simulation never depends on audio.
const audioFiles = /* AUDIO_DATA */{};
const audioPrefs = {music:true, sound:true};
const AUDIO_KEY='poligon-audio-v1';
try {
  const saved=JSON.parse(localStorage.getItem(AUDIO_KEY));
  for (const key of Object.keys(audioPrefs)) audioPrefs[key]=saved?.[key]!==false;
} catch {}
let audioCtx, musicGain, fxGain, lastShot=-1, lastImpact=-1;
const buffers={};
function audioButtons(){
  return Object.keys(audioPrefs).map(key=>{
    const title=key==='music'?'Музыка':'Звуковые эффекты';
    return `<button data-audio="${key}" aria-label="${title}" title="${title}" aria-pressed="${audioPrefs[key]}">${icon(key)}</button>`;
  }).join('');
}
function syncAudio(){
  for(const button of document.querySelectorAll('[data-audio]')){
    button.setAttribute('aria-pressed',String(audioPrefs[button.dataset.audio]));
  }
  if(!audioCtx)return;
  musicGain.gain.setTargetAtTime(audioPrefs.music ? .30 : 0,audioCtx.currentTime,.025);
  fxGain.gain.setTargetAtTime(audioPrefs.sound ? .52 : 0,audioCtx.currentTime,.012);
}
function unlockAudio(){
  const Context=window.AudioContext||window.webkitAudioContext;
  if(!Context||document.hidden||(!audioPrefs.music&&!audioPrefs.sound))return;
  try {
    if(!audioCtx){
      audioCtx=new Context();
      musicGain=audioCtx.createGain();fxGain=audioCtx.createGain();
      musicGain.connect(audioCtx.destination);fxGain.connect(audioCtx.destination);
      syncAudio();
      for(const [name,data] of Object.entries(audioFiles)){
        const bytes=Uint8Array.from(atob(data),c=>c.charCodeAt(0));
        audioCtx.decodeAudioData(bytes.buffer).then(buffer=>{
          buffers[name]=buffer;
          if(name!=='march')return;
          const player=audioCtx.createBufferSource();
          player.buffer=buffer;player.loop=true;
          player.connect(musicGain);player.start();
        }).catch(()=>toast('Не удалось загрузить звук'));
      }
    }
    if(audioCtx.state!=='running')audioCtx.resume().catch(()=>{});
  } catch {toast('Браузер не поддерживает звук')}
}
function playFX(name){
  if(!audioPrefs.sound||!buffers[name]||audioCtx.state!=='running'||document.hidden)return;
  // Limit overlapping voices on rapid fire, splash damage and fast-forward.
  const now=audioCtx.currentTime;
  if(name==='impact'){
    if(now-lastImpact<.12)return;
    lastImpact=now;
  }else{
    if(now-lastShot<(name==='salvo' ? .065 : .095))return;
    lastShot=now;
  }
  const player=audioCtx.createBufferSource();
  player.buffer=buffers[name];
  player.playbackRate.value=1+.07*Math.sin(31*now);
  player.connect(fxGain);player.start();
}
document.addEventListener('click',event=>{
  const key=event.target.closest('[data-audio]')?.dataset.audio;
  if(key){
    audioPrefs[key]=!audioPrefs[key];
    try{localStorage.setItem(AUDIO_KEY,JSON.stringify(audioPrefs))}catch{}
    syncAudio();
  }
  unlockAudio();
},true);
document.addEventListener('visibilitychange',()=>{
  if(!audioCtx)return;
  if(document.hidden)audioCtx.suspend().catch(()=>{});
  else unlockAudio();
});
