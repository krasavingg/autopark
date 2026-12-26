import test from 'node:test';
import assert from 'node:assert/strict';
import {spawn} from 'node:child_process';
import {once} from 'node:events';
import {mkdtemp,writeFile,rm,readdir} from 'node:fs/promises';
import {createServer} from 'node:net';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {createHash} from 'node:crypto';
import {emptyUpdatePolicy,STORE_URLS} from '../src/updates';

test('protected streamed APK upload, immutable releases, public downloads and channel selection',{timeout:30000},async t=>{
  const tmp=await mkdtemp(join(tmpdir(),'tank-apk-'));
  t.after(()=>rm(tmp,{force:true,recursive:true}));
  // Stand-ins for Android CLI tools on CI: exercise the HTTP layer, validation and disk I/O.
  const tool=(name:string,output:string)=>writeFile(join(tmp,name),'#!/bin/sh\n'+output+'\n',{mode:0o755});
  const signer=(hex:string)=>tool('apksigner',`echo 'Signer #1 certificate SHA-256 digest: ${hex.repeat(64)}'`);
  const manifest=(code:number,pkg='com.krasavingg.tankobattler')=>tool('aapt',`echo "package: name='${pkg}' versionCode='${code}' versionName='0.6.4' platformBuildVersionName='16'"`);
  await tool('apksigner','exit 1');
  const sock=createServer();sock.listen(0,'127.0.0.1');await once(sock,'listening');
  const port=String((sock.address() as {port:number}).port);
  await new Promise<void>(r=>sock.close(()=>r()));
  const password='test-apk-'+'x'.repeat(24),origin='https://files.example.org';
  const proc=spawn('node',['dist/src/main.js'],{env:{...process.env,PATH:tmp+':'+process.env.PATH,
    APK_DIR:join(tmp,'data'),APK_PUBLIC_ORIGIN:origin,APK_SIGNER_SHA256:'',STORE:'memory',NODE_ENV:'test',ADMIN_PASSWORD:password,PORT:port,HOST:'127.0.0.1'},stdio:'ignore'});
  t.after(async()=>{if(proc.exitCode===null){proc.kill('SIGTERM');await once(proc,'exit');}});
  const base='http://127.0.0.1:'+port,admin=base+'/admin/api/updates',endpoint=admin+'/apk';
  const headers={Authorization:'Basic '+Buffer.from('admin:'+password).toString('base64'),'X-Update-Action':'1'};
  const mime='application/vnd.android.package-archive';
  const data=Buffer.alloc(1024*1024+6,42);
  const upload=(body=data,h:Record<string,string>=headers,type=mime)=>fetch(endpoint,{method:'POST',headers:{...h,'Content-Type':type},body});
  for(let i=0;i<120;i++){
    try{if((await fetch(base+'/health')).ok)break;}catch{}
    await new Promise(r=>setTimeout(r,50));
  }
  assert.equal((await fetch(endpoint)).status,401);
  assert.equal((await upload(Buffer.from('bad'),{})).status,401);
  assert.equal((await upload(Buffer.from('bad'),{Authorization:headers.Authorization})).status,400);
  assert.equal((await upload(data,headers,'text/plain')).status,415);
  assert.equal((await upload()).status,422);
  assert.deepEqual(await readdir(join(tmp,'data')),[]);
  await signer('a');await manifest(32,'wrong.package');
  assert.equal((await upload()).status,422);
  await manifest(32);
  const saved=await upload();
  assert.equal(saved.status,201);
  const b:any=await saved.json();
  assert.equal(b.url,origin+'/downloads/tankobattler-32.apk');
  assert.equal(b.sha256,createHash('sha256').update(data).digest('hex'));
  assert.equal(b.bytes,data.length);
  assert.deepEqual(await (await fetch(endpoint,{headers})).json(),[b]);
  assert.equal((await upload()).status,201);
  assert.equal((await upload(Buffer.from('other'))).status,409);
  await signer('b');await manifest(33);
  assert.equal((await upload()).status,422);
  assert.equal((await fetch(base+'/downloads/tankobattler-33.apk')).status,404);
  assert.equal((await fetch(base+'/downloads/build.json')).status,404);
  const link=base+new URL(b.url).pathname;
  const download=await fetch(link);
  assert.equal(download.headers.get('content-type'),mime);
  assert.match(download.headers.get('content-disposition')!,/^attachment/);
  assert.deepEqual(Buffer.from(await download.arrayBuffer()),data);
  const part=await fetch(link,{headers:{Range:'bytes=1-3'}});
  assert.equal(part.status,206);
  assert.equal((await part.arrayBuffer()).byteLength,3);
  const policy=emptyUpdatePolicy();
  policy.rustore={latest:33,minimum:0,version:b.version,notes:'',url:b.url};
  const save=()=>fetch(admin,{method:'POST',headers:{...headers,'Content-Type':'application/json'},body:JSON.stringify(policy)});
  assert.deepEqual((await (await fetch(base+'/updates')).json() as any).links,STORE_URLS);
  assert.equal((await save()).status,400);
  policy.rustore.latest=32;
  assert.equal((await save()).status,201);
  assert.deepEqual((await (await fetch(base+'/updates')).json() as any).links,{...STORE_URLS,rustore:b.url});
});
