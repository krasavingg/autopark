import {Inject,Injectable,Logger} from '@nestjs/common';
import {Server as HttpServer} from 'node:http';
import {WebSocket,WebSocketServer} from 'ws';
import {Action,Match} from './game/match';
import {Queue} from './game/queue';
import {rate,Rated} from './game/rating';
import {RULES_VERSION} from './game/catalog';
import {Profile,STORE,Store,nickname} from './store';
import {allowedStyles} from './career';
import {pushReady} from './push';
import {NoticeDraft} from './notification-types';
import {Activity,activityModes,eventKinds,EventKind} from './analytics';
import {randomUUID} from 'node:crypto';
import {TERMS_VERSION,requiresTerms,uuid,SafetyState} from './safety';
import {performance} from 'node:perf_hooks';
import {ReactionLimiter} from './reaction-limiter';
import {ClientRelease,UpdatePolicy,clientRelease,emptyUpdatePolicy,updateRequired} from './updates';
interface Party{leader:string;members:string[]}
interface Invite{from:string;until:number}
interface Peer{frames?:boolean;release?:ClientRelease;recoveryAt?:number;safety?:SafetyState;reportAt?:number;careerBusy?:boolean;careerAt?:number;telemetry?:boolean;activity?:Activity;activityAt?:number;activityWriteAt?:number;activityBusy?:boolean;eventAt?:number;registeredPushAt?:number;available?:boolean;styles?:number[];dmAt?:number;socialBusy?:boolean;ws:WebSocket;profile?:Profile;watch?:{round:number;field:number};loading:boolean;alive:boolean;lastWindow:number;messages:number;joinGeneration:number;authTimer:ReturnType<typeof setTimeout>}
interface Entry{reactionAt?:number;chatEvidence?:Map<string,{sender:string;text:string;recipients:string[]}>;chatAt?:Map<string,number>;match:Match;persisted:boolean;saving:boolean;retryAt:number;ratings:Rated[]|null}
@Injectable()
export class Lobby {
  private log=new Logger('Lobby');
  private reactionLimiter=new ReactionLimiter();
  private releases=emptyUpdatePolicy();
  async initUpdates(){this.releases=await this.store.updatePolicy();}
  updatePolicy(){return this.releases;}
  async setUpdatePolicy(policy:UpdatePolicy){await this.store.setUpdatePolicy(policy);this.releases=policy;}
  private needsUpdate(peer:Peer){return updateRequired(this.releases,peer.release??clientRelease(undefined,undefined));}
  private reactionPruneAt=0;
  private queue=new Queue();
  private parties=new Map<string,Party>();
  private invites=new Map<string,Invite>();
  private idle(id:string){
    const p=this.peers.get(id),entry=this.entry(id);
    return !!p&&p.ws.readyState===WebSocket.OPEN&&p.available===true&&!p.profile?.renameRequired&&!p.loading&&!this.queue.has(id)&&(!entry||entry.persisted);
  }
  private partyState(id:string){
    const party=this.parties.get(id),invite=this.invites.get(id);
    const valid=invite&&invite.until>Date.now()&&this.idle(invite.from);
    return {leader:party?.leader??'',members:(party?.members??[]).map(member=>{
      const p=this.peers.get(member);
      return {id:member,name:p?.profile?.name??'Нет связи',ready:this.idle(member)};
    }),invite:valid?{id:invite.from,name:this.peers.get(invite.from)?.profile?.name??'',until:invite.until}:null};
  }
  private pushParty(id:string){
    const p=this.peers.get(id);if(p)this.send(p,'party',this.partyState(id));
  }
  private pushMembers(party:Party){for(const id of party.members)this.pushParty(id);}
  private cancelSearch(id:string){
    for(const member of this.queue.cancel(id)){
      const p=this.peers.get(member);if(p){p.joinGeneration++;this.send(p,'queue',null);}
    }
  }
  private leaveParty(id:string){
    const party=this.parties.get(id);if(!party)return;
    this.cancelSearch(id);this.parties.delete(id);
    party.members=party.members.filter(x=>x!==id);
    if(party.leader===id)party.leader=party.members[0]??'';
    if(party.members.length===1){const last=party.members[0];this.parties.delete(last);this.pushParty(last);}
    else this.pushMembers(party);
    for(const [target,inv] of this.invites)if(inv.from===id){this.invites.delete(target);this.pushParty(target);}
    this.pushParty(id);
  }
  private async sendSocial(peer:Peer,status=''){
    const data=await this.store.social(peer.profile!.id);
    this.send(peer,'social',{...data,friends:data.friends.map(p=>({...p,online:this.peers.has(p.id)})),status});
  }
  private async sendNotices(peer:Peer){
    if(peer.profile)this.send(peer,'notifications',await this.store.notices(peer.profile.id));
  }
  private async notify(owner:string,notice:NoticeDraft){
    try{
      const item=await this.store.addNotice(owner,notice);
      const peer=this.peers.get(owner);
      if(peer){this.send(peer,'notification',item);await this.sendNotices(peer);}
    }catch{this.log.warn('Notification could not be stored');}
  }
  private styles(raw:unknown){return Array.isArray(raw)&&raw.length===36?raw.map((v,i)=>typeof v==='number'&&Number.isInteger(v)&&v>=0&&v<([5,11,17].includes(i)?24:20)?v:0):undefined;}
  private clean(raw:unknown,max:number){
    if(typeof raw!=='string'||raw.length>max*2)return null;
    const text=raw.normalize('NFC').replace(/[\p{Cc}\p{Cf}\s]+/gu,' ').trim();
    return [...text].length<=max?text:null;
  }
  private matches=new Map<string,Entry>();
  private memberships=new Map<string,string>();
  private peers=new Map<string,Peer>();
  private accountLocks=new Set<string>();
  async accountOperation<T>(id:string,work:()=>Promise<T>,deleting=false):Promise<T|null>{
    if(this.accountLocks.has(id)||deleting&&(this.queue.has(id)||[...this.matches.values()].some(e=>!e.persisted&&e.match.players.some(p=>!p.bot&&p.id===id))))return null;
    this.accountLocks.add(id);
    try{
      const peer=this.peers.get(id);
      if(peer){this.cancelSearch(id);this.leaveParty(id);this.peers.delete(id);peer.ws.close(4003,'session closed');}
      const result=await work();
      if(deleting&&result){this.memberships.delete(id);this.invites.delete(id);for(const [target,inv] of this.invites)if(inv.from===id)this.invites.delete(target);
        // Persisted matches may still be on opponents' result screens.
        for(const entry of this.matches.values()){
          const p=entry.match.players.find(p=>p.id===id);if(!p)continue;
          const anonymous=randomUUID();p.id=anonymous;p.name='Удалённый игрок';
          if(entry.ratings)entry.ratings=entry.ratings.map(r=>r.id===id?{...r,id:anonymous,name:'Удалённый игрок'}:r);
          entry.chatEvidence?.clear();
        }
      }
      return result;
    }finally{this.accountLocks.delete(id);}
  }
  private sendProfile(peer:Peer,type:'authenticated'|'profile'){
    const profile=peer.profile!;
    // 0.7.0 reopens the rename dialog every tick when this flag is set,
    // hiding the terms dialog. Defer only the UI flag, never the server gate.
    if(profile.renameRequired&&!this.accepted(peer)){
      this.send(peer,type,{...profile,renameRequired:false});
    }else this.send(peer,type,profile);
  }
  private async safetyState(peer:Peer){
    if(!peer.profile)return;
    peer.safety=await this.store.safety(peer.profile.id);
    const names:Record<string,string>={};for(const id of peer.safety.blocked){const p=await this.store.profile(id);if(p)names[id]=p.name;}
    this.send(peer,'safety',{...peer.safety,blockedNames:names,required:requiresTerms(),version:TERMS_VERSION});
  }
  async refreshModerated(id:string){
    const peer=this.peers.get(id);if(!peer)return;
    const profile=await this.store.profile(id);if(!profile)return;
    peer.profile=profile;this.sendProfile(peer,'profile');await this.safetyState(peer);await this.sendNotices(peer);
    if(profile.renameRequired){this.cancelSearch(id);this.leaveParty(id);}
  }
  private accepted(peer:Peer){return !requiresTerms()||(peer.safety?.terms??0)>=TERMS_VERSION;}

  private ws?:WebSocketServer;
  private ticker?:ReturnType<typeof setInterval>;
  private heartbeat?:ReturnType<typeof setInterval>;
  private lastQueueUpdate=0;
  private tickTimes:number[]=[];
  private sampleAt=0;
  private sampleBusy=false;
  private recordActivity(peer:Peer,a:Activity){
    if(!peer.profile)return;
    const now=Date.now();
    // In-memory presence is immediate; database updates are bounded and non-blocking.
    const changed=peer.activity?.mode!==a.mode;
    peer.activity=a;peer.activityAt=now;
    if(peer.activityBusy||now-(peer.activityWriteAt??0)<(changed?5000:15000))return;
    peer.activityWriteAt=now;peer.activityBusy=true;
    void this.store.analytics.pulse(peer.profile.id,a).catch(()=>this.log.warn('Activity write failed')).finally(()=>peer.activityBusy=false);
  }
  private status(id:string,peer:Peer){
    if(peer.telemetry&&(!peer.activityAt||Date.now()-peer.activityAt>60000||peer.activity?.mode==='background'))return 'background';
    const match=this.entry(id)?.match;
    if(match&&match.phase!=='end')return 'ranked';
    if(this.queue.has(id))return 'queue';
    return peer.telemetry?peer.activity?.mode??'unknown':'unknown';
  }
  monitoring(){
    const connected=[...this.peers].filter(([,p])=>p.ws.readyState===WebSocket.OPEN).map(([id,p])=>({id,name:p.profile!.name,mode:this.status(id,p),version:p.activity?.version??null}));
    const matches=[...this.matches.values()].map(e=>e.match).filter(m=>m.phase!=='end').map(m=>({id:m.id,phase:m.phase,round:m.turn,createdAt:m.createdAt,players:m.players.map(p=>({id:p.id,name:p.name,bot:p.bot,hp:p.hp,connected:this.peers.has(p.id)}))}));
    const sorted=[...this.tickTimes].sort((a,b)=>a-b);
    return {connections:this.ws?.clients.size??0,connected,online:connected.filter(p=>p.mode!=='background').length,matches,
      tickP95:sorted.length?Math.round(sorted[Math.floor((sorted.length-1)*.95)]*100)/100:null};
  }
  constructor(@Inject(STORE)private store:Store){}
  attach(server:HttpServer){
    this.ws=new WebSocketServer({noServer:true,maxPayload:8192,perMessageDeflate:false});
    server.on('upgrade',(req,socket,head)=>{
      if(req.url?.split('?')[0]!=='/ws'){socket.destroy();return;}
      if(this.ws!.clients.size>=512){socket.destroy();return;}
      this.ws!.handleUpgrade(req,socket,head,ws=>this.connect(ws));
    });
    this.ticker=setInterval(()=>{const start=performance.now();try{this.tick(Date.now());}catch(e){this.log.error('Ticker failure',e instanceof Error?e.stack:undefined);}finally{this.tickTimes.push(performance.now()-start);if(this.tickTimes.length>600)this.tickTimes.shift();}},100);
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
    ws.on('pong',()=>{peer.alive=true;if(!peer.telemetry&&peer.profile&&this.peers.get(peer.profile.id)===peer)this.recordActivity(peer,{mode:'unknown',version:null});});
    ws.on('error',()=>ws.terminate());
    ws.on('close',()=>{
      clearTimeout(peer.authTimer);
      const id=peer.profile?.id;
      if(id&&this.peers.get(id)===peer){this.peers.delete(id);this.cancelSearch(id);this.leaveParty(id);}
    });
    ws.on('message',raw=>{
      const now=Date.now();if(now-peer.lastWindow>=1000){peer.lastWindow=now;peer.messages=0;}
      if(++peer.messages>30){ws.close(4008,'message rate exceeded');return;}
      let data:unknown;try{data=JSON.parse(raw.toString());}catch{this.send(peer,'error',{code:'BAD_JSON'});return;}
      if(!data||typeof data!=='object'||Array.isArray(data)){this.send(peer,'error',{code:'BAD_MESSAGE'});return;}
      void this.message(peer,data as Record<string,unknown>).catch(e=>{this.log.warn('Request failed: '+(e instanceof Error?e.message:'unknown'));this.send(peer,'error',{code:'SERVER_ERROR'});});
    });
    this.send(peer,'hello',{protocol:1,social:true,chat:true,party:true,direct:true,notifications:true,telemetry:true,career:true,safety:true,reactions:true,termsRequired:requiresTerms(),pushReady:pushReady(),rulesVersion:RULES_VERSION});
  }
  private send(peer:Peer,type:string,data:unknown){
    this.sendEncoded(peer,JSON.stringify({type,data}));
  }
  private sendEncoded(peer:Peer,payload:string){
    if(peer.ws.readyState!==WebSocket.OPEN)return;
    if(peer.ws.bufferedAmount>1_000_000){peer.ws.close(4009,'slow connection');return;}
    peer.ws.send(payload);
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
        if(!profile||this.accountLocks.has(profile.id)){peer.ws.close(4003,'invalid session');return;}
        peer.safety=await this.store.safety(profile.id);
        if(peer.ws.readyState!==WebSocket.OPEN||this.accountLocks.has(profile.id))return;
        peer.profile=profile;peer.release=clientRelease(msg.channel,msg.versionCode);peer.frames=msg.battleFrames===true;peer.telemetry=msg.telemetry===true;clearTimeout(peer.authTimer);
        const old=this.peers.get(profile.id);
        this.peers.set(profile.id,peer);old?.ws.close(4000,'another connection');
        if(!peer.telemetry)this.recordActivity(peer,{mode:'unknown',version:null});
        this.sendProfile(peer,'authenticated');this.send(peer,'safety',{...peer.safety,required:requiresTerms(),version:TERMS_VERSION});this.sync(peer);this.pushParty(profile.id);await this.sendNotices(peer);
      }finally{peer.loading=false;}
      return;
    }
    const id=peer.profile.id,entry=this.entry(id);
    if(this.peers.get(id)!==peer||this.accountLocks.has(id))return;
    const regulated=['join','social','note','direct_history','direct_send','chat','reaction','party','set_name'];
    if(regulated.includes(String(msg.type))&&!this.accepted(peer)){this.send(peer,'error',{code:'TERMS_REQUIRED'});return;}
    if(peer.profile.renameRequired&&!['safety_get','terms_accept','recovery_issue','block','report','set_name','career_sync','career_get','sync','notifications','notification_read','push_register','activity','activity_event','leave','watch','action','presence'].includes(String(msg.type))){
      this.send(peer,'error',{code:'NAME_REQUIRED'});return;
    }
    switch(msg.type){
      case 'safety_get':await this.safetyState(peer);return;
      case 'terms_accept':{
        if(msg.version!==TERMS_VERSION)return;
        await this.store.acceptTerms(id);
        await this.safetyState(peer);
        if(peer.profile.renameRequired&&this.accepted(peer))this.sendProfile(peer,'profile');
        return;
      }
      case 'recovery_issue':{
        if(Date.now()-(peer.recoveryAt??0)<1500){this.send(peer,'safety_result',{ok:false,action:'recovery'});return;}peer.recoveryAt=Date.now();
        this.send(peer,'recovery_code',{code:await this.store.issueRecovery(id)});await this.safetyState(peer);return;
      }
      case 'block':{
        if(!uuid(msg.target)||typeof msg.block!=='boolean')return;
        if(await this.store.setBlock(id,msg.target,msg.block)){
          if(msg.block){if(this.parties.get(id)?.members.includes(msg.target))this.leaveParty(id);if(this.invites.get(id)?.from===msg.target)this.invites.delete(id);if(this.invites.get(msg.target)?.from===id)this.invites.delete(msg.target);}
          await this.safetyState(peer);await this.sendSocial(peer);
          const other=this.peers.get(msg.target);if(other){await this.sendSocial(other);this.pushParty(msg.target);}
          this.send(peer,'safety_result',{ok:true,action:msg.block?'block':'unblock'});
        }return;
      }
      case 'report':{
        if(!uuid(msg.target)||msg.target===id||Date.now()-(peer.reportAt??0)<3000)return;peer.reportAt=Date.now();
        let ok=false;
        if(msg.kind==='name'){const p=await this.store.profile(msg.target);if(p)ok=await this.store.report(id,msg.target,'name',p.name);}
        if(msg.kind==='direct'&&uuid(msg.message))ok=await this.store.reportDirect(id,msg.target,msg.message);
        if(msg.kind==='match'&&entry&&uuid(msg.message)){const m=entry.chatEvidence?.get(msg.message);if(m&&m.sender===msg.target&&m.recipients.includes(id))ok=await this.store.report(id,msg.target,'match',m.text);}
        this.send(peer,'safety_result',{ok,action:'report'});return;
      }
      case 'reaction':{
        if(!entry||entry.match.id!==msg.matchId||entry.match.phase==='end'||!Number.isInteger(msg.reaction)||Number(msg.reaction)<0||Number(msg.reaction)>5 )return;
        if((await this.store.safety(id)).muted)return;
        const seat=entry.match.players.findIndex(p=>p.id===id&&!p.bot);if(seat<0)return;
        if(this.peers.get(id)!==peer||this.entry(id)!==entry||this.entry(id)?.match.phase==='end')return;
        const wait=this.reactionLimiter.take(id,Date.now());
        if(wait){this.send(peer,'reaction_wait',{matchId:entry.match.id,retryAfterMs:wait});return;}
        await this.sendReaction(entry,id,Number(msg.reaction));return;
      }

      case 'career_get':{
        if(Date.now()-(peer.careerAt??0)<750)return;peer.careerAt=Date.now();
        this.send(peer,'career',await this.store.career(id));return;
      }
      case 'career_sync':{
        if(peer.careerBusy||Date.now()-(peer.careerAt??0)<750)return;
        if(!msg.data||typeof msg.data!=='object'||Array.isArray(msg.data))return;
        peer.careerBusy=true;peer.careerAt=Date.now();
        try{
          const state=await this.store.syncCareer(id,msg.data,msg.base);
          this.send(peer,'career',state);
        }finally{peer.careerBusy=false;}
        return;
      }
      case 'activity': {
        if(!peer.telemetry||typeof msg.mode!=='string'||!activityModes.includes(msg.mode as Activity['mode']))return;
        if(typeof msg.version!=='string'||!/^\d{1,4}(\.\d{1,4}){1,3}$/.test(msg.version))return;
        this.recordActivity(peer,{mode:msg.mode as Activity['mode'],version:msg.version});
        return;
      }
      case 'activity_event': {
        if(!peer.telemetry||Date.now()-(peer.eventAt??0)<500||typeof msg.kind!=='string'||!eventKinds.includes(msg.kind as typeof eventKinds[number])
          ||typeof msg.operation!=='string'||!/^[-.0-9]{1,80}$/.test(msg.operation))return;
        peer.eventAt=Date.now();
        await this.store.analytics.event(id,msg.operation,msg.kind as EventKind);
        this.send(peer,'activity_event_ack',{operation:msg.operation,kind:msg.kind});
        return;
      }
      case 'social':{
        if(peer.socialBusy)return;
        peer.socialBusy=true;
        try{
          let status='';
          if(msg.action==='add'||msg.action==='remove'){
            const name=nickname(msg.name);
            if(!name||typeof msg.target!=='string')status='NOT_FOUND';
            else{
              const changed=await this.store.changeFriend(id,name,msg.action==='remove',msg.target);status=changed.status;
              if(changed.recipient){

                if(changed.kind)await this.notify(changed.recipient,{kind:changed.kind,title:changed.kind==='friend_request'?'Новая заявка в друзья':'Заявка принята',body:peer.profile.name+(changed.kind==='friend_request'?' хочет добавить вас в друзья.':' теперь ваш друг.'),target:id});
              }
            }
          }
          await this.sendSocial(peer,status);
        }finally{peer.socialBusy=false;}
        return;
      }
      case 'notifications':await this.sendNotices(peer);return;
      case 'notification_read':{
        if(msg.id==='all')await this.store.readNotices(id);
        else if(typeof msg.id==='string'&&/^[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}$/i.test(msg.id))await this.store.readNotices(id,msg.id);
        else return;
        await this.sendNotices(peer);return;
      }
      case 'push_register':{
        if(Date.now()-(peer.registeredPushAt??0)<1000)return;
        if(typeof msg.installation!=='string'||!/^[a-f0-9]{64}$/.test(msg.installation)||typeof msg.token!=='string'||!/^[-_:A-Za-z0-9.]{20,4096}$/.test(msg.token)||typeof msg.social!=='boolean'||typeof msg.system!=='boolean')return;
        peer.registeredPushAt=Date.now();
        const release=peer.release??clientRelease(undefined,undefined);
        await this.store.putDevice(id,{installation:msg.installation,token:msg.token,social:msg.social,system:msg.system,channel:release.channel,versionCode:release.code});
        this.send(peer,'push_registered',{social:msg.social,system:msg.system});return;
      }
      case 'presence':{
        peer.available=msg.available===true;peer.styles=this.styles(msg.styles);
        if(!peer.available){this.cancelSearch(id);this.leaveParty(id);}
        const party=this.parties.get(id);if(party)this.pushMembers(party);
        this.pushParty(id);return;
      }
      case 'note':{
        const note=this.clean(msg.note,100);
        if(typeof msg.target!=='string'||note===null||!await this.store.setNote(id,msg.target,note)){await this.sendSocial(peer,'FRIEND_REQUIRED');return;}
        await this.sendSocial(peer,'NOTE_SAVED');return;
      }
      case 'direct_history':{
        if(typeof msg.target!=='string')return;
        const messages=await this.store.directHistory(id,msg.target);
        if(messages===null){this.send(peer,'direct_error',{target:msg.target,code:'FRIEND_REQUIRED'});return;}
        this.send(peer,'direct_history',{target:msg.target,messages});return;
      }
      case 'direct_send':{
        const target=msg.target,text=this.clean(msg.text,160),now=Date.now();
        if(typeof target!=='string'||!text)return;
        if((await this.store.safety(id)).muted){this.send(peer,'direct_error',{target,code:'CHAT_MUTED'});return;}
        if(now-(peer.dmAt??0)<800){this.send(peer,'direct_error',{target,code:'CHAT_WAIT'});return;}
        peer.dmAt=now;const message=await this.store.directSend(id,target,text);
        if(!message){this.send(peer,'direct_error',{target,code:'FRIEND_REQUIRED'});return;}
        this.send(peer,'direct_message',{target,message});
        const other=this.peers.get(target);
        if(other&&!await this.store.blocked(id,target))this.send(other,'direct_message',{target:id,message});
        if(!await this.store.blocked(id,target))await this.notify(target,{kind:'direct_message',title:'Сообщение от '+peer.profile.name,body:'Новое личное сообщение.',target:id});
        return;
      }
      case 'party':{
        const target=msg.target,action=msg.action;
        const fail=(status:string)=>this.send(peer,'party',{...this.partyState(id),status});
        if(action==='leave'){this.leaveParty(id);return;}
        if(action==='decline'){this.invites.delete(id);this.pushParty(id);return;}
        if(action==='refresh'){this.pushParty(id);return;}
        if(action==='invite'){
          if(typeof target!=='string'||!await this.store.areFriends(id,target)){fail('FRIEND_REQUIRED');return;}
          if(this.peers.get(id)!==peer||!this.idle(id)||this.parties.has(target)||this.queue.has(target)||(this.entry(target)&&!this.entry(target)!.persisted)){fail('PARTY_BUSY');return;}
          const party=this.parties.get(id);
          if(party&&(party.leader!==id||party.members.length>=4)){fail('PARTY_FULL');return;}
          if(this.invites.get(target)?.until&&this.invites.get(target)!.until>Date.now()){fail('PARTY_BUSY');return;}
          const until=Date.now()+60_000;
          this.invites.set(target,{from:id,until});
          this.pushParty(target);fail('INVITED');
          await this.notify(target,{kind:'party_invite',title:'Приглашение в группу',body:peer.profile.name+' приглашает вас в рейтинговую игру.',target:id,expires:until});return;
        }
        if(action==='accept'){
          const inv=this.invites.get(id);
          if(!inv||inv.from!==target||inv.until<Date.now()||!await this.store.areFriends(id,inv.from)){fail('INVITE_EXPIRED');return;}
          if(this.peers.get(id)!==peer||this.invites.get(id)!==inv||!this.idle(id)||!this.idle(inv.from)||this.parties.has(id)){fail('PARTY_BUSY');return;}
          const party=this.parties.get(inv.from)??{leader:inv.from,members:[inv.from]};
          if((await Promise.all(party.members.map(member=>this.store.blocked(id,member)))).some(Boolean)){fail('PARTY_BUSY');return;}
          if(party.leader!==inv.from||party.members.length>=4){fail('PARTY_FULL');return;}
          party.members.push(id);this.invites.delete(id);
          for(const member of party.members)this.parties.set(member,party);
          this.pushMembers(party);return;
        }
        return;
      }
      case 'chat':{
        if(!entry||entry.match.id!==msg.matchId||entry.match.phase==='end'||typeof msg.text!=='string'||msg.text.length>320)return;
        const sender=entry.match.players.find(p=>p.id===id);
        if(!sender||sender.bot||(await this.store.safety(id)).muted)return;
        const text=msg.text.normalize('NFC').replace(/[\p{Cc}\p{Cf}\s]+/gu,' ').trim();
        if(!text||Array.from(text).length>160)return;
        const now=Date.now(),times=entry.chatAt??=new Map<string,number>();
        if(now-(times.get(id)??0)<1500){
          this.send(peer,'chat_wait',{matchId:entry.match.id});return;
        }
        times.set(id,now);
        const messageId=randomUUID(),recipients:string[]=[];
        for(const p of entry.match.players){
          const recipient=this.peers.get(p.id);
          if(recipient&&this.memberships.get(p.id)===entry.match.id&&this.accepted(recipient)&&!await this.store.blocked(id,p.id)){
            recipients.push(p.id);this.send(recipient,'chat',{matchId:entry.match.id,id:messageId,sender:id,name:sender.name,text});
          }
        }
        const evidence=entry.chatEvidence??=new Map();evidence.set(messageId,{sender:id,text,recipients});
        if(evidence.size>200)evidence.delete(evidence.keys().next().value!);
        return;
      }
      case 'sync':this.sync(peer);this.pushParty(id);await this.sendNotices(peer);return;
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
            current.profile=current.profile.games>updated.games?{...current.profile,name,renameRequired:false}:updated;
            this.sendProfile(current,'profile');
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
        if(this.needsUpdate(peer)){this.send(peer,'error',{code:'UPDATE_REQUIRED'});return;}
        const party=this.parties.get(id);
        if(party){
          if(party.leader!==id){this.send(peer,'error',{code:'PARTY_LEADER'});return;}
          if(party.members.some(member=>{const p=this.peers.get(member);return p&&this.needsUpdate(p);})){this.send(peer,'error',{code:'PARTY_UPDATE_REQUIRED'});return;}
          if(!party.members.every(member=>this.idle(member))){this.send(peer,'error',{code:'PARTY_BUSY'});return;}
          const members=party.members.slice();peer.styles=this.styles(msg.styles);peer.loading=true;
          const generation=++peer.joinGeneration;
          try{
            const profiles=await Promise.all(members.map(member=>this.store.profile(member)));
            if(this.parties.get(id)!==party||party.members.join()!==members.join()||generation!==peer.joinGeneration||this.peers.get(id)!==peer)return;
            peer.loading=false;
            if(!members.every(member=>this.idle(member))||profiles.some(p=>!p||p.renameRequired||!nickname(p.name))){this.send(peer,'error',{code:'PARTY_BUSY'});return;}
            const identities=await Promise.all(profiles.map(async p=>({...p!,bot:false,styles:allowedStyles(await this.store.career(p!.id),this.peers.get(p!.id)?.styles)})));
            if(this.parties.get(id)!==party||party.members.join()!==members.join()||generation!==peer.joinGeneration||this.peers.get(id)!==peer)return;
            if(members.some(member=>{const p=this.peers.get(member);return !p||this.needsUpdate(p);})){this.send(peer,'error',{code:'PARTY_UPDATE_REQUIRED'});return;}
            if(!this.queue.joinGroup(identities,Date.now()))return;
            for(const profile of profiles){const p=this.peers.get(profile!.id)!;this.memberships.delete(profile!.id);p.watch=undefined;p.profile=profile!;this.sync(p);}
            // The 100 ms ticker batches joins across all rooms.
          }finally{peer.loading=false;}
          return;
        }
        if(peer.loading)return;peer.loading=true;const generation=++peer.joinGeneration;
        try{
          const profile=await this.store.profile(id);
          if(!profile||this.peers.get(id)!==peer||peer.ws.readyState!==WebSocket.OPEN||generation!==peer.joinGeneration)return;
          if(profile.renameRequired||!nickname(profile.name)){this.send(peer,'error',{code:'NAME_REQUIRED'});return;}
          this.memberships.delete(id);peer.watch=undefined;peer.profile=profile;
          // Cosmetic only. Fixed model order, no user-supplied combat attributes.
          const styles=allowedStyles(await this.store.career(id),this.styles(msg.styles));
          if(this.peers.get(id)!==peer||generation!==peer.joinGeneration)return;
          if(this.needsUpdate(peer)){this.send(peer,'error',{code:'UPDATE_REQUIRED'});return;}
          this.queue.join({...profile,bot:false,styles},Date.now());this.sync(peer);
          // Do not run every active battle for each new queue entry.
        }finally{peer.loading=false;}
        return;
      }
      case 'cancel':peer.joinGeneration++;this.cancelSearch(id);this.sync(peer);return;
      case 'leave':{
        if(typeof msg.matchId!=='string'||msg.matchId.length<1||msg.matchId.length>64){this.send(peer,'error',{code:'BAD_MATCH_ID'});return;}
        // Match-scoped and idempotent: a delayed retry must never surrender a new room.
        if(entry&&entry.match.id===msg.matchId){
          const wasPlaying=entry.match.phase!=='end'&&entry.match.players.some(p=>p.id===id&&p.hp>0);
          entry.match.surrender(id,Date.now());
          if(wasPlaying)void this.store.analytics.event(id,entry.match.id,'ranked_leave').catch(()=>this.log.warn('Leave analytics failed'));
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
  private async sendReaction(entry:Entry,sender:string,reaction:number){
    for(const p of entry.match.players){
      const peer=this.peers.get(p.id);
      if(peer&&this.memberships.get(p.id)===entry.match.id&&this.accepted(peer)&&!await this.store.blocked(sender,p.id))
        this.send(peer,'reaction',{matchId:entry.match.id,sender,reaction});
    }
  }
  private broadcastFrames(match:Match,now:number){
    const packets:string[]=[];
    for(const [seat,p] of match.players.entries()){
      if(p.bot||this.memberships.get(p.id)!==match.id)continue;
      const peer=this.peers.get(p.id);
      if(!peer)continue;
      if(!peer.frames){this.sendView(peer,match,true);continue;}
      // Discard superseded motion on slow sockets. Phase changes always use full views.
      if(peer.ws.bufferedAmount>128*1024&&peer.ws.bufferedAmount<=1_000_000)continue;
      const field=peer.watch?.round===match.turn?peer.watch.field:Math.max(0,match.pairs.findIndex(pair=>pair.includes(seat)));
      packets[field]??=match.encodeFrame(field,now);
      this.sendEncoded(peer,packets[field]);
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
    void this.store.complete({id:m.id,createdAt:m.createdAt,finishedAt:m.finishedAt,rounds:m.turn,standings:entry.ratings,career:m.career}).then(async()=>{
      entry.persisted=true;
      for(const p of m.players.filter(p=>!p.bot)){
        const peer=this.peers.get(p.id);if(!peer)continue;
        // A departed player may already be in another match. Always refresh the
        // account after the old result commits, without reopening the old room.
        if(this.memberships.get(p.id)===m.id)this.send(peer,'rating',{matchId:m.id,standings:entry.ratings});
        const profile=await this.store.profile(p.id);
        if(profile&&this.peers.get(p.id)===peer&&profile.games>=peer.profile!.games){peer.profile=profile;this.sendProfile(peer,'profile');}
      }
    }).catch(e=>{entry.retryAt=Date.now()+5000;this.log.error('Match persistence retry',e instanceof Error?e.stack:undefined);}).finally(()=>entry.saving=false);
  }
  private tick(now:number){
    if(now>=this.reactionPruneAt){this.reactionPruneAt=now+60_000;this.reactionLimiter.prune(now);}
    if(!this.sampleBusy&&now>=this.sampleAt){
      this.sampleAt=now+60000;this.sampleBusy=true;
      const count=[...this.peers].filter(([id,p])=>p.ws.readyState===WebSocket.OPEN&&this.status(id,p)!=='background').length;
      void this.store.analytics.sample(count).catch(()=>this.log.warn('Online sample failed')).finally(()=>this.sampleBusy=false);
    }
    for(const players of this.queue.drain(now)){
      const match=new Match(players,now),entry={match,persisted:false,saving:false,retryAt:0,ratings:null};
      this.matches.set(match.id,entry);
      for(const p of players.filter(p=>!p.bot)){
        this.memberships.set(p.id,match.id);
        const peer=this.peers.get(p.id);if(peer)peer.watch=undefined;
      }
      this.broadcast(entry,false);
      for(const p of players)if(!p.bot)this.pushParty(p.id);
    }
    if(now-this.lastQueueUpdate>=1000){
      this.lastQueueUpdate=now;
      for(const [id,inv] of this.invites)if(inv.until<=now){this.invites.delete(id);this.pushParty(id);}
      for(const [id,p] of this.peers)if(this.queue.has(id))this.send(p,'queue',this.queue.status(id,now));
    }
    for(const [id,entry] of this.matches){
      const m=entry.match;
      const fighting=m.phase==='battle';
      if(m.tick(now)){
        if(fighting&&m.phase==='battle')this.broadcastFrames(m,now);
        else this.broadcast(entry,true);
      }
      if(m.phase!=='end'&&now>=(entry.reactionAt??0)){
        entry.reactionAt=now+12000+Math.random()*18000;
        const bots=m.players.filter(p=>p.bot&&p.hp>0);
        if(bots.length&&Math.random()<0.45){
          const bot=bots[Math.floor(Math.random()*bots.length)];
          if(!this.reactionLimiter.take(m.id+':'+bot.id,now))void this.sendReaction(entry,bot.id,Math.floor(Math.random()*6)).catch(()=>{});
        }
      }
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

