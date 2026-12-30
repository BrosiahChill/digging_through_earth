import * as T from 'three';
import { SIDE, HALF, CELL, AREA, MATERIALS } from './survey.js';

function random(seed) {
  return () => (seed = Math.imul(seed, 1664525) + 1013904223 >>> 0) / 4294967296;
}
function lawnTexture() {
  const rand=random(63);
  const c=document.createElement('canvas');
  c.width=c.height=768;
  const ctx=c.getContext('2d');
  ctx.fillStyle='#7d9045';ctx.fillRect(0,0,768,768);
  for(const [size,alpha] of [[8,.18],[24,.15],[80,.19],[250,.21],[768,.21]]){
    const tile=document.createElement('canvas');
    tile.width=tile.height=size;
    const p=tile.getContext('2d'), data=p.createImageData(size,size);
    for(let i=0;i<data.data.length;i+=4){
      const f=rand();
      data.data.set([45+150*f,62+135*f,22+66*f,255],i);
    }
    p.putImageData(data,0,0);ctx.globalAlpha=alpha;
    ctx.drawImage(tile,0,0,768,768);
  }
  for(let i=0;i<72000;i++){
    const x=rand()*768,y=rand()*768,a=rand()*6.28,b=3+rand()*13;
    ctx.strokeStyle=rand()>.45?'#303920':rand()>.12?'#c6d972':'#d6b685';
    ctx.lineWidth=rand()*1.7+.25;
    ctx.beginPath();ctx.moveTo(x,y);ctx.lineTo(x+b*Math.cos(a),y+b*Math.sin(a));ctx.stroke();
  }
  const texture=new T.CanvasTexture(c);
  texture.colorSpace=T.SRGBColorSpace;
  texture.wrapS=texture.wrapT=T.RepeatWrapping;texture.anisotropy=4;
  return texture;
}

function gravelTexture(snow) {
  const rand=random(101);
  const c=document.createElement('canvas');
  c.width=c.height=512;
  const ctx=c.getContext('2d');
  ctx.fillStyle=snow?'#c8d2db':'#c09971';
  ctx.fillRect(0,0,512,512);
  for(const n of [12,56,170,512]){
    const layer=document.createElement('canvas');
    layer.width=layer.height=n;
    const pen=layer.getContext('2d'),pixels=pen.createImageData(n,n);
    for(let i=0;i<pixels.data.length;i+=4){
      const f=rand()**.56;
      pixels.data.set(snow?[52+195*f,67+188*f,84+171*f,255]:[84+162*f,61+147*f,41+111*f,255],i);
    }
    pen.putImageData(pixels,0,0);ctx.globalAlpha=n===512?.45:.25;
    ctx.drawImage(layer,0,0,512,512);
  }
  for(let i=0;i<1950;i++){
    const x=rand()*512,y=rand()*512,r=.2+rand()**4*2.3;
    ctx.globalAlpha=rand()*(snow?.43:.63);
    ctx.fillStyle=snow?'#263543':'#62432b';
    ctx.beginPath();ctx.ellipse(x+r*.4,y+r*.5,r,r*.76,0,0,Math.PI*2);ctx.fill();
    ctx.fillStyle=rand()<.5?'#ada094':'#ebe4d4';
    ctx.beginPath();ctx.ellipse(x,y,r,r*.72,0,0,Math.PI*2);ctx.fill();
  }
  const texture=new T.CanvasTexture(c);
  texture.colorSpace=T.SRGBColorSpace;
  texture.wrapS=texture.wrapT=T.RepeatWrapping;texture.anisotropy=4;
  return texture;
}

// A tileable material atlas. Channels carry fine roughness, broad soil
// variation, root fibres and embedded pebbles. All distances below are in
// texture pixels, about 2 mm each in the field.
function cutTexture(){
  const rand=random(416), n=512;
  const pixels=new Uint8ClampedArray(n*n*4);
  const index=(x,y)=>4*((x&(n-1))+n*(y&(n-1)));
  const smooth=t=>t*t*(3-2*t);
  function octave(cells){
    const values=Float32Array.from({length:cells*cells},()=>rand()-.5);
    const get=(x,y)=>values[(x%cells)+(y%cells)*cells];
    return (x,y)=>{
      x*=cells/n; y*=cells/n;
      const i=Math.floor(x),j=Math.floor(y),u=smooth(x-i),v=smooth(y-j);
      return (get(i,j)*(1-u)+get(i+1,j)*u)*(1-v)+(get(i,j+1)*(1-u)+get(i+1,j+1)*u)*v;
    };
  }
  const large=octave(4),small=octave(16),clumps=octave(64),grit=octave(128);
  for(let y=0;y<n;y++)for(let x=0;x<n;x++){
    const k=index(x,y);
    const c=clumps(x,y);
    pixels[k]=128+92*c+83*grit(x,y)+132*(rand()-.5);
    pixels[k+1]=128+126*large(x,y)+108*small(x,y)+45*c;
  }
  // Tapering roots branch toward the bottom of the topsoil. Wrap their
  // horizontal coordinates so that branches cross material tile boundaries.
  function root(x,y,length,angle,width){
    const bend=angle;
    for(let i=0;i<length;i++){
      const r=width*(1-i/length);
      for(let j=Math.floor(y-r);j<=Math.ceil(y+r);j++){
        for(let k=Math.floor(x-r);k<=Math.ceil(x+r);k++){
          const offset=index(k,j)+2;
          pixels[offset]=Math.max(pixels[offset],Math.min(1,r)*(r+.64-Math.hypot(x-k,y-j))*255);
        }
      }
      angle=angle*.946+bend*.054+(rand()-.5)*.45;
      x+=Math.sin(angle);y+=Math.cos(angle);
      if(r>1 && rand()<.06)root(x,y,length*.34,angle+(rand()>.5?.88:-.88),r*.54);
    }
  }
  for(let i=0;i<50;i++)root(n*rand(),0,18+rand()**2*146,rand()-.5,.89+rand()**2*1.94);
  for(let p=0;p<1420;p++){
    const cx=rand()*n,cy=rand()*n,r=1+rand()**4*9;
    const a=rand()*Math.PI,u=Math.sin(a),v=Math.cos(a),shape=.45+rand()*.52;
    const shade=75+rand()*138;
    for(let x=Math.floor(cx-r*1.27);x<=cx+r*1.27;x++)for(let y=Math.floor(cy-r*1.27);y<=cy+r*1.27;y++){
      const dx=(x-cx)/r,dy=(y-cy)/r;
      const distance=Math.hypot(dx*u+dy*v,(dx*v-dy*u)/shape)+rand()*.09;
      if(distance>1.21)continue;
      const k=index(x,y);
      if(distance>1){
        pixels[k]*=.56;
      }else{
        pixels[k]=shade+rand()*24-43*dy-31*dx;
        pixels[k+3]=Math.min(1,(1-distance)*5)*255;
      }
    }
  }
  const texture=new T.DataTexture(new Uint8Array(pixels.buffer),n,n,T.RGBAFormat);
  texture.wrapS=texture.wrapT=T.RepeatWrapping;
  texture.magFilter=T.LinearFilter;texture.minFilter=T.LinearMipmapLinearFilter;
  texture.generateMipmaps=true;texture.anisotropy=2;texture.needsUpdate=true;
  return texture;
}

// Keep the dirt fixed in world space as the shovel changes the surface. Each
// wall samples the two axes crossing it, with an XZ projection for the floor.
const cutVaryings=`
  varying vec3 fieldPoint;
  varying vec3 fieldNormal;
`;
const cutFunctions=`
  uniform sampler2D cutMap;
  uniform float fieldSurface;
  vec4 soilProjection(vec3 p,vec3 weight){
    return texture2D(cutMap,vec2(p.z+.37,-p.y))*weight.x
         + texture2D(cutMap,p.xz+vec2(.23,.16))*weight.y
         + texture2D(cutMap,vec2(p.x,-p.y))*weight.z;
  }
  vec3 grainHash(vec3 p){
    p=fract(p*vec3(.1031,.103,.0973));
    p+=dot(p,p.yxz+33.33);
    return fract((p.xxy+p.yxx)*p.zyx);
  }
`;
const cutColor=`
  float soilDepth=max(0.,-fieldPoint.y);
  float soilHeight=0., mineral=0., soilCover=0.;
  if(soilDepth>0. || fieldNormal.y<.999){
    vec3 w=fieldNormal*fieldNormal;
    w*=w;
    w/=max(.00001,w.x+w.y+w.z);
    vec4 details=soilProjection(fieldPoint*.87,w);
    vec4 grit=soilProjection(fieldPoint*2.37+vec3(.41,0.,.68),w);
    float coarse=details.g-.5;
    float grains=details.r*.65+grit.r*.35;
    float layerDepth=soilDepth+coarse*.116+(grit.g-.5)*.033
        +.027*sin(fieldPoint.x*3.6+fieldPoint.z*2.63+soilDepth*5.);
    vec3 humus=fieldSurface<.5 ? vec3(.104,.046,.021)
             : fieldSurface<1.5 ? vec3(.32,.19,.092) : vec3(.125,.108,.092);
    vec3 matrixColor=mix(humus,vec3(.288,.102,.046),smoothstep(.219,.274,layerDepth));
    matrixColor=mix(matrixColor,vec3(.267,.166,.096),smoothstep(.942,1.035,layerDepth));
    matrixColor=mix(matrixColor,vec3(.431,.297,.161),smoothstep(2.926,3.06,layerDepth));
    matrixColor=mix(matrixColor,vec3(.218,.178,.156),smoothstep(4.912,5.09,layerDepth));
    float bedding=.5+.5*sin(layerDepth*62.+3.7*coarse);
    matrixColor*=.91+.16*bedding+.49*coarse;
    float stones=mix(grit.a*.65,max(details.a,grit.a*.4),smoothstep(.45,3.,layerDepth));
    matrixColor=mix(matrixColor,vec3(.234,.192,.15)+grit.g*.116,stones*.82);
    matrixColor*=max(.23,.11+grains*1.78);
    float roots=fieldSurface<.5 ? details.b*(1.-smoothstep(.162,.39,soilDepth)) : 0.;
    matrixColor=mix(matrixColor,vec3(.422,.227,.096)*(.5+grains),roots);

    // Scattered 3D mineral inclusions. A cut through a vein exposes a
    // changing cross section, even if the next scoop is at the same XZ.
    vec3 samplePoint=fieldPoint*6.8+vec3(.55,.13,.69);
    vec3 oreId=grainHash(floor(samplePoint)+vec3(5.,13.,3.));
    float kind=fract(dot(oreId,vec3(7.,13.,19.)));
    vec3 q=fract(samplePoint)-(.235+.53*oreId);
    q.y+=.31*q.x;
    vec3 facets=abs(q)*vec3(1.08,1.27,1.04);
    float size=.098+.12*oreId.y;
    float face=max(max(facets.x,max(facets.y,facets.z)),dot(facets,vec3(.664)))/size;
    float exposed=smoothstep(.11,.31,soilDepth)*step(.72,fract(dot(oreId,vec3(31.,12.,4.))));
    mineral=(1.-smoothstep(.86,1.,face))*exposed;
    vec3 mineralColor=kind<.42 ? vec3(.75,.71,.63) :
                      kind<.73 ? vec3(.67,.231,.067) : vec3(.033,.369,.343);
    if(kind>.917 && soilDepth>3.)mineralColor=vec3(.97,.565,.049);
    float gleam=step(facets.x+facets.z,facets.y*1.86)*step(0.,q.y);
    mineralColor*=.82+.48*gleam+.24*step(facets.x,facets.z);
    matrixColor*=1.-.44*exposed*(1.-smoothstep(1.,1.25,face));
    matrixColor=mix(matrixColor,mineralColor,mineral);

    // Preserve torn patches of turf along the lip of the excavation.
    float edge=soilDepth+.014*coarse+.012*(grains-.55);
    soilCover=smoothstep(.0002,.011,edge)*
        clamp(soilDepth*1000.+1.2*(1.-fieldNormal.y),0.,1.);
    diffuseColor.rgb=mix(diffuseColor.rgb,matrixColor,soilCover);
    soilHeight=soilCover*(.0032*grains+.003*stones+.002*roots+.005*mineral);
  }
`;

function cutMaterial(surface){
  const soil=surface.clone();
  const cutMap={value:cutTexture()},fieldSurface={value:0};
  soil.onBeforeCompile=s=>{
    Object.assign(s.uniforms,{cutMap,fieldSurface});
    s.vertexShader=cutVaryings+s.vertexShader.replace('#include <begin_vertex>',
      '#include <begin_vertex>\n fieldPoint=position; fieldNormal=normal;');
    s.fragmentShader=cutVaryings+cutFunctions+s.fragmentShader
      .replace('#include <map_fragment>','#include <map_fragment>\n'+cutColor)
      .replace('#include <normal_fragment_maps>',`
        #include <normal_fragment_maps>
        // Limit bump strength at grazing angles to keep the cut silhouette
        // stable and let the player's lamp reveal gravel and root detail.
        vec3 along=dFdx(-vViewPosition), across=dFdy(-vViewPosition);
        vec3 soilGrad=dFdx(soilHeight)*cross(across,normal)+dFdy(soilHeight)*cross(normal,along);
        float footprint=max(1e-10,abs(dot(along,cross(across,normal))));
        normal=normalize(normal-soilGrad/max(footprint,length(soilGrad)*1.52));
        roughnessFactor=mix(roughnessFactor,.36,mineral);
      `)
      .replace('#include <aomap_fragment>',`
        #include <aomap_fragment>
        reflectedLight.indirectDiffuse*=.33+.67*exp(-1.67*soilDepth);
      `);
  };
  return {soil,fieldSurface};
}

function addGround(scene,mat,x,z,w,h,dynamic=false){
  const segments=dynamic?SIDE-1:1;
  const geo=new T.PlaneGeometry(w,h,segments,segments).rotateX(-Math.PI/2);
  geo.translate(x,0,z);
  const p=geo.attributes.position,uv=geo.attributes.uv;
  for(let i=0;i<p.count;i++){
    p.setY(i,0);
    uv.setXY(i,p.getX(i)/2,p.getZ(i)/2);
  }
  const m=new T.Mesh(geo,mat);m.receiveShadow=true;scene.add(m);
  return m;
}

function lawnBlades(scene){
  const rand=random(991),pos=[],rgb=[],sites=[];
  const color=new T.Color();
  for(let i=0;i<52000;i++){
    const x=rand()*16-8,z=rand()*18-9;
    if(x>4 || (x< -2 && z< -3.55)) continue;
    const l=.022+rand()**2*.063;
    color.setHSL(.185+.068*rand(),.36+rand()*.22,.26+rand()*.22);
    if(Math.abs(x)<1.8 && Math.abs(z)<1.8)sites.push({x,z,start:pos.length,l});
    for(let j=0;j<3;j++){
      const a=rand()*Math.PI*2,c=Math.cos(a),s=Math.sin(a),r=.003+rand()*.005;
      pos.push(x-c*r,-.001,z-s*r,x+c*r,-.001,z+s*r,x+s*l*.4,l,z-c*l*.4);
      for(const f of [.5,.6,1.25])rgb.push(color.r*f,color.g*f,color.b*f);
    }
  }
  const g=new T.BufferGeometry();
  const p=new T.Float32BufferAttribute(pos,3);
  g.setAttribute('position',p);
  g.setAttribute('color',new T.Float32BufferAttribute(rgb,3));
  g.computeVertexNormals();
  const m=new T.Mesh(g,new T.MeshLambertMaterial({vertexColors:true,side:T.DoubleSide}));
  m.receiveShadow=true;scene.add(m);
  return { mesh:m, trim(grid){
    for(const {x,z,start,l} of sites){
      const gone=grid.depth(x,z)>0;
      for(let j=start;j<start+27;j+=9){
        p.array[j+1]=p.array[j+4]=gone?-9:-.001;
        p.array[j+7]=gone?-9:l;
      }
    }
    p.needsUpdate=true;
  }};
}

export function createLawn(scene,grid){
  const lawn=new T.MeshStandardMaterial({map:lawnTexture(),roughness:1});
  const {soil,fieldSurface}=cutMaterial(lawn);
  const m=HALF*CELL;
  const field=addGround(scene,soil,0,0,2*m,2*m,true);
  field.castShadow=true;
  for(const sign of [-1,1]){
    addGround(scene,lawn,sign*(9+m)/2,0,9-m,20);
    addGround(scene,lawn,0,sign*(10+m)/2,2*m,10-m);
  }
  const blades=lawnBlades(scene);
  const textures={yard:lawn.map};
  function surface(type){
    fieldSurface.value=type==="yard"?0:type==="valley"?1:2;
    blades.mesh.visible=type==='yard';
    textures[type]??=gravelTexture(type==='highland');
    soil.map=lawn.map=textures[type];
  }
  const peg=new T.BoxGeometry(.04,.29,.04);
  const wood=new T.MeshStandardMaterial({color:0xb78853}),flag=new T.MeshStandardMaterial({color:0xff841b});
  const trace=new T.LineBasicMaterial({color:0xffbe52});
  const corners=[];
  for(const [x,z] of [[-1,-1],[1,-1],[1,1],[-1,1]]){
    const post=new T.Mesh(peg,wood);post.position.set(x*AREA,.125,z*AREA);
    post.castShadow=true;scene.add(post);
    const marker=new T.Mesh(peg,flag);marker.scale.set(1.1,.24,1.1);
    marker.position.copy(post.position).y=.25;scene.add(marker);
    corners.push(new T.Vector3(x*AREA,.105,z*AREA));
  }
  scene.add(new T.LineLoop(new T.BufferGeometry().setFromPoints(corners),trace));
  const pos=field.geometry.attributes.position;
  // Tiny faceted stones protrude from exposed seams. Keep their orientation
  // fixed by column so a new scoop only changes the disturbed patch.
  const chips=new T.InstancedMesh(new T.IcosahedronGeometry(1,0),
    new T.MeshStandardMaterial({roughness:.47,metalness:.16,flatShading:true}),pos.count);
  const stone=new T.Object3D(),colors=MATERIALS.map(m=>new T.Color(m.color));
  chips.frustumCulled=false;chips.visible=false;chips.receiveShadow=true;
  scene.add(chips);
  function refresh(){
    let n=0;
    for(let i=0;i<pos.count;i++){
      pos.setY(i,-grid.depths[i]/1000);
      const kind=grid.exposed(i);
      if(!kind)continue;
      const hash=Math.imul(i+13,0x9e3779b1)>>>0;
      if(hash%5<2)continue;
      const r=.009+.012*((hash>>>12)&255)/255;
      stone.position.set(pos.getX(i),pos.getY(i),pos.getZ(i));
      stone.rotation.set((hash&31)*.2,((hash>>>5)&31)*.2,((hash>>>20)&31)*.2);
      stone.scale.set(r*.82,r*1.27,r);
      stone.updateMatrix();
      chips.setMatrixAt(n,stone.matrix);chips.setColorAt(n++,colors[kind]);
    }
    chips.count=n;chips.visible=n>0;
    if(n){chips.instanceMatrix.needsUpdate=true;chips.instanceColor.needsUpdate=true}
    pos.needsUpdate=true;field.geometry.computeVertexNormals();
    field.geometry.computeBoundingSphere();
    if(blades.mesh.visible)blades.trim(grid);
  }
  if(grid.deepest>0)refresh();
  const ring=new T.Mesh(new T.RingGeometry(.975,1,64),new T.MeshBasicMaterial({
    color:0xffdf95,transparent:true,opacity:.8,side:T.DoubleSide,depthTest:false,depthWrite:false
  }));
  ring.renderOrder=4;
  ring.rotation.x=-Math.PI/2;ring.visible=false;scene.add(ring);
  return {refresh,ring,surface};
}
