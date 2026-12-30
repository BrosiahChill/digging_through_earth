// Offline source: NOAA ETOPO1 Ice Surface, every fourth grid point.
// curl -fL -o etopo.bin "https://coastwatch.pfeg.noaa.gov/erddap/griddap/etopo180.dods?altitude%5B0:4:10800%5D%5B0:4:21600%5D"
import fs from 'node:fs';
import {gzipSync} from 'node:zlib';
const d = fs.readFileSync(process.argv[2]);
const n = 5401 * 2701;
const start = d.indexOf('Data:\n')+6;
if (start<6 || d.readInt32BE(start)!==n || d.readInt32BE(start+4)!==n ||
  d.readDoubleBE(start+16+4*n)!==-90) throw new Error('Unexpected NOAA grid');
// Difference predictor. Store the two byte planes separately for gzip.
const out = Buffer.alloc(2*n);
let last = 0;
for(let i=0; i<n; i++){
  const height=d.readInt32BE(start+8+4*i);
  if(Math.abs(height)>12000)throw new Error('Invalid terrain sample');
  const diff=height-last;
  out[i]=diff; out[i+n]=diff>>8;
  last=height;
}
fs.mkdirSync('data',{recursive:true});
fs.writeFileSync('data/etopo1-4m.gz',gzipSync(out,{level:6}));
