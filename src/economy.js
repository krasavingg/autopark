// Both human and automated commanders use the same shop, income and XP rules.
const ROLL_COST=2, XP_COST=3, BANK_STEP=8, START_COINS=7;
function interest(coins=s.coins){return Math.min(3,Math.floor(coins/BANK_STEP))}
function income(coins,win){return 5+Number(win)+interest(coins)}
function offers(level){
  const counts=new Map();
  return Array.from({length:5},()=>{
    // Roll rarity independently. Only the model is restricted after a full triple.
    const tier=chance(SHOP_ODDS[level]);
    const pool=roster.filter(d=>d.cost===tier&&(counts.get(d.id)||0)<3);
    const id=pool[Math.floor(Math.random()*pool.length)].id;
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
  ['m48','type96','isu','m109','t72','m60','t90','abrams']
];
function priority(bot,id){
  const rank=PLANS[bot.style].indexOf(id);
  return rank<0?0:10-rank;
}
function botPurchase(bot,id){
  const size=bot.units.length,cost=DB[id].cost;
  const copies=bot.units.filter(u=>u.id===id);
  if(cost>bot.coins||copies.some(u=>u.star===3))return;
  if(size>=bot.level+8&&copies.filter(u=>u.star===1).length<2)return;
  bot.coins-=cost;
  bot.units.push({id,uid:-(bot.seat*100000+(++bot.serial)),star:1});
  for(let star=1;star<3;star++){
    const group=bot.units.filter(u=>u.id===id&&u.star===star);
    if(group.length<3)break;
    group[0].star++;
    bot.units=bot.units.filter(u=>u!==group[1]&&u!==group[2]);
  }
}
function botShop(bot,round,hp){
  let shop=offers(bot.level);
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
      botPurchase(bot,id);
    }
    if(bot.coins<reserve+ROLL_COST+3||round===1)break;
    bot.coins-=ROLL_COST;shop=offers(bot.level);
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
function rewardBot(bot,win){
  bot.coins+=income(bot.coins,win);grantXP(bot,1);
}
function botSquad(bot,round,hp){
  // Catch up when loading a pre-table save. Reopening the round never rerolls.
  while(bot.round<round){
    if(bot.round)rewardBot(bot,bot.won??false);
    botShop(bot,bot.round+1,hp);
  }
  return deployBot(bot);
}
