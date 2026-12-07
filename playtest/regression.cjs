const fs=require('node:fs'), path=require('node:path'), assert=require('node:assert/strict');
const {PNG}=require('pngjs'), vision=require('./perception.cjs');
const labels=require('./labels-run1.json'), root=process.argv[2];
assert(root,'Usage: node regression.cjs <extracted screenshot directory>');
const files=fs.readdirSync(root), codes={red:'r',blue:'b',orange:'o',empty:'e',unknown:'?'};
let tested=0,failed=0,holdout=0;
for(const [id,[h,b]] of Object.entries(labels)){
 const file=files.find(f=>f.startsWith(id+'-')&&f.endsWith('.png'));
 assert(file,'Missing fixture '+id);
 const p=PNG.sync.read(fs.readFileSync(path.join(root,file)));
 const actual=[vision.hand(p,h.length),vision.board(p)].map(a=>a.map(c=>codes[c]).join(''));
 [h,b].forEach((expected,k)=>{for(let i=0;i<expected.length;i++){
  tested++;if(!['0001','0003'].includes(id))holdout++;
  if(actual[k][i]!==expected[i]){failed++;console.error('Mismatch',file,k,i,expected[i],actual[k][i]);}
 }});
}
console.log('PERCEPTION_REGRESSION',JSON.stringify({frames:Object.keys(labels).length,tested,failed,sameRunNonTemplateSlots:holdout}));
assert.equal(failed,0);assert.equal(tested,526);
