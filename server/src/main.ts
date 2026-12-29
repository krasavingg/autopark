import 'reflect-metadata';
import {Body,Controller,Get,Headers,Inject,Module,Post,Param,Req,Res,UnauthorizedException,BadRequestException,ForbiddenException,HttpException} from '@nestjs/common';
import {NestFactory} from '@nestjs/core';
import {ApiBearerAuth,ApiBody,DocumentBuilder,SwaggerModule} from '@nestjs/swagger';
import {STORE,Store,PgStore,MemoryStore,nickname} from './store';
import {Lobby} from './lobby';
import {Admin} from './admin';
import {startPush} from './push';
import {privacy,terms,deletePage,page} from './legal';
import {TERMS_VERSION,requiresTerms,validRecovery} from './safety';
import {C,RULES_VERSION} from './game/catalog';
import {apkPath} from './apk';
import {releaseInfo} from './updates';

@Controller()
class Api{
  private signupLimits=new Map<string,{count:number;until:number}>();
  constructor(@Inject(STORE)private store:Store,private lobby:Lobby){}
  private recoveryLimits=new Map<string,{count:number;until:number}>();
  private limitRecovery(req:{ip?:string}){
    const ip=req.ip??'unknown',now=Date.now();for(const [k,v] of this.recoveryLimits)if(v.until<=now)this.recoveryLimits.delete(k);
    const v=this.recoveryLimits.get(ip)??{count:0,until:now+60000};
    if(++v.count>8)throw new HttpException('Too many requests',429);this.recoveryLimits.set(ip,v);
  }
  private legalResponse(res:any,html:string,status=200){res.setHeader('Cache-Control','no-store');res.setHeader('X-Content-Type-Options','nosniff');res.setHeader('Referrer-Policy','no-referrer');res.setHeader('Content-Security-Policy',"default-src 'none'; style-src 'unsafe-inline'; form-action 'self'; base-uri 'none'; frame-ancestors 'none'");res.status(status).type('html').send(html);}
  @Get('privacy') privacyPage(@Res()res:any){this.legalResponse(res,privacy());}
  @Get('terms') termsPage(@Res()res:any){this.legalResponse(res,terms());}
  @Get('delete-account') deleteForm(@Res()res:any){this.legalResponse(res,deletePage());}
  @Post('delete-account') async deleteWeb(@Body()body:any,@Req()req:{ip?:string},@Res()res:any){
    this.limitRecovery(req);
    if(!validRecovery(body?.code)||body?.confirmation!=='УДАЛИТЬ'){this.legalResponse(res,deletePage('Проверьте код и подтверждение.'),400);return;}
    const id=await this.store.findRecovery(body.code);
    if(!id){this.legalResponse(res,deletePage('Код недействителен.'),400);return;}
    const result=await this.lobby.accountOperation(id,async()=>await this.store.findRecovery(body.code)===id&&await this.store.deleteAccount(id),true);
    if(!result){this.legalResponse(res,deletePage('Не удалось удалить. Завершите рейтинговый матч и повторите попытку.'),409);return;}
    this.legalResponse(res,page('Аккаунт удалён','<p>Профиль и связанные данные удалены.</p>'));
  }
  @Post('auth/recover') async recover(@Body()body:any,@Req()req:{ip?:string}){
    this.limitRecovery(req);
    if(!validRecovery(body?.code))throw new UnauthorizedException('INVALID_RECOVERY');
    const id=await this.store.findRecovery(body.code);
    if(!id)throw new UnauthorizedException('INVALID_RECOVERY');
    const result=await this.lobby.accountOperation(id,()=>this.store.recover(body.code));
    if(!result)throw new UnauthorizedException('INVALID_RECOVERY');return result;
  }
  @Post('me/delete') @ApiBearerAuth() async deleteMe(@Headers('authorization')header:string|undefined,@Body()body:any){
    const p=await this.auth(header);
    if(body?.confirmation!=='DELETE')throw new BadRequestException('CONFIRM_DELETE');
    const result=await this.lobby.accountOperation(p.id,()=>this.store.deleteAccount(p.id),true);
    if(!result)throw new HttpException('ACCOUNT_BUSY',409);return {deleted:true};
  }
  @Get('downloads/:name')
  async download(@Param('name')name:string,@Res()res:any){
    const path=await apkPath(name);
    res.setHeader('X-Content-Type-Options','nosniff');
    res.setHeader('Content-Type','application/vnd.android.package-archive');
    res.setHeader('Content-Disposition','attachment; filename="'+name+'"');
    res.sendFile(path,{maxAge:'1d',immutable:true});
  }
  @Get('updates')updates(@Res({passthrough:true})res:any){res.setHeader('Cache-Control','no-store');return releaseInfo(this.lobby.updatePolicy());}
  @Get('health')health(){return {ok:true,rulesVersion:RULES_VERSION};}
  @Get('catalog')catalog(){return {version:RULES_VERSION,...C};}
  @Post('auth/guest')
  @ApiBody({schema:{type:'object',properties:{name:{type:'string',minLength:2,maxLength:24,example:'Барс_17'},signupKey:{type:'string',pattern:'^[a-f0-9]{64}$',writeOnly:true}},required:['name']}})
  async guest(@Body()body:unknown,@Req()req:{ip?:string}){
    if(process.env.ALLOW_GUEST_LOGIN!=='true')throw new ForbiddenException('Guest login disabled');
    const ip=req.ip??'unknown',now=Date.now();
    for(const [k,v] of this.signupLimits)if(v.until<=now)this.signupLimits.delete(k);
    const lim=this.signupLimits.get(ip)??{count:0,until:now+60_000};
    if(++lim.count>20)throw new HttpException('Too many requests',429);
    this.signupLimits.set(ip,lim);
    const accepted=body&&typeof body==='object'&&'termsVersion'in body&&body.termsVersion===TERMS_VERSION;
    // Older APKs interpret every HTTP 400 as a rejected nickname.
    if(requiresTerms()&&!accepted)throw new HttpException('TERMS_REQUIRED',428);
    const name=nickname(body&&typeof body==='object'&&'name'in body?body.name:null);
    if(!name)throw new BadRequestException('NAME_REJECTED');
    const signupKey=body&&typeof body==='object'&&'signupKey'in body?body.signupKey:undefined;
    if(signupKey!==undefined&&(typeof signupKey!=='string'||!/^[a-f0-9]{64}$/.test(signupKey)))throw new BadRequestException('Invalid signup key');
    try{const result=await this.store.guest(name,signupKey);if(accepted)await this.store.acceptTerms(result.profile.id);return result;}
    catch(e){if(e instanceof Error&&e.message==='NAME_TAKEN')throw new HttpException('NAME_TAKEN',409);throw e;}
  }
  private async auth(header:string|undefined){
    const match=header?.match(/^Bearer ([A-Za-z0-9_-]+)$/);
    if(!match)throw new UnauthorizedException();
    const profile=await this.store.authenticate(match[1]);if(!profile)throw new UnauthorizedException();return profile;
  }
  @Get('me')@ApiBearerAuth()me(@Headers('authorization')header?:string){return this.auth(header);}
  @Get('me/career')@ApiBearerAuth()async career(@Headers('authorization')header?:string){return this.store.career((await this.auth(header)).id);}
  @Get('me/history')@ApiBearerAuth()async history(@Headers('authorization')header?:string){return this.store.history((await this.auth(header)).id);}
  @Get('me/rank')@ApiBearerAuth()async rank(@Headers('authorization')header?:string){return this.store.rank((await this.auth(header)).id);}
  @Get('leaderboard')leaderboard(){return this.store.leaderboard();}
}
@Module({controllers:[Api,Admin],providers:[Lobby,{provide:STORE,useFactory:()=>{
  if(process.env.STORE==='memory'){
    if(process.env.NODE_ENV==='production')throw Error('Memory store forbidden in production');
    return new MemoryStore();
  }
  if(!process.env.DATABASE_URL)throw Error('DATABASE_URL is required');
  return new PgStore(process.env.DATABASE_URL);
}}]})
class AppModule{}
async function bootstrap(){
  const app=await NestFactory.create(AppModule);
  const store=app.get<Store>(STORE),lobby=app.get(Lobby);
  await store.init();
  await lobby.initUpdates();
  const stopPush=await startPush(store);
  if(process.env.TRUST_PROXY==='1')app.getHttpAdapter().getInstance().set('trust proxy',1);
  if(process.env.ENABLE_SWAGGER==='true'){
    const config=new DocumentBuilder().setTitle('Tankobattler API').setVersion('0.7.0').addBearerAuth().build();
    SwaggerModule.setup('docs',app,SwaggerModule.createDocument(app,config));
  }
  lobby.attach(app.getHttpServer());
  await app.listen(Number(process.env.PORT??3000),process.env.HOST??'0.0.0.0');
  let stopping=false;
  const shutdown=async()=>{if(stopping)return;stopping=true;stopPush();lobby.close();await app.close();await store.close();};
  process.once('SIGTERM',()=>void shutdown());process.once('SIGINT',()=>void shutdown());
}
void bootstrap().catch(err=>{console.error(err);process.exit(1);});

