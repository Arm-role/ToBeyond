const { chromium } = require('playwright');
const { PNG } = require('pngjs');
const fs = require('node:fs');
(async()=>{
 const browser=await chromium.launch({headless:true,args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader']});
 try{
  const page=await browser.newPage({viewport:{width:1280,height:720},deviceScaleFactor:1});
  const errors=[];page.on('pageerror',e=>errors.push(String(e)));page.on('console',m=>{if(m.type()==='error')errors.push(m.text())});
  const load=async url=>{await page.goto(url,{waitUntil:'domcontentloaded',timeout:60000});await page.waitForFunction(()=>!document.querySelector('#status')||document.querySelector('#status-notice')?.textContent?.trim(),null,{timeout:120000});if(await page.locator('#status').count())throw Error('Game startup failed');await page.waitForTimeout(700);};
  const capture=async(name)=>{const data=await page.screenshot({path:'evidence/'+name+'.png'});return PNG.sync.read(data);};
  const warm=p=>{let n=0;for(let y=380;y<475;y++)for(let x=290;x<990;x++){const i=(y*p.width+x)*4;const [r,g,b]=p.data.subarray(i,i+3);if(r>130&&r>g*1.2&&r>b*1.35)n++;}return n;};
  await load('http://127.0.0.1:8765/?vfx=1');
  const peak=await capture('01-lab-95ms');
  const lit=warm(peak);if(lit<600)throw Error('Expected visible warm beam, pixels='+lit);
  await page.mouse.click(321,532);await page.waitForTimeout(450);
  const early=await capture('02-lab-start');
  if(warm(early)>=lit*.5)throw Error('Timeline start not verified');
  await page.mouse.click(640,532);await page.waitForTimeout(450);
  await capture('03-lab-mid');
  await page.mouse.click(1010,532);await page.waitForTimeout(450);
  const end=await capture('04-lab-end');
  if(warm(end)>=lit*.5)throw Error('Timeline fade not verified');
  await load('http://127.0.0.1:8765/');
  await capture('05-game');
  if(errors.length)throw Error(JSON.stringify(errors));
  console.log('VFX_WEB_OK',JSON.stringify({warmPeak:lit,warmStart:warm(early),warmEnd:warm(end),errors}));
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
