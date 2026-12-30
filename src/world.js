import * as T from 'three';
import {createLawn} from './lawn.js';
import {createHorizon} from './horizon.js';
import {createYard} from './yard.js';
import {createHighland} from './highland.js';
import {createValley} from './valley.js';
import {route} from './elevation.js';
import {createHands, makePack, makeBench} from './assets.js';

export function makeWorld(canvas, grid, site) {
  const renderer=new T.WebGLRenderer({canvas,antialias:true,powerPreference:'high-performance'});
  renderer.shadowMap.enabled=true;
  renderer.shadowMap.type=T.PCFSoftShadowMap;
  renderer.shadowMap.autoUpdate=false;
  renderer.shadowMap.needsUpdate=true;
  renderer.toneMapping=T.ACESFilmicToneMapping;
  renderer.toneMappingExposure=1.05;
  const scene=new T.Scene();
  scene.fog=new T.FogExp2(0xdce7e9,.025);
  const camera=new T.PerspectiveCamera(70,1,.015,160);
  camera.rotation.order='YXZ';
  scene.add(camera);
  function size(low=false) {
    camera.aspect=innerWidth/innerHeight;
    camera.updateProjectionMatrix();
    renderer.setPixelRatio(Math.min(devicePixelRatio,low?.72:1.45));
    renderer.setSize(innerWidth,innerHeight,false);
  }
  const sun=new T.DirectionalLight(0xffe0af,2.45);
  sun.position.set(-7,10,5);
  sun.castShadow=true;
  sun.shadow.mapSize.set(2048,2048);
  Object.assign(sun.shadow.camera,{left:-12,right:12,bottom:-12,top:12,near:.1,far:38});
  sun.shadow.camera.updateProjectionMatrix();
  sun.shadow.bias=-.00017;sun.shadow.normalBias=.012;
  scene.add(sun,new T.HemisphereLight(0xe7f2ff,0xffddac,1.46));
  const lamp=new T.SpotLight(0xfff4dc,18,14,.55,.63);
  lamp.visible=false;
  lamp.position.set(.08,.12,-.08);lamp.target.position.set(0,0,-4);
  camera.add(lamp,lamp.target);
  const sky=new T.Mesh(new T.SphereGeometry(125,40,20),new T.ShaderMaterial({
    side:T.BackSide,depthWrite:false,
    vertexShader:'varying vec3 p; void main(){ p=position; gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.); }',
    fragmentShader:`
      varying vec3 p;
      float hash(vec2 v){ return fract(sin(dot(v,vec2(32.311,51.17)))*12312.15); }
      float noise(vec2 v){
        vec2 f=fract(v), i=floor(v);f=f*f*(3.-2.*f);
        return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+1.),f.x),f.y);
      }
      void main(){
        vec3 d=normalize(p);
        float y=max(d.y,0.);
        vec3 col=mix(vec3(.74,.86,.93),vec3(.087,.35,.69),sqrt(y));
        vec2 a=d.xz*2.4/(.16+y);
        float n=noise(a)*.53+noise(a*2.1)*.26+noise(a*4.4)*.135+noise(a*8.)*.075;
        float sun=pow(max(0.,dot(d,normalize(vec3(-7,10,5)))),18.);
        col=mix(col,vec3(1.,.985,.92),.67*smoothstep(.52,.72,n));
        gl_FragColor=vec4(col+sun*.35,1.);
        #include <colorspace_fragment>
      }`
  }));
  scene.add(sky);
  const yard = new T.Group();
  scene.add(yard);
  const {boxes:yardBoxes}=createYard(yard);
  const boxes=[];
  const lawn=createLawn(scene,grid);
  const regions={yard};
  let hills,region,journey;
  function changeSite(site){
    if(hills){
      hills.traverse(o=>{if(o.isMesh){o.geometry.dispose();o.material.dispose()}});
      scene.remove(hills);
    }
    hills=createHorizon(scene,site);
    journey=route(site.lat,site.lon,site.height);
    region=journey.start>=3000 || Math.abs(site.lat)>68 ? 'highland' :
      journey.start<0?'valley':'yard';
    if(!regions[region]){
      regions[region]=region==='highland'?createHighland(scene,site):createValley(scene,site);
    }
    for(const [name,obj] of Object.entries(regions))obj.visible=name===region;
    lawn.surface(region);
    lawn.refresh();
    renderer.shadowMap.needsUpdate=true;
  }
  changeSite(site);
  const hands=createHands(camera);
  function place(object,x,z,angle=0){
    object.position.set(x,0,z);
    object.rotation.y=angle;
    scene.add(object);
    return object;
  }
  const bench=place(makeBench(),-3.65,-2.82);
  const pack=place(makePack(),-3.53,-2.85,.14);
  pack.position.y=.907;
  boxes.push({minX:-4.55,maxX:-2.75,minZ:-3.2,maxZ:-2.5});
  const trays=[];
  for(let i=0;i<4;i++){
    const chunk=new T.Mesh(new T.DodecahedronGeometry(.046,0),new T.MeshStandardMaterial({
      color:[0xf3e9dc,0xd46c3f,0x40bdb4,0xffc034][i],roughness:.44,metalness:.28
    }));
    chunk.position.set(-4.14+i*.107,.953,-2.545);
    chunk.rotation.set(.23,i*1.76,.32);
    chunk.visible=false;
    scene.add(chunk);
    trays.push(chunk);
  }
  function showTools(g){
    trays.forEach((obj,i)=>obj.visible=g.delivered[i+1]>0);
    pack.scale.setScalar(1+g.packLevel*.035);
    renderer.shadowMap.needsUpdate=true;
  }
  const debris=[];
  const clod=new T.DodecahedronGeometry(.027,0);
  for(let i=0;i<50;i++){
    const mesh=new T.Mesh(clod,new T.MeshStandardMaterial({color:[0x59351e,0x93654a,0xb88e5f,0x795037][i%4]}));
    scene.add(mesh);mesh.visible=false;
    debris.push({mesh,vel:new T.Vector3(),ttl:0});
  }
  let next=0;
  function scatter(target,level){
    for(let i=0;i<10+level*3;i++){
      const d=debris[next++%debris.length],o=d.mesh;
      o.visible=true;
      o.scale.setScalar(Math.random()*.93+.28);
      o.position.set(target.x,target.y+.04,target.z);
      d.vel.set((Math.random()-.5)*1.25,.55+Math.random()*1.44,(Math.random()-.5)*1.25);
      d.ttl=.5;
    }
  }
  function animate(dt){
    for(const d of debris)if(d.mesh.visible){
      const o=d.mesh;d.ttl-=dt;
      o.position.addScaledVector(d.vel,dt);d.vel.y-=9.8*dt;
      o.rotation.z+=dt*5;
      if(o.position.y < -grid.depth(o.position.x,o.position.z)||d.ttl<=0)o.visible=false;
    }
  }
  function blocked(x,z){
    if(Math.abs(x)>7.7||Math.abs(z)>8.7)return true;
    for(const b of boxes)if(x>b.minX-.21&&x<b.maxX+.21&&z>b.minZ-.21&&z<b.maxZ+.21)return true;
    if(yard.visible)for(const b of yardBoxes)if(x>b.minX-.21&&x<b.maxX+.21&&z>b.minZ-.21&&z<b.maxZ+.21)return true;
    return false;
  }
  return {camera,renderer,scene,size,changeSite,lamp,bench,hands,lawn,showTools,scatter,animate,blocked,
    get region(){return region},get journey(){return journey}};
}
