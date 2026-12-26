import {updateNoticeRelease} from './updates';
import {createSign} from 'node:crypto';
import {readFile} from 'node:fs/promises';
import {Logger} from '@nestjs/common';
import {PendingPush,PushDevice} from './notification-types';
import {Store} from './store';

interface Credentials {project_id:string;client_email:string;private_key:string}
const scope='https://www.googleapis.com/auth/firebase.messaging';
const oauth='https://oauth2.googleapis.com/token';
const json64=(value:unknown)=>Buffer.from(JSON.stringify(value)).toString('base64url');
export function payload(n:PendingPush,d:PushDevice,now=Date.now()){
  const ttl=Math.max(0,Math.min(86400,Math.floor(((n.expires??(n.at+86400000))-now)/1000)));
  return {message:{token:d.token,notification:{title:n.title,body:n.kind==='direct_message'?'Откройте игру, чтобы прочитать сообщение.':n.body},
    data:{noticeId:n.id,kind:n.kind},
    android:{priority:'HIGH',ttl:ttl+'s',notification:{channel_id:'tankobattler',click_action:'com.krasavingg.tankobattler.OPEN_NOTICE',tag:n.kind==='direct_message'?'chat-'+n.target:n.id}}}};
}
export class FcmTransport{
  private access='';private expires=0;private lastWarning=0;
  private warn(httpStatus:number){if(Date.now()-this.lastWarning>60000){this.lastWarning=Date.now();new Logger('Push').warn('FCM request rejected: HTTP '+httpStatus);}}
  constructor(private credentials:Credentials,private http:typeof fetch=fetch){}
  private async accessToken(){
    const now=Math.floor(Date.now()/1000);
    if(this.expires>now+90)return this.access;
    const c=this.credentials;
    const assertion=json64({alg:'RS256',typ:'JWT'})+'.'+json64({iss:c.client_email,scope,aud:oauth,iat:now,exp:now+3600});
    const signature=createSign('RSA-SHA256').update(assertion).sign(c.private_key,'base64url');
    const r=await this.http(oauth,{method:'POST',body:new URLSearchParams({grant_type:'urn:ietf:params:oauth:grant-type:jwt-bearer',assertion:assertion+'.'+signature}),signal:AbortSignal.timeout(10000)});
    if(!r.ok){this.warn(r.status);throw Error('FCM authorization failed');}
    const token=await r.json() as {access_token?:string;expires_in?:number};
    if(!token.access_token)throw Error('FCM authorization response invalid');
    this.access=token.access_token;this.expires=now+Math.min(token.expires_in??3600,3600);return this.access;
  }
  async send(n:PendingPush,d:PushDevice):Promise<'sent'|'invalid'|'retry'>{
    const token=await this.accessToken();
    const res=await this.http('https://fcm.googleapis.com/v1/projects/'+encodeURIComponent(this.credentials.project_id)+'/messages:send',
      {method:'POST',headers:{Authorization:'Bearer '+token,'Content-Type':'application/json'},body:JSON.stringify(payload(n,d)),signal:AbortSignal.timeout(10000)});
    if(res.ok)return 'sent';
    const error=await res.json().catch(()=>({})) as {error?:{details?:{errorCode?:string}[]}};
    if(error.error?.details?.some(v=>v.errorCode==='UNREGISTERED'))return 'invalid';
    if(res.status===401)this.expires=0;
    this.warn(res.status);
    return 'retry'; // temporary or misconfigured; avoid deleting valid registrations
  }
}
export async function dispatchPush(store:Store,transport:Pick<FcmTransport,'send'>){
  for(const n of await store.pendingPush(12)){
    let retry=false;
    const system=n.kind==='system'||n.kind==='game';
    const release=updateNoticeRelease(n.target);
    const devices=(await store.devices(n.owner)).filter(d=>(system?d.system:d.social)&&(!release||(d.channel===release.channel&&(d.versionCode??0)>0&&d.versionCode!<release.code)));
    for(const d of devices){
      try{
        const result=await transport.send(n,d);
        if(result==='invalid')await store.dropDevice(d.token);
        if(result==='retry')retry=true;
      }catch{retry=true;}
    }
    await store.finishPush(n.id,retry);
  }
}
let enabled=false;
export const pushReady=()=>enabled;
export async function startPush(store:Store):Promise<()=>void>{
  const log=new Logger('Push');
  const file=process.env.GOOGLE_APPLICATION_CREDENTIALS;
  if(!file){log.log('FCM disabled; in-game notifications remain available');return ()=>{};}
  try{
    const c=JSON.parse(await readFile(file,'utf8')) as Credentials;
    if(!c.project_id||!c.client_email||!c.private_key)throw Error('Invalid credentials');
    const transport=new FcmTransport(c);let busy=false;
    const timer=setInterval(async()=>{
      if(busy)return;busy=true;
      try{await dispatchPush(store,transport);}catch{log.warn('Push queue temporarily unavailable');}finally{busy=false;}
    },4000);
    timer.unref();enabled=true;log.log('FCM worker enabled');return ()=>{enabled=false;clearInterval(timer);};
  }catch{log.warn('FCM credentials unavailable; in-game notifications remain available');return ()=>{};}
}

