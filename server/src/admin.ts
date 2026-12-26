import {Controller,Get,Post,Body,Headers,Inject,Query,Param,Res,Req,NotFoundException,HttpException} from '@nestjs/common';
import {createHash,timingSafeEqual} from 'node:crypto';
import {readFile} from 'node:fs/promises';
import {resolve} from 'node:path';
import {STORE,Store} from './store';
import {Lobby} from './lobby';
import {monitorEventLoopDelay} from 'node:perf_hooks';
import {CHANNELS,parseUpdatePolicy,releaseInfo,STORE_URLS} from './updates';
import {IncomingMessage} from 'node:http';
import {apkList,uploadApk,validateApkLinks} from './apk';
import {pushReady} from './push';
type Response={setHeader(name:string,value:string):void;type(t:string):Response;send(body:string):void;};
const digest=(s:string)=>createHash('sha256').update(s).digest();
@Controller('admin')
export class Admin {
  private failures=new Map<string,{count:number;until:number}>();
  private delay=monitorEventLoopDelay({resolution:20});
  private cpuAt=process.hrtime.bigint();
  private cpuUsage=process.cpuUsage();
  private cpuPercent=0;
  constructor(@Inject(STORE)private store:Store,private lobby:Lobby){this.delay.enable();}
  onModuleDestroy(){this.delay.disable();}
  private check(header:string|undefined,ip:string,res:Response){
    res.setHeader('Cache-Control','no-store');
    res.setHeader('X-Content-Type-Options','nosniff');
    res.setHeader('X-Frame-Options','DENY');
    res.setHeader('Referrer-Policy','no-referrer');
    res.setHeader('Content-Security-Policy',"default-src 'none'; script-src 'self'; style-src 'self'; connect-src 'self'; img-src 'self'; base-uri 'none'; frame-ancestors 'none'; form-action 'none'");
    const password=process.env.ADMIN_PASSWORD;
    // Disabled by default and with weak configuration. No game token grants admin rights.
    if(!password||password.length<24)throw new NotFoundException();
    const now=Date.now();
    for(const [key,value] of this.failures)if(value.until<=now)this.failures.delete(key);
    const expected='admin:'+password;
    const got=header?.startsWith('Basic ')&&header.length<2048?Buffer.from(header.slice(6),'base64').toString('utf8'):'';
    if(timingSafeEqual(digest(got),digest(expected))){this.failures.delete(ip);return;}
    const limit=this.failures.get(ip)??{count:0,until:now+60_000};
    if(limit.count>=8)throw new HttpException('Too many requests',429);
    if(this.failures.size<4096||this.failures.has(ip)){limit.count++;this.failures.set(ip,limit);}
    res.setHeader('WWW-Authenticate','Basic realm="Tankobattler admin", charset="UTF-8"');
    throw new HttpException('Authentication required',401);
  }
  @Get()
  async page(@Headers('authorization')h:string|undefined,@Req()req:{ip?:string},@Res()res:Response){
    this.check(h,req.ip??'',res);
    res.type('html').send(await readFile(resolve(process.cwd(),'admin/index.html'),'utf8'));
  }
  @Get('style.css')
  async css(@Headers('authorization')h:string|undefined,@Req()req:{ip?:string},@Res()res:Response){
    this.check(h,req.ip??'',res);
    res.type('text/css').send(await readFile(resolve(process.cwd(),'admin/style.css'),'utf8'));
  }
  @Get('app.js')
  async js(@Headers('authorization')h:string|undefined,@Req()req:{ip?:string},@Res()res:Response){
    this.check(h,req.ip??'',res);
    res.type('application/javascript').send(await readFile(resolve(process.cwd(),'admin/app.js'),'utf8'));
  }
  @Get('api/overview')
  async overview(@Headers('authorization')h:string|undefined,@Req()req:{ip?:string},@Res({passthrough:true})res:Response){
    this.check(h,req.ip??'',res);
    const now=process.hrtime.bigint(),elapsed=Number(now-this.cpuAt)/1000;
    if(elapsed>=1e6){const used=process.cpuUsage(this.cpuUsage);this.cpuPercent=Math.round((used.user+used.system)/elapsed*100);this.cpuAt=now;this.cpuUsage=process.cpuUsage();}
    const mem=process.memoryUsage();
    const delay=this.delay.percentile(95)/1e6;this.delay.reset();
    return {data:await this.store.analytics.overview(),live:this.lobby.monitoring(),system:{cpuPercent:this.cpuPercent,rssMB:Math.round(mem.rss/1048576),heapMB:Math.round(mem.heapUsed/1048576),eventLoopP95:Number(delay.toFixed(1)),uptime:Math.round(process.uptime())},at:Date.now()};
  }
  @Get('api/players')
  async players(@Headers('authorization')h:string|undefined,@Req()req:{ip?:string},@Res({passthrough:true})res:Response,@Query('q')q:unknown,@Query('page')page:unknown){
    this.check(h,req.ip??'',res);
    return this.store.analytics.players(typeof q==='string'?q.slice(0,80):'',Math.max(0,Math.min(10000,Math.floor(Number(page)||0)))*50);
  }
  @Get('updates')
  async updatesPage(@Headers('authorization')h:string|undefined,@Req()req:{ip?:string},@Res()res:Response){
    this.check(h,req.ip??'',res);res.type('html').send(await readFile(resolve(process.cwd(),'admin/updates.html'),'utf8'));
  }
  @Get('updates.js')
  async updatesScript(@Headers('authorization')h:string|undefined,@Req()req:{ip?:string},@Res()res:Response){
    this.check(h,req.ip??'',res);res.type('text/javascript').send(await readFile(resolve(process.cwd(),'admin/updates.js'),'utf8'));
  }
  @Get('api/updates/apk')
  builds(@Headers('authorization')h:string|undefined,@Req()req:{ip?:string},@Res({passthrough:true})res:Response){
    this.check(h,req.ip??'',res);
    return apkList();
  }
  @Post('api/updates/apk')
  upload(@Headers('authorization')h:string|undefined,@Headers('x-update-action')explicit:string|undefined,@Req()req:IncomingMessage & {ip?:string},@Res({passthrough:true})res:Response){
    this.check(h,req.ip??'',res);
    if(explicit!=='1')throw new HttpException('Explicit upload required',400);
    return uploadApk(req);
  }
  @Get('api/updates')
  updates(@Headers('authorization')h:string|undefined,@Req()req:{ip?:string},@Res({passthrough:true})res:Response){
    this.check(h,req.ip??'',res);return {...releaseInfo(this.lobby.updatePolicy()),defaults:STORE_URLS,pushReady:pushReady()};
  }
  @Post('api/updates')
  async saveUpdates(@Headers('authorization')h:string|undefined,@Headers('x-update-action')explicit:string|undefined,@Req()req:{ip?:string},@Res({passthrough:true})res:Response,@Body()body:unknown){
    this.check(h,req.ip??'',res);const policy=parseUpdatePolicy(body);
    if(explicit!=='1'||!policy)throw new HttpException('Invalid update policy',400);
    // A tab with the old interface must not reset previously saved links.
    for(const key of CHANNELS){
      const old=this.lobby.updatePolicy()[key].url;
      if(old&&!Object.hasOwn((body as Record<string,object>)[key],'url'))policy[key].url=old;
    }
    await validateApkLinks(policy);
    await this.lobby.setUpdatePolicy(policy);
    return {...releaseInfo(policy),defaults:STORE_URLS,pushReady:pushReady()};
  }
  @Post('api/updates/announce')
  async announce(@Headers('authorization')h:string|undefined,@Headers('x-update-action')explicit:string|undefined,@Req()req:{ip?:string},@Res({passthrough:true})res:Response,@Body()body:any){
    this.check(h,req.ip??'',res);
    if(explicit!=='1'||!['rustore','google_play'].includes(body?.channel))throw new HttpException('Invalid channel',400);
    const channel=body.channel as 'rustore'|'google_play',release=this.lobby.updatePolicy()[channel];
    if(!release.latest||release.latest!==body.code)throw new HttpException('Save the published release first',400);
    if(!pushReady())throw new HttpException('FCM is not configured',409);
    return {queued:await this.store.announceUpdate(channel,release.latest,release.version)};
  }
  @Get('moderation')
  async moderationPage(@Headers('authorization')h:string|undefined,@Req()req:{ip?:string},@Res()res:Response){
    this.check(h,req.ip??'',res);res.type('html').send(await readFile(resolve(process.cwd(),'admin/moderation.html'),'utf8'));
  }
  @Get('moderation.js')
  async moderationScript(@Headers('authorization')h:string|undefined,@Req()req:{ip?:string},@Res()res:Response){
    this.check(h,req.ip??'',res);res.type('text/javascript').send(await readFile(resolve(process.cwd(),'admin/moderation.js'),'utf8'));
  }
  @Get('api/reports')
  async reports(@Headers('authorization')h:string|undefined,@Req()req:{ip?:string},@Res({passthrough:true})res:Response){
    this.check(h,req.ip??'',res);return this.store.pendingReports();
  }
  @Post('api/reports/:id')
  async moderate(@Headers('authorization')h:string|undefined,@Headers('x-moderation-action')explicit:string|undefined,@Req()req:{ip?:string},@Res({passthrough:true})res:Response,@Param('id')id:string,@Body()body:any){
    this.check(h,req.ip??'',res);if(explicit!=='1'||!['resolve','mute','unmute','remove','rename'].includes(body?.action))throw new HttpException('Invalid action',400);
    const target=(await this.store.pendingReports()).find(r=>r.id===id)?.target;
    if(!await this.store.moderate(id,body.action))throw new NotFoundException();
    if(target)await this.lobby.refreshModerated(target);return {ok:true};
  }
  @Get('api/players/:id')
  async detail(@Headers('authorization')h:string|undefined,@Req()req:{ip?:string},@Res({passthrough:true})res:Response,@Param('id')id:string){
    this.check(h,req.ip??'',res);
    if(!/^[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}$/i.test(id))throw new NotFoundException();
    const result=await this.store.analytics.detail(id);
    if(!result)throw new NotFoundException();
    return result;
  }
}

