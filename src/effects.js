// Skill art uses board coordinates captured at cast time. No simulation state
// is advanced by the renderer or by the catalog preview.
function drawAbility(ctx,e,t,point,grid,field){
  const tau=Math.PI*2,from=point(e.from),targets=e.targets.map(point);
  const target=targets[0]||from;
  const caster=field?.fighters.find(u=>u.uid===e.uid);
  const self=caster?point(caster):from;
  const unit=Math.min(grid.width/5,grid.height/6);
  const k=clamp(unit/65,.62,1.35);
  const gold='#ffd255',fire='#ff7542',mint='#55ffb1',ice='#80edff',white='#fff9de',violet='#d59aff';
  const at=(p,x,y)=>({x:p.x+x*k,y:p.y+y*k});
  const polar=(p,a,r)=>at(p,Math.cos(a)*r,Math.sin(a)*r);
  const between=(a,b,u)=>({x:a.x+(b.x-a.x)*u,y:a.y+(b.y-a.y)*u});
  const phase=(start,duration)=>clamp((t-start)/duration,0,1);
  const opacity=Math.min(1,(1-t)*5);
  function stroke(color,w,alpha){
    ctx.globalAlpha=opacity*alpha;ctx.strokeStyle=color;ctx.lineWidth=w*k;ctx.stroke();
  }
  function line(a,b,color,w=2,alpha=1){
    ctx.beginPath();ctx.moveTo(a.x,a.y);ctx.lineTo(b.x,b.y);stroke(color,w,alpha);
  }
  function arc(p,r,color,w=2,a=0,length=tau,alpha=1){
    ctx.beginPath();ctx.arc(p.x,p.y,r*k,a,a+length);stroke(color,w,alpha);
  }
  function glow(p,r,color,alpha=1){
    const gradient=ctx.createRadialGradient(p.x,p.y,0,p.x,p.y,r*k);
    gradient.addColorStop(0,white);gradient.addColorStop(.26,color);gradient.addColorStop(1,color+'00');
    ctx.fillStyle=gradient;ctx.globalAlpha=opacity*alpha;
    ctx.fillRect(p.x-r*k,p.y-r*k,r*k*2,r*k*2);
  }
  function cross(p,r,color){
    line(at(p,0,-r),at(p,0,r),color,3);line(at(p,-r,0),at(p,r,0),color,3);
  }
  function sparks(p,u,color,count=9,r=34){
    if(u<=0||u>=1)return;
    glow(p,18*(1-u)+3,color);
    for(let i=0;i<count;i++){
      const a=i*tau/count+.22,dist=(.72+.25*Math.sin(i*7))*r*Math.sqrt(u);
      line(polar(p,a,dist*.62),polar(p,a,dist),color,2,1-u);
    }
  }
  function bolt(a,b,u,color,lift=0,w=3){
    if(u<=0||u>=1)return;
    const pos=v=>at(between(a,b,v),0,-lift*Math.sin(v*Math.PI));
    const head=pos(u),tail=pos(Math.max(0,u-.28));
    line(tail,head,color,w*2,.4);line(tail,head,white,w);
    glow(head,10,color);
  }
  function hex(p,r,color,angle=0){
    for(let i=0;i<6;i++)line(polar(p,angle+i*tau/6,r),polar(p,angle+(i+1)*tau/6,r),color,2.4);
  }
  ctx.save();ctx.lineCap='round';ctx.globalCompositeOperation='lighter';
  switch(e.model){
    case 't55': { // Sight closes, then a single pin-point hit.
      const r=31-20*phase(0,.35);
      arc(target,r,gold,1.6);
      for(let i=0;i<4;i++)line(polar(target,i*tau/4,r-6),polar(target,i*tau/4,r+5),white);
      bolt(from,target,phase(.23,.18),gold);
      sparks(target,phase(.41,.5),gold,12);break;
    }
    case 'bmp1': { // Radar sweep and a diamond painted on the target.
      arc(from,55*t,ice,2,0,tau,1-t);
      line(from,polar(from,t*tau,36),ice,2);
      for(let i=0;i<4;i++)line(polar(target,i*tau/4,18),polar(target,(i+1)*tau/4,18),fire);
      line(at(target,-12,24*t-12),at(target,12,24*t-12),white,2);
      break;
    }
    case 'isu': { // One heavy shell and a rolling blast wave.
      const u=phase(.34,.66);
      bolt(from,target,phase(0,.34),fire,22,5);
      if(u>0){
        glow(target,37,fire,1-u);
        arc(target,5+55*Math.sqrt(u),fire,5*(1-u)+1,0,tau,1-u);
        targets.forEach(p=>sparks(p,u,gold,12,44));
      }
      break;
    }
    case 't72': // Segments of reactive armor lock together.
      for(let i=0;i<8;i++){
        const a=i*tau/8+(1-phase(0,.5))*.75;
        arc(self,20+12*(1-phase(0,.4)),ice,5,a,.56);
        arc(self,26,white,1,a,.56);
      }
      break;
    case 'brem': { // Deployment pad, descending marker and service tether.
      line(self,target,mint,1.5);
      const h=35*(1-phase(0,.6));
      for(let i=0;i<3;i++)arc(at(target,0,-h-i*4),10+i*3,mint,1.5,t*4,4);
      cross(at(target,0,-h),6,white);break;
    }
    case 't90': // Double strike, including a possible target change.
      targets.forEach((p,i)=>{
        const delay=i*.32;
        bolt(at(from,i?5:-5,0),p,phase(delay,.24),fire,0,4);
        sparks(p,phase(delay+.24,.38),i?fire:gold,8);
      });break;
    case 'm48': { // Penetrator splits two armor plates.
      const u=phase(.29,.64);
      bolt(from,target,phase(0,.29),white,0,4);
      for(const sign of [-1,1]){
        const p=at(target,sign*(6+18*u),10*u*u);
        arc(p,12,gold,4,sign===1?-1.35:Math.PI-1.35,2.7,1-u);
        line(at(p,-3,-9),at(p,3,9),fire,2,1-u);
      }
      sparks(target,u,white,5);break;
    }
    case 'm113': // A single medical beam and rising crosses.
      line(self,target,mint,4,.4);glow(between(self,target,t),10,mint);
      for(let i=0;i<3;i++)cross(at(target,(i-1)*11,13-38*((t+i/3)%1)),5,mint);
      break;
    case 'm109': // Staggered artillery arcs over the affected area.
      for(let i=0;i<Math.max(3,targets.length);i++){
        const p=targets[i]||at(target,i===1?-12:12,4),d=i*.055;
        bolt(from,p,phase(d,.32),gold,48+i*3);
        sparks(p,phase(d+.32,.37),fire,7,26);
      }
      break;
    case 'm60': // Fortifications rise on both flanks.
      for(const sign of [-1,1])for(let i=0;i<4;i++){
        const x=sign*(14+5*i+12*(1-phase(i*.06,.32)));
        line(at(self,x,-16+i*3),at(self,x,16-i*3),i%2?white:ice,3);
      }
      break;
    case 'bradley': // Thin rapid tracer bursts.
      targets.forEach((p,i)=>{
        bolt(at(from,i*4-4,0),p,phase(i*.2,.2),gold,0,1.6);
        sparks(p,phase(i*.2+.2,.22),gold,5,20);
      });break;
    case 'abrams': // Project shield nodes from the lead tank to its allies.
      targets.forEach((p,i)=>{
        if(i){line(from,p,ice,1.4,.75);glow(between(from,p,phase(0,.45)),8,ice)}
        hex(p,(i?19:26)*phase(i*.09,.3),ice,Math.PI/6);
      });break;
    case 'type59': // A concussive hit with stars circling the stunned target.
      bolt(from,target,phase(0,.2),violet);
      sparks(target,phase(.2,.48),violet);
      if(t>.2)for(let i=0;i<3;i++){
        const a=t*tau+i*tau/3;
        cross(at(target,17*Math.cos(a),-17+6*Math.sin(a)),3.6,gold);
      }
      break;
    case 'type63': { // Exhaust streaks follow the moving vehicle.
      const a=(caster?.ang||0)*Math.PI/180+Math.PI/2;
      for(let i=-1;i<=1;i++){
        const p=polar(self,a+Math.PI/2,7*i);
        const d=10+((t*3+i*.3)%1)*22;
        line(polar(p,a,d),polar(p,a,d+17),ice,3);
        glow(polar(p,a,12),8,ice);
      }
      break;
    }
    case 'plz': // Barrage leaves a slowing striped zone.
      bolt(from,target,phase(0,.25),violet,30);
      if(t>.22)for(const p of targets){
        arc(p,21,violet,2,-t*3,5);
        for(let i=-2;i<=2;i++){
          const y=i*7,x=Math.sqrt(320-y*y);
          line(at(p,-x,y),at(p,x,y),violet,2,.56);
        }
      }
      break;
    case 'type96': // Accelerating pulse and recovery spiral.
      for(let i=0;i<2;i++){
        const a=t*tau*1.6+i*Math.PI;
        arc(self,21,mint,3,a,2.1);
        glow(polar(self,a+2.1,21),8,gold);
      }
      cross(at(self,0,-23*t),6,mint);break;
    case 'wz': // Two repair circuits with counter-moving energy packets.
      targets.forEach((p,i)=>{
        line(self,p,mint,1.6);
        glow(between(self,p,(2*t+i*.5)%1),8,mint);
        cross(p,6,white);
        arc(p,15,mint,2,-Math.PI/2,tau*t);
      });break;
    case 'type99': // First impact ricochets to a second actual victim.
      bolt(from,target,phase(0,.27),fire,0,4);
      sparks(target,phase(.27,.44),fire);
      if(targets[1]){
        line(target,targets[1],gold,1.6,Math.sin(Math.PI*phase(.26,.64)));
        bolt(target,targets[1],phase(.28,.29),gold,14);
        sparks(targets[1],phase(.57,.4),gold);
      }
      break;
  }
  ctx.restore();
}

function previewAbility(id,source){
  const model=DB[id],skill=ABILITIES[id];
  const from={x:2.5,y:4.5},foe={x:2.5,y:1.75},friend={x:1.18,y:3.72},side={x:3.65,y:2.14};
  const targets={
    t90:[foe,foe],bradley:[foe,foe,foe],brem:[{x:3.26,y:4.9}],
    abrams:[from,friend,{x:3.82,y:3.72}],m113:[friend],wz:[friend,from],type99:[foe,side],
    isu:[foe,side],plz:[foe,side],m109:[foe,side]
  }[id]||[skill.kind==='attack'?foe:from];
  const units=[from,...new Set(targets.filter(p=>p!==from))];
  const sample=units.map((p,i)=>{
    const enemy=i>0&&skill.kind==='attack';
    const u={id:i?(id==='brem'?'brem':enemy?'type59':'t55'):id};
    return `<span class="sample-unit ${enemy?'enemy':''}" style="left:${p.x/5*100}%;top:${p.y/6*100}%">${tank(u,enemy)}</span>`;
  }).join('');
  modal(model.name+' · '+skill.name,`<div class="sample">${sample}<canvas id="sampleFx" width="640" height="480"></canvas></div><p>${skill.desc}</p>`,
    [{text:'Все способности',fn:()=>showCatalog(source)},{text:'Закрыть',primary:true,fn:closeModal}]);
  const cv=$('sampleFx'),cx=cv.getContext('2d'),start=performance.now();
  function frame(now){
    if(!cv.isConnected)return;
    cx.setTransform(2,0,0,2,0,0);cx.clearRect(0,0,320,240);
    const t=((now-start)%1800)/1200;
    if(t<1)drawAbility(cx,{model:id,from,targets},t,p=>({x:p.x*64,y:p.y*40}),{width:320,height:240});
    requestAnimationFrame(frame);
  }
  requestAnimationFrame(frame);
}
