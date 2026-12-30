import * as THREE from 'three';
import { elevation, radius } from './elevation.js';
import { isLand } from './map.js';

const RAD = Math.PI / 180;
const SECTORS = 240, RINGS = 36, RANGE = 100_000;
const STEP = RANGE / RINGS, ARC = Math.PI * 2 / SECTORS;
const smooth = THREE.MathUtils.smoothstep;

// Sample great-circle rays from the launch point. Project the local north
// and east basis into Earth coordinates so polar sites and the date line
// work without dividing by the cosine of the site's latitude.
function sampleRings(site, earthRadius) {
  const samples = new Float32Array((RINGS + 1) * SECTORS);
  const water = new Uint8Array(samples.length);
  const lat = site.lat * RAD;
  const cp = Math.cos(lat), sp = Math.sin(lat);
  const landCells = new Map();
  const origin = elevation(site.lat, site.lon);
  if (origin < 0 && !isLand(site.lat, site.lon)) water.fill(1, 0, SECTORS);
  else samples.fill(origin, 0, SECTORS);
  for (let i = 1; i <= RINGS; i++) {
    const angle = i * STEP / earthRadius;
    const ca = Math.cos(angle), sa = Math.sin(angle);
    for (let j = 0; j < SECTORS; j++) {
      const north = Math.cos(j * ARC) * sa, east = Math.sin(j * ARC) * sa;
      const x = cp * ca - sp * north;
      const latitude = Math.atan2(sp * ca + cp * north, Math.hypot(x, east)) / RAD;
      const longitude = (site.lon + Math.atan2(east, x) / RAD + 540) % 360 - 180;
      const k = i * SECTORS + j;
      const height = elevation(latitude, longitude);
      samples[k] = height;
      if (height >= 0) continue;
      // A depression on land can be lower than sea level. Leave those
      // intact while rendering the ocean surface instead of the seafloor.
      const key = Math.round(latitude * 15) * 5401 + Math.round(longitude * 15);
      if (!landCells.has(key)) landCells.set(key, isLand(latitude, longitude));
      if (!landCells.get(key)) {
        samples[k] = 0;
        water[k] = 1;
      }
    }
  }
  return {samples, water};
}

// A perspective backdrop only. Keep the playable yard, shaft coordinates
// and route lengths in meters. North is -Z and east is +X.
export function createHorizon(scene, site) {
  const earthRadius = radius(site.lat);
  const {samples, water} = sampleRings(site, earthRadius);
  const datum = water[0] ? 0 : Number.isFinite(site.height) ? site.height : samples[0];
  const positions = new Float32Array(samples.length * 3);
  const colors = new Float32Array(positions.length);
  const indices = [];
  const green = new THREE.Color(0x527259), rock = new THREE.Color(0x827b71);
  const sea = new THREE.Color(0x618b9e), snow = new THREE.Color(0xf3f7fb);
  const haze = new THREE.Color(0xc2d8e3);
  if (scene.fog) haze.lerp(scene.fog.color, .45);
  const light = new THREE.Vector3(-7,10,5).normalize();
  const normal = new THREE.Vector3(), tint = new THREE.Color();
  // An artistic snow tint, not a seasonal snow-cover measurement.
  const snowLine = 5150 - 5010 * Math.abs(Math.sin(site.lat * RAD)) ** 3;
  for (let i = 0; i <= RINGS; i++) {
    const d = i * STEP;
    const r = i === 0 ? 29 : 35 + 55 * Math.pow(d / RANGE, .78);
    const curvature = earthRadius * (1 - Math.cos(d / earthRadius));
    const hazeAmount = .18 + .68 * Math.pow(d / RANGE, .72);
    for (let j = 0; j < SECTORS; j++) {
      const k = i * SECTORS + j;
      const sn = Math.sin(j * ARC), cs = Math.cos(j * ARC);
      const h = samples[k];
      const delta = h - datum - curvature;
      // Preserve angular relief when moving each ring into the render
      // radius, with mild vertical exaggeration for distant ridgelines.
      // Limit near-field slope at subcell distances where an accurate
      // user-supplied altitude can diverge from the coarse grid.
      const slope = delta / Math.max(d, 5200);
      const y = i === 0 ? -.6 : 1.62 + r * .72 * Math.tanh(slope * 2.55);
      positions.set([r * sn, y, -r * cs], k * 3);

      const prev = j === 0 ? k + SECTORS - 1 : k - 1;
      const next = j === SECTORS - 1 ? k - SECTORS + 1 : k + 1;
      if (water[k]) {
        tint.copy(sea);
      } else {
        // Light the actual geographic slopes before distance compression.
        const dr = (samples[i < RINGS ? k + SECTORS : k] - samples[i ? k - SECTORS : k])
          / (i === RINGS || !i ? STEP : 2 * STEP);
        const dt = (samples[next] - samples[prev]) / Math.max(1, 2 * d * ARC);
        const steepness = Math.hypot(dr, dt);
        const bare = Math.max(smooth(h, snowLine - 1750, snowLine - 300), smooth(steepness,.04,.27));
        tint.copy(green).lerp(rock, bare);
        tint.lerp(snow, smooth(h, snowLine - 310, snowLine + 180) * (1 - smooth(steepness,.3,.6)));
        normal.set(-sn * dr - cs * dt, .39, cs * dr - sn * dt).normalize();
        tint.multiplyScalar(.44 + .69 * Math.max(0, normal.dot(light)));
      }
      tint.lerp(haze, hazeAmount).toArray(colors, 3 * k);
      if (i < RINGS) indices.push(k, next, k + SECTORS, next, next + SECTORS, k + SECTORS);
    }
  }
  const geometry = new THREE.BufferGeometry();
  geometry.setAttribute('position', new THREE.BufferAttribute(positions, 3));
  geometry.setAttribute('color', new THREE.BufferAttribute(colors, 3));
  geometry.setIndex(indices);
  const material = new THREE.MeshBasicMaterial({vertexColors:true, fog:false, toneMapped:false});
  const mesh = new THREE.Mesh(geometry, material);
  mesh.name = 'Regional topography';
  const group = new THREE.Group();
  group.name = 'Horizon';
  group.add(mesh);
  scene.add(group);
  return group;
}
