const { chromium } = require('playwright');
const { PNG } = require('pngjs');
const assert = require('node:assert/strict');
(async()=>{
 const browser=await chromium.launch({headless:true,args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader']});
 try{
  const page=await browser.newPage({viewport:{width:1280,height:720},deviceScaleFactor:1});
  const errors=[];page.on('pageerror',e=>errors.push(String(e)));page.on('console',m=>{if(m.type()==='error')errors.push(m.text())});
  await page.goto('http://127.0.0.1:8765/?combatfx=1',{waitUntil:'domcontentloaded',timeout:60000});
  await page.waitForFunction(()=>!document.querySelector('#status')||document.querySelector('#status-notice')?.textContent?.trim(),null,{timeout:120000});
  assert.equal(await page.locator('#status').count(),0);
  await page.waitForTimeout(750);
  const snap=async n=>PNG.sync.read(await page.screenshot({path:'evidence/'+n+'.png'}));
  const count=(p,x,y,w,h,kind)=>{let n=0;for(let j=y;j<y+h;j++)for(let i=x;i<x+w;i++){const k=(j*p.width+i)*4;const [r,g,b]=p.data.subarray(k,k+3);if(kind==='violet'?b>160&&r>100&&b>g*1.15&&b>r*1.04:r>180&&g>80&&r>b*1.15)n++;}return n;};
  const travel=await snap('28-combat-fx-travel');
  await page.mouse.click(270,580);await page.mouse.move(5,710);await page.waitForTimeout(250);
  const zero=await snap('29-combat-fx-release');
  const wave=count(travel,360,310,540,200,'violet')-count(zero,360,310,540,200,'violet');
  assert(wave>100,'Crescent not visible in travel frame: '+wave);
  await page.mouse.click(620,580);await page.mouse.move(5,710);await page.waitForTimeout(250);
  await snap('30-combat-fx-impact');
  await page.mouse.click(460,580);await page.mouse.move(5,710);await page.waitForTimeout(250);
  const again=await snap('31-combat-fx-travel-return');
  assert(count(again,360,310,540,200,'violet')-count(zero,360,310,540,200,'violet')>100,'Seek failed');
  assert.equal(errors.length,0,JSON.stringify(errors));
  console.log('TB_COMBAT_FX_CHROMIUM_OK',JSON.stringify({wavePixels:wave,errors}));
 }finally{await browser.close();}
})().catch(e=>{console.error(e);process.exitCode=1});
