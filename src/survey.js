// One unit is one meter. Each height field cell records whole millimeters.
// One cell lowered by 1 mm displaces CELL² liters. Pack contents are held
// in these same integer units to keep terrain and inventory exactly in sync.
export const AREA=1.65, CELL=.03, SIDE=121, HALF=(SIDE-1)/2, MAX_DEPTH=8;
export const SHOVELS=[
  {name:'Garden spade',radius:.23,bite:72,seconds:.58,price:0},
  {name:'Steel digging shovel',radius:.265,bite:95,seconds:.49,price:36},
  {name:'Reinforced shovel',radius:.30,bite:124,seconds:.405,price:110},
  {name:'Wide scoop shovel',radius:.34,bite:155,seconds:.34,price:270}
];
export const PACKS=[
  {name:'Canvas pack',liters:32,price:0},
  {name:'Trail pack',liters:56,price:29},
  {name:'Frame pack',liters:96,price:85},
  {name:'Expedition pack',liters:160,price:225}
];
export const MATERIALS=[
  {name:'Soil',color:'#c68e58',rate:1},
  {name:'Quartz',color:'#e3e3dd',rate:9},
  {name:'Copper',color:'#f28b51',rate:16},
  {name:'Turquoise',color:'#6bd0bd',rate:36},
  {name:'Gold',color:'#ffd266',rate:85}
];

// Narrow mineral seams cross the plot at different angles. Each entry gives
// a material, center depth (mm), angle, horizontal offset and thickness (mm).
// Cache the intersected columns once. The heightmap alone then determines
// whether a given part of a seam is buried, exposed or already collected.
const seams=[
  [1,125,0,.75,112],[2,395,.55,.44,148],[1,760,1.33,-.09,148],
  [3,1240,1.8,.2,174],[2,1690,-.97,-.15,176],[1,2130,.35,-.53,170],
  [3,2660,-.32,.47,166],[4,3230,1.25,-.04,118],[2,3840,-1.15,.51,190],
  [3,4390,.41,-.72,195],[4,5020,-.86,.22,137],[2,5710,.96,-.2,222],
  [3,6330,1.79,.47,180],[4,6940,-.27,-.42,135],[4,7670,1.12,0,190]
];
const deposits=Array.from({length:SIDE*SIDE},(_,k)=>{
  const x=(k%SIDE-HALF)*CELL,z=(Math.floor(k/SIDE)-HALF)*CELL;
  const column=[];
  for(const [mineral,center,angle,offset,width] of seams){
    const u=x*Math.cos(angle)-z*Math.sin(angle);
    const v=x*Math.sin(angle)+z*Math.cos(angle);
    const cross=(v-offset-.08*Math.sin(5*u+angle))/.21;
    if(Math.abs(cross)>=1)continue;
    const mid=center+Math.round(48*Math.sin(3*u+angle)+21*cross);
    const half=Math.round(width*.5*Math.sqrt(1-cross*cross));
    if(half>0)column.push({mineral,top:mid-half,base:mid+half});
  }
  return column;
});
export const layer = d=> d<.025?'Turf':d<.25?'Topsoil':d<1?'Clay loam':d<3?'Compact silt':d<5?'Sandy gravel':'Dense gravel';
export const inBounds=(x,z)=>Number.isFinite(x+z)&&Math.max(Math.abs(x),Math.abs(z))<=AREA;
export const rounded=x=>Math.round(x/CELL)*CELL;
const unit=CELL*CELL;
export const liters=n=>n*unit;
export const empty=()=>MATERIALS.map(()=>0);
export const count=g=>g.pack.reduce((n,a)=>n+a,0);
export const capacity=g=>Math.floor(PACKS[g.packLevel].liters/unit);
export const full=g=>count(g)>=capacity(g);
export const price=items=>Math.round(items.reduce((n,x,i)=>n+liters(x)*MATERIALS[i].rate,0));
export const makeGame=(site={lat:40.02,lon:-105.27})=>({
  site,started:false,seconds:0,cash:0,shovelLevel:0,packLevel:0,
  pack:empty(),delivered:empty(),strokes:0,trips:0,complete:false
});
export function fromOld(old){
  const g=makeGame(old.site);
  g.cash=old.cash||0;
  g.started=!!old.started;g.seconds=old.seconds||0;
  g.pack[0]=Math.max(0,Math.min(capacity(g),Math.round((old.loaded||0)/unit)));
  g.delivered[0]=Math.max(0,Math.round((old.volume||0)/unit)-g.pack[0]);
  g.trips=old.loads||0;
  if(old.auger){g.shovelLevel=1;g.packLevel=1}
  return g;
}
export function unload(g) {
  if(!count(g))return null;
  const items=g.pack,earnings=price(items);
  g.cash+=earnings;g.trips++;
  items.forEach((value,i)=>g.delivered[i]+=value);
  g.pack=empty();
  return {items,earnings};
}
export function purchase(g,kind){
  const gear=kind==='pack'?PACKS:kind==='shovel'?SHOVELS:null;
  const key=kind+'Level',next=gear?.[g[key]+1];
  if(!next||g.cash<next.price)return false;
  g.cash-=next.price;g[key]++;return true;
}

export class DigSite {
  constructor(saved){
    this.depths=new Uint16Array(SIDE*SIDE);
    this.deepest=0;this.low={x:0,z:0};
    if(saved?.length===this.depths.length)for(let i=0;i<saved.length;i++){
      const mm=Math.min(MAX_DEPTH*1000,Math.max(0,Math.round(saved[i])||0));
      this.depths[i]=mm;
      this.mark(i,mm);
    }
  }
  mark(i,mm){
    if(mm>this.deepest*1000){
      this.deepest=mm/1000;
      this.low={x:(i%SIDE-HALF)*CELL,z:(Math.floor(i/SIDE)-HALF)*CELL};
    }
  }
  depth(x,z) {
    const a=Math.round(x/CELL)+HALF,b=Math.round(z/CELL)+HALF;
    if(a<0||a>=SIDE||b<0||b>=SIDE)return 0;
    return this.depths[b*SIDE+a]/1000;
  }
  exposed(k){
    const d=this.depths[k];
    if(d)for(const s of deposits[k])if(s.top<=d&&d<s.base)return s.mineral;
    return 0;
  }
  seamAt(x,z){
    if(!inBounds(x,z))return 0;
    return this.exposed((Math.round(z/CELL)+HALF)*SIDE+Math.round(x/CELL)+HALF);
  }
  // Intersect the actual excavated surface, including the near wall of a pit.
  aim(origin,dir){
    if(dir.y>=-.03)return null;
    for(let t=.19;t<3.08;t+=.016){
      const x=origin.x+dir.x*t,z=origin.z+dir.z*t;
      const y=origin.y+dir.y*t;
      if(y>0||y> -this.depth(x,z))continue;
      if(!inBounds(x,z))return null;
      return {x:rounded(x),z:rounded(z),y};
    }
    return null;
  }
  dig(g,x,z){
    const space=capacity(g)-count(g);
    if(!inBounds(x,z)||space<=0)return null;
    const {radius,bite}=SHOVELS[g.shovelLevel];
    const cx=Math.round(x/CELL),cz=Math.round(z/CELL),extent=Math.ceil(radius/CELL);
    const edits=[];
    let potential=0;
    const depth=this.depth(x,z);
    const drag=1+Math.min(1,depth/5)*.26;
    // A broad-bottomed cut lets the player step down into a shaft.
    for(let dz=-extent;dz<=extent;dz++)for(let dx=-extent;dx<=extent;dx++){
      const i=cx+dx,j=cz+dz;
      if(Math.max(Math.abs(i),Math.abs(j))>=HALF)continue;
      const d=Math.hypot(dx,dz)*CELL/radius;
      if(d>=1)continue;
      const k=(j+HALF)*SIDE+i+HALF;
      const weight=Math.min(1,(1-d)*1.75);
      const inc=Math.min(MAX_DEPTH*1000-this.depths[k],Math.round(weight*weight*bite/drag));
      if(inc>0){edits.push([k,inc]);potential+=inc}
    }
    if(!potential)return null;
    // A partial last scoop scales the whole blade footprint, with no lost dirt.
    const units=Math.min(space,potential);
    let total=0,applied=0;
    const ore=empty();
    for(const [k,inc] of edits){
      total+=inc;
      const cumulative=Math.floor(total*units/potential);
      const old=this.depths[k];
      this.depths[k]+=cumulative-applied;
      for(const s of deposits[k]){
        // One part in five in the seam is recoverable stone. Count only the
        // part crossed in this stroke, even for a nearly full pack.
        const start=Math.max(old,s.top),end=Math.min(this.depths[k],s.base);
        if(end>start)ore[s.mineral]+=Math.floor(end/5)-Math.floor(start/5);
      }
      applied=cumulative;this.mark(k,this.depths[k]);
    }
    // Mineral fragments replace part of the lifted material. Their volume
    // counts toward the same capacity as dirt, even on the last stroke.
    const phase=(g.strokes*37+Math.abs(cx*7+cz*17)+Math.floor(depth*71))%100;
    if(!ore.some(Boolean)){
      const loose=depth>3&&phase<12?4:depth>1&&phase<22?3:
        depth>.2&&phase<40?2:phase<23||g.strokes%5===1?1:0;
      if(loose)ore[loose]=Math.floor(units*(.075+(phase%11)*.005));
    }
    let mineral=0;
    g.pack[0]+=units;
    for(let i=1;i<ore.length;i++){
      g.pack[0]-=ore[i];g.pack[i]+=ore[i];
      if(ore[i]>ore[mineral])mineral=i;
    }
    g.strokes++;
    return {units,mineral,pieces:ore[mineral]};
  }
}
