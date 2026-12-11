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
  assert.equal(errors.length,0,JSON.stringify(errors));
  console.log('TB_FLAT_BOARD_CHROMIUM_OK',JSON.stringify({interaction:['select','place','take','discard','deck','walk'],errors}));
 }finally{await browser.close();}
})().catch(e=>{console.error(e);process.exitCode=1});
