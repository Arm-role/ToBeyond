const fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict'),{PNG}=require('pngjs'),v=require('./numeric.cjs');
const truths=require('./numeric-labels.json');
let total=0,failed=0;
for(let run=0;run<2;run++){
 const dir=process.argv[2+run],files=fs.readdirSync(dir);
 for(const [id,want] of Object.entries(truths[run])){
  const file=files.find(f=>f.startsWith(id.padStart(4,'0')+'-')&&f.endsWith('.png'));assert(file);
  const p=PNG.sync.read(fs.readFileSync(path.join(dir,file))),s=v.read(p);
  const got=[s.hero?.hp,s.hero?.max,s.enemy?.hp,s.enemy?.max,s.damage,s.gold,s.discards];
  for(let i=0;i<want.length;i++){total++;if(got[i]!==want[i]){failed++;console.error('NUMERIC_MISMATCH',run+1,id,i,want[i],got[i]);}}
  if(run===1&&Number(id)===28){assert(v.mirrorVisible(p),'Mirror not recognized in loss fixture');assert.equal(s.shield,3,'Carried shield loss fixture');}
  if(run===1&&Number(id)===1)assert(!v.mirrorVisible(p),'False mirror at start');
 }
}
console.log('NUMERIC_REGRESSION',JSON.stringify({total,failed}));assert.equal(failed,0);
