// Rebuild the portable HTML from the same raw files that can be imported in Godot.
const fs=require('node:fs'),path=require('node:path');
process.chdir(path.join(__dirname,'..'));
const read=file=>fs.readFileSync(file,'utf8');
const files=(dir,decode)=>Object.fromEntries(fs.readdirSync('assets/'+dir).sort()
  .filter(name=>/\.(webp|svg|mp3|wav)$/.test(name))
  .map(name=>[path.parse(name).name,decode('assets/'+dir+'/'+name)]));
const base64=file=>fs.readFileSync(file).toString('base64');
const art=files('art',base64);
const icons=files('icons',file=>read(file).trim());
const styles=Object.entries(art).map(([name,data])=>'--'+name+':url(data:image/webp;base64,'+data+');').join('\n');
const js=['audio','ui','economy','match','effects','game'].map(name=>read('src/'+name+'.js')).join('\n')
  .replace('/* AUDIO_DATA */{}',()=>JSON.stringify(files('audio',base64)))
  .replace('/* ICON_DATA */{}',()=>JSON.stringify(icons));
const html=read('src/index.html')
  .replace('/* STYLE */',()=>':root{\n'+styles+'\n}\n'+read('src/style.css'))
  .replace('/* SCRIPT */',()=>js);
if(process.argv.includes('--check')){
  if(read('tank-autobattler.html')!==html)throw Error('Run node tools/build.cjs to refresh tank-autobattler.html');
}else fs.writeFileSync('tank-autobattler.html',html);
