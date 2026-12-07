// Approximate look-ahead over visible cards, not a second copy of Godot.
// Base pops precede strikes; Mirror returns along the route and repeats flags.
// Source: scripts/domino/domino_sim.gd, data/domino/{artifacts,bosses}.
// Other artifact reactions and carried shield are omitted; predictions are estimates.
function scenarios(s){
 let fs=s.flags.length?[s.flags]:Array.from({length:8},(_,i)=>[i]);
 let base=18;for(let i=1;i<s.stage;i++)base=Math.round(base*1.25);
 const boss=s.stage%3===0;
 const bulwark=boss&&s.enemy.max===Math.round(base*1.5);
 const drifter=boss&&s.enemy.max===Math.round(base*1.4)&&s.damage===Math.round(8*1.15**(s.stage-1)*.9)&&s.flags.length===1;
 return fs.map(flags=>({flags,bulwark,drifter,twin:flags.length===2}));
}
function predict(s,b,sc){
 let hp=s.hero.hp,enemy=s.enemy.hp,shield=s.shield??0,gold=0,reds=0,flags=[...sc.flags],moved=false;
 // Use displayed strike with a half-point guard for Godot's rounded label.
 const strike=(s.damage+.5)*(sc.twin?.6:1);
 const route=[0,1,2,3,4,5,6,7];if(s.mirror)route.push(7,6,5,4,3,2,1,0);
 for(const i of route){
  if(b[i]==='blue')shield+=3;
  if(b[i]==='red'){reds++;if(!sc.bulwark||reds>2)enemy=Math.max(0,enemy-4);}
  if(b[i]==='orange')gold++;
  if(enemy<=0)break;
  if(flags.includes(i)){
   if(sc.drifter&&!moved){flags=flags.map(f=>f===i?Math.min(7,i+2):f);moved=true;}
   hp-=Math.max(0,strike-shield);shield=Math.max(0,shield-Math.ceil(strike));
   if(hp<=0)break;
  }
 }
 return {hp:Math.max(0,hp),margin:hp,enemy,gold,shield};
}
function plan(s,cards,board){
 const available=board.map((c,i)=>c==='empty'?i:-1).filter(i=>i>=0);
 const items=cards.map((c,i)=>({c,i})).filter(a=>a.c!=='empty');
 let best=null;const sc=scenarios(s);
 function walk(remaining,chosen){
  if(!remaining.length||chosen.length===available.length){
   const b=[...board];const actions=chosen.map((a,i)=>({...a,tile:available[i]}));
   for(const a of actions)b[a.tile]=a.c;
   const predictions=sc.map(x=>predict(s,b,x));
   const hp=Math.min(...predictions.map(x=>x.hp)),enemy=Math.max(...predictions.map(x=>x.enemy)),gold=Math.min(...predictions.map(x=>x.gold));
   const survive=hp>0,kill=survive&&enemy===0;
   const damage=s.enemy.hp-enemy,loss=s.hero.hp-hp;
   const margin=Math.min(...predictions.map(x=>x.margin));
   const score=(survive?10000:margin*100)+(kill?5000:0)+hp*(survive?2:0)+damage*3-loss*(s.hero.hp<=s.damage*2?5:1.5)+gold*1.5;
   if(!best||score>best.score)best={actions,score,hp,enemy,gold,survive,kill,scenarios:sc.length};
   return;
  }
  const seen=new Set();for(let i=0;i<remaining.length;i++){if(seen.has(remaining[i].c))continue;seen.add(remaining[i].c);walk(remaining.filter((_,j)=>j!==i),[...chosen,remaining[i]]);}
 }
 walk(items,[]);return best;
}
function discardChoice(s,cards,board,current){
 if(!s.discards||!current||current.kill)return -1;
 let best=-1,bestValue=0;
 for(let i=0;i<cards.length;i++){
  if(cards[i]==='empty')continue;
  let value=0;for(const [c,prob] of [['red',20/45],['blue',15/45],['orange',10/45]]){
   const a=[...cards];a[i]=c;const candidate=plan(s,a,board);
   value+=prob*(candidate.score-current.score);
  }
  // If no safe plan, prefer draws that create a possible safe plan, even if the
  // weighted score is uncertain. Never assume access to future cards.
  if(value>bestValue+.1){bestValue=value;best=i;}
 }
 return best;
}
module.exports={plan,predict,scenarios,discardChoice};
