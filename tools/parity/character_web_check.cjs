const { chromium } = require('playwright');
const { PNG } = require('pngjs');
const assert = require('node:assert/strict');
(async()=>{
 const browser=await chromium.launch({headless:true,args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader']});
 try{
  const page=await browser.newPage({viewport:{width:1280,height:720},deviceScaleFactor:1});
  const errors=[];page.on('pageerror',e=>errors.push(String(e)));page.on('console',m=>{if(m.type()==='error')errors.push(m.text())});
  await page.goto('http://127.0.0.1:8765/',{waitUntil:'domcontentloaded',timeout:60000});
  await page.waitForFunction(()=>!document.querySelector('#status')||document.querySelector('#status-notice')?.textContent?.trim(),null,{timeout:120000});assert.equal(await page.locator('#status').count(),0);await page.waitForTimeout(800);
  const snap=async n=>PNG.sync.read(await page.screenshot(n?{path:'evidence/'+n+'.png'}:{}));
  const delta=(a,b,x,y,w,h)=>{let n=0;for(let j=y;j<y+h;j++)for(let i=x;i<x+w;i++){const k=(j*a.width+i)*4;if(Math.abs(a.data[k]-b.data[k])+Math.abs(a.data[k+1]-b.data[k+1])+Math.abs(a.data[k+2]-b.data[k+2])>40)n++;}return n;};
  const ready=await snap('23-character-opening');
  let idleDelta=0,enemyIdleDelta=0;
  // Cover a complete slower enemy cycle as well as the Hero cycle.
  for(let i=0;i<20;i++){
    await page.waitForTimeout(210);
    const frame=await snap();
    const d=delta(ready,frame,140,169,270,164);
    const e=delta(ready,frame,855,169,270,164);
    if(d>idleDelta){idleDelta=d;require('node:fs').writeFileSync('evidence/37-hero-idle-pose.png',PNG.sync.write(frame));}
    if(e>enemyIdleDelta){enemyIdleDelta=e;require('node:fs').writeFileSync('evidence/38-enemy-idle-pose.png',PNG.sync.write(frame));}
  }
  assert(idleDelta>120,'Hero idle not visible: '+idleDelta);
  assert(enemyIdleDelta>120,'Enemy idle not visible: '+enemyIdleDelta);
  // Keep prior attack-motion regression isolated from idle motion.
  await page.goto('http://127.0.0.1:8765/?idle=0',{waitUntil:'domcontentloaded',timeout:60000});
  await page.waitForFunction(()=>!document.querySelector('#status')||document.querySelector('#status-notice')?.textContent?.trim(),null,{timeout:120000});
  assert.equal(await page.locator('#status').count(),0);await page.waitForTimeout(750);
  // Actual UI: play all four random dealt Gems. Record the resulting fight.
  for(let i=0;i<4;i++){await page.mouse.click(418+i*148,621);await page.waitForTimeout(130);await page.mouse.click(210+i*123,445);await page.waitForTimeout(130);}
  const pre=await snap('24-character-before-walk');
  await page.mouse.click(1145,660);await page.mouse.move(5,710);
  let maxHero=0,maxEnemy=0,heroFrame=null,enemyFrame=null;
  for(let i=0;i<65;i++){await page.waitForTimeout(170);let frame=await snap();let dh=delta(pre,frame,145,165,245,175),de=delta(pre,frame,855,165,270,175);if(dh>maxHero){maxHero=dh;heroFrame=frame;}if(de>maxEnemy){maxEnemy=de;enemyFrame=frame;}}
  const fs=require('node:fs');if(heroFrame)fs.writeFileSync('evidence/25-character-hero-motion.png',PNG.sync.write(heroFrame));if(enemyFrame)fs.writeFileSync('evidence/26-character-enemy-motion.png',PNG.sync.write(enemyFrame));
  await snap('27-character-end');
  assert(maxHero>500 || maxEnemy>500,'No combat motion captured');
  assert.equal(errors.length,0,JSON.stringify(errors));
  console.log('TB_FLAT_CHARACTER_CHROMIUM_OK',JSON.stringify({idleDelta,enemyIdleDelta,maxHero,maxEnemy,errors,notes:'Random hand; exact pose and grip checked separately in native test'}));
 }finally{await browser.close();}
})().catch(e=>{console.error(e);process.exitCode=1});
