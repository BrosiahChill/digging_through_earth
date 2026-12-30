// Draws every icon in assets/icons. Run with: node tools/make_icons.mjs
// Names, colours and shapes come from scripts/gear.gd and scripts/geology.gd.
import fs from 'node:fs';
import path from 'node:path';
const root = path.join(import.meta.dirname, '..');
const gear = fs.readFileSync(path.join(root, 'scripts/gear.gd'), 'utf8');
const geology = fs.readFileSync(path.join(root, 'scripts/geology.gd'), 'utf8');
const INK = '#17130f';
const rgb = h => [0, 2, 4].map(i => parseInt(h.slice(i, i + 2), 16));
// t above 0 mixes towards white, below 0 towards black.
const tone = (h, t) => '#' + rgb(h).map(v => Math.round(t > 0 ? v + (255 - v) * t : v * (1 + t)).toString(16).padStart(2, '0')).join('');
const poly = (pts, fill, extra = '') => `<polygon points="${pts.map(p => p.map(v => +v.toFixed(1)).join(',')).join(' ')}" fill="${fill}" ${extra}/>`;
const line = (d, color, w = 3) => `<path d="${d}" fill="none" stroke="${color}" stroke-width="${w}" stroke-linecap="round" stroke-linejoin="round"/>`;
const shape = (d, fill, w = 4) => `<path d="${d}" fill="${fill}" stroke="${INK}" stroke-width="${w}" stroke-linejoin="round"/>`;
const rim = (pts, w = 4) => poly(pts, 'none', `stroke="${INK}" stroke-width="${w}" stroke-linejoin="round"`);
const circle = (x, y, r, fill, w = 0) => `<circle cx="${x}" cy="${y}" r="${r}" fill="${fill}"${w ? ` stroke="${INK}" stroke-width="${w}"` : ''}/>`;
let seed = 1;
const rnd = () => (seed = (seed * 16807) % 2147483647) / 2147483647;

function crystal(c, x, y, w, h, tilt) {
  const a = tilt * Math.PI / 180, at = (u, v) => [x + u * Math.cos(a) - v * Math.sin(a), y + u * Math.sin(a) + v * Math.cos(a)];
  const L = at(-w, 0), M1 = at(-w * .3, 0), M2 = at(w * .5, 0), R = at(w, 0), l = at(-w, -h), m1 = at(-w * .3, -h * .92), m2 = at(w * .5, -h * .92), r = at(w, -h), t = at(-w * .05, -h - w * 1.3);
  return poly([L, M1, m1, l], tone(c, .15)) + poly([M1, M2, m2, m1], tone(c, .45)) + poly([M2, R, r, m2], tone(c, -.3))
    + poly([l, m1, t], tone(c, .3)) + poly([m1, m2, t], tone(c, .65)) + poly([m2, r, t], tone(c, -.12)) + rim([L, R, r, t, l]);
}
function cube(c, x, y, s) {
  const k = s * .5, T = [x, y - s], a = [x - s * .87, y - k], b = [x + s * .87, y - k], m = [x, y], d = [x - s * .87, y + k], e = [x + s * .87, y + k], B = [x, y + s];
  return poly([T, b, m, a], tone(c, .45)) + poly([a, m, B, d], c0(c)) + poly([m, b, e, B], tone(c, -.35)) + rim([T, b, e, B, d, a]);
}
const c0 = c => '#' + c;
const shapes = {
  pile(c) {
    let s = shape('M8 76 Q14 58 30 50 Q38 28 50 26 Q62 28 67 46 Q84 56 88 76 Q48 86 8 76Z', c0(c));
    s += `<path d="M14 72 Q22 58 34 53 Q42 34 50 31 Q52 44 44 56 Q34 70 14 72Z" fill="${tone(c, .22)}"/>`;
    for (const [x, y, r] of [[30, 66, 3.5], [44, 46, 3], [56, 62, 4], [68, 66, 3], [60, 44, 2.6], [40, 72, 2.6], [76, 72, 2.6]]) s += circle(x, y, r, tone(c, -.35));
    for (const [x, y, r] of [[36, 60, 2.5], [51, 38, 2.2], [66, 56, 2.5], [50, 72, 2.5]]) s += circle(x, y, r, tone(c, .5));
    return s;
  },
  stones(c) {
    return [['M10 72 Q8 54 26 52 Q44 52 44 70 Q42 82 26 82 Q12 82 10 72Z', -.12], ['M50 74 Q48 54 68 54 Q88 56 86 74 Q82 84 68 84 Q52 84 50 74Z', .05], ['M28 48 Q28 28 48 26 Q70 26 70 44 Q68 58 48 58 Q30 58 28 48Z', .2]]
      .map(([d, t]) => shape(d, tone(c, t))).join('') + line('M38 38 Q44 32 52 33', tone(c, .7)) + line('M60 66 Q64 61 70 62', tone(c, .6)) + line('M18 64 Q21 59 27 59', tone(c, .5));
  },
  lump(c) {
    const o = [[12, 58], [22, 32], [46, 16], [72, 24], [86, 50], [76, 76], [44, 84], [20, 76]], p = [40, 44], q = [62, 54];
    return poly([o[0], o[1], p], tone(c, .12)) + poly([o[1], o[2], p], tone(c, .42)) + poly([o[2], o[3], q, p], tone(c, .24)) + poly([o[3], o[4], q], c0(c))
      + poly([o[4], o[5], q], tone(c, -.35)) + poly([o[5], o[6], q], tone(c, -.45)) + poly([o[6], p, q], tone(c, -.2)) + poly([o[6], o[7], o[0], p], tone(c, -.12)) + rim(o) + line('M30 34 L43 25', tone(c, .75));
  },
  crystals: c => crystal(c, 30, 80, 10, 34, -20) + crystal(c, 68, 80, 10, 30, 22) + crystal(c, 49, 84, 13, 50, 2),
  cubes: c => cube(c, 60, 38, 24) + cube(c, 34, 60, 25) + cube(c, 71, 70, 16),
  block(c) {
    const a = [12, 40], b = [36, 22], d = [84, 30], e = [62, 50], f = [66, 82], g = [18, 72], h = [88, 60];
    return poly([a, b, d, e], tone(c, .5)) + poly([a, e, f, g], c0(c)) + poly([e, d, h, f], tone(c, -.32)) + rim([a, b, d, h, f, g])
      + line('M22 52 L56 60', tone(c, .55), 2.5) + line('M24 62 L44 67', tone(c, -.2), 2.5) + line('M72 48 L75 66', tone(c, -.5), 2.5);
  },
  sheets(c) {
    let s = '';
    for (let i = 4; i >= 0; i--) {
      const x = [0, 3, -2, 4, 0][i], y = 40 + i * 9, o = [[14, y], [32, y - 16], [66, y - 16], [84, y], [64, y + 15], [30, y + 15]].map(([u, v]) => [u + x, v]);
      s += poly(o, i ? tone(c, i % 2 ? -.3 : -.1) : tone(c, .3), `stroke="${INK}" stroke-width="3.5" stroke-linejoin="round"`);
    }
    return s + poly([[30, 40], [40, 29], [54, 29], [38, 48]], tone(c, .65));
  },
  octahedron(c) {
    const T = [48, 8], B = [48, 88], L = [12, 50], R = [84, 46], F = [40, 58];
    return poly([T, L, F], tone(c, .4)) + poly([T, F, R], tone(c, .08)) + poly([L, F, B], tone(c, -.2)) + poly([F, R, B], tone(c, -.45)) + rim([T, R, B, L]) + line('M43 24 L28 44', tone(c, .75));
  },
  nugget(c) {
    return shape('M12 58 Q10 42 26 38 Q30 20 48 20 Q64 18 70 34 Q88 38 86 56 Q86 72 70 74 Q56 86 40 78 Q16 78 12 58Z', c0(c))
      + `<path d="M20 54 Q20 44 32 44 Q34 28 48 27 Q58 27 60 36 Q46 38 44 50 Q34 52 32 62 Q20 64 20 54Z" fill="${tone(c, .38)}"/>`
      + `<path d="M56 74 Q74 70 80 54 Q84 68 68 70 Q62 78 50 77Z" fill="${tone(c, -.35)}"/>` + line('M50 56 Q58 48 70 52', tone(c, -.3)) + circle(40, 36, 4, tone(c, .85)) + circle(29, 51, 2.6, tone(c, .8));
  },
  gem(c) {
    const o = [[28, 18], [68, 18], [88, 42], [48, 86], [8, 42]], a = [32, 42], b = [64, 42], m = [48, 18];
    return poly([o[4], o[0], a], tone(c, .3)) + poly([o[0], m, a], tone(c, .55)) + poly([m, b, a], tone(c, .75)) + poly([m, o[1], b], tone(c, .35)) + poly([o[1], o[2], b], tone(c, -.05))
      + poly([o[4], a, o[3]], tone(c, .05)) + poly([a, b, o[3]], tone(c, .2)) + poly([b, o[2], o[3]], tone(c, -.35)) + rim(o);
  },
};
function tile(c, look) {
  seed = 7 + look.length * 31 + parseInt(c, 16) % 1000;
  let s = `<clipPath id="k"><rect x="8" y="8" width="80" height="80" rx="16"/></clipPath><g clip-path="url(#k)"><rect x="8" y="8" width="80" height="80" fill="${c0(c)}"/>`;
  const dots = (n, r0, r1, tones) => { for (let i = 0; i < n; i++) s += circle(+(8 + rnd() * 80).toFixed(1), +(8 + rnd() * 80).toFixed(1), +(r0 + rnd() * (r1 - r0)).toFixed(1), tone(c, tones[i % tones.length])); };
  const wave = (y, w, t, bend) => { s += line(`M4 ${y} Q28 ${y - bend} 48 ${y} T92 ${y}`, tone(c, t), w); };
  if (look === 'soil') dots(34, 1.5, 4.5, [-.35, .25, -.2]);
  if (look === 'grains') { for (const y of [28, 50, 70]) wave(y, 5, -.18, 5); dots(60, 1.2, 2.4, [.35, -.3]); }
  if (look === 'pebbles') { dots(10, 7, 12, [.25, -.2, .1]); dots(20, 1.5, 4, [-.35, .35]); }
  if (look === 'laminated') for (let y = 14, i = 0; y < 90; y += 8, i++) wave(y, i % 2 ? 2.5 : 4, i % 2 ? .28 : -.3, 2);
  if (look === 'banded') for (let y = 12, i = 0; y < 100; y += 11, i++) wave(y, i % 2 ? 6 : 4, i % 2 ? .35 : -.4, 10);
  if (look === 'speckled') for (let i = 0; i < 46; i++) { const x = 8 + rnd() * 80, y = 8 + rnd() * 80, r = 3 + rnd() * 5, a = rnd() * 6; s += poly([0, 1.7, 3.3, 4.8].map(t => [x + r * Math.cos(a + t), y + r * Math.sin(a + t)]), tone(c, [.45, -.45, .2, -.2][i % 4])); }
  if (look === 'fossils') { dots(24, 1.2, 3, [-.2, .3]); for (const [x, y, r] of [[32, 34, 13], [64, 60, 15]]) { s += circle(x, y, r, tone(c, .35)); s += line(`M${x} ${y} m-3 0 a3 3 0 1 1 6 1 a6 6 0 1 1 -11 -2 a9 9 0 0 1 16 -2`, tone(c, -.4), 2.5); } wave(82, 4, -.2, 3); }
  return s + `<rect x="8" y="8" width="80" height="14" fill="#ffffff" fill-opacity="0.13"/></g><rect x="8" y="8" width="80" height="80" rx="16" fill="none" stroke="${INK}" stroke-width="4"/>`;
}
const at45 = s => `<g transform="rotate(45 48 48)">${s}</g>`;
const bar = (x, y, w, h, f, r = 3) => `<rect x="${x}" y="${y}" width="${w}" height="${h}" rx="${r}" fill="${f}" stroke="${INK}" stroke-width="4"/>`;
const shovel = (blade, w, wood) => at45(bar(44, 6, 8, 50, wood) + bar(34, 0, 28, 9, wood) + shape(`M${48 - w} 54 L${48 + w} 54 L${48 + w} 76 Q${48 + w * .7} 94 48 98 Q${48 - w * .7} 94 ${48 - w} 76Z`, blade) + line(`M${48 - w * .5} 62 L${48 - w * .5} 78`, '#ffffff', 3));
const pack = (c, w, h, extra) => { const x = 48 - w / 2, y = 86 - h; return line(`M38 ${y + 4} Q38 ${y - 12} 48 ${y - 12} Q58 ${y - 12} 58 ${y + 4}`, INK, 5) + bar(x - 7, y + h * .45, 14, h * .42, tone(c, -.25), 6) + bar(x + w - 7, y + h * .45, 14, h * .42, tone(c, -.25), 6) + bar(x, y, w, h, c0(c), 13) + bar(x + 7, y + h * .52, w - 14, h * .36, tone(c, .18), 6) + shape(`M${x} ${y + 13} Q${x} ${y} ${x + 13} ${y} L${x + w - 13} ${y} Q${x + w} ${y} ${x + w} ${y + 13} L${x + w} ${y + h * .32} Q48 ${y + h * .48} ${x} ${y + h * .32}Z`, tone(c, -.12)) + bar(44, y + h * .32, 8, 11, '#e8c35a', 2) + extra; };
const shirt = (c, extra) => shape('M32 14 L14 26 L6 52 L20 57 L25 44 L25 86 L71 86 L71 44 L76 57 L90 52 L82 26 L64 14 Q48 26 32 14Z', c0(c)) + `<path d="M28 42 L28 83 L40 83 L38 26 Z" fill="${tone(c, .25)}"/>` + extra;
const suit = (c, visor, extra) => shape('M28 46 L12 54 L8 80 L22 82 L26 70 L26 90 L70 90 L70 70 L74 82 L88 80 L84 54 L68 46Z', c0(c)) + `<path d="M29 52 L29 87 L40 87 L39 50Z" fill="${tone(c, .3)}"/>` + extra + shape('M24 34 Q24 6 48 6 Q72 6 72 34 Q72 52 48 52 Q24 52 24 34Z', tone(c, .12)) + `<rect x="31" y="20" width="34" height="19" rx="9" fill="${visor}" stroke="${INK}" stroke-width="3.5"/>` + line('M38 27 L46 25', '#ffffff', 3);
const snow = (x, y, r, c) => [0, 60, 120].map(a => { const t = a * Math.PI / 180, u = r * Math.cos(t), v = r * Math.sin(t); return line(`M${(x - u).toFixed(1)} ${(y - v).toFixed(1)} L${(x + u).toFixed(1)} ${(y + v).toFixed(1)}`, c, 3); }).join('');
const bucket = (c, y) => line(`M30 ${y} Q48 ${y - 26} 66 ${y}`, INK, 5) + line(`M48 4 L48 ${y - 12}`, '#8b7a5a', 5) + shape(`M24 ${y} L72 ${y} L65 ${y + 36} L31 ${y + 36}Z`, c) + `<path d="M29 ${y + 4} L38 ${y + 4} L40 ${y + 32} L34 ${y + 32}Z" fill="#ffffff" fill-opacity="0.35"/>`;
const own = {
  'Quartzite': shapes.lump('d9cbbd') + line('M24 62 L38 50 L56 60 L74 46', '#ffffff', 4),
  'Dolerite': shapes.lump('2b323b') + line('M14 56 L32 58 L44 44 L62 54 L84 50 M44 44 L48 18 M32 58 L34 80 M62 54 L66 78', '#ff7a2e', 4),
  'Garden spade': shovel('#a9b0b2', 13, '#b98452'), 'Steel digging shovel': shovel('#c9d4da', 16, '#a0683a'),
  'Reinforced shovel': shovel('#8fa6b8', 18, '#c2453a') , 'Wide scoop shovel': shovel('#e0b04a', 23, '#3f4a50'),
  'Jackhammer': at45(bar(43, 60, 10, 24, '#b6bfc4') + shape('M43 82 L53 82 L48 100Z', '#b6bfc4') + bar(34, 18, 28, 44, '#e8a81e', 6) + line('M36 32 L60 32 M36 42 L60 42 M36 52 L60 52', INK, 3) + bar(18, 6, 60, 10, '#2f3639', 5)),
  'Rock drill': at45(shape('M40 52 L56 52 L54 88 L48 102 L42 88Z', '#b6bfc4') + line('M41 62 L55 56 M42 73 L55 66 M43 84 L54 77', INK, 3) + bar(32, 14, 32, 40, '#d9591f', 8) + bar(38, 22, 20, 18, '#2f3639', 3) + bar(20, 4, 56, 10, '#2f3639', 5)),
  'Boring machine': circle(48, 48, 40, '#e8a81e', 4) + circle(48, 48, 31, '#2f3639', 3) + [0, 60, 120, 180, 240, 300].map(a => `<g transform="rotate(${a} 48 48)">${bar(44, 19, 8, 24, '#e8a81e', 2)}${circle(48, 25, 4, '#dfe6e9', 2)}</g>`).join('') + circle(48, 48, 9, '#dfe6e9', 4),
  'Canvas pack': pack('b79a68', 46, 54, ''), 'Trail pack': pack('5d8a57', 50, 60, ''), 'Frame pack': pack('3f78a8', 52, 66, line('M20 14 L20 90 M76 14 L76 90', '#c9d4da', 5)),
  'Expedition pack': pack('c2453a', 56, 62, bar(18, 12, 60, 15, '#e8c35a', 7) + line('M32 13 L32 26 M64 13 L64 26', INK, 3)),
  'No hoist': `<g opacity="0.4">${bucket('#8a9094', 46)}</g>`, 'Bucket hoist': bucket('#a9b0b2', 46),
  'Powered hoist': bucket('#e8a81e', 52) + bar(24, 4, 48, 20, '#2f3639', 5) + shape('M50 6 L42 15 L48 15 L46 22 L55 12 L49 12Z', '#ffd84a', 1),
  'Conveyor belt': shape('M14 62 L70 24 Q86 18 88 32 Q88 40 80 44 L26 82 Q12 88 8 76 Q7 68 14 62Z', '#2f3639') + circle(19, 73, 7, '#c9d4da', 3) + circle(77, 33, 7, '#c9d4da', 3) + shape('M24 46 L36 38 L44 46 L34 54Z', '#ffc93c', 3) + shape('M46 30 L58 20 L67 28 L56 38Z', '#c22f3e', 3) + line('M40 76 L40 90 M66 58 L66 90', '#8a9094', 5),
  'Work clothes': shirt('5b7fa6', line('M48 26 L48 82', INK, 3) + circle(48, 42, 2.5, '#fff') + circle(48, 58, 2.5, '#fff') + bar(55, 42, 11, 13, tone('5b7fa6', -.2), 2)),
  'Cooling vest': shape('M34 12 L22 20 L22 86 L74 86 L74 20 L62 12 Q58 34 48 36 Q38 34 34 12Z', '#e9f3f7') + line('M48 38 L48 84', INK, 3) + snow(35, 60, 8, '#2f9bd8') + snow(61, 60, 8, '#2f9bd8'),
  'Liquid-cooled suit': shirt('dfe7ea', line('M32 36 Q48 44 64 36 M30 50 Q48 60 66 50 M30 64 Q48 74 66 64 M30 77 Q48 85 66 77', '#2f9bd8', 4)),
  'Aluminised suit': suit('b9c4cc', '#d9a53a', line('M48 56 L48 86', INK, 3)),
  'Volcano suit': suit('dfe3e6', '#ff7a2e', shape('M48 58 Q60 70 55 80 Q50 86 43 81 Q37 74 44 68 Q46 64 48 58Z', '#ff7a2e', 3)),
  'Ceramic suit': suit('f0e6d2', '#3b4a55', line('M30 62 L66 62 M30 74 L66 74 M42 52 L42 62 M56 62 L56 74 M42 74 L42 87', '#a08c68', 3)),
  'Deep crust suit': suit('3a3f4a', '#5fe0ff', circle(48, 68, 9, '#5fe0ff', 3) + circle(48, 68, 4, '#ffffff') + line('M34 56 L34 84 M62 56 L62 84', '#e8a81e', 3)),
};
const out = path.join(root, 'assets/icons');
let n = 0;
const save = (name, body) => { fs.writeFileSync(path.join(out, name.toLowerCase().replace(/[ -]/g, '_') + '.svg'), `<svg xmlns="http://www.w3.org/2000/svg" width="96" height="96" viewBox="0 0 96 96">${body}</svg>\n`); n++; };
for (const [, name, color, kind] of gear.matchAll(/"([^"]+)": \[[\d.]+, "(\w{6})", "(\w+)"\]/g)) save(name, shapes[kind](color));
for (const [, name, color, look] of geology.matchAll(/"name": "([^"]+)", "top": [\d.]+, "color": "(\w{6})", "look": "(\w+)"/g)) save('layer ' + name, tile(color, look));
for (const [name, body] of Object.entries(own)) save(name, body);
console.log(n + ' icons');
