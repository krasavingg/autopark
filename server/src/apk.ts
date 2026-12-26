import {HttpException,NotFoundException} from '@nestjs/common';
import {execFile} from 'node:child_process';
import {createHash} from 'node:crypto';
import {createWriteStream} from 'node:fs';
import {mkdir,readFile,readdir,rename,rm,stat,writeFile} from 'node:fs/promises';
import {IncomingMessage} from 'node:http';
import {join,resolve} from 'node:path';
import {pipeline} from 'node:stream/promises';
import {promisify} from 'node:util';
import {updateUrl,UpdatePolicy,CHANNELS} from './updates';

const run=promisify(execFile);
const folder=resolve(process.env.APK_DIR||'apk-data');
const origin=process.env.APK_PUBLIC_ORIGIN||'https://api.tankobattler.ru';
const prefix=origin+'/downloads/tankobattler-';
const maxBytes=256*1024*1024;
const digits=/^[1-9]\d{0,9}$/;
type Build={code:number;version:string;bytes:number;sha256:string;signer:string;uploadedAt:number};
const url=(code:number)=>prefix+code+'.apk';
const file=(key:string)=>join(folder,key,'game.apk');
let uploading=false;

async function metadata(key:string):Promise<Build>{
  const data:Build=JSON.parse(await readFile(join(folder,key,'build.json'),'utf8'));
  if(String(data.code)!==key||(await stat(file(key))).size!==data.bytes)throw new Error('APK storage mismatch');
  return data;
}
export async function apkList(){
  const keys=await readdir(folder).catch(e=>{if(e.code==='ENOENT')return [];throw e;});
  const builds=await Promise.all(keys.filter(k=>digits.test(k)).map(metadata));
  return builds.sort((a,b)=>b.code-a.code).map(b=>({...b,url:url(b.code)}));
}

async function inspect(path:string){
  const options={timeout:60000,maxBuffer:1024*1024,encoding:'utf8' as const};
  try{
    const {stdout:cert}=await run('apksigner',['verify','--print-certs',path],options);
    const signers=[...cert.matchAll(/^Signer #\d+ certificate SHA-256 digest: ([a-f0-9]{64})\s*$/gim)];
    const {stdout:manifest}=await run('aapt',['dump','badging',path],options);
    const info=/^package: name='com\.krasavingg\.tankobattler' versionCode='([1-9]\d{0,9})' versionName='(\d+\.\d+\.\d+)'/m.exec(manifest);
    if(!info||Number(info[1])>2100000000||/^application-debuggable/m.test(manifest)||signers.length!==1||/certificate DN: .*CN=Android Debug/i.test(cert))throw Error();
    return {code:Number(info[1]),version:info[2],signer:signers[0][1].toLowerCase()};
  }catch(e:any){
    if(e.code==='ENOENT')throw new HttpException('APK_TOOLS_MISSING',503);
    throw new HttpException('INVALID_RELEASE_APK',422);
  }
}

// Single API instance. The staging directory is never addressable by a download URL.
// Publish metadata and file together, keeping all older links immutable.
export async function uploadApk(req:IncomingMessage){
  if(uploading)throw new HttpException('UPLOAD_BUSY',409);
  if(req.headers['content-type']!=='application/vnd.android.package-archive'||req.headers['content-encoding'])throw new HttpException('APK_REQUIRED',415);
  const bytes=Number(req.headers['content-length']);
  if(!Number.isSafeInteger(bytes)||bytes<1)throw new HttpException('LENGTH_REQUIRED',411);
  if(bytes>maxBytes)throw new HttpException('APK_TOO_LARGE',413);
  if(!updateUrl(origin)||new URL(origin).origin!==origin)throw new HttpException('APK_ORIGIN_INVALID',503);
  uploading=true;
  const staging=join(folder,'.upload');
  try{
    await rm(staging,{recursive:true,force:true});
    await mkdir(staging,{recursive:true,mode:0o700});
    const hash=createHash('sha256');
    const dest=file('.upload');
    await pipeline(req,async function*(chunks){
      for await(const chunk of chunks){hash.update(chunk);yield chunk;}
    },createWriteStream(dest,{flags:'wx',mode:0o600}));
    if(!req.complete||(await stat(dest)).size!==bytes)throw new HttpException('INCOMPLETE_APK',400);
    const sha256=hash.digest('hex');
    const info=await inspect(dest);
    const builds=await apkList();
    const trusted=process.env.APK_SIGNER_SHA256?.replaceAll(':','').toLowerCase()||builds[0]?.signer;
    if(trusted&&info.signer!==trusted)throw new HttpException('WRONG_SIGNER',422);
    const existing=builds.find(b=>b.code===info.code);
    if(existing){
      if(existing.sha256===sha256)return existing;
      throw new HttpException('VERSION_CODE_TAKEN',409);
    }
    const build:Build={...info,sha256,bytes,uploadedAt:Date.now()};
    await writeFile(join(staging,'build.json'),JSON.stringify(build),{mode:0o600});
    await rename(staging,join(folder,String(build.code)));
    return {...build,url:url(build.code)};
  }catch(e:any){
    if(e.code==='ENOSPC')throw new HttpException('DISK_FULL',507);
    throw e;
  }finally{
    await rm(staging,{recursive:true,force:true}).catch(()=>{});
    uploading=false;
  }
}

export async function validateApkLinks(policy:UpdatePolicy){
  for(const key of CHANNELS){
    const row=policy[key];
    if(!row.url?.startsWith(origin+'/downloads/'))continue;
    const build=await metadata(String(row.latest)).catch(()=>null);
    if(!build||row.url!==url(build.code)||row.version!==build.version)throw new HttpException('APK_VERSION_MISMATCH',400);
  }
}

export async function apkPath(name:string){
  const key=/^tankobattler-([1-9]\d{0,9})\.apk$/.exec(name)?.[1];
  if(!key)throw new NotFoundException();
  await metadata(key).catch(()=>{throw new NotFoundException();});
  return file(key);
}
