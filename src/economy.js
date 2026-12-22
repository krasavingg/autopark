// Both human and automated commanders use the same shop, income and XP rules.
const ROLL_COST=2, XP_COST=3, BANK_STEP=8, START_COINS=7;
function interest(coins=s.coins){return Math.min(3,Math.floor(coins/BANK_STEP))}
const POOL_SIZE=[0,24,18,15,12,10];
const COPIES=[0,1,3,9];
// Pay once at each milestone, not on every win after reaching it.
const WIN_INTERVAL=3;
function winStreakBonus(wins){return Number(wins>0&&wins%WIN_INTERVAL===0)}
function payRound(commander,win,draw){
  commander.winStreak=win&&!draw?(commander.winStreak||0)+1:0;
  const winBonus=winStreakBonus(commander.winStreak);
  commander.losses=win||draw?0:(commander.losses||0)+1;
  const recovery=Math.min(3,Math.floor(commander.losses/2));
  const payout=5+Number(win&&!draw)+interest(commander.coins)+recovery+winBonus;
  commander.coins+=payout;
  return {winStreak:commander.winStreak,winBonus,losses:commander.losses,recovery,payout};
}
// Derive remaining copies from holdings, never from combat snapshots or ghosts.
// Old saves may already hold more copies than a new match allows.
function stockFor(units,held=[]){
  const stock=Object.fromEntries(roster.map(d=>[d.id,POOL_SIZE[d.cost]]));
  for(const u of units)stock[u.id]=Math.max(0,stock[u.id]-COPIES[u.star]);
  for(const id of held)if(id)stock[id]=Math.max(0,stock[id]-1);
  return stock;
}
function tableStock(held=[]){
  if(!s.table)return null;
  const bots=s.table.bots.flatMap((b,i)=>b&&s.table.hp[i]>0?b.units:[]);
  return stockFor([...owned(),...bots],held);
}
function offers(level,stock=null){
  const counts=new Map();
  return Array.from({length:5},()=>{
    // Choose rarity first, then sample individual copies without replacement.
    const weight=d=>{
      const n=counts.get(d.id)||0;
      return n>=3?0:stock?Math.max(0,stock[d.id]-n):1;
    };
    let tier=chance(SHOP_ODDS[level]);
    const poolFor=t=>roster.filter(d=>d.cost===t&&weight(d)>0);
    let pool=poolFor(tier);
    if(!pool.length){
      // Redistribute only an exhausted tier's roll. Never unlock higher tiers.
      const odds=SHOP_ODDS[level].map((p,i)=>poolFor(i+1).length?p:0);
      const total=odds.reduce((a,b)=>a+b,0);
      if(!total)return null;
      tier=chance(odds.map(p=>p*100/total));
      pool=poolFor(tier);
    }
    let roll=Math.random()*pool.reduce((n,d)=>n+weight(d),0);
    const id=pool.find(d=>(roll-=weight(d))<0).id;
    counts.set(id,(counts.get(id)||0)+1);
    return id;
  });
}
function grantXP(commander,n){
  if(commander.level>=8)return;
  commander.xp+=n;
  while(commander.level<8&&commander.xp>=XP_REQ[commander.level]){
    commander.xp-=XP_REQ[commander.level++];
    if(commander.level===8)commander.xp=0;
  }
}
function createBot(seat,style){
  return {seat,style,level:2,xp:0,coins:START_COINS,units:[],serial:0,round:0};
}
// Preferences affect spending and deployment only. No access to opposing squads.
const PLANS=[
  ['m48','type59','m60','m109','bradley','abrams','t72','t90'],
  ['t55','bmp1','isu','t72','brem','type96','t90','type99'],
  ['type59','type63','plz','type96','wz','t72','type99','abrams'],
  ['m48','type96','isu','m109','t72','wz','t90','abrams']
];
function priority(bot,id){
  const rank=PLANS[bot.style].indexOf(id);
  return rank<0?0:10-rank;
}
function botPurchase(bot,id,stock){
  if(stock&&stock[id]<=0)return;
  const size=bot.units.length,cost=DB[id].cost;
  const copies=bot.units.filter(u=>u.id===id);
  if(cost>bot.coins||copies.some(u=>u.star===3))return;
  if(size>=bot.level+8&&copies.filter(u=>u.star===1).length<2)return;
  if(stock)stock[id]--;
  bot.coins-=cost;
  bot.units.push({id,uid:-(bot.seat*100000+(++bot.serial)),star:1});
  for(let star=1;star<3;star++){
    const group=bot.units.filter(u=>u.id===id&&u.star===star);
    if(group.length<3)break;
    group[0].star++;
    bot.units=bot.units.filter(u=>u!==group[1]&&u!==group[2]);
  }
}
function botShop(bot,round,hp,stock){
  let shop=offers(bot.level,stock).filter(Boolean);
  const reserve=hp<16?0:Math.min(16,Math.floor(round/3)*BANK_STEP);
  // Build a core first, then alternate between levels and rerolls.
  const goal=Math.min(8,2+Math.floor((round+1)/2));
  if(bot.level<goal&&bot.coins>=XP_COST+reserve&&bot.units.length>=bot.level){
    bot.coins-=XP_COST;grantXP(bot,2);
  }
  for(;;){
    const value=id=>priority(bot,id)+12*Number(bot.units.some(u=>u.id===id));
    shop.sort((a,b)=>value(b)-value(a));
    for(const id of shop){
      const onPlan=priority(bot,id)>0;
      const filling=bot.units.length<bot.level;
      if(!filling&&!onPlan)continue;
      if(!filling&&bot.coins<DB[id].cost+reserve&&bot.units.length>=bot.level+2)continue;
      if(bot.units.length>=bot.level+6&&!bot.units.some(u=>u.id===id))continue;
      botPurchase(bot,id,stock);
    }
    if(bot.coins<reserve+ROLL_COST+3||round===1)break;
    bot.coins-=ROLL_COST;shop=offers(bot.level,stock).filter(Boolean);
  }
  bot.round=round;
}
function deployBot(bot){
  const score=u=>starMult[u.star]*(1+.32*DB[u.id].cost)*(1+.025*priority(bot,u.id));
  const units=bot.units.slice().sort((a,b)=>score(b)-score(a)).slice(0,bot.level);
  // Place armour between the two lines, with guns at the back and room between them.
  const rows={heavy:0,main:1,recon:2,support:3,artillery:4};
  units.sort((a,b)=>rows[DB[a.id].role]-rows[DB[b.id].role]);
  const slots=[7,5,9,6,8,2,0,4],rear=[0,4,2,1,3,6,8,7];
  const occupied=new Set();
  return units.map(u=>{
    const candidates=rows[DB[u.id].role]>=3?rear:slots;
    const pos=candidates.find(p=>!occupied.has(p));
    occupied.add(pos);
    return {...u,pos};
  });
}
function botSquad(bot,round,hp,stock=null){
  // Catch up when loading a pre-table save. Reopening the round never rerolls.
  while(bot.round<round){
    if(bot.round){
      payRound(bot,!!bot.won,bot.draw??(bot.won==null));
      grantXP(bot,1);
    }
    botShop(bot,bot.round+1,hp,stock);
  }
  return deployBot(bot);
}
