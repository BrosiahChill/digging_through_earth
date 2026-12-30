import * as THREE from 'three';

const V = THREE.Vector3;
const TAU = Math.PI * 2;

function seeded(seed) {
  return (a = 0, b = 1) => {
    seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0;
    return a + (b - a) * seed / 4294967296;
  };
}

// Small, reusable, locally painted textures. The grain runs up the long axis
// of a timber. The geometry builder chooses the orientation on each face.
function paint(size, draw) {
  const canvas = document.createElement('canvas');
  canvas.width = canvas.height = size;
  draw(canvas.getContext('2d'), size, seeded(8491));
  const texture = new THREE.CanvasTexture(canvas);
  texture.colorSpace = THREE.SRGBColorSpace;
  texture.wrapS = texture.wrapT = THREE.RepeatWrapping;
  texture.anisotropy = 4;
  return texture;
}

function grain(c, n, rand) {
  const data = c.createImageData(n, n);
  const knots = Array.from({length: 8}, () => [rand(10,n-10), rand(20,n-20), rand(.4,1)]);
  const stripes = Array.from({length:n}, () => rand(-11,10));
  for (let y=0; y<n; y++) {
    const drift = 1.8*Math.sin(y*TAU/n) + .8*Math.cos(4*y*TAU/n);
    for (let x=0; x<n; x++) {
      let u = x + drift*Math.cos(x*.09817);
      let dark = 0;
      for (const [kx, ky, strength] of knots) {
        const dx = x-kx, dy = (y-ky)*.48;
        const r2 = dx*dx+dy*dy;
        if (r2>1000) continue;
        const w = strength*(1-r2*.001)**3;
        u += dx*w*2;
        dark += w*(28 + 22*Math.sin(Math.sqrt(r2)*1.65)) + Math.max(0,75-2*r2);
      }
      const value = 225 + 8*Math.sin(u*.417) + 7*Math.sin(.9*u + Math.cos(u*.123)*6)
        + stripes[(Math.floor(u)+n)%n] - dark + rand(-12,12);
      const i = (y*n + x)*4;
      data.data[i] = value;
      data.data[i+1] = value;
      data.data[i+2] = value;
      data.data[i+3] = 255;
    }
  }
  c.putImageData(data,0,0);
}

function shingles(c, n, rand) {
  c.fillStyle='#666';
  c.fillRect(0,0,n,n);
  for (let y=0; y<16; y++) {
    for (let x=-1; x<8; x++) {
      const ox = (x + y%2*.5)*n/8, oy = y*n/16;
      const l = Math.floor(rand(69,83));
      c.fillStyle='hsl(30,3%,'+l+'%)';
      c.fillRect(ox,oy,n/8-1,n/16-3);
      c.fillStyle='rgba(30,30,30,.18)';
      c.fillRect(ox,oy,n/8-1,5);
      c.fillStyle='rgba(255,255,255,.38)';
      c.fillRect(ox,oy+n/16-4,n/8-1,1);
    }
  }
  for(let i=0; i<40000; i++) {
    c.fillStyle=rand()<.5?'rgba(0,0,0,.15)':'rgba(255,255,255,.4)';
    c.fillRect(rand(0,n),rand(0,n),1.5,1.5);
  }
}

function glass(c,n,rand) {
  const gradient=c.createLinearGradient(0,0,0,n);
  gradient.addColorStop(0,'#aac3cc');
  gradient.addColorStop(.6,'#7395a3');
  gradient.addColorStop(1,'#3d5257');
  c.fillStyle=gradient;
  c.fillRect(0,0,n,n);
  for (let i=0;i<260;i++) {
    const x=rand(-20,n+20);
    const y=n*(.55+Math.sin(x*.038)*.09)+rand(-8,80);
    c.fillStyle='rgba(34,49,45,.32)';
    c.beginPath();
    c.arc(x,y,rand(4,17),0,TAU);
    c.fill();
  }
  c.fillStyle='rgba(26,37,42,.33)';
  c.fillRect(0,0,n,n);
  c.fillStyle='rgba(243,238,215,.12)';
  c.fillRect(7,0,11,n);
}

// Each canopy card contains individual pointed leaves and a few branchlets.
// Gaps in the alpha mask let real sunlight fall through to the lawn.
function foliage(c,n,rand) {
  c.translate(n/2,n/2);
  c.scale(n/256,n/256);
  for (let i=0; i<15; i++) {
    const theta=i*2.4+rand(-.35,.35);
    c.save();
    c.rotate(theta);
    const length=rand(67,110);
    c.strokeStyle='#756143';
    c.lineWidth=1.8;
    c.beginPath();
    c.moveTo(0,0);
    c.lineTo(length,0);
    c.stroke();
    for (let j=0; j<22; j++) {
      c.save();
      c.translate(rand(4,length),rand(-15,15));
      c.rotate(rand(-1.8,1.8));
      const w=rand(12,26), h=w*rand(.24,.41);
      c.fillStyle='hsl('+rand(42,74)+','+rand(7,26)+'%,'+rand(58,98)+'%)';
      c.beginPath();
      c.moveTo(-w*.15,0);
      c.quadraticCurveTo(w*.3,h*1.4,w*.75,0);
      c.quadraticCurveTo(w*.3,-h*1.5,-w*.15,0);
      c.fill();
      c.restore();
    }
    c.restore();
  }
}

// Static scenery is baked once into a handful of indexed draw calls. Keep
// architecture separate from the distant backdrop for shadow performance.
class Batch {
  constructor(map = null, leaves = false, unlit = false) {
    const options = {map, vertexColors:true};
    if (leaves) Object.assign(options, {side:THREE.DoubleSide, alphaTest:.43, emissive:0x0c1005});
    this.material = unlit ? new THREE.MeshBasicMaterial(options) : new THREE.MeshLambertMaterial(options);
    this.positions=[];
    this.normals=[];
    this.colors=[];
    this.uvs=[];
    this.indices=[];
  }

  face(vertices, tint, u=1, v=1, dx=0, dy=0, normals=null) {
    const [a,b,c] = vertices;
    const normal=normals ? null : new V().subVectors(b,a).cross(new V().subVectors(c,a)).normalize();
    const color = tint.isColor ? tint : new THREE.Color(tint);
    const base=this.positions.length/3;
    for(let i=0; i<vertices.length; i++) {
      const p=vertices[i];
      const n=normals ? normals[i] : normal;
      this.positions.push(p.x,p.y,p.z);
      this.normals.push(n.x,n.y,n.z);
      this.uvs.push(dx+(i===1||i===2?u:0),dy+(i>=2?v:0));
      // A little contact darkening at the foot of walls, pots and fences.
      const shade=.69+.31*THREE.MathUtils.smoothstep(p.y,0,.64);
      this.colors.push(color.r*shade,color.g*shade,color.b*shade);
    }
    this.indices.push(base,base+1,base+2);
    if(vertices.length===4) this.indices.push(base,base+2,base+3);
  }

  addTo(group, name, shadows=true) {
    if(!this.positions.length) return;
    const geometry=new THREE.BufferGeometry();
    geometry.setAttribute('position',new THREE.Float32BufferAttribute(this.positions,3));
    geometry.setAttribute('normal',new THREE.Float32BufferAttribute(this.normals,3));
    geometry.setAttribute('color',new THREE.Float32BufferAttribute(this.colors,3));
    geometry.setAttribute('uv',new THREE.Float32BufferAttribute(this.uvs,2));
    geometry.setIndex(this.indices);
    const mesh=new THREE.Mesh(geometry,this.material);
    mesh.name=name;
    mesh.receiveShadow=shadows;
    mesh.castShadow=shadows;
    group.add(mesh);
  }
}

export function createYard(scene) {
  const group=new THREE.Group();
  group.name='Backyard scenery';
  const boxes=[];
  const block=(minX,maxX,minZ,maxZ)=>boxes.push({minX,maxX,minZ,maxZ});
  const rand=seeded(5719);
  const choose=items=>items[Math.floor(rand(0,items.length))];
  const variation=(color,amount=.12)=>new THREE.Color(color).multiplyScalar(rand(1-amount,1+amount));
  const flat=new Batch();
  const wood=new Batch(paint(512,grain));
  const roof=new Batch(paint(512,shingles));
  const pane=new Batch(paint(128,glass),false,true);
  const leaves=new Batch(paint(256,foliage),true);
  const skyline=new Batch();
  const trim=0xe6ded0, iron=0x343836, charcoal=0x424548;

  // Construction coordinates are in meters. Local +Z points out of the
  // building so details can be placed relative to any facade.
  function frame(x0,y0,z0,yaw=0) {
    const cs=Math.cos(yaw), sn=Math.sin(yaw);
    const point=(x,y,z)=>new V(x0+x*cs+z*sn,y+y0,z0+z*cs-x*sn);
    function box(x,y,z,w,h,d,tint,batch=flat,angle=0) {
      const center=point(x,y,z), co=Math.cos(angle), si=Math.sin(angle);
      const axes=[
        new V(cs*co,si,-sn*co).multiplyScalar(w*.5),
        new V(-cs*si,co,sn*si).multiplyScalar(h*.5),
        new V(sn,0,cs).multiplyScalar(d*.5),
      ];
      for(let i=0;i<3;i++) {
        let u=axes[(i+1)%3], v=axes[(i+2)%3];
        if(batch===wood && u.lengthSq()>v.lengthSq()) {
          [u,v]=[v.clone().negate(),u];
        }
        const textured=batch===wood||batch===roof;
        const su=batch===wood ? 2*u.length()/1.3 : batch===roof ? 2*u.length()/2.7 : 1;
        const sv=batch===wood ? 2*v.length()/2.5 : batch===roof ? 2*v.length()/2.7 : 1;
        const ou=textured?rand():0, ov=textured?rand():0;
        for(const sign of [-1,1]) {
          const p=center.clone().addScaledVector(axes[i],sign);
          batch.face([
            p.clone().addScaledVector(u,-sign).sub(v),p.clone().addScaledVector(u,sign).sub(v),
            p.clone().addScaledVector(u,sign).add(v),p.clone().addScaledVector(u,-sign).add(v),
          ],tint,su,sv,ou,ov);
        }
      }
    }
    return {point,box};
  }

  // A tapered pole, branch or pipe may connect any two points.
  function tube(a,b,r1,r2,tint,batch=flat,sides=9,caps=false) {
    const dir=b.clone().sub(a).normalize();
    const tangent=dir.clone().cross(Math.abs(dir.y)>.9?new V(0,0,1):new V(0,1,0)).normalize();
    const bitangent=dir.clone().cross(tangent);
    const length=a.distanceTo(b);
    let prev, start, end;
    for(let i=0;i<=sides;i++) {
      const angle=TAU*i/sides;
      const norm=tangent.clone().multiplyScalar(Math.cos(angle)).addScaledVector(bitangent,Math.sin(angle));
      const a1=a.clone().addScaledVector(norm,r1), b1=b.clone().addScaledVector(norm,r2);
      if(i) {
        batch.face([start,a1,b1,end],tint,r1*TAU/sides,length*.6,i*r1*TAU/sides,0,[prev,norm,norm,prev]);
        if(caps) {
          batch.face([a,a1,start],tint);
          batch.face([b,end,b1],tint);
        }
      }
      start=a1; end=b1; prev=norm;
    }
  }

  function fence(x,z,yaw,length) {
    const {box}=frame(x,0,z,yaw);
    const n=Math.round(length/.151), stride=length/n;
    // Overlapping shadow rail behind narrow gaps in the weatherboards.
    box(0,.8,-.032,length,1.65,.035,0x513b2b);
    for(let i=0;i<n;i++) {
      const h=rand(1.75,1.81);
      const face=variation(choose([0xb89774,0xbf976e,0xb38862,0xb4987b]),.12);
      box((i+.5)*stride-length*.5,h*.5-.025,rand(-.004,.004),stride-.005,h,.034,face,wood);
    }
    for(const h of [.35,1.37]) box(0,h,.048,length,.097,.054,0x997454,wood);
    for(let i=0; i<=length/2; i++) {
      const px=i*2-length*.5;
      box(px,.907,.058,.125,1.852,.13,0x9e7852,wood);
      box(px,1.847,.058,.157,.04,.165,0x604f42);
      for(const h of [.35,1.37]) box(px,h,.127,.027,.026,.012,0x53524c);
    }
  }
  fence(0,-9,0,16);
  fence(0,9,Math.PI,16);
  fence(-8,0,Math.PI/2,18);
  fence(8,0,-Math.PI/2,18);

  // Gable with a ridge cap, exposed fascia and projecting eaves.
  function pitchedRoof(f,width,depth,y,rise,wallColor,roofColor,fascia,over=.23,far=false) {
    const {box,point}=f;
    const half=width/2, pitch=Math.atan2(rise,half);
    const cap=far?skyline:flat, surface=far?skyline:roof;
    cap.face([point(-half,y,0),point(half,y,0),point(0,y+rise,0)],wallColor);
    cap.face([point(half,y,-depth),point(-half,y,-depth),point(0,y+rise,-depth)],wallColor);
    for(const side of [-1,1]) {
      const a=-side*pitch, span=half+over, h=y+rise*.5-rise*over/width;
      box(side*span*.5,h,-depth*.5,span/Math.cos(pitch),.105,depth+2*over,roofColor,surface,a);
      for (const z of [over+.01,-depth-over-.01]) {
        box(side*span*.5,h-.065,z,span/Math.cos(pitch)+.016,.167,.047,fascia,cap,a);
      }
      box(side*span,y-rise*over/half-.065,-depth*.5,.046,.16,depth+over*2,fascia,cap);
    }
    box(0,y+rise+.04,-depth*.5,.166,.064,depth+over*2+.032,roofColor,cap);
  }

  function windowFrame(f,x,y,w,h,z=0,paint=trim) {
    const {box}=f;
    box(x,y,z+.023,w+.12,h+.13,.07,0x3d3732);
    box(x,y,z+.063,w,h,.018,0xffffff,pane);
    for(const side of [-1,1]) {
      box(x+side*w/2,y,z+.09,.071,h+.08,.077,paint,wood);
      box(x,y+h*side/2,z+.09,w+.09,.064,.077,paint,wood);
    }
    box(x,y,z+.082,.038,h,.043,paint);
    box(x,y,z+.082,w,.031,.043,paint);
    box(x,y-h/2-.056,z+.119,w+.23,.067,.193,paint,wood);
  }

  function shed() {
    const f=frame(-3.9,0,-3.6);
    const {box,point}=f;
    block(-5.82,-1.98,-7.02,-3.55);
    box(0,.087,-1.7,3.91,.2,3.5,0x747269);
    box(0,1.206,-1.7,3.79,2.15,3.39,0x503e30);
    for(let i=0; i<30; i++) {
      const x=(i+.5)*3.8/30-1.9;
      const h=2.13+.89*(1-(Math.abs(x)+.06)/1.9);
      box(x,.16+h/2,.003,.121,h,.04,variation(0xb8794c),wood);
    }
    for(const side of [-1,1]) {
      for(let i=0;i<27;i++) {
        box(side*1.9,1.224,-(i+.5)*3.4/27,.043,2.13,.121,variation(0xae7749),wood);
      }
      box(side*1.89,1.186,.035,.121,2.29,.122,0xd1b89c,wood);
      box(side*1.923,.206,-1.7,.085,.124,3.46,0x805637,wood);
    }
    pitchedRoof(f,3.8,3.4,2.29,.91,0x765339,0x535b60,0xe0cfb4);
    box(0,2.272,.054,3.77,.113,.078,0xd1b89c,wood);
    box(-.6,1.14,.058,1.86,2.112,.065,0x292824);
    for(const side of [-1,1]) {
      const x=-.6+.43*side;
      for(let i=0;i<7;i++) box(x+(.5+i-3.5)*.12,1.14,.091,.116,1.962,.058,variation(0x406153),wood);
      for(const offset of [-.39,.39]) box(x+offset,1.141,.139,.089,1.96,.06,0x547160,wood);
      for(const y of [.215,1.14,2.054]) box(x,y,.146,.84,.103,.05,0x557564,wood);
      for(const y of [.677,1.598]) box(x,y,.136,1.045,.089,.064,0x4b6a59,wood,-side*.856);
      for(const y of [.34,1.952]) {
        box(x+side*.328,y,.175,.266,.051,.023,iron);
        box(x+side*.434,y,.178,.041,.13,.032,iron);
      }
      box(-.6+.92*side,1.132,.129,.112,2.14,.105,0xdcceb4,wood);
      box(-.6+.108*side,1.124,.189,.052,.183,.073,iron);
    }
    box(-.6,2.155,.132,1.96,.108,.108,0xdcceb4,wood);
    windowFrame(f,1.075,1.448,.89,.847,.031,0xe0d2b9);
    box(0,2.644,.064,.56,.297,.073,0x363228);
    for(let i=0;i<5;i++) box(0,2.513+i*.064,.114,.57,.028,.062,0x967455,wood);
    // Green enamel goose-neck lamp over the doors.
    tube(point(-.6,2.48,.051),point(-.6,2.48,.35),.023,.023,iron);
    tube(point(-.6,2.48,.35),point(-.6,2.401,.35),.023,.023,iron);
    tube(point(-.6,2.368,.35),point(-.6,2.433,.35),.145,.047,0x244536,flat,16,true);
    tube(point(-.6,2.327,.35),point(-.6,2.37,.35),.031,.043,0xffeabb,flat,12,true);
    // Rain barrel tucked against one side of the shed.
    const at=h=>point(-2.457,h,-.48);
    tube(at(0),at(.895),.308,.35,0x426758,flat,24,true);
    for(const y of [.119,.722,.878]) {
      const r=.322+y*.048;
      tube(at(y),at(y+.039),r,r,0x324c42,flat,24,true);
    }
    tube(at(.92),at(1.8),.046,.046,0x616661);
    tube(at(1.8),point(-2.123,2.14,-.48),.048,.048,0x606866);
    block(-6.75,-6,-4.48,-3.72);
  }
  shed();

  function house() {
    const f=frame(5.65,0,1.7,-Math.PI/2);
    const {box}=f;
    block(5.5,8,-3.02,6.42);
    block(4.06,5.71,.67,4.32);
    box(0,.295,-2.76,9.46,.61,5.59,0x87877d);
    box(0,1.919,-2.771,9.4,2.79,5.49,0xafac98);
    for(let i=0;i<21;i++) {
      const y=.56+i*.131;
      box(0,y,.012,9.402,.126,.058,variation(0xe4dfcb,.035),wood);
      for(const s of [-1,1]) box(4.705*s,y,-2.77,.056,.126,5.58,0xe2dcc6,wood);
    }
    for(const s of [-1,1]) box(s*4.677,1.914,.021,.103,2.8,.144,trim,wood);
    pitchedRoof(frame(8.407,0,6.4),5.514,9.4,3.276,1.95,0xd5cbb5,0x525256,trim,.41);
    box(0,3.13,.374,9.4,.101,.113,0x92958e);
    for (const x of [-3.114,3.73]) {
      windowFrame(f,x,1.907,1.12,1.434,.062);
      for(const side of [-1,1]) {
        const sx=x+side*.804;
        box(sx,1.906,.151,.32,1.55,.059,0x374c45,wood);
        for(let i=0;i<22;i++) box(sx,1.256+i*.062,.194,.267,.041,.037,0x475e57,wood);
      }
    }
    windowFrame(f,-1.28,1.907,.89,1.434,.058);
    box(.86,1.586,.069,1.19,2.278,.089,trim,wood);
    box(.86,1.565,.13,1.036,2.2,.077,0x3c5148,wood);
    windowFrame(f,.86,1.966,.722,.932,.131);
    for(const x of [.646,1.072]) box(x,.98,.169,.351,.676,.045,0x53665a,wood);
    box(1.268,1.467,.229,.091,.14,.076,0xb78f58);
    // Porch with exposed timber floorboards and a shallow metal awning.
    for(let i=0;i<10;i++) box(.8,.452,.129+.112*i,3.541,.093,.107,variation(0xae916d),wood);
    box(.8,.213,.609,3.541,.417,1.116,0x70624f,wood);
    for(let i=0;i<2;i++) box(.8,.16-.076*i,1.253+.207*i,1.633,.30-.144*i,.214,0xbca58b,wood);
    for(const x of [-.849,2.448]) {
      box(x,1.637,1.087,.15,2.361,.15,trim,wood);
      box(x,.715,1.087,.196,.443,.193,trim,wood);
      for(const h of [.663,1.389]) box(x,h,.613,.078,.089,1.009,trim,wood);
      for(let i=0;i<6;i++) box(x,1.025,.195+i*.143,.041,.708,.046,trim,wood);
    }
    box(.8,2.755,1.108,3.776,.19,.163,trim,wood);
    for(let i=0;i<11;i++) box(.8,3.028-.021*i,.105+i*.126,3.923,.073,.134,0x475657);
    for (const s of [-1,1]) {
      const p=f.point(4.492*s,.08,.114);
      tube(p,f.point(4.492*s,3.156,.114),.045,.045,0x9ca09b);
    }
  }
  house();

  function neighbor(x,z,yaw,width,color,top) {
    const f=frame(x,0,z,yaw);
    f.box(0,top/2,-4,width,top,8,color,skyline);
    pitchedRoof(f,width,8,top,1.85,color,choose([0x534a42,0x555f68,0x664c42]),trim,.32,true);
    f.box(width*.225,top+.82,-3,.65,2.25,.742,0x986858,skyline);
    f.box(width*.225,top+1.94,-3,.724,.132,.824,0xaca095,skyline);
    for(let x=-width*.32;x<width*.45;x+=2.65) {
      f.box(x,top-1.21,.027,1.22,1.432,.063,trim,skyline);
      f.box(x,top-1.21,.085,1.109,1.31,.061,0x445562,skyline);
      f.box(x,top-1.21,.132,.054,1.31,.04,trim,skyline);
    }
  }
  neighbor(4,-16,-.18,8.3,0xbcbdb2,3.1);
  neighbor(-9,-18,.15,8.56,0xc2ad91,5.48);
  neighbor(-14,4,Math.PI/2,10,0xc4bbae,3.69);
  neighbor(4,17,Math.PI,9.85,0xd7c3b0,5.2);
  neighbor(16,-10,-.98,8,0xaaaaa1,4);

  // Place branchlets across a rough ellipsoid. The card normals follow the
  // canopy, with extra variation so that a close pass still has parallax.
  const distantLeaves=new Batch(leaves.material.map,true);
  function crown(center,rx,ry,rz,count,color,batch=leaves) {
    for(let i=0;i<count;i++) {
      const azimuth=i*2.4+rand(-.48,.48);
      const y=rand(-1,1), r=Math.sqrt(1-y*y);
      const n=new V(Math.cos(azimuth)*r,y,Math.sin(azimuth)*r);
      const p=center.clone().addScaledVector(new V(n.x*rx,n.y*ry,n.z*rz),rand(.44,.97));
      n.x+=rand(-.48,.48); n.z+=rand(-.48,.48); n.y+=.25;
      n.normalize();
      const size=rand(.61,.97)*Math.max(rx,ry,rz)*Math.sqrt(21/count);
      const u=n.clone().cross(new V(0,1,0)).normalize().applyAxisAngle(n,rand(0,TAU)).multiplyScalar(size);
      const v=n.clone().cross(u).multiplyScalar(rand(.73,1.09));
      const tint=variation(color,.24).multiplyScalar(.95+.33*y);
      batch.face([p.clone().sub(u).sub(v),p.clone().add(u).sub(v),
        p.clone().add(u).add(v),p.clone().sub(u).add(v)],tint);
    }
  }

  function tree(x,z,height,radius,base,color,far=false) {
    const bark=0x67503d, batch=far?skyline:wood;
    const foot=new V(x,-.04,z);
    const fork=new V(x+rand(-.1,.1),height*.29,z+rand(-.1,.1));
    const top=new V(x+rand(-.35,.35),height*.775,z+rand(-.35,.35));
    tube(foot,fork,base*1.1,base*.73,bark,batch,12);
    tube(fork,top,base*.75,base*.17,bark,batch,9);
    if(!far) {
      block(x-base,x+base,z-base,z+base);
      for(let i=0;i<7;i++) {
        const a=i*TAU/7;
        const tip=new V(x+Math.cos(a)*base*2.4,-.042,z+Math.sin(a)*base*2.4);
        tube(tip,foot.clone().lerp(fork,.24),base*.28,base*.604,bark,batch,7);
      }
    }
    const limbs=far?9:13;
    for(let i=0;i<limbs;i++) {
      const t=(i+rand(0,.5))/limbs;
      const a=i*2.4+rand(-.28,.28);
      const extent=radius*(.73-.33*t*t);
      const joint=fork.clone().lerp(top,t);
      const direction=new V(Math.sin(a)*extent,height*(.22-.09*t),Math.cos(a)*extent);
      const bend=joint.clone().addScaledVector(direction,.55);
      bend.y+=rand(-.15,.22);
      const thickness=base*(.44-.23*t);
      tube(joint,bend,thickness,thickness*.65,bark,batch,7);
      for(const side of [-1,1]) {
        const tip=joint.clone().add(direction);
        tip.x+=side*Math.cos(a)*radius*.19;
        tip.z-=side*Math.sin(a)*radius*.19;
        tip.y+=height*rand(-.035,.046);
        tube(bend,tip,thickness*.59,.012,bark,batch,6);
        const size=radius*rand(.34,.53);
        crown(tip,size,height*.135,size,far?15:29,variation(color,.17),far?distantLeaves:leaves);
      }
    }
  }
  tree(2.92,-6.44,7.47,2.64,.229,0x799542);
  tree(-6.72,5.93,7.18,2.49,.215,0x6c903e);
  tree(-1.9,-12.86,9.15,3.84,.29,0x517537,true);
  tree(-8.25,-9.76,10.56,3.91,.3,0x6f8838,true);
  tree(-11.35,-2.9,7.37,3.34,.24,0x587e3c,true);
  tree(-9.63,2.18,9.85,4.0,.31,0x778e43,true);
  tree(-5.33,12.57,8.54,3.48,.28,0x668043,true);
  tree(.644,14,6.95,3.14,.19,0x5e7f37,true);
  tree(8.3,10.87,8.55,4.23,.29,0x668238,true);
  tree(9.54,-7.71,10.52,3.84,.3,0x587943,true);

  // Border shrubs and raised beds soften the fence line without interfering
  // with the player's approach to the workbench and excavation site.
  function bed(x,z,length,yaw) {
    const {box,point}=frame(x,0,z,yaw);
    box(0,.15,0,length,.19,.79,0x4b3929);
    for(const side of [-1,1]) {
      box(0,.142,side*.422,length+.138,.31,.082,0x997252,wood);
      box(side*(length/2+.034),.14,0,.076,.301,.79,0x846144,wood);
      for(let i=0;i<=2;i++) box((i-1)*length*.48,.167,side*.469,.091,.375,.061,0x796049,wood);
    }
    const ext=point(length*.5,.1,.5);
    const dx=Math.abs(ext.x-x)+.05, dz=Math.abs(ext.z-z)+.05;
    block(x-dx,x+dx,z-dz,z+dz);
    for(let i=0;i<length/.35;i++) {
      const px=-length*.5+.152+i*.35;
      const y=rand(.385,.545);
      const color=choose([0x68873c,0x7b9e44,0x527c40,0x507443]);
      crown(point(px,y,rand(-.12,.09)),.27,y-.18,.274,17,color);
      const bloom=choose([0xffcb4c,0xe98880,0xfff4c7,0xcc6c53]);
      for(let j=0;j<6;j++) {
        const p=point(px+rand(-.15,.15),y*1.6+rand(.01,.16),rand(-.14,.263));
        tube(new V(p.x,.35,p.z),p,.003,.002,0x4f6e30,flat,4);
        const stem=p.clone().add(new V(rand(-.018,.018),.024,rand(-.012,.018)));
        tube(p,stem,.013,rand(.023,.04),variation(bloom),flat,6,true);
      }
    }
  }
  bed(.35,-8.142,3.9,0);
  bed(-7.167,-.128,4.57,Math.PI/2);
  bed(2.84,8.054,4.33,Math.PI);
  for(const [x,z] of [[-7,-7.6],[5.24,-8],[6.72,-7.54],[7.15,-6.12],
    [5.93,-4.21],[-7.16,3.56],[7.03,7.4],[-5.84,8],[-4.36,8.04],[-3.04,8.04]]) {
    const h=rand(.75,1.46);
    block(x-.46,x+.46,z-.41,z+.41);
    for(let j=0;j<5;j++) {
      crown(new V(x+rand(-.58,.58),h*rand(.39,.72),z+rand(-.28,.28)),
        .535,h*.481,.511,23,choose([0x4b713d,0x63833e,0x678442]));
    }
  }

  flat.addTo(group,'Fittings');
  wood.addTo(group,'Timber');
  pane.addTo(group,'Glass',false);
  roof.addTo(group,'Roofing');
  leaves.addTo(group,'Foliage');
  distantLeaves.addTo(group,'Distant foliage',false);
  skyline.addTo(group,'Neighborhood',false);
  scene.add(group);
  return {boxes};
}
