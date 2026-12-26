/** A per-sender sliding window, independent of WebSocket connections. */
export class ReactionLimiter {
  static readonly WINDOW=60_000;
  static readonly GAP=3_000;
  private history=new Map<string,number[]>();
  private recent(key:string,now:number):number[]{
    return (this.history.get(key)??[]).filter(t=>now-t<ReactionLimiter.WINDOW);
  }
  /** Returns 0 and consumes a slot on success, otherwise milliseconds to wait. */
  take(key:string,now:number):number{
    const times=this.recent(key,now);
    const gap=times.length?Math.max(0,times[times.length-1]+ReactionLimiter.GAP-now):0;
    const window=times.length>=2?Math.max(0,times[0]+ReactionLimiter.WINDOW-now):0;
    const wait=Math.max(gap,window);
    if(!wait){times.push(now);this.history.set(key,times);}
    return wait;
  }
  prune(now:number){
    for(const [key] of this.history){
      const times=this.recent(key,now);
      if(times.length)this.history.set(key,times);else this.history.delete(key);
    }
  }
}
