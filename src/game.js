import * as T from 'three';
import etopo from '../data/etopo1-4m.gz';
import {initTerrain} from './elevation.js';
import {isLand,openAtlas} from './map.js';
import {makeWorld} from './world.js';
import {createAudio} from './audio.js';
import {DigSite,makeGame,fromOld,layer,MAX_DEPTH,SHOVELS,PACKS,MATERIALS,
  liters,count,full,capacity,price,unload,purchase} from './survey.js';

const $=id=>document.getElementById(id);
const say=(id,t)=>{const e=$(id);if(e.textContent!==t)e.textContent=t};
const meters=m=>m.toFixed(2)+' m';
const amount=n=>n.toLocaleString('en-US');
const KEY='digging-through-earth.survey.2';
const v=(x,y,z)=>new T.Vector3(x,y,z);
const clamp=T.MathUtils.clamp;

async function main(){
  await initTerrain(etopo,isLand);
  let saved=null, canSave=true;
  try{
    saved=JSON.parse(localStorage.getItem(KEY));
    if(!saved){
      saved=JSON.parse(localStorage.getItem('digging-through-earth.survey.1'));
      if(saved?.game)saved.game=fromOld(saved.game);
    }
  }catch{saved=null;canSave=false}
  let g=Object.assign(makeGame(),saved?.game);
  if(!isLand(g.site?.lat,g.site?.lon))g=makeGame();
  const grid=new DigSite(saved?.depths);
  const canvas=$('view');
  const world=makeWorld(canvas,grid,g.site);
  const {camera,renderer,scene,hands,lawn}=world;
  const audio=createAudio();
  let active=false,low=!!saved?.low,sound=saved?.sound??true;
  let yaw=.08,pitch=-.166,walk=0,clock=0,down=false,held=false;
  let swing=0,stroke=null,aim=null,toastEnd=0,climbing=false,foot=0;
  let shop=false,receipt=null,edgeX=0,edgeY=0,lastMouse=null,captured=false;
  const keys=new Set();
  const player=v(0,1.64,5.3),forward=v();
  const desk=world.bench.position.clone().setY(1.18);
  const plot=v(0,.12,0),projected=v(),direction=v();
  const workspace=()=>foot<.28&&Math.hypot(player.x-desk.x,player.z-desk.z)<=2.15;
  const resize=()=>world.size(low);
  const refresh=()=>world.showTools(g);
  const render=()=>renderer.render(scene,camera);
  function save(){
    if(!canSave)return;
    try{
      localStorage.setItem(KEY,JSON.stringify({game:g,depths:Array.from(grid.depths),low,sound}));
      
    }catch{canSave=false;notice('Local saving unavailable in this browser.')}
  }
  function notice(message,duration=2.4){
    say('toast',message);toastEnd=clock+duration;
  }
  function home(){
    const {lat,lon}=g.site;
    const r=world.journey;
    const coord=(n,pos,neg)=>Math.abs(n).toFixed(3)+'° '+(n>=0?pos:neg);
    say('location',coord(lat,'N','S')+'   /   '+coord(lon,'E','W')+'  ·  '+amount(r.start)+' m elevation');
    say('distance',amount(Math.round(r.total)/1000)+' km through the center to the opposite surface');
    say('pitch',g.started?meters(grid.deepest)+' dug  ·  $'+g.cash+'  ·  '+(canSave?'Saved locally':'Session only'):
      'Dig with your shovel, fill your backpack and trade your finds for better gear.');
    $('play').firstChild.nodeValue=g.started?'Resume survey ':world.region==='yard'?'Enter yard ':'Enter site ';
    $('pauseOptions').hidden=!g.started;
    say('audio',sound?'Sound on':'Sound off');say('quality',low?'Quality low':'Quality high');
  }
  function pose(){
    camera.position.copy(player);
    camera.position.y+=Math.sin(clock*13)*.021*walk;
    camera.rotation.set(pitch,yaw,Math.sin(clock*6.5)*walk*.008,'YXZ');
    camera.updateMatrixWorld();
    camera.getWorldDirection(forward);
  }
  function clearControls(){
    keys.clear();down=held=false;walk=0;edgeX=edgeY=0;lastMouse=null;
  }
  function release(){
    clearControls();captured=false;
    canvas.classList.remove('playing');
    if(document.pointerLockElement===canvas)document.exitPointerLock();
  }
  function control(){
    active=true;canvas.classList.add('playing');lastMouse=null;
    // Always handle ordinary mouse motion too. Some embedded browsers
    // decline pointer lock or only support it after another user gesture.
    try{canvas.requestPointerLock?.()?.catch(()=>{})}catch{}
  }
  function pause(){
    if(!active)return;
    active=false;release();save();audio.enable(false);
    $('hud').hidden=true;$('home').hidden=false;$('help').hidden=true;
    home();
  }
  function resume(){
    if(!$('atlas').hidden||$('confirm').open)return;
    $('home').hidden=true;$('hud').hidden=false;
    if(!g.started||player.z===5.3){player.set(0,1.64,2.46);yaw=0;pitch=-.80}
    g.started=true;control();
    try{audio.enable(sound,world.region,foot)}catch{sound=false}
    if(!canSave)notice('Saving disabled · session only');
    pose();save();
  }
  function closeAtlas(){
    $('atlas').hidden=true;$('atlas').replaceChildren();
    $('choose').focus();
  }
  function atlas(){
    pause();$('atlas').hidden=false;
    openAtlas($('atlas'),g.site,site=>{
      if(!isLand(site.lat,site.lon))return;
      g.site=site;world.changeSite(site);
      save();home();closeAtlas();render();
    },closeAtlas);
  }
  $('play').onclick=resume;
  $('choose').onclick=atlas;
  $('restart').onclick=()=>$('confirm').showModal();
  $('confirm').onclose=()=>{
    if($('confirm').returnValue!=='new')return;
    g=makeGame(g.site);foot=0;climbing=false;
    grid.depths.fill(0);grid.deepest=0;grid.low={x:0,z:0};lawn.refresh();
    player.set(0,1.64,5.3);yaw=.08;pitch=-.166;swing=0;stroke=null;toastEnd=0;
    world.lamp.visible=false;lawn.ring.visible=false;
    hands.update({tool:'none'});refresh();pose();save();home();render();
  };
  $('audio').onclick=()=>{sound=!sound;home();save()};
  $('quality').onclick=()=>{low=!low;resize();home();save();render()};
  window.addEventListener('resize',()=>{resize();render()});
  document.addEventListener('pointerlockchange',()=>{
    if(document.pointerLockElement===canvas){
      captured=true;edgeX=edgeY=0;
      if(!active)release();
    }else if(captured){captured=false;pause()}
  });
  document.addEventListener('visibilitychange',()=>{if(document.hidden)pause()});
  window.addEventListener('pagehide',save);
  window.addEventListener('blur',()=>{
    pause();
    if(!$('inventory').hidden)audio.enable(false);
  });
  window.addEventListener('focus',()=>{
    if(!$('inventory').hidden&&sound)audio.enable(true,world.region,foot);
  });
  window.addEventListener('contextmenu',e=>{if(active)e.preventDefault()});
  window.addEventListener('mousemove',e=>{
    if(!active)return;
    const locked=document.pointerLockElement===canvas;
    let dx=e.movementX||0,dy=e.movementY||0;
    if(!locked){
      if(lastMouse){dx=e.clientX-lastMouse.x;dy=e.clientY-lastMouse.y}
      lastMouse={x:e.clientX,y:e.clientY};
      const edge=(x,size)=>clamp((x-size+38)/34,0,1)-clamp((38-x)/34,0,1);
      edgeX=edge(e.clientX,innerWidth);edgeY=edge(e.clientY,innerHeight);
    }
    yaw-=dx*(locked?.0023:.0044);
    pitch=clamp(pitch-dy*(locked?.0023:.0044),-Math.PI/2,1.43);
  });
  document.addEventListener('mouseleave',()=>{edgeX=edgeY=0;lastMouse=null});
  window.addEventListener('mousedown',e=>{
    if(active&&e.button===0){down=true;use()}
  });
  window.addEventListener('mouseup',e=>{if(e.button===0)down=false});
  window.addEventListener('keydown',e=>{
    if($('confirm').open)return;
    if(!$('atlas').hidden){if(e.code==='Escape')closeAtlas();return}
    if(!$('inventory').hidden){
      if(e.repeat)return;
      if(['KeyB','Escape','KeyE'].includes(e.code))closePack();
      if(e.code==='Digit1')buy('shovel');
      if(e.code==='Digit2')buy('pack');
      return;
    }
    if(!active)return;
    e.preventDefault();keys.add(e.code);
    if(e.repeat)return;
    switch(e.code){
      case 'Escape':case 'KeyP':pause();break;
      case 'KeyM':atlas();break;
      case 'KeyH':$('help').hidden=!$('help').hidden;break;
      case 'KeyF':world.lamp.visible=!world.lamp.visible;break;
      case 'KeyB':openPack(false);break;
      case 'KeyE':if(workspace())openPack(true);else notice('Walk to the workbench to empty your pack');break;
      case 'KeyR':if(foot>.18){climbing=true;down=held=false;swing=0;stroke=null}break;
      case 'Space':held=true;use();break;
    }
  });
  window.addEventListener('keyup',e=>{keys.delete(e.code);if(e.code==='Space')held=false});
  const volume=units=>units&&liters(units)<.05?'< 0.1 L':liters(units).toFixed(1)+' L';
  function packScreen(){
    const items=receipt?.items||g.pack;
    say('packMode',shop?'Workbench  /  Equipment':'Inventory  /  '+PACKS[g.packLevel].name);
    say('packTitle',receipt?'Backpack emptied':shop?'Upgrade gear':'Backpack');
    say('report',receipt?volume(items.reduce((a,b)=>a+b,0))+' sold · Your pack is empty.':
      volume(count(g))+' of '+PACKS[g.packLevel].liters+' L carried');
    $('itemRows').replaceChildren();
    items.forEach((n,i)=>{
      if(!n)return;
      const m=MATERIALS[i];
      const row=document.createElement('div');row.className='cargo';
      row.innerHTML='<span><i style="background:'+m.color+'"></i>'+m.name+'</span><span>'+volume(n)+'</span><strong>$'+(liters(n)*m.rate).toFixed(2)+'</strong>';
      $('itemRows').append(row);
    });
    say('total',(receipt?'Sold for $'+receipt.earnings:'Pack value  $'+price(items))+(items.some(Boolean)?' · rounded':''));
    say('wallet','Cash  $'+g.cash);
    $('upgrades').hidden=!shop;
    say('packGuide',shop?'Choose either upgrade you can afford.':'Press E at the workbench to sell everything.');
    for(const kind of ['shovel','pack']){
      const spade=kind==='shovel',list=spade?SHOVELS:PACKS;
      const index=g[kind+'Level'],current=list[index],next=list[index+1];
      const btn=$(spade?'spadeBuy':'packBuy');
      btn.disabled=!next||next.price>g.cash;
      const label=spade?'1 / Shovel':'2 / Backpack';
      const detail=!next?'Fully upgraded':spade?
        'Wider blade · '+Math.round((current.seconds/next.seconds-1)*100)+'% faster':
        current.liters+' L → '+next.liters+' L capacity';
      btn.innerHTML='<span class="mono">'+label+'</span><strong>'+(next||current).name+
        '</strong><small>'+detail+'</small><b>'+(next?'$'+next.price:'Max level')+'</b>';
    }
  }
  function openPack(atBench){
    active=false;release();swing=0;stroke=null;
    shop=atBench;receipt=shop?unload(g):null;
    if(receipt){
      const finish=!g.complete&&grid.deepest>=MAX_DEPTH;
      if(finish)g.complete=true;
      audio.play(finish?'finish':'dump');refresh();save();
    }
    $('hud').hidden=true;$('inventory').hidden=false;packScreen();
  }
  function closePack(){
    shop=false;receipt=null;$('inventory').hidden=true;$('hud').hidden=false;
    $('help').hidden=true;control();
  }
  function buy(kind){
    if(!shop||!purchase(g,kind))return;
    audio.play('purchase');refresh();save();packScreen();
    say('packGuide',(kind==='shovel'?SHOVELS[g.shovelLevel]:PACKS[g.packLevel]).name+' equipped.');
  }
  $('return').onclick=$('back').onclick=closePack;
  $('spadeBuy').onclick=()=>buy('shovel');
  $('packBuy').onclick=()=>buy('pack');
  function use(){
    if(!$('help').hidden){$('help').hidden=true;down=held=false;return}
    if(swing||climbing||full(g)||!aim)return;
    stroke=aim;swing=.001;
  }
  function shovelHit(){
    const result=grid.dig(g,stroke.x,stroke.z);
    if(!result){notice('8 m depth limit · Widen the opening',1.4);return}
    world.scatter(stroke,g.shovelLevel);audio.play('dig');lawn.refresh();
    if(result.pieces){
      if(liters(result.pieces)>=.05)audio.play('stone');
      notice(MATERIALS[result.mineral].name+' · '+volume(result.pieces),1.1);
    }
    if(full(g)){audio.play('full');down=held=false;notice('Backpack full · Return to the workbench',1.8)}
    save();
  }
  function move(dt){
    const k=code=>keys.has(code)?1:0;
    yaw+=(k('ArrowLeft')-k('ArrowRight')-edgeX)*dt*2.1;
    pitch=clamp(pitch+(k('ArrowUp')-k('ArrowDown')-edgeY)*dt*1.6,-Math.PI/2,1.43);
    if(climbing){
      foot=Math.max(0,foot-4.3*dt);
      if(!foot){climbing=false;player.x=clamp(player.x,-1.6,1.6);player.z=2.08;pitch=-.57}
      player.y=1.64-foot;walk=0;pose();return;
    }
    const a=k('KeyD')-k('KeyA'),b=k('KeyW')-k('KeyS'),len=Math.hypot(a,b);
    const step=(keys.has('ShiftLeft')?4.7:2.9)*dt/Math.max(1,len);
    const dx=step*(Math.cos(yaw)*a-Math.sin(yaw)*b);
    const dz=step*(-Math.sin(yaw)*a-Math.cos(yaw)*b);
    const free=(x,z)=>!world.blocked(x,z)&&grid.depth(x,z)>=foot-.41;
    if(free(player.x+dx,player.z))player.x+=dx;
    if(free(player.x,player.z+dz))player.z+=dz;
    const floor=grid.depth(player.x,player.z);
    foot=T.MathUtils.damp(foot,floor,15,dt);
    player.y=1.64-foot;
    walk=T.MathUtils.damp(walk,Math.min(1,len),10,dt);
    pose();
  }
  function marker(p,name){
    $('label').hidden=!p;
    if(!p)return;
    const range=player.distanceTo(p);
    projected.copy(p).project(camera);
    direction.subVectors(p,player);
    const behind=forward.dot(direction)<0;
    const x=behind?(projected.x<0?2:-2):projected.x;
    const y=behind?0:projected.y;
    const screenX=clamp((x+1)*.5*innerWidth,97,innerWidth-97);
    const screenY=clamp((1-y)*.5*innerHeight-32,innerHeight*.27,innerHeight*.69);
    $('label').style.left=screenX+'px';$('label').style.top=screenY+'px';
    say('destination',(x<-.86?'‹ ':'')+name+' · '+range.toFixed(1)+' m'+(x>.86?' ›':''));
  }
  function hud(){
    let title,hint,action='',dest,where;
    plot.set(grid.low.x,.10,grid.low.z);
    const qty=count(g),packed=full(g),atBench=workspace(),needClimb=foot>.33;
    if(clock>toastEnd)say('toast','');
    if(climbing){title='Climbing out';hint='Returning to the surface.'}
    else if(atBench){
      title='Workbench';hint='Sell your haul and improve your gear.';
      action=qty?'E   ·   Empty pack for $'+price(g.pack):'E   ·   Upgrade equipment';
    }else if(packed||(!g.complete&&grid.deepest>=MAX_DEPTH&&qty)){
      title=packed?'Backpack full':'Final haul';
      hint='Empty your pack at the workbench.';
      dest=desk;where='Workbench';
      action=needClimb?'R   ·   Climb out':'E at the workbench   ·   Sell for $'+price(g.pack);
    }else{
      title=g.complete?'8 m reached':g.strokes?'Dig to 8 meters':'Take your first scoop';
      hint=g.complete?'Keep digging or start a new survey.':g.strokes?'Your finds go into your pack. Sell them at the bench.':'Look down inside the four stakes. Click to dig.';
      if(aim){
        const seam=grid.seamAt(aim.x,aim.z);
        if(seam){
          title=MATERIALS[seam].name+' seam';
          hint='Follow the exposed stones with your shovel.';
        }
        const target=seam?MATERIALS[seam].name:materialAt(grid.depth(aim.x,aim.z));
        action=swing?'':'Click   ·   Dig '+target.toLowerCase();
      }
      else if(qty){dest=desk;where='Sell here'}
      else{dest=plot;where='Dig here'}
      if(needClimb&&!swing)action='R   ·   Climb out';
    }
    marker(dest,where);
    say('stage',g.complete?'Field trial complete':'Excavation  /  8 m');
    say('objective',title);say('hint',hint);say('prompt',action);
    say('credits','$'+g.cash+'  ·  '+SHOVELS[g.shovelLevel].name);
    say('altitude',(world.journey.start-grid.deepest).toLocaleString('en-US',{minimumFractionDigits:2,maximumFractionDigits:2})+' m elevation');
    say('depth',meters(grid.deepest));$('progress').style.width=grid.deepest/MAX_DEPTH*100+'%';
    say('toolname','B  /  '+PACKS[g.packLevel].name);
    say('toolinfo',volume(qty)+' / '+PACKS[g.packLevel].liters+' L   ·   $'+price(g.pack));
    say('quickfind',g.pack.map((n,i)=>n?MATERIALS[i].name:'').filter(Boolean).join(' · '));
    $('fill').style.width=(qty/capacity(g)*100)+'%';
    $('fill').style.background=packed?'#ff8650':'#ffca58';
    lawn.ring.visible=!!aim&&!packed&&!climbing;
    if(lawn.ring.visible){
      lawn.ring.position.set(aim.x,aim.y+.022,aim.z);
      lawn.ring.scale.setScalar(SHOVELS[g.shovelLevel].radius);
    }
  }
  function materialAt(depth){
    if(world.region==='yard')return layer(depth);
    if(depth<.25)return world.region==='highland'?'Frosted soil':'Dry sand';
    return layer(depth);
  }
  let last=performance.now();
  function frame(now){
    requestAnimationFrame(frame);
    const dt=Math.min(.09,(now-last)/1000);last=now;
    if(!active)return;
    clock+=dt;g.seconds+=dt;
    move(dt);aim=grid.aim(camera.position,forward);
    if(!swing&&(down||held))use();
    if(swing>0){
      const old=swing;swing+=dt/SHOVELS[g.shovelLevel].seconds;
      if(old<.42&&swing>=.42)shovelHit();
      if(swing>=1){swing=0;stroke=null}
    }
    world.animate(dt);
    hands.update({tool:'shovel',shovelLevel:g.shovelLevel,swing,walk,time:clock});
    audio.update({walk,depth:foot,dt,region:world.region});
    hud();render();
  }
  resize();refresh();home();
  if(!g.started){yaw=.08;pitch=-.166}
  pose();render();
  $('loading').hidden=true;$('home').hidden=false;
  requestAnimationFrame(frame);
}
main().catch(e=>{
  console.error(e);
  $('loading').firstElementChild.textContent='Unable to start the survey. Use a current desktop browser with WebGL 2 and hardware acceleration. '+e.message;
});
