import {Identity,botsFor} from './match';
export const WAIT_MS=30_000;
interface Ticket {player:Identity;since:number}
export class Queue {
  private tickets=new Map<string,Ticket>();
  join(player:Identity,now:number){if(!this.tickets.has(player.id))this.tickets.set(player.id,{player,since:now});}
  cancel(id:string){this.tickets.delete(id);}
  has(id:string){return this.tickets.has(id);}
  private candidates(t:Ticket,now:number){
    const range=Math.min(500,100+Math.floor((now-t.since)/1000)*15);
    return [...this.tickets.values()].filter(x=>x.player.id!==t.player.id&&Math.abs(x.player.rating-t.player.rating)<=range)
      .sort((a,b)=>a.since-b.since||Math.abs(a.player.rating-t.player.rating)-Math.abs(b.player.rating-t.player.rating)).slice(0,3);
  }
  status(id:string,now:number){
    const t=this.tickets.get(id);return t?{joinedAt:t.since,deadline:t.since+WAIT_MS,serverTime:now,found:1+this.candidates(t,now).length}:null;
  }
  drain(now:number):Identity[][]{
    const groups:Identity[][]=[];
    for(const t of [...this.tickets.values()].sort((a,b)=>a.since-b.since)){
      if(!this.has(t.player.id))continue;
      const candidates=this.candidates(t,now);
      if(candidates.length<3&&now<t.since+WAIT_MS)continue;
      const players=[t.player,...candidates.map(x=>x.player)];
      for(const p of players)this.cancel(p.id);
      groups.push([...players,...botsFor(players)]);
    }
    return groups;
  }
}
