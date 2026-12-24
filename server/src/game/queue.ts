import {Identity,botsFor} from './match';
export const WAIT_MS=30_000;
interface Ticket {players:Identity[];since:number}
const rating=(t:Ticket)=>t.players.reduce((sum,p)=>sum+p.rating,0)/t.players.length;
export class Queue {
  private tickets=new Map<string,Ticket>();
  join(player:Identity,now:number){this.joinGroup([player],now);}
  joinGroup(players:Identity[],now:number){
    if(!players.length||players.length>4||new Set(players.map(p=>p.id)).size!==players.length||players.some(p=>this.has(p.id)))return false;
    const t={players,since:now};
    for(const p of players)this.tickets.set(p.id,t);
    return true;
  }
  cancel(id:string){
    const t=this.tickets.get(id);if(!t)return [];
    for(const p of t.players)this.tickets.delete(p.id);
    return t.players.map(p=>p.id);
  }
  has(id:string){return this.tickets.has(id);}
  private candidates(t:Ticket,now:number){
    const range=Math.min(500,100+Math.floor((now-t.since)/1000)*15);
    const available=[...new Set(this.tickets.values())].filter(x=>x!==t&&Math.abs(rating(x)-rating(t))<=range)
      .sort((a,b)=>a.since-b.since||Math.abs(rating(a)-rating(t))-Math.abs(rating(b)-rating(t)));
    // Fill any remaining seats without splitting a party.
    let chosen:Ticket[]=[];
    const search=(start:number,remaining:number,group:Ticket[])=>{
      if(group.reduce((sum,x)=>sum+x.players.length,0)>chosen.reduce((sum,x)=>sum+x.players.length,0))chosen=group;
      if(!remaining)return true;
      for(let i=start;i<available.length;i++){
        const x=available[i];if(x.players.length<=remaining&&search(i+1,remaining-x.players.length,[...group,x]))return true;
      }return false;
    };
    // Only three free seats exist. Retain the earliest tickets of each size.
    const counts=new Map<number,number>();
    const bounded=available.filter(x=>{const n=(counts.get(x.players.length)??0)+1;counts.set(x.players.length,n);return n<=3;});
    available.splice(0,available.length,...bounded);search(0,4-t.players.length,[]);
    return chosen.flatMap(x=>x.players);
  }
  status(id:string,now:number){
    const t=this.tickets.get(id);return t?{joinedAt:t.since,deadline:t.since+WAIT_MS,serverTime:now,found:t.players.length+this.candidates(t,now).length}:null;
  }
  drain(now:number):Identity[][]{
    const groups:Identity[][]=[];
    for(const t of [...new Set(this.tickets.values())].sort((a,b)=>a.since-b.since)){
      if(!this.has(t.players[0].id))continue;
      const candidates=this.candidates(t,now);
      if(t.players.length+candidates.length<4&&now<t.since+WAIT_MS)continue;
      const players=[...t.players,...candidates];
      for(const p of players)this.cancel(p.id);
      groups.push([...players,...botsFor(players)]);
    }
    return groups;
  }
}
