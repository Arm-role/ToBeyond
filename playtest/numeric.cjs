// Small, version-specific glyph recognizer; no external OCR service.
// Templates calibrated on run 1 HP digits and run 2 discard examples.
const base={"0":"183c666243c3c34362663e18","1":"0878f8181818181818187fff","2":"387ec60606060c183070feff","3":"38fec606061c06030386fe7c","4":"040e0e0e16166666feff0604","5":"7e7e40c0f8fe03030386fe3c","6":"0e3c3060f8fec3c3c3c67e38","7":"ffff0306061c1c3838383838","8":"387ec6c6c67ec68383c7fe3c","9":"387ee6c3c3c77f3e06387040","/":"010302040c081810306060c0"};
const discardRefs={"0":"7e7ec3c3c3c3c3c3c3c37e3c","1":"3cfc9c1c1c1c1c1c1c1cffff","2":"7cfe030306060c1c3830ffff","3":"7cfe06061c3c03030303fe3c","4":base["4"]};
function glyphs(p,box){
 const [x0,y0,x1,y1]=box,w=x1-x0,h=y1-y0;
 const mask=Array.from({length:h},(_,y)=>Array.from({length:w},(_,x)=>{
  const q=((y+y0)*p.width+x+x0)*4;const a=[p.data[q],p.data[q+1],p.data[q+2]];
  return Math.min(...a)>=105&&Math.max(...a)-Math.min(...a)<60?1:0;
 }));
 const out=[];let x=0;
 while(x<w){
  if(!mask.some(row=>row[x])){x++;continue;}
  const l=x;while(x<w&&mask.some(row=>row[x]))x++;
  const r=x;let top=0,bot=h;
  while(top<bot&&!mask[top].slice(l,r).some(Boolean))top++;
  while(bot>top&&!mask[bot-1].slice(l,r).some(Boolean))bot--;
  if(bot-top<10||r-l<3)continue;
  const rows=[];
  for(let y=0;y<12;y++){let v=0;for(let k=0;k<8;k++){v=(v<<1)|mask[top+Math.min(bot-top-1,Math.floor((y+.5)*(bot-top)/12))][l+Math.min(r-l-1,Math.floor((k+.5)*(r-l)/8))];}rows.push(v);}
  out.push({l,r,top,bot,rows});
 }return out;
}
const bits=n=>{let a=0;for(;n;n&=n-1)a++;return a};
function readGlyph(g,refs=base){
 const rank=Object.entries(refs).map(([c,t])=>({c,d:g.rows.reduce((s,v,i)=>s+bits(v^parseInt(t.slice(i*2,i*2+2),16)),0)/96})).sort((a,b)=>a.d-b.d);
 return rank[0].d<=.26&&rank[1].d-rank[0].d>=.01?rank[0].c:'?';
}
function hp(p,box){
 const s=glyphs(p,box).map(g=>readGlyph(g)).join('');
 const m=s.match(/(\d{1,3})\/(\d{1,3})$/);
 if(!m)return null;
 const a=Number(m[1]),b=Number(m[2]);return b>0&&a<=b?{hp:a,max:b}:null;
}
function read(p){
 if(p.width!==1280||p.height!==720)throw Error('Unsupported viewport');
 const hero=hp(p,[155,283,280,302]),enemy=hp(p,[1008,283,1145,302]);
 const dg=glyphs(p,[995,106,1188,130]).filter(g=>[6,7,8].includes(g.top)&&g.bot-g.top>=13&&g.r-g.l<=11);
 let ds='';for(let i=0;i<dg.length;i++){if(i&&dg[i].l-dg[i-1].r>4)break;ds+=readGlyph(dg[i]);}
 const gs=glyphs(p,[1175,27,1241,53]).filter(g=>g.l>10&&g.bot-g.top>=15).map(g=>readGlyph(g)).join('');
 const d=glyphs(p,[1153,554,1196,585]).sort((a,b)=>Math.abs((a.l+a.r)/2-28)-Math.abs((b.l+b.r)/2-28))[0];
 const discard=d?readGlyph(d,discardRefs):'?';
 const sg=glyphs(p,[225,78,315,120]).filter(g=>g.bot-g.top>=20);
 const ss=sg.map(g=>readGlyph(g)).join('');
 const shield=sg.length===0?0:/^\d{1,3}$/.test(ss)?Number(ss):null;
 return {hero,enemy,shield,damage:/^\d{1,2}$/.test(ds)?Number(ds):null,gold:/^\d{1,3}$/.test(gs)?Number(gs):null,discards:/^[0-4]$/.test(discard)?Number(discard):null};
}
const mirror=Buffer.from('3a2f55a36d4abb9576cdb192be8f6b80584c3a2f55694a4ebf9b7fc2eafde3f6feddeef4b5896c684a528a5e4fcccfc8c5ebfdc6ecfdd6f1fed5ccbd7651498e6252cfe9f4cdeefdc9edfdc9edfdd6d4ca7b555178534fdad9d1d6f1fed2f0feceeffed5d2c8684a4e805850c4a58edef4fedaf3fed7f1fec69c7d5d434e483751a36d50bea28ee6dbcebe997c9462473b2f52','hex');
function mirrorVisible(p){
 for(let slot=0;slot<5;slot++){
  const cx=Math.round((664+slot*124+48)*2/3);
  for(let shift=-1;shift<=1;shift++){
   let i=0,sum=0;
   for(let dy=-9;dy<=9;dy+=3)for(let dx=-9;dx<=9;dx+=3)for(let c=0;c<3;c++){
    let v=0;for(let y=-1;y<=1;y++)for(let x=-1;x<=1;x++)v+=p.data[((45+dy+y)*p.width+cx+shift+dx+x)*4+c];
    sum+=(v/9-mirror[i++])**2;
   }
   if(Math.sqrt(sum/i)<25)return true;
  }
 }return false;
}
module.exports={read,mirrorVisible};
