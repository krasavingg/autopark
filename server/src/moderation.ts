/** Server-side nickname policy. Compare normalized forms, not display spelling. */
const latinToCyr:Record<string,string>={a:'а',b:'в',c:'с',e:'е',h:'н',k:'к',m:'м',o:'о',p:'р',t:'т',x:'х',y:'у','0':'о','3':'з','4':'ч','6':'б','9':'я'};
const cyrToLatin:Record<string,string>={'а':'a','е':'e','ё':'e','о':'o','р':'p','с':'c','у':'y','х':'x','к':'k','м':'m','т':'t','в':'b','н':'h','п':'p','и':'i','з':'z','д':'d','й':'y','б':'b','л':'l','я':'ya'};
const ru=/(?:ху[йеяюи]|хуесос|п[ие]зд|[её]б(?:ан|ат|ал|ен|ну|уч|ло|ля|ище)|ёб|бля[дт]|п[ие]д(?:ор|ар|рил|рас)|муд[ао]к|гандон|гондон|долбо[её]б|шлюх|суч(?:ка|ар)|говн|залуп|хер(?:ня|ов))/u;
const en=/(?:fuck|f[uv]ck|motherfucker|dickhead|nigg(?:er|a)|faggot|whore|asshole|hu[ye]sos|xuesos|pizd|pidor|pidar|blyad|blyat|dolboeb|gandon|mudak)/u;
export function blockedNickname(value:string):boolean{
  const s=value.normalize('NFKC').toLowerCase().replace(/\p{M}/gu,'');
  const compact=s.replace(/[^\p{L}\p{N}]/gu,'');
  const cyr=[...compact].map(c=>latinToCyr[c]??c).join('');
  const lat=[...compact].map(c=>cyrToLatin[c]??c).join('').replace(/0/g,'o').replace(/1/g,'i').replace(/3/g,'e').replace(/4/g,'a').replace(/5/g,'s').replace(/7/g,'t');
  const tokens=s.split(/[^\p{L}\p{N}]+/u);
  const shortRu=/^\d*(?:сука|суки|суку|сукой|сучка)\d*$/u;
  const shortEn=/^\d*(?:cunt|cunts|bitch|bitches|shit|shits|shitty|khuy|huy|hui|xuy|xui|suka)\d*$/u;
  const harmlessRu=/^(?:под)?страхуй(?:те|ся)?\d*$/u;
  const checkRu=(v:string)=>!harmlessRu.test(v)&&ru.test(v);
  return checkRu(compact)||checkRu(cyr)||en.test(compact)||en.test(lat)||
    [compact,cyr,...tokens].some(t=>shortRu.test(t))||
    [compact,lat,...tokens].some(t=>shortEn.test(t))||
    /^(?:кака|какаш[а-я]*|хер|писька|срань|хуй|ебло|мразь)\d*$/u.test(cyr)||
    tokens.some(t=>/^(?:кака|какашка|хер|писька|мразь)$/u.test(t));
}
export function maskedNickname(number?:number){return number?'Командир #'+number:'Командир';}
export function nickname(value:unknown):string|null{
  if(typeof value!=='string')return null;
  const name=value.normalize('NFKC').trim();
  if([...name].length<2||[...name].length>24||/[\p{Cc}\p{Cf}\p{Zl}\p{Zp}]/u.test(name)||!/[\p{L}\p{N}]/u.test(name)||/^командир(?:[-_ ]?[a-f0-9]{8}|\s*#\s*\d+)?$/iu.test(name)||blockedNickname(name))return null;
  return name;
}
export function publicName(name:string,number?:number){return nickname(name)?name:maskedNickname(number);}
