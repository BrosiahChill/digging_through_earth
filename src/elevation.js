const W=5401, H=2701, N=W*H;
let heights, landMask;
export async function initTerrain(bytes, isLand) {
  const raw = new Uint8Array(await new Response(new Blob([bytes]).stream()
    .pipeThrough(new DecompressionStream('gzip'))).arrayBuffer());
  if(raw.length!==2*N) throw new Error('Unexpected relief grid size');
  heights=new Int16Array(N);
  for(let i=0,last=0;i<N;i++){
    last=heights[i]=last+raw[i]+(raw[N+i]<<8);
  }
  landMask=isLand;
}
export function elevation(lat,lon) {
  const x=(((lon+180)%360+360)%360)*15, y=Math.min(2700,Math.max(0,(lat+90)*15));
  const ix=Math.min(W-2,Math.floor(x)), iy=Math.min(H-2,Math.floor(y));
  const u=x-ix,v=y-iy,k=iy*W+ix;
  return (heights[k]*(1-u)+heights[k+1]*u)*(1-v)+(heights[k+W]*(1-u)+heights[k+W+1]*u)*v;
}
// WGS 84 geodetic latitude to geocentric radius of the reference ellipsoid.
export function radius(lat) {
  const a=6378137, b=a*(1-1/298.257223563);
  const phi=lat*Math.PI/180, ac=a*Math.cos(phi), bs=b*Math.sin(phi);
  return Math.hypot(a*ac,b*bs)/Math.hypot(ac,bs);
}
export function route(lat,lon,height) {
  const antiLon=lon>=0?lon-180:lon+180;
  const r=radius(lat);
  // Approximate orthometric heights as radial offsets. Ocean water is counted
  // separately, so below-sea-level *land* is never filled up to sea level.
  const ocean=!landMask(-lat,antiLon);
  const start=Number.isFinite(height)?height:Math.round(elevation(lat,lon));
  const far=Math.round(elevation(-lat,antiLon));
  const end=ocean?Math.min(0,far):far;
  const solid=2*r+start+end, water=ocean?-end:0;
  return {start,end,solid,water,ocean,total:solid+water,center:r+start};
}
