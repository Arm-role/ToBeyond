const { chromium } = require('playwright');
const { PNG } = require('pngjs');
const assert = require('node:assert/strict');
(async()=>{
 const browser=await chromium.launch({headless:true,args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader']});
 try{
  const page=await browser.newPage({viewport:{width:1280,height:720},deviceScaleFactor:1});
  const errors=[];page.on('pageerror',e=>errors.push(String(e)));page.on('console',m=>{if(m.type()==='error')errors.push(m.text())});
  await page.goto('http://127.0.0.1:8765/',{waitUntil:'domcontentloaded',timeout:60000});
  await page.waitForFunction(()=>!document.querySelector('#status')||document.querySelector('#status-notice')?.textContent?.trim(),null,{timeout:120000});
  assert.equal(await page.locator('#status').count(),0);
  await page.waitForTimeout(800);
  const snap=async n=>PNG.sync.read(await page.screenshot({path:'evidence/'+n+'.png'}));
  const diff=(a,b,x,y,w,h)=>{let n=0;for(let j=y;j<y+h;j++)for(let i=x;i<x+w;i++){const k=(j*a.width+i)*4;if(Math.abs(a.data[k]-b.data[k])+Math.abs(a.data[k+1]-b.data[k+1])+Math.abs(a.data[k+2]-b.data[k+2])>30)n++;}return n;};
  const click=async(x,y)=>{await page.mouse.click(x,y);await page.mouse.move(5,710);await page.waitForTimeout(500);};
  const opening=await snap('09-board-opening');
  await click(418,621);const picked=await snap('10-board-selected');
  assert(diff(opening,picked,350,550,140,140)>100,'Selection not visible');
  await click(210,445);const placed=await snap('11-board-placed');
  assert(diff(opening,placed,160,395,100,100)>500,'Placed gem not visible');
  assert(diff(opening,placed,1060,630,170,65)>500,'Walk state not changed');
  await click(210,445);const taken=await snap('12-board-taken');
  assert(diff(placed,taken,160,395,100,100)>500,'Take back not visible');
  await click(418,621);await click(1145,568);const discarded=await snap('13-board-discard');
  assert(diff(opening,discarded,1125,545,100,55)>25,'Discard label not changed');
  await click(140,630);const deck=await snap('14-board-deck');
  assert(diff(discarded,deck,350,100,600,500)>5000,'Deck modal not visible');
  // Reload a real fight rather than depending on modal close coordinates.
  await page.reload({waitUntil:'domcontentloaded'});
  await page.waitForFunction(()=>!document.querySelector('#status')||document.querySelector('#status-notice')?.textContent?.trim(),null,{timeout:120000});
  assert.equal(await page.locator('#status').count(),0);
  await page.waitForTimeout(700);
  await click(418,621);await click(210,445);
  const beforeWalk=await snap('15-board-before-walk');
  await click(1145,660);
  await page.waitForTimeout(18000);
  const afterWalk=await snap('16-board-after-walk');
  assert(diff(beforeWalk,afterWalk,350,550,570,140)>500,'New hand not visible after walk');
  // Visual-only trace scenario. Identify real gems in the rendered hand rather than
  // using internal game state or debug fixtures. A missing/ambiguous color fails closed.
  const colorCount=(p,x,y,color)=>{let n=0;for(let j=y-18;j<=y+18;j++)for(let i=x-18;i<=x+18;i++){const k=(j*p.width+i)*4;const [r,g,b]=p.data.subarray(k,k+3);if(color==='red'?r>120&&r>g*1.6&&r>b*1.4:b>140&&b>r*1.5&&b>g*1.12)n++;}return n;};
  const choose=(p,color)=>{const hits=[418,567,714,862].map(x=>({x,n:colorCount(p,x,615,color)})).filter(v=>v.n>=500);assert(hits.length,'Trace scenario: no visually identified '+color+' gem');return hits[0].x;};
  assert(colorCount(beforeWalk,210,445,'red')>=500,'Initial trace gem must be red');
  const secondRed=choose(afterWalk,'red');
  await click(secondRed,621);await click(210,445);
  const repeatPlaced=await snap('39-trace-repeat-placed');
  assert(colorCount(repeatPlaced,210,445,'red')>=500,'Repeat red not rendered on same tile');
  await click(1145,660);await page.waitForTimeout(18000);
  const repeatResult=await snap('40-trace-repeat-after-walk');
  assert(diff(afterWalk,repeatResult,190,430,42,35)>8,'Trace label pixels did not change after repeat');
  const blue=choose(repeatResult,'blue');
  await click(blue,621);await click(210,445);
  const switchPlaced=await snap('41-trace-switch-placed');
  assert(colorCount(switchPlaced,210,445,'blue')>=500,'Switch blue not rendered on same tile');
  await click(1145,660);await page.waitForTimeout(18000);
  const switchResult=await snap('42-trace-switch-after-walk');
  assert(diff(repeatResult,switchResult,190,430,42,35)>8,'Trace label pixels did not change after color switch');
  console.log('TB_TRACE_CHROMIUM_EVIDENCE',JSON.stringify({screenshots:['39-trace-repeat-placed','40-trace-repeat-after-walk','41-trace-switch-placed','42-trace-switch-after-walk'],fixture:'ordinary combat, screenshot-derived colors; numeric cap and reset verified by check_trace_port.gd'}));
  assert.equal(errors.length,0,JSON.stringify(errors));
  console.log('TB_FLAT_BOARD_CHROMIUM_OK',JSON.stringify({interaction:['select','place','take','discard','deck','walk'],errors}));
 }finally{await browser.close();}
})().catch(e=>{console.error(e);process.exitCode=1});
