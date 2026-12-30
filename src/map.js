import land from 'world-atlas/land-10m.json' with { type: 'json' };
import { feature } from 'topojson-client';
import { elevation, radius, route } from './elevation.js';

export function distanceMeters(lat) {
  return 2 * radius(lat);
}

// TopoJSON joins coastlines across the date line. Unwrap each ring and
// duplicate just the seam-crossing pieces for a flat, editable world map.
let coast;
function coastline() {
  if (coast) return coast;
  coast = [];
  const polygons = feature(land, land.objects.land).features[0].geometry.coordinates;
  for (const polygon of polygons) for (const ring of polygon) {
    let left = Infinity, right = -Infinity, top = -Infinity, bottom = Infinity;
    let prev = ring[0][0], offset = 0;
    const points = ring.map(([lon, lat]) => {
      if (lon - prev > 180) offset -= 360;
      if (lon - prev < -180) offset += 360;
      prev = lon;
      left = Math.min(left, lon + offset);
      right = Math.max(right, lon + offset);
      bottom = Math.min(bottom, lat);
      top = Math.max(top, lat);
      return [lon + offset, lat];
    });
    if (top === bottom) continue; // Synthetic pole ring.
    // The 10m dataset includes a fictional square called Null Island at 0°, 0°.
    if (left > -0.01 && right < 0.01 && bottom > -0.01 && top < 0.01) continue;
    if (offset) {
      // Antarctica encircles the South Pole.
      points.push([points.at(-1)[0], -90], [points[0][0], -90]);
      bottom = -90;
    }
    for (const shift of [-360, 0, 360]) {
      if (right + shift <= -180 || left + shift >= 180) continue;
      coast.push({ left: left + shift, right: right + shift, bottom, top,
        points: shift ? points.map(([x, y]) => [x + shift, y]) : points });
    }
  }
  return coast;
}

export function isLand(lat, lon) {
  if (!Number.isFinite(lat) || !Number.isFinite(lon) || Math.abs(lat) > 90 || Math.abs(lon) > 180) return false;
  if (lon === 180) lon = -180;
  // Use the same even-odd fill as the map, including inland holes.
  let inside = false;
  for (const { left, right, bottom, top, points } of coastline()) {
    if (lon < left || lon > right || lat < bottom || lat > top) continue;
    let [x0, y0] = points.at(-1);
    for (const [x, y] of points) {
      if ((y > lat) !== (y0 > lat) && lon < x + (x0 - x) * (lat - y) / (y0 - y)) inside = !inside;
      x0 = x;
      y0 = y;
    }
  }
  return inside;
}

const clamp = (n, range) => Math.max(-range, Math.min(range, n));
const degrees = (n, axis, digits = 4) =>
  Math.abs(n).toFixed(digits) + '°' + (n === 0 ? '' : axis[n < 0 ? 0 : 1]);
const km = meters => (meters / 1000).toLocaleString('en-US', { minimumFractionDigits: 3, maximumFractionDigits: 3 }) + ' km';
const heightLabel = meters => (meters > 0 ? '+' : '') + meters.toLocaleString('en-US') + ' m';

// The California presets share a latitude and exit at sea level, isolating
// the difference in start elevations when comparing overall route lengths.
const presets = [
  { name: 'Backyard', region: 'Boulder, Colorado', lat: 40.02, lon: -105.27 },
  { name: 'High country', region: 'Sierra Nevada, California', lat: 36.6, lon: -118.27 },
  { name: 'Desert valley', region: 'Death Valley, California', lat: 36.6, lon: -117 }
];

function drawProfile(svg, site, start) {
  svg.replaceChildren();
  if (!site) return;
  // Sample 60 km each way on a great circle heading west and east.
  const phi = site.lat * Math.PI / 180;
  const heights = Array.from({ length: 121 }, (_, index) => {
    const angle = (index - 60) / 6371;
    const lat = Math.asin(Math.sin(phi) * Math.cos(angle)) * 180 / Math.PI;
    const lon = site.lon + Math.atan2(Math.sin(angle), Math.cos(phi) * Math.cos(angle)) * 180 / Math.PI;
    return elevation(lat, lon);
  });
  const low = Math.min(0, start, ...heights), high = Math.max(0, start, ...heights);
  const y = h => (39 - 32 * (h - low) / Math.max(50, high - low)).toFixed(1);
  const points = heights.map((h, i) => (i * 2.2).toFixed(1) + ',' + y(h)).join(' ');
  svg.innerHTML = `
    <path d="M0,43 L${points} L264,43 Z" fill="#68816c" fill-opacity=".5"/>
    <polyline points="${points}" fill="none" stroke="#b2c5a7" stroke-width="1.4"/>
    <path d="M0,${y(0)}h264" stroke="#f8f3e578" stroke-dasharray="3 3"/>
    <path d="M132,2V43" stroke="#ffca58"/>
    <circle cx="132" cy="${y(start)}" r="3.6" fill="#ffca58" stroke="#101f1b"/>
    <g font-size="10" font-family="monospace" fill="#bac7bc">
      <text x="1" y="55">W</text><text x="132" y="55" text-anchor="middle">120 km</text>
      <text x="263" y="55" text-anchor="end">E</text>
    </g>`;
}

// Build a small shaded relief texture once. Readouts always use the full grid.
let relief;
function terrainTexture() {
  if (relief) return relief;
  relief = document.createElement('canvas');
  const w = relief.width = 2160, h = relief.height = 1080;
  const ctx = relief.getContext('2d'), pixels = ctx.createImageData(w, h);
  const previous = new Float32Array(w);
  for (let y = 0; y < h; y++) {
    let west;
    for (let x = 0; x < w; x++) {
      const z = elevation(90 - (y + 0.5) / 6, (x + 0.5) / 6 - 180);
      const slope = x && y ? (west + previous[x] - 2 * z) / 20 : 0;
      const light = 128 + z / (z > 0 ? 62 : 190) + slope;
      const i = (y * w + x) * 4;
      pixels.data[i] = pixels.data[i + 1] = pixels.data[i + 2] = light;
      pixels.data[i + 3] = 255;
      previous[x] = west = z;
    }
  }
  ctx.putImageData(pixels, 0, 0);
  return relief;
}

let landPath, pathZoom;
function drawChart(canvas, view) {
  const ctx = canvas.getContext('2d');
  const w = canvas.width, h = canvas.height, k = w / 360 * view.zoom;
  if (view.zoom !== pathZoom) {
    // Skip subpixel segments only for display. isLand uses every vertex.
    const tolerance = 1 / k;
    landPath = new Path2D();
    for (const { points, left, right, bottom, top } of coastline()) {
      if (right - left < tolerance && top - bottom < tolerance) continue;
      let [px, py] = points[0];
      landPath.moveTo(px, py);
      for (const [x, y] of points) {
        if (Math.abs(x - px) < tolerance && Math.abs(y - py) < tolerance) continue;
        landPath.lineTo(x, y);
        px = x;
        py = y;
      }
      landPath.closePath();
    }
    pathZoom = view.zoom;
  }
  const ox = w / 2 - view.lon * k, oy = h / 2 + view.lat * k;
  ctx.fillStyle = '#112b2c';
  ctx.fillRect(0, 0, w, h);
  ctx.save();
  ctx.setTransform(k, 0, 0, -k, ox, oy);
  ctx.lineJoin = 'round';
  ctx.strokeStyle = '#20403d';
  ctx.lineWidth = 9 / k;
  ctx.stroke(landPath);
  ctx.fillStyle = '#68816c';
  ctx.fill(landPath, 'evenodd');
  ctx.strokeStyle = '#a5b69a';
  ctx.lineWidth = 1.5 / k;
  ctx.stroke(landPath);
  ctx.restore();
  ctx.save();
  ctx.globalCompositeOperation = 'overlay';
  ctx.drawImage(terrainTexture(), ox - 180 * k, oy - 90 * k, 360 * k, 180 * k);
  ctx.restore();

  // Keep the grid and its edge labels legible at all zoom levels.
  const step = 30 / view.zoom;
  ctx.font = '500 22px monospace';
  ctx.textAlign = 'center';
  ctx.fillStyle = '#f0f0da';
  ctx.shadowColor = '#081816';
  ctx.shadowBlur = 5;
  for (let t = -180; t <= 180; t += step) {
    const x = ox + k * t, y = oy - k * t;
    ctx.strokeStyle = t === 0 ? '#f3f5e362' : '#f3f5e322';
    ctx.lineWidth = 1.5;
    ctx.beginPath();
    ctx.moveTo(x, 0); ctx.lineTo(x, h);
    ctx.moveTo(0, y); ctx.lineTo(w, y);
    ctx.stroke();
    const decimals = Number.isInteger(t) ? 0 : 2;
    if (x > 95 && x < w - 80) ctx.fillText(degrees(t, 'WE', decimals), x, 32);
    if (y > 65 && y < h - 20) ctx.fillText(degrees(t, 'SN', decimals), 65, y + 7);
  }
  ctx.shadowBlur = 0;
}

const style = `
  .survey-atlas {
    --paper:#f8f3e5; --accent:#ffca58; --dim:#bac7bc; --rule:#ffffff27;
    position:absolute; inset:0; display:flex; overflow:auto; padding:clamp(12px,3vw,36px);
    color:var(--paper); background:#050f0cbd; backdrop-filter:blur(6px);
    font:14px/1.45 system-ui,sans-serif; text-align:left; letter-spacing:normal; text-transform:none;
    cursor:auto; pointer-events:auto; user-select:text; overscroll-behavior:contain;
  }
  .survey-atlas, .survey-atlas * {box-sizing:border-box}
  .survey-atlas .sheet {
    width:min(1040px,100%); margin:auto; background:#101f1bef; border:1px solid var(--rule);
    padding:clamp(14px,2.4vw,28px); box-shadow:0 18px 90px #0006; border-radius:6px;
  }
  .survey-atlas .row {display:flex; align-items:center; justify-content:space-between; gap:10px}
  .survey-atlas .tag {
    display:block; font:600 11px/1.5 ui-monospace,Consolas,monospace;
    text-transform:uppercase; letter-spacing:.12em; color:var(--dim);
  }
  .survey-atlas .accent {color:var(--accent)}
  .survey-atlas h2 {font:600 clamp(22px,3vw,30px)/1.2 system-ui,sans-serif; letter-spacing:-.03em; margin:3px 0 0}
  .survey-atlas button, .survey-atlas input {
    position:static; width:auto; height:36px; margin:0; border:1px solid var(--rule); background:#ffffff07;
    border-radius:5px; color:var(--paper); padding:0 10px; cursor:pointer; box-shadow:none;
    font:500 15px/1 system-ui,sans-serif; text-transform:none; letter-spacing:normal;
  }
  .survey-atlas button:hover {background:#ffffff16; border-color:#fff7}
  .survey-atlas :focus-visible {outline:2px solid var(--accent); outline-offset:3px}
  .survey-atlas .close {font-size:24px; width:36px; padding:0}
  .survey-atlas .columns {
    display:grid; grid-template-columns:minmax(0,1fr) 264px; gap:clamp(16px,2.4vw,28px);
    margin:20px 0 15px;
  }
  .survey-atlas .chart {
    position:relative; overflow:hidden; border-radius:5px; outline:1px solid var(--rule);
    aspect-ratio:2; cursor:crosshair; touch-action:none; user-select:none;
  }
  .survey-atlas canvas {position:static; display:block; width:100%; height:100%; pointer-events:none}
  .survey-atlas .pin, .survey-atlas .key {
    display:inline-block; width:11px; height:11px; border:2px solid var(--paper); border-radius:50%;
    vertical-align:middle; margin-right:5px; color:var(--paper);
  }
  .survey-atlas .pin {position:absolute; transform:translate(-50%,-50%); width:17px; height:17px;
    box-shadow:0 0 0 2px #0b211f, inset 0 0 0 1px #0b211f; pointer-events:none}
  .survey-atlas .start {background:var(--accent); border-color:var(--accent); color:var(--accent)}
  .survey-atlas .pin.start {outline:2px solid currentColor; outline-offset:5px}
  .survey-atlas .pin.blocked {background:#112b2c}
  .survey-atlas .tools {margin-top:10px; color:var(--dim); font-size:13px; flex-wrap:wrap}
  .survey-atlas .tools button {font-size:18px; height:32px; min-width:32px; padding:0 7px}
  .survey-atlas .presets {display:flex; gap:5px}
  .survey-atlas .presets button {font-size:13px; padding:0 9px}
  .survey-atlas .presets button[aria-pressed=true] {border-color:#ffca5880; color:var(--accent); background:#ffca5810}
  .survey-atlas .profile {display:none}
  @media (min-width:950px) and (min-height:750px) {
    .survey-atlas .profile {display:block; width:100%; height:57px; margin-top:5px}
  }
  @media (max-width:960px) {
    .survey-atlas .presets {order:1; width:100%}
    .survey-atlas .presets button {flex:1; padding:0 4px; font-size:12px}
  }
  .survey-atlas .hint.delta {margin-top:4px; color:var(--accent)}
  .survey-atlas button[data-zoom="1"] {font:13px ui-monospace,monospace; width:52px}
  .survey-atlas button:disabled {opacity:.45; cursor:default}
  .survey-atlas form {display:flex; flex-direction:column; margin:0; gap:12px}
  .survey-atlas label {min-width:0; flex:1}
  .survey-atlas input {
    background:#091611; margin-top:5px; font:14px ui-monospace,Consolas,monospace;
    padding:0 8px; width:100%; height:40px; cursor:text; user-select:text; appearance:textfield;
  }
  .survey-atlas input::-webkit-inner-spin-button {appearance:none}
  .survey-atlas input::placeholder {color:#afbaaf}
  .survey-atlas .override {display:block; margin-top:10px}
  .survey-atlas .hint {font-size:13px; color:var(--dim); margin-top:7px}
  .survey-atlas .details {border-top:1px solid var(--rule); padding-top:10px}
  .survey-atlas .value {margin-top:3px; font-variant-numeric:tabular-nums; font-size:16px}
  .survey-atlas .distance {font-size:25px; font-weight:550; line-height:1.15; letter-spacing:-.025em}
  .survey-atlas button.accept {width:100%; height:44px; color:#101913; background:var(--accent); font-weight:650; margin-top:auto}
  .survey-atlas button.accept:enabled:hover {background:#ffda88}
  .survey-atlas .note {border-top:1px solid var(--rule); padding-top:12px; font-size:12px; color:var(--dim)}
  @media (max-width:800px) {
    .survey-atlas .columns {grid-template-columns:1fr; margin-top:14px}
    .survey-atlas form {gap:12px}
    .survey-atlas .details {padding-top:9px}
    .survey-atlas .sheet {max-width:620px}
  }
`;

export function openAtlas(host, site, onAccept, onClose) {
  host.innerHTML = `
    <style>${style}</style>
    <div class="survey-atlas">
      <section class="sheet" role="dialog" aria-modal="true" aria-labelledby="survey-title">
        <div class="row">
          <div><span class="tag accent">Site survey</span><h2 id="survey-title">Choose a starting point</h2></div>
          <button class="close" type="button" aria-label="Close map">×</button>
        </div>
        <div class="columns">
          <div>
            <div class="chart">
              <canvas width="1600" height="800" role="img" aria-label="World map. Select land or enter coordinates in the fields."></canvas>
              <span class="pin exit"></span><span class="pin start"></span>
            </div>
            <div class="row tools">
              <div><span class="key start"></span>Start &nbsp; <span class="key"></span>Exit</div>
              <div class="presets" role="group" aria-label="Example sites">
                ${presets.map((p, i) => `<button type="button" data-preset="${i}" title="${p.region}">${p.name}</button>`).join('')}
              </div>
              <div>
                <button type="button" data-zoom="0.5" aria-label="Zoom out">−</button>
                <button type="button" data-zoom="1" aria-label="Reset zoom">1×</button>
                <button type="button" data-zoom="2" aria-label="Zoom in">+</button>
              </div>
            </div>
            <div class="hint">Select land on the map or enter decimal degrees. Zoom in and drag to explore. Water starts unlock after 3 land crossings.</div>
          </div>
          <form novalidate>
            <div>
              <div class="row">
                <label><span class="tag">Latitude °</span><input name="lat" type="number" min="-90" max="90" step="any" required></label>
                <label><span class="tag">Longitude °</span><input name="lon" type="number" min="-180" max="180" step="any" required></label>
              </div>
              <div class="hint">Use negative values for south and west.</div>
              <label class="override">
                <span class="tag">Start height override (m)</span>
                <input name="height" type="number" min="-500" max="9000" step="any" aria-describedby="survey-height">
              </label>
              <div class="hint" id="survey-height">Optional · Meters above sea level</div>
            </div>
            <div>
              <div class="tag status" role="status"></div>
              <svg class="profile" viewBox="0 0 264 57" role="img" aria-label="Approximate terrain 60 km west and east of the start. The dot marks the start height and the dashed line marks sea level."></svg>
            </div>
            <div class="details">
              <span class="tag endpoint"></span>
              <div class="value coordinates"></div>
              <div class="hint seafloor"></div>
            </div>
            <div>
              <span class="tag">Via Earth’s center · WGS 84</span>
              <div class="value distance"></div>
              <div class="hint delta"></div>
            </div>
            <button type="submit" class="accept">Use this site</button>
          </form>
        </div>
        <div class="note">Changing sites keeps your progress. The landscape is representative. Approximate terrain from NOAA ETOPO1 sampled every 4 arcminutes (~7.4 km at the equator). Coastlines from Natural Earth at 1:10 million via World Atlas. Small islands, peaks and valleys may be missing.</div>
      </section>
    </div>`;

  const find = selector => host.querySelector(selector);
  const chart = find('.chart'), canvas = find('canvas'), form = find('form');
  const { lat, lon, height } = form.elements;
  const presetButtons = host.querySelectorAll('[data-preset]');
  const view = { lat: 0, lon: 0, zoom: 1 };
  let selection, exit;
  const place = (pin, point) => {
    pin.style.display = point ? 'block' : 'none';
    if (!point) return;
    pin.style.left = 50 + (point.lon - view.lon) * view.zoom / 3.6 + '%';
    pin.style.top = 50 + (view.lat - point.lat) * view.zoom / 1.8 + '%';
  };
  function showPins() {
    place(find('.pin.start'), selection);
    place(find('.pin.exit'), exit);
  }
  function center(point) {
    view.lat = clamp(point.lat, 90 - 90 / view.zoom);
    view.lon = clamp(point.lon, 180 - 180 / view.zoom);
    drawChart(canvas, view);
    showPins();
  }
  function update() {
    const valid = lat.validity.valid && lon.validity.valid;
    selection = valid ? { lat: lat.valueAsNumber, lon: lon.valueAsNumber } : null;
    const onLand = valid && isLand(selection.lat, selection.lon);
    if (selection && height.validity.valid && height.value !== '') selection.height = height.valueAsNumber;
    const estimate = valid ? Math.round(elevation(selection.lat, selection.lon)) : 0;
    height.placeholder = valid ? 'Auto · ' + heightLabel(estimate) : 'Auto';
    const suspect = onLand && (estimate < -500 || estimate > 9000);
    const allowed = onLand && height.validity.valid && !(suspect && height.value === '');
    const trip = valid ? route(selection.lat, selection.lon, selection.height) : null;
    exit = valid ? { lat: -selection.lat, lon: selection.lon + (selection.lon >= 0 ? -180 : 180) } : null;
    find('.status').textContent = !valid ? 'Latitude ±90° · Longitude ±180°' :
      !onLand ? 'Water locked · Select land' :
      !height.validity.valid ? 'Use a height from −500 to 9,000 m' :
      !allowed ? 'Unreliable terrain · Enter a height' :
      'Land · ' + heightLabel(trip.start) + (height.value === '' ? ' estimated' : ' override');
    find('.status').classList.toggle('accent', !allowed);
    find('.pin.start').classList.toggle('blocked', !allowed);
    find('.endpoint').textContent = !exit ? 'Exit' : trip.ocean ? 'Exit · Water' : 'Exit · Land';
    find('.coordinates').textContent = exit ? degrees(exit.lat, 'SN') + '  /  ' + degrees(exit.lon, 'WE') : '—';
    find('.seafloor').textContent = !allowed ? '' : trip.ocean ?
      km(trip.solid) + ' to seafloor (' + heightLabel(trip.end) + ')' :
      'Estimated elevation ' + heightLabel(trip.end);
    find('.distance').textContent = allowed ? km(trip.total) : '—';
    // With the same latitude and exit, the route changes by the start height.
    find('.delta').textContent = allowed ? heightLabel(trip.start) + ' vs. a sea-level start' : '';
    drawProfile(find('.profile'), allowed ? selection : null, trip?.start);
    for (const button of presetButtons) {
      const preset = presets[button.dataset.preset];
      const matches = selection?.lat === preset.lat && selection.lon === preset.lon && !height.value;
      button.setAttribute('aria-pressed', String(matches));
    }
    find('.accept').disabled = !allowed;
    showPins();
  }
  function select(point) {
    lat.value = point.lat;
    lon.value = point.lon;
    height.value = point.height ?? '';
    update();
  }
  for (const button of presetButtons) button.onclick = () => {
    select(presets[button.dataset.preset]);
    if (view.zoom > 1) center(selection);
  };
  form.oninput = e => {
    if (e.target !== height) height.value = '';
    update();
    if (e.target !== height && selection && view.zoom > 1) center(selection);
  };
  form.onsubmit = e => {
    e.preventDefault();
    update();
    if (selection && !find('.accept').disabled) onAccept(selection);
  };
  find('.close').onclick = () => onClose();
  find('.sheet').onkeydown = e => {
    if (e.key !== 'Tab') return;
    const focusable = host.querySelectorAll('button:enabled,input');
    const first = focusable[0], last = focusable[focusable.length - 1];
    if (e.shiftKey && e.target === first) { e.preventDefault(); last.focus(); }
    if (!e.shiftKey && e.target === last) { e.preventDefault(); first.focus(); }
  };
  const zoomButtons = host.querySelectorAll('[data-zoom]');
  function zoom(factor) {
    view.zoom = factor === 1 ? 1 : Math.max(1, Math.min(16, view.zoom * factor));
    zoomButtons[0].disabled = view.zoom === 1;
    zoomButtons[1].textContent = view.zoom + '×';
    zoomButtons[2].disabled = view.zoom === 16;
    center(selection || view);
  }
  for (const button of zoomButtons) button.onclick = () => zoom(Number(button.dataset.zoom));

  let drag;
  chart.onpointerdown = e => {
    if (!e.isPrimary || e.button !== 0) return;
    chart.setPointerCapture(e.pointerId);
    drag = { id: e.pointerId, x: e.clientX, y: e.clientY, lat: view.lat, lon: view.lon };
  };
  chart.onpointermove = e => {
    if (e.pointerId !== drag?.id || view.zoom === 1) return;
    const dx = e.clientX - drag.x, dy = e.clientY - drag.y;
    if (!drag.moved && Math.hypot(dx, dy) < 4) return;
    drag.moved = true;
    const scale = 360 / chart.getBoundingClientRect().width / view.zoom;
    center({ lon: drag.lon - dx * scale, lat: drag.lat + dy * scale });
  };
  chart.onpointerup = e => {
    if (e.pointerId !== drag?.id || drag.moved) return;
    const box = chart.getBoundingClientRect();
    const x = (e.clientX - box.left) / box.width - 0.5;
    const y = (e.clientY - box.top) / box.height - 0.5;
    if (Math.abs(x) > 0.5 || Math.abs(y) > 0.5) return;
    select({ lon: +(view.lon + x * 360 / view.zoom).toFixed(5),
      lat: +(view.lat - y * 180 / view.zoom).toFixed(5) });
  };
  chart.onlostpointercapture = () => { drag = null; };
  select(site);
  zoom(1);
  find('.close').focus({ preventScroll: true });
}
