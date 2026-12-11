const { chromium } = require('playwright');
const { PNG } = require('pngjs');
const assert = require('node:assert/strict');
(async()=>{
 const browser=await chromium.launch({headless:true,args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader']});
 try {
  const page=await browser.newPage({viewport:{width:1280,height:720},deviceScaleFactor:1});
  const errors=[], messages=[];
  page.on('pageerror',e=>errors.push(String(e)));
  page.on('console',m=>{messages.push(m.text());if(m.type()==='error')errors.push(m.text());});
  await page.goto('http://127.0.0.1:8765/?assets=1',{waitUntil:'domcontentloaded',timeout:60000});
  await page.waitForFunction(()=>!document.querySelector('#status')||document.querySelector('#status-notice')?.textContent?.trim(),null,{timeout:120000});
  assert.equal(await page.locator('#status').count(),0,'Godot startup');
  for(let i=0;i<40&&!messages.some(x=>x.includes('TB_FLAT_VECTOR_WEB_OK assets=43'));i++)await page.waitForTimeout(250);
  assert(messages.some(x=>x.includes('TB_FLAT_VECTOR_WEB_OK assets=43')),'Missing asset import confirmation');
  await page.waitForTimeout(500);
  const arena=await page.screenshot({path:'evidence/06-asset-arena.png'});
  const image=PNG.sync.read(arena);
  let cyan=0;
  for(let y=80;y<340;y++)for(let x=200;x<1080;x++){const k=(y*image.width+x)*4;let [r,g,b]=image.data.subarray(k,k+3);if(b>130&&g>r*1.4&&b>r*1.4)cyan++;}
  assert(cyan>1000,'Arena background not visible');
  await page.mouse.click(100,35);await page.waitForTimeout(450);
  const atlas=await page.screenshot({path:'evidence/07-asset-atlas.png'});
  assert(!arena.equals(atlas),'Atlas toggle did not change view');
  await page.mouse.click(100,35);await page.waitForTimeout(450);
  await page.screenshot({path:'evidence/08-asset-arena-return.png'});
  assert.equal(errors.length,0,JSON.stringify(errors));
  console.log('TB_FLAT_VECTOR_CHROMIUM_OK',JSON.stringify({assets:43,cyanPixels:cyan,errors}));
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
