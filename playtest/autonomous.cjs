// Visual-only baseline player for ToBeyond. No game memory, no debug URL, no model API.
// Calibrated against v0.1.96, viewport 1280x720. Unknown state => stop, retain evidence.
const { chromium } = require('playwright');
const { PNG } = require('pngjs');
const fs = require('node:fs/promises');
const crypto = require('node:crypto');
const W=1280,H=720, OUT='evidence';
const url='https://arm-role.github.io/ToBeyond/';
const tiles=Array.from({length:8},(_,i)=>Math.round(211+i*184*2/3));
let stage=1, handSize=4, turns=0, frame=0, browser, page, result='incomplete', reason='', owned=0;
let history=[], errors=[];
const report=()=>({version:'visual-baseline-v0.1',url,stage,turns,owned,handSize,result,reason,history,errors});
const log=(type,data={})=>{const event={type,stage,turn:turns,...data};history.push(event);console.log('EVENT',JSON.stringify(event));};
const px=(p,x,y)=>{const i=(Math.round(y)*p.width+Math.round(x))*4;return [p.data[i],p.data[i+1],p.data[i+2]]};
const near=(p,x,y,rgb,t=10)=>px(p,x,y).every((v,i)=>Math.abs(v-rgb[i])<=t);
const count=(p,x0,y0,x1,y1,fn,step=2)=>{let n=0;for(let y=y0;y<=y1;y+=step)for(let x=x0;x<=x1;x+=step)if(fn(...px(p,x,y)))n++;return n};
const color=(p,x,y,w=25,h=30)=>{
  const counts={red:0,blue:0,orange:0};
  for(let yy=y-h;yy<=y+h;yy+=2)for(let xx=x-w;xx<=x+w;xx+=2){
    const [r,g,b]=px(p,xx,yy);
    if(r>105&&r>g*1.5&&r>b*1.4&&g<140)counts.red++;
    else if(b>100&&b>r*1.5&&b>g*1.05)counts.blue++;
    else if(r>145&&g>75&&r>g*1.12&&g>b*1.4)counts.orange++;
  }
  const sorted=Object.entries(counts).sort((a,b)=>b[1]-a[1]);
  return sorted[0][1]>=45&&sorted[0][1]>=sorted[1][1]*1.3?sorted[0][0]:sorted[0][1]<20?'empty':'unknown';
};
const handX=()=>Array.from({length:handSize},(_,i)=>Math.round(640+(i-(handSize-1)/2)*221*2/3));
const hand=p=>handX().map(x=>color(p,x,620));
const board=p=>tiles.map(x=>color(p,x,445,20,24));
const white=(p,x0,y0,x1,y1)=>count(p,x0,y0,x1,y1,(r,g,b)=>r>140&&g>140&&b>140&&Math.max(r,g,b)-Math.min(r,g,b)<55);
const activeGo=p=>near(p,1070,640,[46,158,91],20);
const activeDiscard=p=>near(p,1070,550,[201,130,43],20);
const ratio=(p,x0,x1,enemy=false)=>{
  let last=x0-1;
  for(let x=x0;x<=x1;x++)if(count(p,x,283,x,300,(r,g,b)=>enemy?r>90&&r>g*1.5&&r>b*1.5:g>90&&g>r*1.35&&g>b*1.25,1)>3)last=x;
  return Math.max(0,Math.min(1,(last-x0+1)/(x1-x0+1)));
};
const health=p=>({hero:ratio(p,112,319),enemy:ratio(p,964,1178,true)});
const flag=p=>tiles.map((x,i)=>({i,n:count(p,x-44,357,x+44,382,(r,g,b)=>r>95&&r>g*1.5&&r>b*1.25)})).filter(v=>v.n>30).map(v=>v.i);
const overlay=p=>px(p,10,100).every(v=>v<20);
const panel=(p,x,y)=>near(p,x,y,[42,35,64],12);
const mode=p=>{
  if(overlay(p)){
    if(panel(p,1230,350))return 'shop';
    if(panel(p,320,310))return 'cards';
    if(white(p,545,39,735,78)>15&&white(p,550,580,730,632)>10)return 'summary';
    return 'unknown-overlay';
  }
  if(near(p,10,100,[36,29,58],12)){
    const h=health(p);
    if((h.hero<.005||h.enemy<.005)&&white(p,570,475,710,526)>18)return 'terminal';
    if(activeGo(p)||hand(p).some(c=>['red','blue','orange'].includes(c)))return 'combat';
  }
  return 'unknown';
};
const click=async(x,y)=>{await page.mouse.click(x,y,{delay:60});await page.mouse.move(5,710);await page.waitForTimeout(140)};
async function shot(tag,save=true){
  const bytes=await page.screenshot({type:'png',timeout:30000});
  const p=PNG.sync.read(bytes);
  if(save){frame++;const file=String(frame).padStart(4,'0')+'-'+tag+'.png';await fs.writeFile(OUT+'/'+file,bytes);p.file=file;}
  p.hash=crypto.createHash('sha256').update(bytes).digest('hex');return p;
}
async function stable(tag,ms=24000){
  let previous=null;
  const end=Date.now()+ms;
  while(Date.now()<end){
    await page.waitForTimeout(600);
    const p=await shot('poll',false);
    if(previous===p.hash&&mode(p)!=='unknown')return shot(tag);
    previous=p.hash;
  }
  return shot(tag+'-timeout');
}
function assert(ok,msg){if(!ok)throw Error(msg)}
async function discard(i,p){
  const before=hand(p);
  await click(handX()[i],620);
  const selected=await shot('discard-selected',false);
  if(!activeDiscard(selected)){await click(handX()[i],620);return {p:await stable('discard-unavailable'),ok:false};}
  await click(1150,568);
  const next=await stable('discard');
  assert(mode(next)==='combat','Unexpected screen after discard');
  const after=hand(next);
  assert(!after.includes('unknown'),'Uncertain replacement gem');
  log('discard',{slot:i,from:before[i],to:after[i],image:next.file});
  return {p:next,ok:true};
}
async function combat(p){
  assert(mode(p)==='combat','Combat expected');
  let cards=hand(p), b=board(p);
  assert(!cards.includes('unknown')&&!b.includes('unknown'),'Gem classifier uncertain');
  // Only use visible information. Re-draw excess coin or shield if short on attack.
  for(let d=0;d<3&&cards.filter(c=>c==='red').length<2;d++){
    let i=cards.indexOf('orange');
    if(i<0&&cards.filter(c=>c==='blue').length>2)i=cards.lastIndexOf('blue');
    if(i<0)break;
    const v=await discard(i,p);p=v.p;cards=hand(p);if(!v.ok)break;
  }
  const flags=flag(p), hp=health(p), empty=b.map((c,i)=>c==='empty'?i:-1).filter(i=>i>=0);
  const order=cards.map((c,i)=>({c,i})).filter(v=>v.c!=='empty');
  // Prioritize shield before early strikes. Otherwise place coins before lethal damage.
  const pri=flags.length&&flags[0]<=1?{blue:0,red:1,orange:2}:{blue:0,orange:1,red:2};
  order.sort((a,z)=>pri[a.c]-pri[z.c]);
  assert(order.length>0&&empty.length>0,'No placeable gems');
  const plan=order.slice(0,empty.length).map((v,i)=>({...v,tile:empty[i]}));
  for(const a of plan){await click(handX()[a.i],620);await click(tiles[a.tile],445);}
  const placed=await stable('placed');
  assert(mode(placed)==='combat','Placement left combat');
  const after=board(placed), remaining=hand(placed);
  assert(plan.every(a=>after[a.tile]===a.c&&remaining[a.i]==='empty'),'Placement verification failed: '+JSON.stringify({plan,after,remaining}));
  assert(activeGo(placed),'Walk button not enabled');
  log('turn-plan',{hp,flags,cards,plan,image:placed.file});
  await click(1150,660);turns++;
  await page.waitForTimeout(4500);
  const next=await stable('walk-result',30000);
  assert(next.hash!==placed.hash,'Walk did not change screenshot');
  log('walk-result',{screen:mode(next),hp:health(next),image:next.file});
  return next;
}
const shopCardX=[77,187,297,407];
function available(p,x,y,rgb){
  return near(p,x-27,y-35,rgb,15)&&count(p,x-32,y+39,x+32,y+64,(r,g,b)=>r>160&&g>115&&b<170&&r>b*1.3)>2;
}
async function buy(p,x,y,kind){
  const old=p.hash;
  await click(x,y);
  const detail=await stable('shop-detail');
  assert(mode(detail)==='shop'&&detail.hash!==old,'Shop detail failed');
  assert(white(detail,940,353,1160,405)>10,'Shop action not visible');
  await click(1045,380);
  const after=await stable('shop-purchase');
  assert(mode(after)==='shop','Unexpected purchase screen');
  // The right detail panel resets after a successful purchase.
  const reset=white(after,940,353,1160,405)<10;
  assert(reset&&after.hash!==detail.hash,'Purchase not verified');
  log('purchase',{kind,position:[x,y],image:after.file});
  return after;
}
async function shop(p){
  assert(mode(p)==='shop','Shop expected');
  // Buy the hand upgrade if visibly enabled; then affordable artifacts, then HP.
  if(handSize===4&&available(p,187,305,[31,58,64])){
    p=await buy(p,187,305,'hand-upgrade');handSize=5;
  }
  for(let i=0;i<4&&owned<5;i++){
    const x=shopCardX[i];
    if(!available(p,x,145,[58,47,85]))continue;
    p=await buy(p,x,145,'artifact-slot-'+(i+1));owned++;
  }
  if(available(p,77,305,[31,58,64]))p=await buy(p,77,305,'max-hp');
  assert(mode(p)==='shop'&&white(p,555,620,725,670)>10,'Continue button not verified');
  await click(640,646);
  return stable('after-shop');
}
async function main(){
  await fs.mkdir(OUT,{recursive:true});
  browser=await chromium.launch({headless:true,args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader']});
  page=await browser.newPage({viewport:{width:W,height:H},deviceScaleFactor:1});
  page.on('pageerror',e=>errors.push(String(e)));
  page.on('console',m=>{if(m.type()==='error')errors.push(m.text().slice(0,500));});
  page.on('requestfailed',r=>errors.push(r.url()+': '+r.failure()?.errorText));
  await page.goto(url,{waitUntil:'domcontentloaded',timeout:60000});
  await page.waitForFunction(()=>!document.querySelector('#status')||document.querySelector('#status-notice')?.textContent?.trim(),null,{timeout:120000});
  assert(await page.locator('#status').count()===0,'Godot loading failed');
  await page.bringToFront();await page.waitForTimeout(1500);
  let p=await shot('start');assert(mode(p)==='combat','Initial combat not recognized');
  await click(80,36);await click(80,36);p=await stable('speed-three');
  let phase='combat',loops=0,deadline=Date.now()+12*60*1000;
  while(loops++<150&&turns<100&&Date.now()<deadline){
    const m=mode(p);log('observe',{screen:m,phase,hp:health(p),image:p.file});
    if(m==='terminal'){
      const h=health(p);
      if(h.hero<.005){result='loss';reason='Hero HP bar empty and restart visible';return;}
      if(stage===10&&h.enemy<.005){result='win';reason='Stage 10 enemy HP bar empty and restart visible';return;}
      throw Error('Terminal inconsistent with stage');
    }
    if(phase==='combat'&&m==='combat'){p=await combat(p);continue;}
    if(phase==='combat'&&m==='summary'){
      log('stage-cleared',{image:p.file});await click(640,606);p=await stable('after-summary');phase='after-summary';continue;
    }
    if(phase==='after-summary'&&m==='cards'){
      // Baseline skips optional elite reward; no claims about optimized synergy.
      assert(white(p,555,598,725,648)>10,'Reward skip not verified');
      log('reward-skipped',{image:p.file});await click(640,625);p=await stable('after-reward');continue;
    }
    if(phase==='after-summary'&&m==='shop'){p=await shop(p);phase='after-shop';continue;}
    if(phase==='after-shop'&&m==='cards'){
      assert(white(p,555,598,725,648)>10,'Fight button not verified');
      await click(640,625);p=await stable('next-fight');assert(mode(p)==='combat','Next fight not verified');stage++;phase='combat';continue;
    }
    throw Error('Unrecognized transition '+phase+' -> '+m);
  }
  reason='Bounded run exhausted';result='incomplete';
}
main().catch(e=>{result='blocked';reason=String(e);console.error('BLOCKER',reason);process.exitCode=1}).finally(async()=>{
  console.log('RESULT',JSON.stringify({result,reason,stage,turns,owned,handSize,errors}));
  await fs.writeFile(OUT+'/report.json',JSON.stringify(report(),null,2));
  if(browser)await browser.close();
  if(result!=='win'&&result!=='loss')process.exitCode=1;
});
