/** Career is cosmetic; offline counters are client reported. Ranked goals are
 * advanced by Match only, except the one-time migration for existing accounts. */
export const RANK_KEYS=['rank_wins','rank_lv6','rank_top2','rank_star3','rank_lv7','rank_streak3'] as const;
export type RankKey=typeof RANK_KEYS[number];
export type RankGoals=Partial<Record<RankKey,number>>;
export type MatchGoals=Partial<Record<RankKey,boolean>>;
const OBJ=(v:unknown):Record<string,unknown>=>v&&typeof v==='object'&&!Array.isArray(v)?v as Record<string,unknown>:{};
const count=(v:unknown,max=2_000_000_000)=>typeof v==='number'&&Number.isFinite(v)?Math.max(0,Math.min(max,Math.floor(v))):0;
const ids=(v:unknown,max:number)=>Array.isArray(v)?[...new Set(v.filter(x=>Number.isInteger(x)&&x>=0&&x<=max))]:[];
const validModels=[5,11,17];
const persisted=['xp','rounds','winter','rewards'] as const;
const modelFields=['xp','rounds','kills','damage','wins','repair','max_star'] as const;
type Model=Record<string,number|boolean>;
export interface CareerState{
  revision:number;legacyAllowed:boolean;data:Record<string,any>;ranked:RankGoals;earned:number[];
}
export function emptyCareer(legacyAllowed=false):CareerState{return {revision:0,legacyAllowed,data:{models:{},medals:[],pins:[],daily:[0,0,0],weekly:[0,0,0],day:-1,week:-1},ranked:{},earned:[]};}
export function legendEarned(s:CareerState,i:number){
  const m=s.data.models?.[i]??{},r=s.ranked;
  if(s.earned.includes(i))return true;
  if(i===5)return count(m.rounds)>=20&&count(r.rank_wins)>=3&&count(r.rank_lv6)>=5;
  if(i===11)return count(m.wins)>=10&&count(r.rank_top2)>=5&&count(r.rank_star3)>=3;
  if(i===17)return count(m.damage)>=5000&&count(r.rank_lv7)>=3&&count(r.rank_streak3)>=3;
  return false;
}
function legacyEarned(m:Model,i:number){
  return count(m.rounds)>=20&&(i===5?count(m.kills)>=12&&count(m.wins)>=8:i===11?count(m.wins)>=10&&count(m.damage)>=4000:count(m.kills)>=10&&count(m.damage)>=5000);
}
function retainEarned(s:CareerState){for(const i of validModels)if(legendEarned(s,i)&&!s.earned.includes(i))s.earned.push(i);}
const contracts:Record<number,readonly [string,number][]>={
  5:[['rounds',20],['rank_wins',3],['rank_lv6',5]],
  11:[['wins',10],['rank_top2',5],['rank_star3',3]],
  17:[['damage',5000],['rank_lv7',3],['rank_streak3',3]]
};
function goalDone(s:CareerState,i:number,j:number){
  const [key,target]=contracts[i][j];
  return s.earned.includes(i)||count(key.startsWith('rank_')?s.ranked[key as RankKey]:s.data.models?.[i]?.[key])>=target;
}
function advanceGoal(s:CareerState){
  const a=s.data.active_legend_goal;
  if(!Array.isArray(a)||a.length!==2||!validModels.includes(a[0])||!Number.isInteger(a[1])||a[1]<0||a[1]>=3||!goalDone(s,a[0],a[1]))return;
  const start=validModels.indexOf(a[0]);
  for(let offset=0;offset<validModels.length;offset++){
    const i=validModels[(start+offset)%validModels.length];
    for(let j=0;j<3;j++)if(!goalDone(s,i,j)){s.data.active_legend_goal=[i,j];return;}
  }
  s.data.active_legend_goal=[];
}
export function mergeCareer(s:CareerState,raw:unknown,base:unknown):CareerState{
  const v=OBJ(raw),d=s.data;
  const preferences=typeof base==='number'&&base===s.revision;
  for(const key of persisted)d[key]=Math.max(count(d[key]),count(v[key],key==='rewards'?5:undefined));
  d.medals=[...new Set([...ids(d.medals,11),...ids(v.medals,11)])];
  d.shown=[...new Set([...ids(d.shown,20),...ids(v.shown,20)])];
  for(const [period,field] of [['day','daily'],['week','weekly']] as const){
    const stamp=typeof v[period]==='number'?Math.floor(v[period] as number):-1;
    const values=Array.isArray(v[field])?(v[field] as unknown[]).slice(0,3).map(x=>count(x)):null;
    const nowDay=Math.floor((Date.now()+10800000)/86400000),latest=period==='day'?nowDay:Math.floor((nowDay+3)/7);
    if(values?.length===3&&stamp>=d[period]&&stamp<=latest){
      d[field]=stamp===d[period]?values.map((n,i)=>Math.max(n,count(d[field]?.[i]))):values;d[period]=stamp;
    }
  }
  const models=OBJ(v.models),prior=OBJ(d.models);
  for(let i=0;i<18;i++){
    const m=OBJ(models[i]),old=OBJ(prior[i]),out:Model={};
    for(const key of modelFields)out[key]=Math.max(count(old[key]),count(m[key],key==='max_star'?3:undefined));
    out.paint=count(preferences&&m.paint!==undefined?m.paint:old.paint,4);
    out.legend=preferences&&typeof m.legend==='boolean'?m.legend:old.legend===true;
    d.models[i]=out;
  }
  if(s.legacyAllowed){
    // Migration is only available to accounts present before this schema upgrade.
    // These local cosmetics were never server-verifiable in the old clients.
    for(const key of RANK_KEYS)s.ranked[key]=Math.max(count(s.ranked[key]),count(OBJ(v.ranked_goals)[key]));
    for(const i of validModels)if(legacyEarned(d.models[i],i)||ids(v.legend_grandfathered,17).includes(i))if(!s.earned.includes(i))s.earned.push(i);
    s.legacyAllowed=false;
  }
  retainEarned(s);
  for(const i of validModels)if(!legendEarned(s,i))d.models[i].legend=false;
  if(preferences){
    d.pins=ids(v.pins,11).filter(x=>d.medals.includes(x)).slice(0,3);
    d.favorite=count(v.favorite,17);
    d.build=typeof v.build==='number'&&Number.isInteger(v.build)&&v.build>=-1&&v.build<=20?v.build:-1;
    const a=v.active_legend_goal;
    d.active_legend_goal=Array.isArray(a)&&a.length===2&&validModels.includes(a[0])&&Number.isInteger(a[1])&&a[1]>=0&&a[1]<3?a:[];
    for(const k of ['tips','voice'])if(typeof v[k]==='boolean')d[k]=v[k];
    s.revision++;
  }
  advanceGoal(s);
  return s;
}
export function applyMatchCareer(s:CareerState,goals:MatchGoals,place:number){
  for(const key of RANK_KEYS){
    const ok=key==='rank_wins'?place===1:key==='rank_top2'?place<=2&&place>=1:goals[key]===true;
    if(ok)s.ranked[key]=count(s.ranked[key])+1;
  }
  retainEarned(s);
  advanceGoal(s);
  return s;
}
export function allowedStyles(s:CareerState,styles?:number[]){
  return styles?.map((style,i)=>style>=20&&!legendEarned(s,i)?style%4:style);
}
