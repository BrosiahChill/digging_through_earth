// Yard equipment in metres. Each rigid assembly is batched by material.
import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';
import { RoundedBoxGeometry } from 'three/addons/geometries/RoundedBoxGeometry.js';

const V = (x, y, z) => new THREE.Vector3(x, y, z);
const up = V(0, 1, 0);
const tau = Math.PI * 2;
const mats = new Map();

function finish(key, build) {
  if (!mats.has(key)) mats.set(key, build());
  return mats.get(key);
}

function texture(kind) {
  return finish('texture-' + kind, () => {
    const canvas = document.createElement('canvas');
    canvas.width = canvas.height = 256;
    const c = canvas.getContext('2d');
    let seed = 183745;
    const rand = () => (seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0) / 4294967296;
    const pixels = c.createImageData(256, 256);
    const grain = Array.from({length:256}, () => rand() * 38);
    const wood = kind === 'wood' || kind === 'planks';
    const fabric = kind === 'canvas';
    for (let y = 0; y < 256; ++y) {
      for (let x = 0; x < 256; ++x) {
        const w = kind === 'planks' ? y : x;
        const h = kind === 'planks' ? x : y;
        const bend = w + Math.sin(tau*h/256 + w*0.06)*3 + 5*Math.sin(w*0.08);
        let n = 237 - rand() * 24;
        if (wood) n = 216 + 12*Math.sin(bend*.51) - grain[(bend|0)&255] + 23*rand();
        if (fabric) n = 188 + (x%3 ? 19 : 0) + (y%3 ? 14 : 0) + 32*rand();
        if (kind === 'earth') n = 135 + rand()*112 + 18*Math.sin(x*.5+y*.21);
        const i = 4 * (y*256+x);
        pixels.data[i] = pixels.data[i+1] = pixels.data[i+2] = n;
        pixels.data[i+3] = 255;
      }
    }
    c.putImageData(pixels, 0, 0);
    if (!fabric) {
      for (let j = 0; j < 1700; ++j) {
        const x = rand()*256, y = rand()*256;
        const len = rand() * (wood ? 56 : 12);
        c.strokeStyle = rand() < .5 ? 'rgba(44,25,12,.18)' : 'rgba(255,246,217,.24)';
        c.lineWidth = .25 + rand()*.87;
        c.beginPath(); c.moveTo(x, y);
        if (kind === 'planks') c.lineTo(x+len, y+rand()*2);
        else c.lineTo(x+(rand()-.5)*(wood ? 1 : len*.9), y+len);
        c.stroke();
      }
    }
    const map = new THREE.CanvasTexture(canvas);
    map.colorSpace = THREE.SRGBColorSpace;
    map.wrapS = map.wrapT = THREE.RepeatWrapping;
    map.anisotropy = 4;
    return map;
  });
}

function surface(color, kind = 'paint', roughness = .64, metalness = .12) {
  return finish([color, kind, roughness, metalness].join('/'), () => {
    const map = texture(kind);
    return new THREE.MeshStandardMaterial({
      color, roughness, metalness, map, side:THREE.DoubleSide,
      bumpMap: map, bumpScale: kind === 'earth' ? .003 : kind === 'canvas' ? .001 : .0006
    });
  });
}

function palette() {
  return {
    steel: surface(0x939da1,'paint',.48,.40),
    zinc: surface(0xd4d8d6,'paint',.36,.36),
    iron: surface(0x4c555d,'paint',.52,.39),
    rubber: surface(0x262b2e,'paint',.85,0),
    black: surface(0x111517,'paint',.75,0),
    red: surface(0xca3b22,'paint',.52,.19),
    orange: surface(0xff6b0b,'paint',.45,.13),
    ash: surface(0xe3ac69,'wood',.7,0),
    plank: surface(0xcb965e,'planks',.74,0),
    wood: surface(0xc99459,'wood',.74,0),
    earth: surface(0x744122,'earth',.98,0)
  };
}

function add(g, geo, mat, p) {
  const mesh = new THREE.Mesh(geo, mat);
  if (p) mesh.position.fromArray(p);
  mesh.castShadow = mesh.receiveShadow = true;
  g.add(mesh);
  return mesh;
}
function box(g, mat, p, size, bevel = 0) {
  const geo = bevel ? new RoundedBoxGeometry(...size, 1, bevel) : new THREE.BoxGeometry(...size);
  return add(g, geo, mat, p);
}
function rod(g, mat, a, b, r, top = r, segments = 16) {
  const mid = V(...a).lerp(V(...b), .5), axis = V(...b).sub(V(...a));
  const piece = add(g, new THREE.CylinderGeometry(top, r, axis.length(), segments), mat);
  piece.position.copy(mid);
  piece.quaternion.setFromUnitVectors(up, axis.normalize());
  return piece;
}
function shaft(g, mat, start, end, r, top = r) {
  return rod(g, mat, [0,start,0], [0,end,0], r, top, 24);
}
function pipe(g, mat, coords, r, segments = 24, closed = false) {
  const curve = new THREE.CatmullRomCurve3(coords.map(p => V(...p)), closed);
  return add(g, new THREE.TubeGeometry(curve, segments, r, 8, closed), mat);
}
function ring(g, mat, p, r, thickness, axis = 'x') {
  const mesh = add(g, new THREE.TorusGeometry(r, thickness, 10, 36), mat, p);
  if (axis === 'x') mesh.rotation.y = Math.PI*.5;
  if (axis === 'y') mesh.rotation.x = Math.PI*.5;
  return mesh;
}
function batch(g) {
  const buckets = new Map(), group = new THREE.Group();
  for (const item of g.children) {
    item.updateMatrix();
    const geo = item.geometry.index ? item.geometry.toNonIndexed() : item.geometry;
    geo.applyMatrix4(item.matrix);
    if (!buckets.has(item.material)) buckets.set(item.material, []);
    buckets.get(item.material).push(geo);
  }
  for (const [material, parts] of buckets) add(group, mergeGeometries(parts), material);
  return group;
}

// A curved surface, sampled in two parameters. Endpoints duplicate the seam
// so that axial grain follows a handle and scratches follow the rolled steel.
function sheet(g, mat, cols, rows, sample) {
  const geo = new THREE.PlaneGeometry(1,1,cols,rows);
  const points = geo.getAttribute('position');
  for (let y=0; y<=rows; ++y)
    for (let x=0; x<=cols; ++x)
      points.setXYZ(y*(cols+1)+x, ...sample(x/cols,y/rows));
  geo.computeVertexNormals();
  return add(g, geo, mat);
}

function load(g, p, size) {
  const geo = new THREE.SphereGeometry(1,32,15,0,tau,0,Math.PI*.5);
  const pos = geo.getAttribute('position');
  const v = V();
  for (let i=0; i<pos.count; ++i) {
    v.fromBufferAttribute(pos,i);
    const r = 1 + .055*Math.sin(v.x*23+v.z*41) + .03*Math.cos(v.z*39-v.x*17);
    pos.setXYZ(i, v.x*r*size[0], v.y*r*size[1], v.z*r*size[2]);
  }
  geo.computeVertexNormals();
  const pile = add(g, geo, palette().earth, p);
  pile.visible = false;
  return pile;
}

export function makeShovel(level=0) {
  const g = new THREE.Group(), m = palette();
  const width = 1 + level*.17;
  const collar = [m.red,m.orange,surface(0x279ed8),surface(0x4ebf81)][level];
  // Pressed steel scoop, polished lip, rolled foot rests, socket and rivets.
  const blade = (u,v) => {
    const across = u*2-1;
    const edge = Math.abs(across);
    const y = v*.304 + (1-v)*.093*Math.pow(edge,1.65);
    const x = width*across*(.118 + .008*Math.sin(v*Math.PI) - .009*v);
    const z = .033*across*across + .036*(1-v)**2 -
      .016*Math.exp(-54*across**2)*v*v;
    return [x,y,z];
  };
  sheet(g,m.steel,26,16,blade);
  pipe(g,m.zinc,Array.from({length:19},(_,i) => blade(i/18,0)),.003,32);
  shaft(g,m.ash,.37,1.03,.018,.016);
  shaft(g,m.iron,.17,.29,.006,.025);
  shaft(g,m.iron,.29,.411,.025,.021);
  shaft(g,m.zinc,.402,.412,.022);
  shaft(g,collar,.412,.472,.020);
  for(let i=0;i<level;i++) shaft(g,m.zinc,.317+i*.021,.326+i*.021,.025);
  for (let i=0; i<4; ++i) shaft(g,m.rubber,.432+i*.004,.434+i*.004,.0195);
  for (const s of [-1,1]) {
    const a = blade(.5+s*.12,1), b = blade(.5+s*.5,1);
    rod(g,m.iron,a,b,.009);
    if(level>=1){
      box(g,m.zinc,[.067*s*width,.304,.017],[.089*width,.016,.042],.004);
      for(let j=0;j<4;j++) box(g,m.iron,[s*width*(.035+.021*j),.312,.017],[.006,.005,.033]);
    }
    if(level>=2){
      const edge=Array.from({length:13},(_,j)=>blade((s+1)/2,j/12));
      pipe(g,m.iron,edge,.007,20);
      pipe(g,collar,edge.map(([x,y,z])=>[x,y,z+.006]),.003,20);
    }
    if(level===3){
      const tip=blade(.5+s*.30,.18);
      rod(g,m.zinc,[.014*s,.28,.006],tip,.007,.003);
      rod(g,m.iron,tip,[tip[0],tip[1],tip[2]+.008],.006,.006,6);
    }
    rod(g,m.zinc,[.019*s,.375,0],[.024*s,.375,0],.005);
    pipe(g,collar,[[0,1,0],[.018*s,1.048,0],[.072*s,1.12,0],[.076*s,1.187,0]],.011);
    rod(g,m.iron,[.061*s,1.18,0],[.087*s,1.18,0],.022);
    rod(g,m.zinc,[.083*s,1.18,0],[.09*s,1.18,0],.007);
  }
  shaft(g,collar,.961,1.031,.019);
  shaft(g,m.iron,.961,.97,.020);
  rod(g,m.plank,[-.066,1.18,0],[.066,1.18,0],.019);
  const tool = batch(g);
  tool.name = 'Spade';
  const pile = load(tool,[0,.167,.015],[.095*width,.058+.006*level,.116]);
  pile.rotation.x = Math.PI*.5;
  tool.userData.pile = pile;
  return tool;
}

export function makePack() {
  const g=new THREE.Group(), m=palette();
  const canvas=surface(0x507449,'canvas',.95,0);
  const lid=surface(0x72935b,'canvas',.92,0);
  const webbing=surface(0x323e2b,'canvas',.91,0);
  const leather=surface(0x90502d,'canvas',.84,0);
  // Rounded body with a scuff-resistant base, draw collar and overhanging flap.
  box(g,canvas,[0,.217,0],[.335,.421,.211],.057);
  box(g,webbing,[0,.036,0],[.34,.072,.217],.027);
  box(g,lid,[0,.41,.008],[.359,.103,.246],.039);
  box(g,webbing,[0,.366,.02],[.344,.018,.225],.007);
  pipe(g,webbing,[[-.061,.444,-.042],[-.051,.492,-.045],[0,.50,-.045],
    [.051,.492,-.045],[.061,.444,-.042]],.012,18);
  // Paired shoulder pads, side pouches, adjustable front straps and buckles.
  for (const s of [-1,1]) {
    const x=s*.092;
    pipe(g,webbing,[[x,.401,-.067],[x,.35,-.15],[s*.125,.239,-.161],
      [s*.147,.108,-.122],[s*.142,.073,-.053]],.022,19);
    box(g,canvas,[s*.172,.155,0],[.075,.188,.156],.023);
    box(g,lid,[s*.176,.24,0],[.078,.049,.17],.014);
    box(g,leather,[s*.211,.209,0],[.012,.059,.029],.004);
    box(g,canvas,[s*.079,.164,.119],[.143,.171,.073],.017);
    box(g,lid,[s*.079,.243,.127],[.145,.056,.071],.013);
    box(g,webbing,[x,.343,.134],[.028,.205,.01],.003);
    box(g,webbing,[x,.189,.162],[.028,.167,.008],.003);
    box(g,webbing,[x,.459,.02],[.028,.009,.177],.003);
    box(g,m.black,[x,.28,.152],[.043,.054,.025],.006);
    box(g,m.steel,[x,.282,.165],[.026,.012,.005],.001);
    box(g,leather,[x,.108,.168],[.029,.036,.008],.003);
  }
  box(g,leather,[0,.411,.132],[.079,.044,.008],.003);
  for(const s of [-1,1]) {
    rod(g,m.zinc,[s*.03,.411,.135],[s*.03,.411,.14],.003);
    box(g,m.orange,[s*.077,.206,.159],[.053,.011,.008],.002);
  }
  const pack=batch(g);
  pack.name='Field pack';
  return pack;
}

export function makeBench() {
  const g = new THREE.Group(), m = palette();
  for (const s of [-1,1]) {
    for (const t of [-1,1])
      box(g,m.wood,[s*.754,.429,t*.257],[.095,.858,.095],.005);
    for (const y of [.197,.772]) {
      box(g,m.plank,[0,y,s*.268],[1.42,.108,.054],.004);
      box(g,m.plank,[s*.745,y,0],[.071,.108,.452],.004);
      for (const dy of [-.026,.026])
        rod(g,m.steel,[s*.755,y+dy,.302],[s*.755,y+dy,.311],.01,.01,6);
    }
    box(g,m.plank,[0,.257,s*.108],[1.525,.036,.214],.003);
  }
  for (let i=0; i<4; ++i) {
    const z = -.27+.18*i;
    box(g,m.plank,[0,.874,z],[1.80,.066,.176],.005);
    for (const s of [-1,1])
      rod(g,m.iron,[.744*s,.906,z],[.744*s,.909,z],.006);
  }
  // Latched steel box, enamel vise, spanner and spare oil on the lower shelf.
  const blue = surface(0x3f7592), green = surface(0x596549);
  box(g,m.red,[-.42,1.012,-.12],[.54,.208,.29],.018);
  box(g,m.iron,[-.42,1.075,-.12],[.548,.015,.298],.005);
  box(g,m.red,[-.42,1.139,-.12],[.529,.087,.284],.024);
  for (const x of [-.57,-.27]) {
    box(g,m.zinc,[x,1.068,.032],[.046,.084,.014],.005);
    box(g,m.iron,[x,1.06,.043],[.033,.038,.013],.003);
    rod(g,m.zinc,[x,1.179,-.116],[x,1.235,-.116],.009);
  }
  rod(g,m.rubber,[-.578,1.235,-.116],[-.262,1.235,-.116],.018);
  rod(g,blue,[.575,.902,.193],[.575,.946,.193],.117);
  box(g,blue,[.575,.977,.226],[.135,.094,.278],.015);
  for (const z of [.168,.292]) {
    box(g,blue,[.575,1.034,z],[.154,.108,.078],.009);
    box(g,m.steel,[.575,1.09,z],[.17,.031,.064],.002);
  }
  rod(g,m.steel,[.575,.984,.19],[.575,.984,.416],.019);
  rod(g,m.zinc,[.436,.898,.394],[.68,1.049,.394],.007);
  box(g,m.steel,[-.494,.915,.163],[.271,.014,.031],.005).rotation.y = -.42;
  for (const s of [-1,1]) ring(g,m.steel,[-.494+.14*s,.918,.163+.062*s],.024,.009,'y');
  for (const x of [.205,.419]) {
    box(g,green,[x,.453,0],[.194,.353,.344],.029);
    box(g,m.iron,[x,.611,0],[.201,.014,.35],.005);
    rod(g,m.red,[x,.624,.115],[x,.659,.115],.04);
    pipe(g,green,[[x,.606,-.12],[x,.663,-.108],[x,.666,.021],[x,.609,.034]],.014);
  }
  for (let i=0; i<3; ++i) {
    const piece = box(g,m.plank,[-.357,.3+.052*i,0],[.55,.045,.204],.003);
    piece.rotation.y = .073*i;
  }
  const bench = batch(g);
  bench.name = 'Workbench';
  return bench;
}

// Local +Y follows the shaft toward the operator.
function glove() {
  const g = new THREE.Group(), m = palette();
  const hide = surface(0xdc9a45,'canvas',.89,0), palm = surface(0x4a4240,'canvas',.9,0);
  const jacket = surface(0x32465a,'canvas',.95,0);
  const cuff = surface(0x202c38,'canvas',.95,0);
  const ball = (mat,p,size) => {
    const piece = add(g,new THREE.SphereGeometry(1,14,10),mat,p);
    piece.scale.fromArray(size);
    return piece;
  };
  ball(hide,[-.041,.012,.013],[.041,.069,.046]);
  box(g,hide,[-.036,.003,.032],[.066,.106,.05],.022);
  for (let i=0;i<4;++i) {
    const y = -.039+i*.025, r = .013-(i===3?.001:0);
    pipe(g,hide,[[-.05,y,.043],[-.025,y,.046],[.007,y,.04],[.026,y,.024]],r,10);
    pipe(g,palm,[[.018,y,.032],[.032,y,.013],[.032,y,-.011],[.017,y,-.024]],r,10);
    ball(palm,[.016,y,-.024],[r,r,r]);
    pipe(g,palm,[[-.018,y-r*.68,.058],[-.009,y,.057],[-.018,y+r*.68,.058]],.0012,5);
  }
  pipe(g,hide,[[-.059,.042,-.016],[-.049,.006,-.031],[-.027,-.033,-.032],[.007,-.048,-.025]],.019);
  ball(palm,[.007,-.048,-.025],[.02,.019,.016]);
  box(g,palm,[-.052,.003,.052],[.035,.076,.011],.005);
  for (let i=0;i<3;++i)
    box(g,hide,[-.052,i*.012,.058],[.021,.005,.002],.001);
  const at = t => [-.052-t*.71,.038+t*.57,.004-t*.414];
  rod(g,hide,at(.002),at(.061),.046,.054);
  rod(g,cuff,at(.051),at(.092),.055,.056);
  rod(g,m.rubber,at(.058),at(.073),.057);
  rod(g,jacket,at(.09),at(.8),.073,.099);
  for (let i=0;i<4;++i)
    rod(g,jacket,at(.087+i*.039),at(.112+i*.039),.068+i*.004,.078+i*.003);
  return batch(g);
}

export function createHands(camera) {
  const root = new THREE.Group();
  const tools = [0,1,2,3].map(makeShovel);
  const hand = glove();
  hand.position.y = .541;
  // Prebuild the four heads so upgrades have no allocation cost during play.
  root.add(...tools,hand);
  root.visible = false;
  root.scale.setScalar(.34);
  root.traverse(obj => { obj.castShadow = obj.receiveShadow = false; });
  camera.add(root);
  const x = V(), y = V(), z = V(), basis = new THREE.Matrix4();
  const smooth = THREE.MathUtils.smoothstep;
  function update({tool, swing=0, walk=0, time=0, shovelLevel=0}) {
    root.visible = tool === 'shovel';
    if (!root.visible) return;
    const level = THREE.MathUtils.clamp(Math.trunc(shovelLevel),0,3);
    for(let i=0;i<tools.length;i++) tools[i].visible = i===level;

    // A short wind-up, fast bite, loaded return, then roll the scoop sideways.
    const windup = Math.sin(Math.PI*Math.min(1,swing/.21))**2;
    const bite = smooth(swing,.105,.42)*(1-smooth(swing,.42,.72));
    const lift = smooth(swing,.42,.69)*(1-smooth(swing,.69,1));
    const roll = smooth(swing,.67,.83)*(1-smooth(swing,.83,1));
    const amount = smooth(swing,.42,.51)*(1-smooth(swing,.75,.89));
    const pile=tools[level].userData.pile;
    pile.visible = amount>0;
    pile.scale.set(1,amount,1);

    // Orient the shaft with +Y toward the operator and the blade face up.
    y.set(.449-.14*bite-.05*lift,-.188+.17*bite-.06*lift-.1*roll,1).normalize();
    z.set(.19-.31*lift+.93*roll,1,0);
    x.crossVectors(y,z).normalize();
    z.crossVectors(x,y);
    root.quaternion.setFromRotationMatrix(basis.makeBasis(x,y,z));
    root.position.set(
      .074+.034*windup-.096*bite-.059*lift+.097*roll+.014*walk*Math.sin(time*7),
      -.16+.034*windup-.149*bite+.082*lift+.004*Math.sin(time*2.1)+.012*walk*Math.sin(time*14),
      -.943+.058*windup-.196*bite+.087*lift
    ).multiplyScalar(.34);
  }
  return {update};
}
