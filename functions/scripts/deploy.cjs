// Explicit deployment only. This script never changes billing or creates secrets.
const fs=require('node:fs');
const path=require('node:path');
const {spawnSync}=require('node:child_process');
const root=path.resolve(__dirname,'../..');
const project=JSON.parse(fs.readFileSync(path.join(root,'.firebaserc'),'utf8')).projects.default;
if(project!=='aj-om-vibzcheck')throw Error('Unexpected Firebase project; inspect .firebaserc before deployment.');
const npmCli=process.env.npm_execpath;
if(!npmCli)throw Error('Run through npm: npm --prefix functions run deploy:backend');
function npm(args,options={}){
 const result=spawnSync(process.execPath,[npmCli,...args],{cwd:root,stdio:'inherit',...options});
 if(result.status!==0){
  if(options.stdio==='pipe'){
   try{console.error(JSON.parse(result.stdout).error??'Firebase prerequisite check failed.');}catch{console.error('Firebase prerequisite check failed. Check project access, billing and secret configuration.');}
  }
  process.exit(result.status??1);
 }
 return result;
}
npm(['--prefix','functions','run','build']);
const required=['firestore.rules','storage.rules','remoteconfig.template.json','functions/lib/index.js'];
for(const file of required){if(!fs.existsSync(path.join(root,file)))throw Error(`Missing ${file}`);}
if(process.argv.includes('--check')){
 console.log('Local deployment configuration verified. No cloud deployment or billing change was attempted.');
 process.exit(0);
}
const firebase=(args,options={})=>npm(['exec','--yes','--package=firebase-tools@15.35.0','--','firebase',...args],options);
// Metadata only; secret values are never requested or printed.
for(const key of ['SPOTIFY_CLIENT_ID','SPOTIFY_CLIENT_SECRET']){
 const result=firebase(['functions:secrets:get',key,'--project',project,'--json'],{stdio:'pipe',encoding:'utf8'});
 const metadata=JSON.parse(result.stdout);
 if(!metadata.result?.secrets?.some(version=>version.state==='ENABLED'))throw Error(`Configure an enabled ${key} version with firebase functions:secrets:set before deployment.`);
 console.log(`${key}: enabled secret version found (value not read).`);
}
firebase(['deploy','--only','functions,firestore,storage,remoteconfig','--config',path.join(root,'firebase.json'),'--project',project]);
