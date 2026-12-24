import {Inject,Injectable,Logger} from '@nestjs/common';
import {Server as HttpServer} from 'node:http';
import {WebSocket,WebSocketServer} from 'ws';
import {Action,Match} from './game/match';
import {Queue} from './game/queue';
import {rate,Rated} from './game/rating';
import {RULES_VERSION} from './game/catalog';
import {Profile,STORE,Store,nickname} from './store';
interface Peer{socialBusy?:boolean;ws:WebSocket;profile?:Profile;watch?:{round:number;field:number};loading:boolean;alive:boolean;lastWindow:number;messages:number;joinGeneration:number;authTimer:ReturnType<typeof setTimeout>}
interface Entry{chatAt?:Map<string,number>;match:Match;persisted:boolean;saving:boolean;retryAt:number;ratings:Rated[]|null}
@Injectable()
export class Lobby {
  private log=new Logger('Lobby');
  private queue=new Queue();
  private matches=new Map<string,Entry>();
  private memberships=new Map<string,string>();
  private peers=new Map<string,Peer>();
  private ws?:WebSocketServer;
  private ticker?:ReturnType<typeof setInterval>;
  private heartbeat?:ReturnType<typeof setInterval>;
  private lastQueueUpdate=0;
  constructor(@Inject(STORE)private store:Store){}
  attach(server:HttpServer){
    this.ws=new WebSocketServer({noServer:true,maxPayload:8192,perMessageDeflate:false});
    server.on('upgrade',(req,socket,head)=>{
      if(req.url?.split('?')[0]!=='/ws'){socket.destroy();return;}
      if(this.ws!.clients.size>=512){socket.destroy();return;}
      this.ws!.handleUpgrade(req,socket,head,ws=>this.connect(ws));
    });
    this.ticker=setInterval(()=>{try{this.tick(Date.now());}catch(e){this.log.error('Ticker failure',e instanceof Error?e.stack:undefined);}},100);
    this.heartbeat=setInterval(()=>{
      for(const ws of this.ws!.clients){const p=(ws as WebSocket&{peer?:Peer}).peer;if(!p?.alive){ws.terminate();continue;}p.alive=false;ws.ping();}
    },15_000);
  }
  close(){
    clearInterval(this.ticker);clearInterval(this.heartbeat);
    for(const ws of this.ws?.clients??[])ws.terminate();
    this.ws?.close();
  }
  private connect(ws:WebSocket){
    const peer:Peer={ws,loading:false,alive:true,lastWindow:Date.now(),messages:0,joinGeneration:0,authTimer:setTimeout(()=>ws.close(4001,'authenticate first'),5000)};
    (ws as WebSocket&{peer:Peer}).peer=peer;
    ws.on('pong',()=>peer.alive=true);
    ws.on('error',()=>ws.terminate());
    ws.on('close',()=>{
      clearTimeout(peer.authTimer);
      const id=peer.profile?.id;
      if(id&&this.peers.get(id)===peer){this.peers.delete(id);this.queue.cancel(id);}
    });
    ws.on('message',raw=>{
      const now=Date.now();if(now-peer.lastWindow>=1000){peer.lastWindow=now;peer.messages=0;}
      if(++peer.messages>30){ws.close(4008,'message rate exceeded');return;}
      let data:unknown;try{data=JSON.parse(raw.toString());}catch{this.send(peer,'error',{code:'BAD_JSON'});return;}
      if(!data||typeof data!=='object'||Array.isArray(data)){this.send(peer,'error',{code:'BAD_MESSAGE'});return;}
      void this.message(peer,data as Record<string,unknown>).catch(e=>{this.log.warn('Request failed: '+(e instanceof Error?e.message:'unknown'));this.send(peer,'error',{code:'SERVER_ERROR'});});
    });
    this.send(peer,'hello',{protocol:1,social:true,chat:true,rulesVersion:RULES_VERSION});
  }
  private send(peer:Peer,type:string,data:unknown){
    if(peer.ws.readyState!==WebSocket.OPEN)return;
    if(peer.ws.bufferedAmount>1_000_000){peer.ws.close(4009,'slow connection');return;}
    peer.ws.send(JSON.stringify({type,data}));
  }
  private entry(id:string){const key=this.memberships.get(id);return key?this.matches.get(key):undefined;}
  private sendView(peer:Peer,match:Match,includeFx:boolean){
    // Scouting is local during preparation. Spectator choices expire each round.
    if(match.phase!=='battle'||peer.watch?.round!==match.turn)peer.watch=undefined;
    this.send(peer,'match',match.view(peer.profile!.id,Date.now(),peer.watch?.field,includeFx));
  }
  private sync(peer:Peer,includeFx=false){
    const id=peer.profile!.id,entry=this.entry(id);
    if(entry){this.sendView(peer,entry.match,includeFx);if(entry.persisted)this.send(peer,'rating',{matchId:entry.match.id,standings:entry.ratings});}
    else this.send(peer,'queue',this.queue.status(id,Date.now()));
  }
  private async message(peer:Peer,msg:Record<string,unknown>){
    if(!peer.profile){
      if(msg.type!=='auth'||typeof msg.token!=='string'||msg.rulesVersion!==RULES_VERSION||peer.loading){
        this.send(peer,'error',{code:msg.rulesVersion&&msg.rulesVersion!==RULES_VERSION?'UPDATE_REQUIRED':'AUTH_REQUIRED'});return;
      }
      peer.loading=true;
      try{
        const profile=await this.store.authenticate(msg.token);
        if(peer.ws.readyState!==WebSocket.OPEN)return;
        if(!profile){peer.ws.close(4003,'invalid session');return;}
        peer.profile=profile;clearTimeout(peer.authTimer);
        const old=this.peers.get(profile.id);
        this.peers.set(profile.id,peer);old?.ws.close(4000,'another connection');
        this.send(peer,'authenticated',profile);this.sync(peer);
      }finally{peer.loading=false;}
      return;
    }
    const id=peer.profile.id,entry=this.entry(id);
    if(this.peers.get(id)!==peer)return;
    switch(msg.type){
      case 'social':{
        if(peer.socialBusy)return;
        peer.socialBusy=true;
        try{
          let status='';
          if(msg.action==='add'||msg.action==='remove'){
            const name=nickname(msg.name);
            if(!name||typeof msg.target!=='string')status='NOT_FOUND';
            else status=await this.store.friend(id,name,msg.action==='remove',msg.target);
          }
          this.send(peer,'social',{...await this.store.social(id),status});
        }finally{peer.socialBusy=false;}
        return;
      }
      case 'chat':{
        if(!entry||entry.match.id!==msg.matchId||entry.match.phase==='end'||typeof msg.text!=='string'||msg.text.length>320)return;
        const sender=entry.match.players.find(p=>p.id===id);
        if(!sender||sender.bot)return;
        const text=msg.text.normalize('NFC').replace(/[\p{Cc}\p{Cf}\s]+/gu,' ').trim();
        if(!text||Array.from(text).length>160)return;
        const now=Date.now(),times=entry.chatAt??=new Map<string,number>();
        if(now-(times.get(id)??0)<1500){
          this.send(peer,'chat_wait',{matchId:entry.match.id});return;
        }
        times.set(id,now);
        for(const p of entry.match.players){
          const recipient=this.peers.get(p.id);
          if(recipient&&this.memberships.get(p.id)===entry.match.id)
            this.send(recipient,'chat',{matchId:entry.match.id,name:sender.name,text});
        }
        return;
      }
      case 'sync':this.sync(peer);return;
      case 'set_name':{
        const name=nickname(msg.name);
        if(!name){this.send(peer,'error',{code:'NAME_REQUIRED'});return;}
        if(peer.loading||this.queue.has(id)||(entry&&!entry.persisted)){this.send(peer,'error',{code:'NAME_LOCKED'});return;}
        peer.loading=true;
        try{
          const updated=await this.store.rename(id,peer.profile.name,name);
          const current=this.peers.get(id);
          if(updated&&current?.profile){
            // A completed match can update the rating alongside the rename.
            current.profile=current.profile.games>updated.games?{...current.profile,name}:updated;
            this.send(current,'profile',current.profile);
          }else this.send(peer,'error',{code:'NAME_LOCKED'});
        }catch(e){
          if(e instanceof Error&&e.message==='NAME_TAKEN')this.send(peer,'error',{code:'NAME_TAKEN'});
          else throw e;
        }finally{peer.loading=false;}
        return;
      }
      case 'join':{
        if(entry&&!entry.persisted){this.sync(peer);return;}
        if(this.queue.has(id)){this.sync(peer);return;}
        if(peer.loading)return;peer.loading=true;const generation=++peer.joinGeneration;
        try{
          const profile=await this.store.profile(id);
          if(!profile||this.peers.get(id)!==peer||peer.ws.readyState!==WebSocket.OPEN||generation!==peer.joinGeneration)return;
          if(!nickname(profile.name)){this.send(peer,'error',{code:'NAME_REQUIRED'});return;}
          this.memberships.delete(id);peer.watch=undefined;peer.profile=profile;
          // Cosmetic only. Fixed model order, no user-supplied combat attributes.
          const styles=Array.isArray(msg.styles)&&msg.styles.length===18
            ? msg.styles.map((v:unknown)=>typeof v==='number'&&Number.isInteger(v)&&v>=0&&v<20?v:0):undefined;
          this.queue.join({...profile,bot:false,styles},Date.now());this.sync(peer);
          this.tick(Date.now());
        }finally{peer.loading=false;}
        return;
      }
      case 'cancel':peer.joinGeneration++;this.queue.cancel(id);this.sync(peer);return;
      case 'leave':{
        if(typeof msg.matchId!=='string'||msg.matchId.length<1||msg.matchId.length>64){this.send(peer,'error',{code:'BAD_MATCH_ID'});return;}
        // Match-scoped and idempotent: a delayed retry must never surrender a new room.
        if(entry&&entry.match.id===msg.matchId){
          entry.match.surrender(id,Date.now());
          this.memberships.delete(id);peer.watch=undefined;
          // If everyone left, resolve a bot-only remainder immediately.
          if(entry.match.players.every(p=>p.bot||this.memberships.get(p.id)!==entry.match.id))entry.match.finishUnobserved(Date.now());
          this.broadcast(entry,true);
          if(entry.match.phase==='end')this.finish(entry,Date.now());
        }
        this.send(peer,'match_left',{matchId:msg.matchId});
        return;
      }
      case 'watch':{
        if(!entry||!Number.isInteger(msg.field)){this.send(peer,'error',{code:'BAD_FIELD'});return;}
        const match=entry.match,field=Number(msg.field);
        if(match.phase==='battle'&&(msg.round===undefined||msg.round===match.turn)&&match.pairs[field]){
          peer.watch={field,round:match.turn};
        }
        this.sync(peer);return;
      }
      case 'action':{
        if(!entry||!msg.action||typeof msg.action!=='object'||Array.isArray(msg.action)){this.send(peer,'error',{code:'NO_MATCH'});return;}
        try{entry.match.action(id,msg.action as Action,Date.now());}
        catch(e){this.send(peer,'error',{code:e instanceof Error?e.message:'INVALID_ACTION'});this.sync(peer);return;}
        this.broadcast(entry,true);return;
      }
      default:this.send(peer,'error',{code:'UNKNOWN_MESSAGE'});
    }
  }
  private broadcast(entry:Entry,includeFx:boolean){
    for(const p of entry.match.players){
      const peer=this.peers.get(p.id);
      if(peer&&this.memberships.get(p.id)===entry.match.id)this.sendView(peer,entry.match,includeFx);
    }
  }
  private finish(entry:Entry,now:number){
    if(entry.persisted||entry.saving||now<entry.retryAt)return;
    entry.saving=true;entry.ratings??=rate(entry.match.placements());
    const m=entry.match;
    void this.store.complete({id:m.id,createdAt:m.createdAt,finishedAt:m.finishedAt,rounds:m.turn,standings:entry.ratings}).then(async()=>{
      entry.persisted=true;
      for(const p of m.players.filter(p=>!p.bot)){
        const peer=this.peers.get(p.id);if(!peer)continue;
        // A departed player may already be in another match. Always refresh the
        // account after the old result commits, without reopening the old room.
        if(this.memberships.get(p.id)===m.id)this.send(peer,'rating',{matchId:m.id,standings:entry.ratings});
        const profile=await this.store.profile(p.id);
        if(profile&&this.peers.get(p.id)===peer&&profile.games>=peer.profile!.games){peer.profile=profile;this.send(peer,'profile',profile);}
      }
    }).catch(e=>{entry.retryAt=Date.now()+5000;this.log.error('Match persistence retry',e instanceof Error?e.stack:undefined);}).finally(()=>entry.saving=false);
  }
  private tick(now:number){
    for(const players of this.queue.drain(now)){
      const match=new Match(players,now),entry={match,persisted:false,saving:false,retryAt:0,ratings:null};
      this.matches.set(match.id,entry);
      for(const p of players.filter(p=>!p.bot)){
        this.memberships.set(p.id,match.id);
        const peer=this.peers.get(p.id);if(peer)peer.watch=undefined;
      }
      this.broadcast(entry,false);
    }
    if(now-this.lastQueueUpdate>=1000){
      this.lastQueueUpdate=now;
      for(const [id,p] of this.peers)if(this.queue.has(id))this.send(p,'queue',this.queue.status(id,now));
    }
    for(const [id,entry] of this.matches){
      const m=entry.match;
      if(m.tick(now))this.broadcast(entry,true);
      if(m.phase==='end'){
        this.finish(entry,now);
        if(entry.persisted&&now-m.finishedAt>600_000){
          for(const p of m.players)if(this.memberships.get(p.id)===id)this.memberships.delete(p.id);
          this.matches.delete(id);
        }
      }
    }
  }
}
