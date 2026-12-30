import * as T from 'three';

// A dry, eroded basin. Only the local relief is synthesized. The survey datum
// and the height of the playable surface are supplied by the site and lawn.
export function createValley(scene,site) {
  const group = new T.Group();
  group.name = 'Dry basin';
  scene.add(group);
  const tau = 2*Math.PI;
  let seed = 57293 + Math.round((site?.lat || 0)*100);
  const random = () => (seed = (Math.imul(seed,1664525)+1013904223)>>>0) / 4294967296;
  const smooth = T.MathUtils.smoothstep;
  const ink = new T.Color();
  const noise = (x,z) => {
    const i = Math.floor(x), j = Math.floor(z);
    const hash = (a,b) => {
      const h = Math.sin(a*137.5+b*312.8)*28471.85;
      return h - Math.floor(h);
    };
    const u=smooth(x-i,0,1),v=smooth(z-j,0,1);
    return (hash(i,j)*(1-u)+hash(i+1,j)*u)*(1-v)
      +(hash(i,j+1)*(1-u)+hash(i+1,j+1)*u)*v;
  };

  function relief(x,z) {
    const r=Math.hypot(x,z), a=Math.atan2(x,-z);
    const edge=Math.max(Math.abs(x)-9,Math.abs(z)-10);
    const wash = noise(.38*x,.38*z)*.34 + noise(1.7*x,1.7*z)*.065;
    const terrace = smooth(edge,-1.5,.3)*wash-.024;
    if(r<14) return terrace;
    const rib = noise(x*.35,z*.35)-.5, masses = noise(x*.083,z*.083);
    const gully = Math.abs(Math.sin(a*34+noise(x*.16,z*.16)*3.5));
    const ridge = .35+.65*smooth(Math.abs(Math.sin(a-.125)),0,.68);
    const foothills = smooth(r,14,21)*(masses+.5)*ridge*(1.7+rib*1.2);
    const d = r+rib*2.6+gully*1.3+Math.sin(8*a)*2.2;
    const face = smooth(d,17.8,22)*.32+smooth(d,22,23.3)*.22+
      smooth(d,24,25)*.17+smooth(d,26,28)*.29;
    const escarpment = face*(1-smooth(r,29,37))*(6+8*masses+rib*2.6)*ridge;
    const range = smooth(r,33,51)*(9+18*masses+4*rib+4*Math.sin(a*7));
    return terrace+foothills+escarpment+range;
  }

  function mesh(pos,colors,index,cast,flat) {
    const geo=new T.BufferGeometry();
    geo.setAttribute('position',new T.Float32BufferAttribute(pos,3));
    geo.setAttribute('color',new T.Float32BufferAttribute(colors,3));
    if(index) geo.setIndex(index);
    geo.computeVertexNormals();
    const obj=new T.Mesh(geo,new T.MeshStandardMaterial({
      vertexColors:true,roughness:1,flatShading:flat,side:T.DoubleSide
    }));
    obj.castShadow=cast; obj.receiveShadow=true;
    group.add(obj);
  }

  // A ring leaves the dig volume completely open at every excavation depth.
  const verts=[], colors=[], indices=[], columns=400, rows=76;
  for(let j=0;j<=rows;j++) {
    const r=j<60 ? 7+j*.42 : 32.2+(j-60)*2.4;
    for(let i=0;i<columns;i++) {
      const a=tau*(i+random()*.32)/columns;
      const x=Math.sin(a)*r,z=-Math.cos(a)*r,y=relief(x,z);
      const bed=y+.108*x+.065*z+noise(.19*x,.19*z)*.57;
      const band=Math.sin(bed*3.7)+.5*Math.cos(bed*7.6);
      ink.setHex(y<.46 ? 0xd2b489 : y<1.45 ? 0xbb8058 :
        band<-.86 ? 0x8a4f3d : band>.96 ? 0xd69a69 : 0xb76c4e);
      if(r>34)ink.lerp(new T.Color(0x736276),.60);
      ink.multiplyScalar(.71+.24*noise(x*.47,z*.47)+random()*.17);
      verts.push(x,y,z);
      colors.push(ink.r,ink.g,ink.b);
      if(j<rows){
        const k=j*columns+i,l=j*columns+(i+1)%columns;
        indices.push(k,l,k+columns,l,l+columns,k+columns);
      }
    }
  }
  mesh(verts,colors,indices,false,false);

  // Angular scree, bleached chunks and sage clumps share one draw call.
  const pos=[],rgb=[];
  const small=new T.IcosahedronGeometry(1,0), large=new T.IcosahedronGeometry(1,1);
  const rocks=[0x96705a,0xa57353,0x744938,0x70594d,0xcea781,0xbdb095];
  function stone(x,y,z,size,shrub=false) {
    const points=(size>.28 ? large : small).attributes.position;
    const phase=random()*tau,c=Math.cos(phase),s=Math.sin(phase);
    const h=size*(.36+.51*random()),w=size*(.47+.53*random());
    ink.setHex(shrub ? (random()<.5 ? 0x8a8844 : 0x686d38) :
      rocks[Math.floor(random()*rocks.length)]);
    for(let k=0;k<points.count;k++){
      const u=points.getX(k),v=points.getY(k),b=points.getZ(k);
      const dist=1+.145*Math.sin(7*u+4*b+9*v+phase);
      const level=shrub ? v : Math.min(.79,v+.14*u+.08*b);
      pos.push(x+(c*u*size+s*b*w)*dist,y+h*level*dist,z+(c*b*w-s*u*size)*dist);
      const shade=(.79+.28*v)*(.83+random()*.29);
      rgb.push(ink.r*shade,ink.g*shade,ink.b*shade);
    }
  }
  function scrub(x,y,z,size) {
    for(let k=0;k<6;k++){
      const a=random()*tau;
      stone(x+Math.cos(a)*size*.49,y+size*.37,z+Math.sin(a)*size*.49,size*.54,true);
    }
    for(let k=0;k<88;k++){
      const a=random()*tau,u=random()*size*1.23,c=Math.cos(a),s=Math.sin(a);
      const h=size*(.44+random()*.62)-u*.34;
      const dx=x+u*c,dz=z+u*s;
      pos.push(x+u*c*.36,y,z+u*s*.36,dx,y+h,dz,dx+.04*s,y+h*.8,dz-.04*c);
      ink.setHex(random()<.35 ? 0xe0b768 : 0x888942);
      for(const t of [.33,1,.8])rgb.push(ink.r*t,ink.g*t,ink.b*t);
    }
  }
  for(let i=0;i<1040;i++){
    const x=random()*19-9.5,z=random()*21-10.5;
    if(Math.max(Math.abs(x),Math.abs(z))<1.85)continue;
    stone(x,0,z,.011+.046*random()**3);
  }
  for(let i=0;i<107;i++){
    const a=random()*tau, r=8.7+random()*9.3;
    const x=Math.sin(a)*r,z=Math.cos(a)*r;
    if(Math.abs(x)<8.3 && Math.abs(z)<9.2)continue;
    const y=relief(x,z);
    if(i%3===0) scrub(x,y,z,.24+.44*random());
    else stone(x,y,z,.24+random()**2*1.49);
    for(let j=0;j<6;j++){
      const px=x+random()*2-1,pz=z+random()*2-1;
      stone(px,relief(px,pz),pz,.06+random()*.23);
    }
  }
  small.dispose();large.dispose();
  mesh(pos,rgb,null,true,true);
  return group;
}
