import garden from '../data/audio/garden.mp3';
import wind from '../data/audio/wind.mp3';
import footsteps from '../data/audio/footsteps.mp3';
import spade from '../data/audio/spade.mp3';
import pebbles from '../data/audio/pebbles.mp3';
import unload from '../data/audio/unload.mp3';

// Edited ElevenLabs effects are embedded by the offline build. The two
// action recordings contain seven evenly spaced cuts with different impacts.
const samples={garden,wind,footsteps,spade,pebbles,unload};
const random=(lo,hi)=>lo+Math.random()*(hi-lo);
const cuts={
  step:     {clip:'footsteps',stride:.5, volume:.37, rate:1},
  dig:      {clip:'spade',    stride:.65,volume:.51, rate:.94},
  stone:    {clip:'pebbles', volume:.19, rate:.88, length:.28},
  full:     {clip:'unload',  volume:.16, rate:.72, length:.36, offset:.33},
  purchase: {clip:'pebbles', volume:.4,  rate:1.23,length:.43},
  dump:     {clip:'unload',  volume:.32, rate:.83},
  finish:   {clip:'unload',  volume:.32, rate:.83}
};

export function createAudio(){
  const loaded={},last={},active=new Set();
  let ctx,bus,air,filter,bed,region='yard',depth=0,gait=0,session=0;
  let oldLevel=-1;

  function startBed(){
    if(!bus)return;
    const key=region==='yard'?'garden':'wind';
    if(bed?.key===key||!loaded[key])return;
    if(bed){bed.stop();bed.disconnect()}
    bed=ctx.createBufferSource();
    bed.key=key;
    bed.buffer=loaded[key];bed.loop=true;
    bed.playbackRate.value=region==='valley'?.89:1;
    bed.connect(filter);
    bed.start(0,Math.random()*bed.buffer.duration);
    oldLevel=-1;
    adjustBed();
  }

  function adjustBed(){
    if(!bed||Math.abs(oldLevel-depth)<.025)return;
    oldLevel=depth;
    // The opening overhead admits less light and muffles treble as you descend.
    const surface=Math.exp(-.69*depth);
    const level=region==='yard'?.103:region==='valley'?.074:.125;
    const t=ctx.currentTime;
    air.gain.setTargetAtTime(level*surface,t,.22);
    filter.frequency.setTargetAtTime(460+10500*surface,t,.17);
  }

  function enable(on,place=region,meters=depth){
    region=place;depth=meters;
    if(!on){
      if(!bus)return;
      session++;gait=0;
      bus.disconnect();bus=null;
      if(bed){bed.stop();bed.disconnect();bed=null}
      for(const s of active){s.onended=null;s.stop();s.disconnect()}
      active.clear();
      ctx.suspend().catch(()=>{});
      return;
    }
    const Audio=globalThis.AudioContext||globalThis.webkitAudioContext;
    if(!Audio)return;
    if(!ctx){
      ctx=new Audio();
      for(const [key,bytes] of Object.entries(samples)){
        ctx.decodeAudioData(bytes.slice().buffer).then(buffer=>{
          loaded[key]=buffer;
          startBed();
        }).catch(error=>console.warn('Audio unavailable',key,error.message));
      }
    }
    ctx.resume().catch(()=>{});
    if(bus)return;
    bus=ctx.createGain();bus.gain.value=.88;bus.connect(ctx.destination);
    air=ctx.createGain();air.gain.value=0;air.connect(bus);
    filter=ctx.createBiquadFilter();filter.type='lowpass';filter.Q.value=-3;filter.connect(air);
    startBed();
  }

  function play(name){
    const fx=cuts[name];
    if(!bus||!fx||active.size>=8)return;
    const buffer=loaded[fx.clip];
    if(!buffer){
      // A first click can land just ahead of the asynchronous decoder.
      const id=session;
      setTimeout(()=>{if(session===id&&loaded[fx.clip])play(name)},70);
      return;
    }
    let offset=fx.offset||0;
    if(fx.stride){
      const previous=last[name];
      const pick=previous===undefined?Math.floor(Math.random()*7):(previous+1+Math.floor(Math.random()*6))%7;
      last[name]=pick;offset=pick*fx.stride;
    }
    const length=Math.min(buffer.duration-offset,fx.length||fx.stride||buffer.duration);
    const source=ctx.createBufferSource(),gain=ctx.createGain();
    const speed=fx.rate*random(.95,1.045);
    source.buffer=buffer;source.playbackRate.value=speed;
    const now=ctx.currentTime,end=now+length/speed;
    const volume=fx.volume*random(.9,1);
    gain.gain.setValueAtTime(0,now);
    gain.gain.linearRampToValueAtTime(volume,now+(fx.clip==='unload'?.065:.004));
    gain.gain.setValueAtTime(volume,end-.053);
    gain.gain.linearRampToValueAtTime(0,end);
    // Filter crunch on turf and let the gravel become clearer below the sod.
    const tone=ctx.createBiquadFilter();
    tone.type='lowpass';tone.Q.value=-2;
    tone.frequency.value=name==='step'&&region==='yard'&&depth<.08?1600:
      name==='dig'?1950+Math.min(3,depth)*1050:
      name==='full'?920:fx.clip==='unload'?2450:7700;
    source.connect(tone);tone.connect(gain);gain.connect(bus);
    active.add(source);
    source.onended=()=>{active.delete(source);source.disconnect();tone.disconnect();gain.disconnect()};
    source.start(now,offset,length);
    if(name==='finish'){
      const id=session;
      setTimeout(()=>{if(id===session)play('purchase')},680);
    }
  }

  function update({walk=0,depth:meters=0,dt=0,region:place='yard'}){
    if(!bus)return;
    depth=Math.max(0,meters);
    if(place!==region){region=place;startBed()}
    adjustBed();
    if(walk<.15){gait=0;return}
    const interval=2*Math.PI/13;
    if(!gait)gait=interval-.13;
    gait+=Math.min(dt,.1)*walk;
    if(gait>=interval){gait%=interval;play('step')}
  }
  return {enable,play,update};
}
