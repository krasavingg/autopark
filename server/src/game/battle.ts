import { C, ABILITIES, Group, NATIONS, ROLES, RNG, Slot, STAR, clamp } from './catalog';
type Point={x:number;y:number};
const distance2=(a:Point,b:Point)=>(a.x-b.x)**2+(a.y-b.y)**2;
const distance=(a:Point,b:Point)=>Math.sqrt(distance2(a,b));
const direction=(a:Point,b:Point)=>{const d=distance(a,b)||1;return {x:(b.x-a.x)/d,y:(b.y-a.y)/d};};
interface Unit {
  uid:number; parent:number|null;targetUid:number;avoid:number;i:number;star:number;side:number;p:Point;hp:number;maxhp:number;dmg:number;armor:number;
  taken:number;blocked:number;kills:number;repaired:number;fired:number;death:number;cd:number;healcd:number;dealt:number;aim:Point;angle:number;cast_at:number;heal:number;reload:number;role_bonus:number;
  synergy:number;lastHit:number;reserve:number;spent:boolean;
  rage:number;gain:number;stun:number;slow:number;buff:number;mark:number;breach:number;guard:number;shield:number;until:number;
  aux:boolean;expires:number;
}
export interface Shot {from:Point;to:Point;side:number;arc:boolean}
export interface Cast {id:string;uid:number;from:Point;targets:Point[]}
function bonus(team:Slot[],key:'nation'|'role'|'spirit',value:string,group:Group){
  const count=new Set(team.filter(u=>u&&C.roster[u.i][key]===value).map(u=>u!.i)).size;
  // 6+2 requires two distinct vehicles from a single second army, never bench copies.
  if(key==='nation'&&count===6&&group.combined!==undefined){
    const partners=team.filter((u):u is NonNullable<Slot>=>!!u&&C.roster[u.i].nation!==value);
    if(partners.length===2&&partners[0].i!==partners[1].i&&
       C.roster[partners[0].i].nation===C.roster[partners[1].i].nation)return group.combined;
  }
  return group.threshold.reduce((last,n,i)=>count>=n?group.values[i]:last,0);
}
/** Port of native battle.gd; 10 authoritative ticks/sec, no client RNG. */
export class Battle {
  units:Unit[]=[];shots:Shot[]=[];casts:Cast[]=[];events:string[]=[];result:number|null=null;tick=0;
  private casting:Cast|null=null;
  constructor(private rng:RNG,first:Slot[],second:Slot[]){this.side(first,0);this.side(second,1);}
  get time(){return this.tick/10;}
  private side(board:Slot[],side:number){
    const team=board.slice(0,15);
    team.forEach((card,slot)=>{
      if(!card)return;
      const d=C.roster[card.i],n=bonus(team,'nation',d.nation,NATIONS[d.nation]),r=bonus(team,'role',d.role,ROLES[d.role]),mult=STAR[card.star];
      const hp=d.hp*mult*(d.nation==='ru'?1+n:1);
      const x=slot%5,y=3+Math.floor(slot/5),p=side?{x:4-x,y:5-y}:{x,y};
      this.units.push({uid:this.units.length,parent:null,targetUid:-1,avoid:0,i:card.i,star:card.star,side,p,hp,maxhp:hp,dmg:d.damage*mult*(d.nation==='us'?1+n:1)*(d.role==='main'?1+r:1),
        armor:d.armor+(d.role==='heavy'?r:0),cd:this.rng.range(.22,.6),healcd:1,taken:0,blocked:0,kills:0,repaired:0,fired:0,death:-1,dealt:0,aim:p,angle:side?Math.PI:0,cast_at:-2,
        heal:mult*(23+4*d.cost)*(1+r),reload:d.reload/(1+(d.nation==='cn'?n:0)+(d.role==='recon'?r:0)),
        synergy:n,lastHit:-1,reserve:0,spent:false,role_bonus:r,rage:15,gain:d.spirit?1+bonus(team,'spirit','spirit',C.SPIRITS.spirit):1,
        stun:0,slow:0,buff:0,mark:0,breach:0,guard:0,shield:0,until:0,aux:false,expires:100});
    });
  }
  private linked(a:Unit){
    return this.units.some(u=>u!==a&&u.side===a.side&&!u.aux&&u.hp>0&&distance2(a.p,u.p)<=2.25);
  }
  private hit(a:Unit,b:Unit,factor:number){
    if(b.hp<=0||factor<=0)return;
    const armor=clamp(b.armor+(b.guard>this.time?.15:0)-(b.breach>this.time?.1:0),0,.75);
    const nation=C.roster[a.i].nation;
    if(nation==='de'&&a.lastHit===b.uid)factor*=1+a.synergy;
    if(nation==='fr'&&a.synergy&&this.linked(a))factor*=1+a.synergy;
    a.lastHit=b.uid;
    const damage=a.dmg*factor*(1-armor)*(b.mark>this.time?1.25:1);
    let absorbed=Math.min(b.shield,damage);b.shield-=absorbed;
    const extra=Math.min(b.reserve,damage-absorbed);b.reserve-=extra;absorbed+=extra;
    const lost=Math.min(b.hp,damage-absorbed);
    a.dealt+=lost;b.taken+=lost;b.blocked+=absorbed;b.hp=Math.max(0,b.hp-damage+absorbed);
    if(!b.spent&&b.hp>0&&b.hp<=b.maxhp*.5&&C.roster[b.i].nation==='gb'){
      b.spent=true;b.reserve=b.maxhp*b.synergy;
    }
    if(b.hp<=0){b.death=this.time;if(!b.aux)a.kills++;}
    b.rage+=(4+30*(damage-absorbed)/b.maxhp)*b.gain;this.casting?.targets.push(b.p);
  }
  private shield(u:Unit,f:number){this.casting?.targets.push(u.p);u.shield=Math.max(u.shield,u.maxhp*f);u.until=this.time+4;}
  private heal(a:Unit,u:Unit,v:number){a.repaired+=Math.min(v,u.maxhp-u.hp);this.casting?.targets.push(u.p);u.hp=Math.min(u.maxhp,u.hp+v);}
  private cast(a:Unit,b:Unit,foes:Unit[],allies:Unit[],wounded:Unit[]){
    const id=C.roster[a.i].id,t=this.time;
    if(['m113','wz','berge','fv','dcl'].includes(id)&&!wounded.length)return false;
    if(ABILITIES[id].kind==='defense'&&a.hp>=a.maxhp*.9&&distance(a.p,b.p)>C.roster[a.i].range+1)return false;
    a.rage=0;a.cd=Math.max(a.cd,.24);a.aim=b.p;a.cast_at=t;
    this.casting={id,uid:a.uid,from:a.p,targets:[]};this.casts.push(this.casting);
    this.events.push(t.toFixed(1)+' '+(a.side===0?'▲':'▼')+' '+C.roster[a.i].name+' / '+ABILITIES[id].name);
    switch(id){
      case 'leo1':this.hit(a,b,1.8);b.breach=t+3;break;
      case 'luchs':this.hit(a,b,.9);b.mark=t+3;break;
      case 'pzh':this.hit(a,b,1.05);this.hit(a,b,1.05);break;
      case 'leo4':this.shield(a,.22);a.guard=t+3;break;
      case 'berge':this.heal(a,wounded[0],wounded[0].maxhp*.28);wounded[0].stun=0;break;
      case 'leo7':this.hit(a,b,a.lastHit===b.uid?2.4:1.7);break;
      case 'cent':this.hit(a,b,b.hp>b.maxhp*.5?2.2:1.65);break;
      case 'fv':{const v=wounded[0];this.heal(a,v,v.maxhp*(v.hp<v.maxhp*.5?.35:.2));break;}
      case 'as90':case 'caesar':{
        const slow=id==='as90';
        for(const v of [b,...foes.filter(x=>x!==b)])if(distance(v.p,b.p)<=(slow?1.4:1.5)){
          this.hit(a,v,slow?(v===b?1.45:.4):(v===b?1.3:.5));
          if(slow)v.slow=t+2;
        }break;
      }
      case 'chief':this.shield(a,.2);a.guard=t+5;break;
      case 'warrior':this.hit(a,b,1.55);b.slow=t+4;break;
      case 'chall':{
        this.shield(a,.24);
        const v=allies.filter(x=>x!==a&&x.hp>0&&!x.aux).sort((x,y)=>distance2(x.p,a.p)-distance2(y.p,a.p))[0];
        if(v)this.shield(v,.23);break;
      }
      case 'amx50':this.hit(a,b,1.2);this.shield(a,.12);break;
      case 'amx10':this.hit(a,b,1);b.mark=t+2.5;b.slow=t+1;break;
      case 'amx30':this.hit(a,b,1);this.hit(a,b,1);a.buff=t+2;break;
      case 'dcl':{
        const v=wounded.slice().sort((x,y)=>distance2(x.p,a.p)-distance2(y.p,a.p))[0];
        this.heal(a,v,v.maxhp*.3);this.shield(v,.09);break;
      }
      case 'leclerc':this.hit(a,b,1.9);if(this.linked(a))this.hit(a,b,.55);break;
      case 't55': this.hit(a,b,2.2);break;
      case 'bmp1':this.hit(a,b,.8);b.mark=t+4;break;
      case 'isu':case 'm109':case 'plz':{
        const [main,splash]={isu:[1.6,.55],m109:[1.35,.6],plz:[1.15,.45]}[id];
        for(const v of [b,...foes.filter(x=>x!==b)])if(distance(v.p,b.p)<=1.4){this.hit(a,v,v===b?main:splash);if(id==='plz')v.slow=t+3;}break;
      }
      case 't72':this.shield(a,.3);break;
      case 'm60':this.shield(a,.25);a.guard=t+4;break;
      case 'abrams':this.shield(a,.3);for(const v of allies.filter(v=>v!==a&&v.hp>0).sort((x,y)=>distance2(x.p,a.p)-distance2(y.p,a.p)).slice(0,2))this.shield(v,.14);break;
      case 'brem':{
        const old=allies.find(v=>v.aux&&v.parent===a.uid&&v.hp>0);
        if(old){this.casting.targets.push(old.p);old.expires=t+7;a.repaired+=old.maxhp-old.hp;old.hp=old.maxhp;break;}
        const maxhp=135*STAR[a.star],p={x:a.p.x+(a.p.x<2?.38:-.38),y:a.p.y};
        this.units.push({...a,uid:this.units.length,parent:a.uid,aux:true,expires:t+7,maxhp,hp:maxhp,heal:42*STAR[a.star],healcd:.25,taken:0,blocked:0,kills:0,repaired:0,fired:0,death:-1,dealt:0,p});
        this.casting.targets.push(p);break;
      }
      case 't90':case 'bradley':for(let k=0;k<(id==='t90'?2:3);k++){const v=foes.find(v=>v.hp>0&&distance(a.p,v.p)<=C.roster[a.i].range);if(v)this.hit(a,v,id==='t90'?1.1:.65);}break;
      case 'm48':this.hit(a,b,1.8);b.breach=t+4;break;
      case 'm113':case 'wz':for(const v of wounded.slice(0,id==='m113'?1:2))this.heal(a,v,v.maxhp*(id==='m113'?.3:.25));break;
      case 'type59':this.hit(a,b,1.3);b.stun=t+1.5;break;
      case 'type63':case 'type96':a.buff=t+4;if(id==='type96')this.heal(a,a,a.maxhp*.22);break;
      case 'type99':this.hit(a,b,2.1);{const v=foes.filter(v=>v!==b&&distance(v.p,b.p)<=2.8).sort((x,y)=>distance2(x.p,b.p)-distance2(y.p,b.p))[0];if(v)this.hit(a,v,.5);}break;
    }
    this.casting=null;return true;
  }
  step(){
    if(this.result!==null)return;
    this.tick++;const t=this.time;this.shots=[];this.casts=[];
    const order=this.tick%2?[...this.units].reverse():[...this.units];
    for(const u of order){if(u.until<=t)u.shield=0;if(u.expires<=t)u.hp=0;}
    const teams=[this.units.filter(u=>u.side===0&&u.hp>0),this.units.filter(u=>u.side===1&&u.hp>0)];
    for(const a of order){
      if(a.hp<=0)continue;const d=C.roster[a.i],foes=teams[1-a.side].filter(v=>v.hp>0);
      if(!foes.length)continue;
      let b=foes[0];for(const v of foes)if(distance2(v.p,a.p)<distance2(b.p,a.p))b=v;
      const previous=foes.find(v=>v.uid===a.targetUid);
      if(previous&&distance(previous.p,a.p)<=distance(b.p,a.p)+.25)b=previous;
      a.targetUid=b.uid;
      if(a.rage>=99&&['bradley','t90'].includes(d.id))foes.sort((x,y)=>distance2(x.p,a.p)-distance2(y.p,a.p));
      const allies=teams[a.side],wounded=d.role==='support'?allies.filter(v=>v.hp>0&&v.hp<v.maxhp&&distance(v.p,a.p)<=3.2).sort((x,y)=>x.hp/x.maxhp-y.hp/y.maxhp):[];
      a.rage+=.7*a.gain;a.healcd-=.1;a.cd-=.1*(a.slow>t?.65:1)*(a.buff>t?(d.id==='type63'?1.5:1.35):1);
      if(a.stun>t)continue;
      if(d.role==='support'&&a.healcd<=0){const v=wounded.find(v=>v!==a);if(v){this.heal(a,v,a.heal);a.healcd=a.aux?1.05:1.35;}}
      if(a.aux)continue;
      const desiredAngle=Math.atan2(b.p.y-a.p.y,b.p.x-a.p.x)+Math.PI/2;
      const angleDelta=Math.atan2(Math.sin(desiredAngle-a.angle),Math.cos(desiredAngle-a.angle));
      a.angle+=angleDelta*.45;
      const dist=distance(a.p,b.p),near=dist<=d.range;
      if(a.rage>=99.999&&(dist<=d.range+.02||ABILITIES[d.id].kind!=='attack')&&this.cast(a,b,foes,allies,wounded))continue;
      if(!near){
        const walk=({recon:.118,heavy:.063,artillery:.056} as Record<string,number>)[d.role]??.078;
        const f=Math.min(dist-d.range+.025,walk*(a.buff>t&&d.id==='type63'?1.3:1)),dir=direction(a.p,b.p);
        let dx=dir.x*f,dy=dir.y*f;
        let avoidTarget=0;
        for(const v of allies)if(v!==a&&v.hp>0)avoidTarget=Math.max(avoidTarget,clamp((.62-distance(v.p,{x:a.p.x+dx,y:a.p.y+dy}))/.25,0,1)*.8);
        a.avoid+=(avoidTarget-a.avoid)*.35;
        const k=a.avoid*(a.uid%2?1:-1),length=Math.hypot(dx,dy);
        [dx,dy]=[dx+dy*k,dy-dx*k];const adjusted=Math.hypot(dx,dy);
        if(adjusted>length&&adjusted>0){dx*=length/adjusted;dy*=length/adjusted;}
        a.p={x:clamp(a.p.x+dx,-.2,4.2),y:clamp(a.p.y+dy,-.2,5.2)};
      }else if(a.cd<=0){
        a.cd=a.reload;a.fired++;this.shots.push({from:a.p,to:b.p,side:a.side,arc:d.role==='artillery'});this.hit(a,b,this.rng.range(.91,1.09));a.rage+=18*a.gain;
        if(d.role==='artillery')for(const v of foes)if(v!==b&&distance(b.p,v.p)<1.15)this.hit(a,v,a.role_bonus);
      }
    }
    const stars=[0,0],hp=[0,0],total=[0,0];
    for(const u of this.units)if(!u.aux){total[u.side]+=u.maxhp;hp[u.side]+=u.hp;if(u.hp>0)stars[u.side]+=u.star;}
    if(this.tick>=350||Math.min(...stars)===0){
      const diff=hp[0]/Math.max(total[0],1)-hp[1]/Math.max(total[1],1);
      this.result=Math.abs(diff)<.01&&(Math.min(...stars)>0||Math.max(...stars)===0)?0:diff>0?stars[0]:-stars[1];
    }
  }
  // Each side gets only the modifiers committed by Match before tick 1.
  doctrines(side:number,ids:number[]){
    if(this.tick!==0)throw Error('PHASE_LOCKED');
    for(const u of this.units){
      if(u.side!==side)continue;
      const role=C.roster[u.i].role,has=(i:number)=>ids.includes(i);
      const hp=(has(0)?2:0)+(has(3)&&role==='heavy'?5:0)+(has(7)&&role==='recon'?5:0)+(has(8)&&u.p.y===(side?2:3)?3:0);
      const hit=(has(1)?1:0)+(has(4)&&role==='main'?4:0)+(has(6)&&role==='artillery'?5:0);
      u.hp=u.maxhp*=1+Math.min(7,hp)/100;
      u.dmg*=1+hit/100;
      if(has(2))u.reload/=1.02;
      if(has(5))u.heal*=1.06;
    }
  }
  report(){
    return this.units.map(({uid,parent,i,star,side,aux,dealt,taken,blocked,kills,repaired,fired,death,hp})=>
      ({uid,parent,i,star,side,aux,dealt,taken,blocked,kills,repaired,fired,death,hp}));
  }
  snapshot(includeFx=true){
    const units=this.units.map(u=>({uid:u.uid,i:u.i,star:u.star,side:u.side,p:u.p,hp:u.hp,maxhp:u.maxhp,angle:u.angle,cast_at:u.cast_at,rage:clamp(u.rage,0,100),shield:u.shield+u.reserve,aux:u.aux,dealt:u.dealt}));
    return {tick:this.tick,result:this.result,units,shots:includeFx?this.shots:[],casts:includeFx?this.casts:[]};
  }
}
