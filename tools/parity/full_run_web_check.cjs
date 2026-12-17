const { chromium }=require('playwright');
const { PNG }=require('pngjs');
const assert=require('node:assert/strict');
(async()=>{
 const browser=await chromium.launch({headless:true,args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader']});
 try {
  const page=await browser.newPage({viewport:{width:1280,height:720},deviceScaleFactor:1});
  const errors=[];page.on('pageerror',e=>errors.push(String(e)));page.on('console',m=>{if(m.type()==='error')errors.push(m.text())});
  const load=async q=>{await page.goto('http://127.0.0.1:8765/'+q,{waitUntil:'domcontentloaded',timeout:60000});await page.waitForFunction(()=>!document.querySelector('#status')||document.querySelector('#status-notice')?.textContent?.trim(),null,{timeout:120000});assert.equal(await page.locator('#status').count(),0);await page.waitForTimeout(750);};
  const snap=async n=>PNG.sync.read(await page.screenshot({path:'evidence/'+n+'.png'}));
  const delta=(a,b,x,y,w,h)=>{let n=0;for(let j=y;j<y+h;j++)for(let i=x;i<x+w;i++){let k=(j*a.width+i)*4;if(Math.abs(a.data[k]-b.data[k])+Math.abs(a.data[k+1]-b.data[k+1])+Math.abs(a.data[k+2]-b.data[k+2])>40)n++;}return n;};
  const click=async(x,y)=>{await page.mouse.click(x,y);await page.mouse.move(5,710);await page.waitForTimeout(650);};
  await load('?shop=1&idle=0'); // exact static alignment test, not the idle test
  const shop=await snap('32-full-shop');
  await click(1133,406);
  const detail=await snap('33-full-shop-hp-detail');
  assert(delta(shop,detail,950,200,315,175)>1000,'HP detail not visible');
  await click(1133,366);
  const bought=await snap('34-full-shop-after-purchase');
  assert(delta(detail,bought,950,200,315,175)>1000,'Purchase did not reset shop');
  assert(delta(shop,bought,1128,18,124,48)>30,'Shop gold not updated');
  await click(1130,660);
  const game=await snap('35-full-shop-return');
  const heroDelta=delta(shop,game,235,184,100,118);
  assert(heroDelta<80,'Hero render alignment changed: '+heroDelta);
  assert(delta(bought,game,100,100,1100,490)>15000,'Shop did not close');
  await page.setViewportSize({width:960,height:540});await page.waitForTimeout(600);
  const small=await snap('36-full-landscape-960');
  assert.equal(small.width,960);assert.equal(small.height,540);
  const canvas=await page.locator('canvas').first().boundingBox();
  assert(canvas&&canvas.width>800&&canvas.height>450,'Responsive canvas');
  await page.setViewportSize({width:1280,height:720});
  await load('?shop=1&mapqa=1&idle=1');
  await click(1130,660);
  const map=await snap('map-01-after-shop');
  assert(delta(shop,map,0,0,1280,720)>100000,'Map must replace shop');
  await page.waitForTimeout(520);
  const live=await snap('map-01b-live');
  const waterDelta=delta(map,live,227,202,74,65);
  assert(waterDelta>20,'Waterfall frozen: '+waterDelta);
  console.log('TB_MAP_LIVE',waterDelta);
  // Stage 3 is inspectable, never enterable; return to stage 2.
  await click(489,396);
  const future=await snap('map-02-locked-future-preview');
  assert(delta(map,future,950,130,315,470)>1500,'Future detail did not update');
  await click(1115,640);
  const locked=await snap('map-03-locked-confirm');
  assert(delta(future,locked,960,150,300,425)<500,'Locked confirm changed scene');
  await click(303,437);
  const next=await snap('map-04-current-selected');
  assert(delta(future,next,950,130,315,470)>1500,'Current detail did not restore');
  await click(1115,640);
  await page.waitForTimeout(1600); // include the committed walk
  const combat=await snap('map-05-next-combat');
  assert(delta(next,combat,0,100,1280,550)>100000,'Map did not transition to combat');
  await load('?shop=1&mapqa=1&idle=1');
  await click(1130,660);
  await page.setViewportSize({width:960,height:540});
  await page.waitForTimeout(800);
  await snap('map-06-landscape-960');
  await page.setViewportSize({width:1280,height:720});
  assert.equal(errors.length,0,JSON.stringify(errors));
  console.log('TB_MAP_CHROMIUM_OK shopExit:true, lockedPreview:true, nextCombat:true, fixture:mapqa=1');
  console.log('TB_FULL_RUN_CHROMIUM_OK',JSON.stringify({shopPurchase:true,shopReturn:true,heroDelta,canvas,errors,fixture:'existing shop=1 debug route; native test covers true stage transitions'}));
 } finally {await browser.close();}
})().catch(e=>{console.error(e);process.exitCode=1});
