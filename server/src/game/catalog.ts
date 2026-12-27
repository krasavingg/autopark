import data from './catalog.json';
export const C=data;
export const RULES_VERSION='fronts-0.7.0';
export type UnitDef=typeof C.roster[number];
export type Card={i:number;star:number};
export type Slot=Card|null;
export type Group={combined?:number;threshold:number[];values:number[]};
export const STAR=[0,1,1.65,2.65];
export const COPIES=[0,1,3,9];
export const NATIONS=C.NATIONS as Record<string,Group>;
export const ROLES=C.ROLES as Record<string,Group>;
export const ABILITIES=C.ABILITIES as Record<string,{name:string;kind:string}>;
export const XP_REQ=C.XP_REQ as Record<string,number>;
export const SHOP_ODDS=C.SHOP_ODDS as Record<string,number[]>;
export const clamp=(n:number,min:number,max:number)=>Math.max(min,Math.min(max,n));
// A private deterministic PRNG per match (seed generated on server).
export class RNG {
  constructor(private state:number){this.state=state>>>0;}
  next(){this.state=(this.state+0x6D2B79F5)>>>0;let t=this.state;t=Math.imul(t^(t>>>15),t|1);t^=t+Math.imul(t^(t>>>7),t|61);return ((t^(t>>>14))>>>0)/4294967296;}
  int(n:number){return Math.floor(this.next()*n);}
  range(a:number,b:number){return a+(b-a)*this.next();}
  weighted(w:number[]){const total=w.reduce((a,b)=>a+b,0);if(total<=0)return -1;let r=this.next()*total;for(let i=0;i<w.length;i++){r-=w[i];if(r<0)return i;}return w.length-1;}
}
