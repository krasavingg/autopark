export interface Standing {id:string;name:string;bot:boolean;rating:number;place:number;hp:number}
export interface Rated extends Standing {delta:number}
/** Pairwise Elo generalized to four seats. Bot comparisons are quarter weight;
 * an entirely bot-filled match can change a human's rating by at most two points.
 */
export function rate(standing:Standing[]):Rated[]{
  const humans=standing.filter(p=>!p.bot).length;
  return standing.map(p=>{
    if(p.bot)return {...p,delta:0};
    const raw=standing.filter(q=>q.id!==p.id).reduce((sum,q)=>{
      const expected=1/(1+10**((q.rating-p.rating)/400));
      const actual=p.place===q.place?.5:p.place<q.place?1:0;
      return sum+(actual-expected)*(q.bot?.25:1);
    },0)*24/3;
    const delta=Math.round(raw);
    return {...p,delta:Math.max(-p.rating,humans===1?Math.max(-2,Math.min(2,delta)):delta)};
  });
}
