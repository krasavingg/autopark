import {randomBytes,randomUUID} from 'node:crypto';
import {Battle} from './battle';
import {MatchGoals} from '../career';
import {C, Card, COPIES, RNG, RULES_VERSION, SHOP_ODDS, Slot, STAR, XP_REQ, clamp} from './catalog';
export interface Identity {id:string;name:string;rating:number;bot:boolean;styles?:number[]}
export interface Player extends Identity {
  hp:number;coins:number;lv:number;xp:number;slots:Slot[];shop:number[];frozen:boolean;streak:number;ready:boolean;revision:number;
  eliminatedRound:number|null;eliminationOrder:number;income:number;xpGain:number;roundDamage:number;
}
export interface Action {type:string;turn:number;revision:number;slot?:number;from?:number;to?:number}
type Pair=[number,number];
type Phase='prep'|'battle'|'result'|'end';
const EMPTY=()=>Array<Slot>(23).fill(null);
const STOCK=[0,24,18,15,12,10];
const ROTATION:Pair[][]=[[[0,1],[2,3]],[[0,2],[3,1]],[[0,3],[1,2]]];
const PLANS=['m48 type59 m60 m109 bradley abrams t72 t90','t55 bmp1 isu t72 brem type96 t90 type99','type59 type63 plz type96 wz t72 type99 abrams','m48 type96 isu m109 t72 wz t90 abrams'].map(s=>s.split(' '));
const names=['Барс','Буран','Искра','Механик','Гранит','Сокол','Кедр'];
const validIndex=(v:unknown,n:number):v is number=>Number.isInteger(v)&&Number(v)>=0&&Number(v)<n;
const fieldCount=(p:Player)=>p.slots.slice(0,15).filter(Boolean).length;
export const price=(u:Card)=>C.roster[u.i].cost+2*(u.star-1);
export function botsFor(players:Identity[]):Identity[]{
  const rating=Math.round(players.reduce((sum,p)=>sum+p.rating,0)/players.length);
  const used=new Set(players.map(p=>p.name.toLowerCase()));
  return Array.from({length:4-players.length},(_,i)=>{
    const name=names.find(n=>!used.has(n.toLowerCase()))??'Бот '+(i+1);used.add(name.toLowerCase());
    return {id:'bot-'+randomUUID(),name,rating,bot:true};
  });
}
export class Match {
  readonly armies:string[];
  readonly id=randomUUID();readonly createdAt:number;readonly players:Player[];
  readonly career:Record<string,MatchGoals>={};
  // One shuffled deck for all seats, isolated from the economy and combat RNG.
  private deck=Array.from({length:9},(_,i)=>i);
  private orders:number[][]=[[],[],[],[]];
  private offers:number[][]=[[],[],[],[]];
  private rng:RNG;turn=1;phase:Phase='prep';deadline=0;
  pairs:Pair[]=[];battles:Battle[]=[];strikeUntil:number[]=[];bye:number[]=[];
  private scouting:Slot[][]=[];private lastStep=0;private endAt=0;private eliminationSeq=0;
  lastResult:{round:number;pairs:Pair[];deltas:number[]} | null=null;
  constructor(identities:Identity[],now:number,seed=randomBytes(4).readUInt32LE()){
    if(identities.length!==4||new Set(identities.map(x=>x.id)).size!==4)throw Error('Four distinct seats required');
    // Independent draw, sampled once per lobby, shared by all seats.
    const bag=Object.keys(C.NATIONS), chooser=new RNG(seed^0x35ecb719);
    this.armies=Array.from({length:3},()=>bag.splice(chooser.int(bag.length),1)[0]);
    const draft=new RNG(seed^0x1588);
    for(let i=8;i>0;i--){
      const j=draft.int(i+1);
      [this.deck[i],this.deck[j]]=[this.deck[j],this.deck[i]];
    }
    this.createdAt=now;this.rng=new RNG(seed);
    this.players=identities.map(p=>({...p,hp:50,coins:7,lv:2,xp:0,slots:EMPTY(),shop:[],frozen:false,streak:0,ready:false,revision:0,eliminatedRound:null,eliminationOrder:0,income:0,xpGain:0,roundDamage:0}));
    this.prepare(now);
  }
  stock(){
    const stock=C.roster.map(d=>this.armies.includes(d.nation)?STOCK[d.cost]:0);
    for(const p of this.players)if(p.hp>0){
      for(const u of p.slots)if(u)stock[u.i]-=COPIES[u.star];
      for(const i of p.shop)if(i>=0)stock[i]--;
    }
    return stock;
  }
  private draw(p:Player){
    // Current offers reserve inventory; release them before drawing.
    p.shop=[];
    const stock=this.stock(),cards:number[]=[];
    for(let k=0;k<5;k++){
      const weights=SHOP_ODDS[String(p.lv)].map((w,tier)=>stock.some((n,i)=>n>0&&C.roster[i].cost===tier+1&&cards.filter(x=>x===i).length<3)?w:0);
      const tier=this.rng.weighted(weights);
      if(tier<0){cards.push(-1);continue;}
      const i=this.rng.weighted(stock.map((n,j)=>C.roster[j].cost===tier+1&&cards.filter(x=>x===j).length<3?Math.max(0,n):0));
      cards.push(i);if(i>=0)stock[i]--;
    }
    p.shop=cards;
  }
  private experience(p:Player,n:number){
    if(p.lv>=8)return;
    p.xp+=n;
    while(p.lv<8&&p.xp>=XP_REQ[String(p.lv)]){p.xp-=XP_REQ[String(p.lv)];p.lv++;if(p.lv===8)p.xp=0;}
  }
  private buy(p:Player,shopSlot:number){
    const i=p.shop[shopSlot];if(i===undefined||i<0||p.coins<C.roster[i].cost)throw Error('NOT_AVAILABLE');
    let slot=p.slots.indexOf(null,15);
    if(slot<0){if(p.slots.filter(u=>u?.i===i&&u.star===1).length<2)throw Error('RESERVE_FULL');slot=23;p.slots.push(null);}
    p.slots[slot]={i,star:1};p.coins-=C.roster[i].cost;p.shop[shopSlot]=-1;
    for(const star of [1,2]){
      const ids=p.slots.flatMap((u,j)=>u?.i===i&&u.star===star?[j]:[]);
      if(ids.length<3)break;
      p.slots[ids[0]]={i,star:star+1};p.slots[ids[1]]=p.slots[ids[2]]=null;
    }
    p.slots.length=23;
  }
  private autofill(p:Player){
    for(let i=15;i<23&&fieldCount(p)<p.lv;i++)if(p.slots[i]){p.slots[p.slots.indexOf(null)]=p.slots[i];p.slots[i]=null;}
  }
  private bot(p:Player,seat:number){
    const plan=PLANS[seat%PLANS.length],priority=(i:number)=>{const j=plan.indexOf(C.roster[this.armies.indexOf(C.roster[i].nation)*6+i%6].id);return j<0?0:10-j;};
    const bank=p.hp<16?0:Math.min(16,Math.floor(this.turn/3)*8),style=seat%4;
    if(p.lv<Math.min(8,2+Math.floor((this.turn+1)/2))&&p.coins>=bank+3&&p.slots.filter(Boolean).length>=p.lv){p.coins-=3;this.experience(p,2);}
    for(let pass=0;pass<6;pass++){
      const candidates=p.shop.map((i,k)=>({i,k,val:i<0?-1:priority(i)+(p.slots.some(u=>u?.i===i)?12:0)})).filter(a=>a.i>=0).sort((a,b)=>b.val-a.val);
      for(const a of candidates){
        const size=p.slots.filter(Boolean).length,d=C.roster[a.i];
        if(size>=p.lv&&priority(a.i)===0)continue;
        if(size>=p.lv+2&&p.coins<d.cost+bank)continue;
        if(size>=p.lv+6&&a.val<12)continue;
        if(p.slots.some(u=>u?.i===a.i&&u.star===3))continue;
        try{this.buy(p,a.k);}catch{/* invalid/unaffordable offer */}
      }
      if(p.coins<bank+5||this.turn===1||style===0&&p.coins<16)break;
      p.coins-=2;this.draw(p);
    }
    const units=p.slots.filter((u):u is Card=>Boolean(u));
    const score=(u:Card)=>STAR[u.star]*(1+.32*C.roster[u.i].cost)*(1+.025*priority(u.i));
    units.sort((a,b)=>score(b)-score(a));p.slots=EMPTY();
    units.slice(p.lv).forEach((u,i)=>{if(i<8)p.slots[15+i]=u;});
    const roles=['heavy','main','recon','support','artillery'];
    for(const u of units.slice(0,p.lv).sort((a,b)=>roles.indexOf(C.roster[a.i].role)-roles.indexOf(C.roster[b.i].role))){
      const order=roles.indexOf(C.roster[u.i].role)>=3?[14,10,12,13,11,8,6,7]:[7,9,5,8,6,12,14,10];
      const k=order.find(k=>!p.slots[k])??p.slots.indexOf(null);p.slots[k]=u;
    }
    // Bots do not keep unused cards reserved.
    p.shop=[];p.ready=true;
  }
  private prepare(now:number){
    this.phase='prep';this.deadline=now+Math.min(60,27+this.turn*3)*1000;
    this.battles=[];this.strikeUntil=[];this.scouting=this.players.map(p=>structuredClone(p.slots));
    for(const p of this.players){p.ready=p.hp<=0;p.revision++;p.roundDamage=0;p.income=0;p.xpGain=0;if(!p.frozen||p.hp<=0)p.shop=[];}
    const stage=[4,9,15].indexOf(this.turn);
    this.offers=this.players.map(p=>stage<0||p.hp<=0?[]:this.deck.slice(stage*3,stage*3+3));
    // Rotate shop dealing order so the same player does not always reserve first.
    for(let step=0;step<4;step++){
      const i=(step+this.turn-1)%4,p=this.players[i];
      if(p.hp<=0)continue;
      if(!p.frozen)this.draw(p);
      p.frozen=false;
      if(p.bot)this.bot(p,i);
    }
    this.pairSurvivors();
  }
  private pairSurvivors(){
    const live=this.players.flatMap((p,i)=>p.hp>0?[i]:[]);
    this.bye=[];
    if(live.length===4)this.pairs=ROTATION[(this.turn-1)%3].map(p=>[...p] as Pair);
    else if(live.length===3){
      // A rotating bye receives base income, not a free win / HQ damage.
      const bye=live[(this.turn-1)%3];this.bye=[bye];this.pairs=[live.filter(i=>i!==bye) as Pair];
    }else this.pairs=live.length===2?[live as Pair]:[];
  }
  /** Leaving is an authoritative elimination, not a disconnect. The committed
   * battle (if any) can still resolve for the other players in that round. */
  surrender(playerId:string,now:number){
    const p=this.players.find(p=>p.id===playerId&&!p.bot);
    if(!p)throw Error('NOT_MEMBER');
    if(this.phase==='end'||p.hp<=0)return;
    p.hp=0;p.eliminatedRound=this.turn;p.eliminationOrder=++this.eliminationSeq;p.ready=true;p.shop=[];p.frozen=false;
    p.income=0;p.xpGain=0;p.roundDamage=0;p.revision++;
    if(this.players.filter(q=>q.hp>0).length<=1){this.end(now);return;}
    if(this.phase==='prep'){
      // Re-pair only. Do not reset the remaining players' shops, XP or timer.
      this.pairSurvivors();
      if(this.players.every(q=>q.ready))this.launch(now);
    }
  }
  /** No spectator or human combatant remains. Resolve the bot-only remainder
   * by the existing HQ-HP tie breaker rather than consuming server time. */
  finishUnobserved(now:number){
    if(this.phase!=='end'&&this.players.every(p=>p.bot||p.hp<=0))this.end(now);
  }
  private end(now:number){this.phase='end';this.endAt=now;this.deadline=0;}
  action(playerId:string,a:Action,now:number){
    const p=this.players.find(p=>p.id===playerId&&!p.bot);
    if(!p)throw Error('NOT_MEMBER');
    if(this.phase!=='prep'||now>=this.deadline||p.hp<=0||p.ready)throw Error('PHASE_LOCKED');
    if(a.turn!==this.turn||a.revision!==p.revision)throw Error('STALE_STATE');
    switch(a.type){
      case 'doctrine':{
        const seat=this.players.indexOf(p);
        if(!validIndex(a.slot,9)||!this.offers[seat].includes(a.slot))throw Error('BAD_SLOT');
        this.orders[seat].push(a.slot);
        this.offers[seat]=[];
        break;
      }
      case 'buy':if(!validIndex(a.slot,5))throw Error('BAD_SLOT');this.buy(p,a.slot);break;
      case 'sell':if(!validIndex(a.slot,23)||!p.slots[a.slot])throw Error('BAD_SLOT');p.coins+=price(p.slots[a.slot]!);p.slots[a.slot]=null;break;
      case 'move':{
        if(!validIndex(a.from,23)||!validIndex(a.to,23)||!p.slots[a.from])throw Error('BAD_SLOT');
        if(a.from>=15&&a.to<15&&!p.slots[a.to]&&fieldCount(p)>=p.lv)throw Error('FIELD_FULL');
        [p.slots[a.from],p.slots[a.to]]=[p.slots[a.to],p.slots[a.from]];break;
      }
      case 'roll':if(p.coins<2)throw Error('NOT_ENOUGH_COINS');p.coins-=2;p.frozen=false;this.draw(p);break;
      case 'xp':if(p.lv>=8||p.coins<3)throw Error('NOT_AVAILABLE');p.coins-=3;this.experience(p,2);break;
      case 'freeze':p.frozen=!p.frozen;break;
      case 'ready':if(!fieldCount(p))throw Error('FIELD_EMPTY');p.ready=true;break;
      default:throw Error('UNKNOWN_ACTION');
    }
    p.revision++;
    if(this.players.every(p=>p.ready))this.launch(now);
  }
  private launch(now:number){
    for(const p of this.players){if(p.hp>0&&!p.ready&&fieldCount(p)===0)this.autofill(p);p.ready=true;}
    this.phase='battle';this.deadline=0;this.lastStep=now;
    // Same default for bots, disconnected players and older APKs.
    this.offers.forEach((choices,i)=>{
      if(choices.length&&this.players[i].hp>0)this.orders[i].push(choices[0]);
    });
    this.offers=[[],[],[],[]];
    this.battles=this.pairs.map(([a,b])=>{
      const fight=new Battle(new RNG(this.rng.int(2**32)),this.players[a].slots,this.players[b].slots);
      fight.doctrines(0,this.orders[a]);
      fight.doctrines(1,this.orders[b]);
      return fight;
    });
    this.strikeUntil=this.battles.map(()=>0);
  }
  private reward(p:Player,delta:number,bye=false){
    if(!bye)p.streak=delta>0?Math.max(0,p.streak)+1:delta<0?Math.min(0,p.streak)-1:0;
    const bonus=bye?0:(delta>0?1:0)+(p.streak>0&&p.streak%3===0?1:0)+clamp(Math.floor(-p.streak/2),0,3);
    p.income=5+Math.min(3,Math.floor(p.coins/8))+bonus;p.coins+=p.income;
    p.xpGain=Number(p.lv<8);this.experience(p,1);
  }
  private settle(now:number){
    const deltas=this.battles.map(b=>b.result!),eliminationOrder=++this.eliminationSeq;
    this.lastResult={round:this.turn,pairs:this.pairs,deltas};
    for(let i=0;i<this.pairs.length;i++){
      const [a,b]=this.pairs[i],delta=deltas[i];
      for(const [seat,score] of [[a,delta],[b,-delta]]){
        const p=this.players[seat];if(p.hp<=0)continue;p.roundDamage=Math.max(0,-score);p.hp=Math.max(0,p.hp-p.roundDamage);
        if(p.hp===0){p.eliminatedRound=this.turn;p.eliminationOrder=eliminationOrder;p.shop=[];p.frozen=false;}
        else this.reward(p,score);
        if(!p.bot){
          const goals=this.career[p.id]??={};
          if(p.lv>=6)goals.rank_lv6=true;
          if(p.lv>=7)goals.rank_lv7=true;
          if(p.streak>=3)goals.rank_streak3=true;
          if(this.battles[i].report().some(u=>u.side===Number(seat===b)&&!u.aux&&u.star>=3))goals.rank_star3=true;
        }
      }
    }
    for(const seat of this.bye)if(this.players[seat].hp>0)this.reward(this.players[seat],0,true);
    const live=this.players.filter(p=>p.hp>0);
    // Guard against endless all-draw matches. Ties at turn cap are resolved by HQ HP.
    if(live.length<=1||this.turn>=100){this.end(now);return;}
    this.phase='result';this.deadline=now+4000;
  }
  tick(now:number):boolean{
    if(this.phase==='prep'&&now>=this.deadline){this.launch(now);return true;}
    if(this.phase==='result'&&now>=this.deadline){this.turn++;this.prepare(now);return true;}
    if(this.phase!=='battle')return false;
    let changed=false;
    // Bounded catchup; keep each authoritative simulation step exactly 100 ms.
    for(let steps=0;steps<5&&now-this.lastStep>=100;steps++){
      this.lastStep+=100;changed=true;
      for(let i=0;i<this.battles.length;i++){
        const b=this.battles[i];if(b.result!==null){b.shots=[];b.casts=[];continue;}b.step();
        if(b.result!==null)this.strikeUntil[i]=this.lastStep+1450+(b.result===0?0:3150);
      }
    }
    if(this.battles.every((b,i)=>b.result!==null&&now>=this.strikeUntil[i])){this.settle(now);return true;}
    return changed;
  }
  placements(){
    // Simultaneous combat eliminations share a place. Earlier surrender
    // events are ordered before later eliminations, even in the same round.
    const compare=(a:Player,b:Player)=>{
      if(a.hp>0||b.hp>0)return a.hp-b.hp;
      return (a.eliminatedRound??0)-(b.eliminatedRound??0)||a.eliminationOrder-b.eliminationOrder;
    };
    return this.players.map(p=>({id:p.id,name:p.name,bot:p.bot,rating:p.rating,place:1+this.players.filter(q=>compare(q,p)>0).length,hp:p.hp}));
  }
  // Only public, changing state. Identical for all spectators of this field.
  battleFrame(selected:number,now:number,includeFx=true){
    const b=this.battles[selected];
    return {id:this.id,round:this.turn,serverTime:now,watch:selected,
      battleStatuses:this.battles.map((fight,i)=>({result:fight.result,strikeStartAt:fight.result===null?0:this.strikeUntil[i]-(fight.result===0?0:3150),strikeUntil:this.strikeUntil[i]})),
      battle:b?{...b.snapshot(includeFx),strikeStartAt:b.result===null?0:this.strikeUntil[selected]-(b.result===0?0:3150),strikeUntil:this.strikeUntil[selected],pair:this.pairs[selected]}:null,
    };
  }
  encodeFrame(field:number,now:number){
    const frame=this.battleFrame(field,now);
    if(!frame.battle)throw Error('BAD_FIELD');
    // Wire order matches online_client.gd. All values are absolute, never deltas.
    const units=frame.battle.units.map(u=>[u.uid,u.i,u.star,u.side,u.p.x,u.p.y,u.hp,u.maxhp,u.angle,u.cast_at,u.rage,u.shield,u.aux,u.dealt]);
    return JSON.stringify({type:'battle_frame',data:{...frame,battle:{...frame.battle,units}}});
  }
  view(id:string,now:number,watch?:number,includeFx=true){
    const me=this.players.findIndex(p=>p.id===id&&!p.bot);
    if(me<0)throw Error('NOT_MEMBER');
    const ownPair=this.pairs.findIndex(p=>p.includes(me));
    const selected=validIndex(watch,this.pairs.length)?watch:Math.max(0,ownPair);
    return {...this.battleFrame(selected,now,includeFx),armies:this.armies,rulesVersion:RULES_VERSION,phase:this.phase,deadline:this.deadline,me,bye:this.bye,pairs:this.pairs,
      players:this.players.map((p,i)=>({id:p.id,name:p.name,bot:p.bot,rating:p.rating,styles:p.styles,hp:p.hp,lv:p.lv,ready:p.ready,eliminatedRound:p.eliminatedRound,
        slots:i===me? p.slots : this.phase==='prep'?this.scouting[i].slice(0,15):p.slots.slice(0,15),
        ...(i===me?{coins:p.coins,xp:p.xp,shop:p.shop,frozen:p.frozen,revision:p.revision,streak:p.streak,income:p.income,xpGain:p.xpGain,roundDamage:p.roundDamage}:{})})),
      choices:this.offers[me].slice(),orders:this.orders[me].slice(),
      stock:this.phase==='prep'?this.stock():null,
      report:(this.phase==='result'||this.phase==='end')&&this.lastResult?.round===this.turn&&ownPair>=0 ? this.battles[ownPair]?.report():undefined,
      results:this.lastResult,placements:this.phase==='end'?this.placements():null};
  }
  get finishedAt(){return this.endAt;}
}

