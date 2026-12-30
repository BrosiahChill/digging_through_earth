import * as T from 'three';
import {elevation} from './elevation.js';

const tau=Math.PI*2;
const smooth=T.MathUtils.smoothstep;
const vec=(x,y,z)=>new T.Vector3(x,y,z);

// Scenic foreground for the high camp. These nearby crags and snowdrifts
// are procedural, separate from the regional elevation mesh and dig grid.
export function createHighland(scene,site){
  const group=new T.Group();
  group.name='Alpine camp';
  const altitude=site.height ?? elevation(site.lat,site.lon);
  const snowiness=Math.max(smooth(altitude,3000,4600),smooth(Math.abs(site.lat),58,72));
  let seed=(Math.round(site.lat*1000)*73856093 ^ Math.round(site.lon*1000)*19349663)>>>0;
  const random=()=>((seed=Math.imul(1664525,seed)+1013904223>>>0)/4294967296);
  const table=Float32Array.from({length:16384},()=>random()*2-1);
  const hash=(x,z)=>table[(x&127)+128*(z&127)];
  function noise(x,z){
    const i=Math.floor(x),j=Math.floor(z);
    const u=smooth(x-i,0,1),v=smooth(z-j,0,1);
    return (hash(i,j)*(1-u)+hash(i+1,j)*u)*(1-v)
      +(hash(i,j+1)*(1-u)+hash(i+1,j+1)*u)*v;
  }

  const peaks=[];
  for(let i=0;i<17;i++){
    const a=tau*(i+random()*.46)/17-.21;
    const r=i%2 ? 31+random()*6 : 45+random()*7;
    peaks.push([Math.sin(a)*r,-Math.cos(a)*r,
      r*(i===0?.365:.145+random()*.21),.53+random()*.31]);
  }
  function terrain(x,z){
    const edge=Math.max(Math.abs(x)-8,Math.abs(z)-9);
    const rim=smooth(edge,-.18,.59);
    const coarse=noise(x*.23,z*.23),cracks=noise(x*.71,z*.71);
    const grain=noise(x*2.8,z*2.8);
    const apron=.30+.14*coarse+.09*cracks+.058*grain;
    let ridge=0;
    if(edge>5){
      const wx=x+coarse*1.57,wz=z+noise(z*.23,x*.23)*1.94;
      for(const [px,pz,h,slope] of peaks){
        const a=wx-px,b=wz-pz;
        ridge=Math.max(ridge,h-Math.sqrt(a*a+b*b)*slope);
      }
    }
    const talus=1.2+.89*noise(x*.12,z*.12)+coarse*.46+cracks*.24+grain*.05;
    const face=ridge+(coarse*.7-1.2*Math.abs(cracks)+grain*.23)*smooth(ridge,0,6);
    return -.19*(1-rim)+rim*apron+smooth(edge,1,10)*(talus+face);
  }

  // Start just underneath the rectangular graded ground, then open out
  // into a circular mesh. More radial resolution near the rope line.
  const sectors=320, rings=65, positions=[], indices=[], colors=[];
  for(let i=0;i<=rings;i++){
    const t=i/rings;
    for(let j=0;j<sectors;j++){
      const a=(j+(i%2)*.45)*tau/sectors;
      const sn=Math.sin(a),cs=Math.cos(a);
      const inner=1/Math.max(Math.abs(sn)/7.74,Math.abs(cs)/8.74);
      const radius=inner+(78-inner)*t**1.49;
      const x=sn*radius,z=-cs*radius;
      positions.push(x,terrain(x,z),z);
      if(i<rings){
        const k=i*sectors+j,next=i*sectors+(j+1)%sectors;
        indices.push(k,next,k+sectors,next,next+sectors,k+sectors);
      }
    }
  }
  const geometry=new T.BufferGeometry();
  geometry.setAttribute('position',new T.Float32BufferAttribute(positions,3));
  geometry.setIndex(indices);
  geometry.computeVertexNormals();
  const normal=new T.Vector3(),sun=vec(-7,10,5).normalize();
  const frost=new T.Color(0xf1f8ff),rock=new T.Color(0x545861);
  const haze=new T.Color(0xc0d1dc),tint=new T.Color();
  for(let i=0;i<positions.length;i+=3){
    const x=positions[i],y=positions[i+1],z=positions[i+2];
    const d=Math.hypot(x,z);
    normal.fromBufferAttribute(geometry.attributes.normal,i/3);
    const cold=Math.max(snowiness,smooth(y,3,10));
    const snow=smooth(normal.y+.12*noise(x*.8,z*.8)+.13*noise(x*.18,z*.18)+.08*normal.z,
      1.11-.35*cold,1.31-.39*cold);
    const light=Math.max(0,sun.dot(normal));
    tint.copy(rock).multiplyScalar(.8+.35*noise(x*2,y+z*3)).lerp(frost,snow);
    tint.multiplyScalar(.31+light*.89);
    tint.b+=.081*(1-light)*snow;
    tint.r+=.032*(1-snow);
    tint.lerp(haze,.045+smooth(d,14,85)*.56);
    colors.push(tint.r,tint.g,tint.b);
  }
  geometry.setAttribute('color',new T.Float32BufferAttribute(colors,3));
  const range=new T.Mesh(geometry,new T.MeshBasicMaterial({vertexColors:true,fog:false,toneMapped:false}));
  range.name='Snowfields and slate ridges';
  group.add(range);

  // Batch physical props into one shadow-casting mesh.
  const props=[],rgb=[];
  const p=new T.Vector3();
  function bake(geo,color){
    const attr=geo.attributes.position,idx=geo.index;
    tint.set(color);
    for(let i=0;i<(idx?idx.count:attr.count);i++){
      p.fromBufferAttribute(attr,idx?idx.getX(i):i);
      props.push(p.x,p.y,p.z);
      rgb.push(tint.r,tint.g,tint.b);
    }
    geo.dispose();
  }
  for(let i=0;i<255;i++){
    const a=random()*tau,sn=Math.sin(a),cs=Math.cos(a);
    const r=1/Math.max(Math.abs(sn)/8,Math.abs(cs)/9)+.47+random()**2*6;
    const x=r*sn,z=-r*cs;
    const h=.045+random()**3*.61;
    const stone=new T.DodecahedronGeometry(1)
      .scale(h*(.86+random()*.57),h*(.35+random()*.68),h*.87)
      .rotateX(random()*.56).rotateY(random()*tau).translate(x,terrain(x,z)-h*.23,z);
    bake(stone,new T.Color(0x615f5d).multiplyScalar(.56+random()*.95));
  }
  const posts=[];
  for(const [x0,z0,x1,z1] of [[-8,-9,8,-9],[8,-9,8,9],[8,9,-8,9],[-8,9,-8,-9]]){
    for(let index=0;index<5;index++){
      const x=x0+(x1-x0)*index/5,z=z0+(z1-z0)*index/5;
      posts.push(vec(x,.86,z));
      for(const [y,h,r,color] of [[.48,1.04,.034,0xae4f24],[.76,.078,.036,0xfdf1c9],
        [.93,.073,.036,0xfdf1c9],[1,.042,.043,0x202c36]]){
        bake(new T.CylinderGeometry(r,r,h,8).translate(x,y,z),color);
      }
    }
  }
  for(let i=0;i<posts.length;i++){
    const a=posts[i],b=posts[(i+1)%posts.length];
    const mid=a.clone().lerp(b,.5);
    mid.y-=.18;
    const rope=new T.QuadraticBezierCurve3(a,mid,b);
    bake(new T.TubeGeometry(rope,9,.012,5),0xd7882e);
  }
  const details=new T.BufferGeometry();
  details.setAttribute('position',new T.Float32BufferAttribute(props,3));
  details.setAttribute('color',new T.Float32BufferAttribute(rgb,3));
  details.computeVertexNormals();
  const mesh=new T.Mesh(details,new T.MeshLambertMaterial({vertexColors:true}));
  mesh.name='Camp rope and boulders';
  mesh.castShadow=mesh.receiveShadow=true;
  group.add(mesh);
  scene.add(group);
  return group;
}
