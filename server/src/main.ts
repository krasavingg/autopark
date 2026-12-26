import 'reflect-metadata';
import {Body,Controller,Get,Headers,Inject,Module,Post,Req,UnauthorizedException,BadRequestException,ForbiddenException,HttpException} from '@nestjs/common';
import {NestFactory} from '@nestjs/core';
import {ApiBearerAuth,ApiBody,DocumentBuilder,SwaggerModule} from '@nestjs/swagger';
import {STORE,Store,PgStore,MemoryStore,nickname} from './store';
import {Lobby} from './lobby';
import {Admin} from './admin';
import {startPush} from './push';
import {C,RULES_VERSION} from './game/catalog';

@Controller()
class Api{
  private signupLimits=new Map<string,{count:number;until:number}>();
  constructor(@Inject(STORE)private store:Store){}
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
    const name=nickname(body&&typeof body==='object'&&'name'in body?body.name:null);
    if(!name)throw new BadRequestException('NAME_REJECTED');
    const signupKey=body&&typeof body==='object'&&'signupKey'in body?body.signupKey:undefined;
    if(signupKey!==undefined&&(typeof signupKey!=='string'||!/^[a-f0-9]{64}$/.test(signupKey)))throw new BadRequestException('Invalid signup key');
    try{return await this.store.guest(name,signupKey);}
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
  const stopPush=await startPush(store);
  if(process.env.TRUST_PROXY==='1')app.getHttpAdapter().getInstance().set('trust proxy',1);
  if(process.env.ENABLE_SWAGGER==='true'){
    const config=new DocumentBuilder().setTitle('Tankobattler API').setVersion('0.2.13').addBearerAuth().build();
    SwaggerModule.setup('docs',app,SwaggerModule.createDocument(app,config));
  }
  lobby.attach(app.getHttpServer());
  await app.listen(Number(process.env.PORT??3000),process.env.HOST??'0.0.0.0');
  let stopping=false;
  const shutdown=async()=>{if(stopping)return;stopping=true;stopPush();lobby.close();await app.close();await store.close();};
  process.once('SIGTERM',()=>void shutdown());process.once('SIGINT',()=>void shutdown());
}
void bootstrap().catch(err=>{console.error(err);process.exit(1);});

