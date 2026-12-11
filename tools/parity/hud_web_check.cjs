const { chromium } = require('playwright');
const { PNG } = require('pngjs');
const assert = require('node:assert/strict');
(async()=>{
 const browser=await chromium.launch({headless:true,args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader']});
 try{
  const page=await browser.newPage({viewport:{width:1280,height:720},deviceScaleFactor:1});
  const errors=[];page.on('pageerror',e=>errors.push(String(e)));page.on('console',m=>{if(m.type()==='error')errors.push(m.text())});
  const load=async(q)=>{await page.goto('http://127.0.0.1:8765/'+q,{waitUntil:'domcontentloaded',timeout:60000});await page.waitForFunction(()=>!document.querySelector('#status')||document.querySelector('#status-notice')?.textContent?.trim(),null,{timeout:120000});assert.equal(await page.locator('#status').count(),0);await page.waitForTimeout(800);};
  const snap=async n=>PNG.sync.read(await page.screenshot({path:'evidence/'+n+'.png'}));
  const diff=(a,b,x,y,w,h)=>{let n=0;for(let j=y;j<y+h;j++)for(let i=x;i<x+w;i++){let k=(j*a.width+i)*4;if(Math.abs(a.data[k]-b.data[k])+Math.abs(a.data[k+1]-b.data[k+1])+Math.abs(a.data[k+2]-b.data[k+2])>30)n++;}return n;};
  const click=async(x,y)=>{await page.mouse.click(x,y);await page.mouse.move(5,710);await page.waitForTimeout(500);};
  await load('?arts=echo,mirror,coal,ring,riposte');
  const opening=await snap('17-hud-artifacts');
  let red=0;for(let y=280;y<316;y++)for(let x=115;x<319;x++){const k=(y*1280+x)*4;const [r,g,b]=opening.data.subarray(k,k+3);if(r>160&&g<90&&b<115)red++;}
  assert(red>500,'HP fill not rendered');
  await click(475,99);const selected=await snap('18-artifact-selected');
  assert(diff(opening,selected,440,45,75,115)>400,'Selection missing');
  assert(diff(opening,selected,450,160,370,145)>5000,'Detail panel missing');
  await click(557,99);const swapped=await snap('19-artifact-swapped');
  assert(diff(opening,swapped,440,57,145,83)>300,'Swap not visible');
  await click(78,36);const faster=await snap('20-speed');
  assert(diff(swapped,faster,80,18,51,37)>15,'Speed label unchanged');
  await load('?arts=echo');
  await click(78,36);await click(78,36);
  await click(418,621);await click(210,445);
  const pre=await snap('21-trigger-before');
  await click(1145,660);await page.waitForTimeout(12500);
  const post=await snap('22-trigger-after');
  assert(diff(pre,post,441,44,75,103)>150,'Artifact trigger state missing');
  assert.equal(errors.length,0,JSON.stringify(errors));
  console.log('TB_FLAT_HUD_CHROMIUM_OK',JSON.stringify({redPixels:red,tests:['HP render','select','detail','swap','speed','real echo trigger'],errors}));
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
