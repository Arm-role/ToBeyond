const assert=require('node:assert/strict');
const d=require('./decision.cjs');
const board=Array(8).fill('empty');
const s={stage:3,hero:{hp:12,max:30},enemy:{hp:30,max:46},damage:11,shield:3,discards:3,flags:[1],mirror:true};
const bad=['red','red','red','blue'];
const p=d.plan(s,bad,board);assert.equal(p.survive,false);assert.notEqual(d.discardChoice(s,bad,board,p),-1);
const safe=d.plan(s,['red','red','blue','blue'],board);assert(safe.survive);assert.equal(safe.actions.filter(a=>a.c==='blue').length,2); // multiple safe arrangements are valid
const placed=Array(8).fill('empty');for(const a of safe.actions)placed[a.tile]=a.c;
assert(d.scenarios(s).every(sc=>d.predict(s,placed,sc).hp>0));
const ordinary={...s,stage:1,hero:{hp:4,max:30},enemy:{hp:4,max:18},damage:8,flags:[1],mirror:false};
assert(d.plan(ordinary,['red','orange','blue','red'],board).kill);
const hidden={...s,flags:[],mirror:false};assert.equal(d.plan(hidden,bad,board).scenarios,8);
console.log('DECISION_TEST',JSON.stringify({tests:6,passed:true,mirrorRisk:p,saferPlan:safe}));
