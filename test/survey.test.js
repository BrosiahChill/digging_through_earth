import { test } from 'node:test';
import assert from 'node:assert/strict';
import {
  AREA, CELL, SIDE, MAX_DEPTH, SHOVELS, PACKS, DigSite, makeGame, fromOld,
  count, capacity, full, liters, purchase, unload
} from '../src/survey.js';

const sum = values => values.reduce((total, value) => total + value, 0);
const down = {x:0, y:-1, z:0};

test('the opening dig exposes a quartz seam and the first sale affords either upgrade', () => {
  const g=makeGame(), site=new DigSite();
  const origin={x:0,y:1.64,z:2.46},direction={x:0,y:-Math.sin(.8),z:-Math.cos(.8)};
  let exposed=false;
  assert.equal(site.seamAt(0,.78),0);
  for(let n=0;n<12&&!full(g);n++){
    const {x,z}=site.aim(origin,direction);
    const quartz=g.pack[1];
    site.dig(g,x,z);
    if(site.seamAt(x,z)===1){
      exposed=true;
      assert.ok(g.pack[1]>quartz);
      assert.equal(new DigSite(site.depths).seamAt(x,z),1);
    }
  }
  assert.ok(exposed&&full(g));
  assert.equal(site.seamAt(0,.78),0);
  assert.equal(sum(site.depths),count(g));
  const {earnings}=unload(g);
  assert.ok(earnings>=Math.max(PACKS[1].price,SHOVELS[1].price));
  assert.ok(earnings<PACKS[1].price+SHOVELS[1].price);
});

test('the last partial scoop includes minerals, preserves the footprint and never overfills', () => {
  for (const [packLevel, pack] of PACKS.entries()) {
    const g = makeGame(), site = new DigSite();
    g.packLevel = packLevel;
    assert.ok(liters(capacity(g)) <= pack.liters && liters(capacity(g)+1) > pack.liters);
    g.pack[0] = capacity(g)-500;
    const {units, mineral, pieces} = site.dig(g,0,0);
    assert.equal(units,500);
    assert.ok(mineral > 0 && pieces > 0 && pieces < units);
    assert.equal(g.pack[mineral],pieces);
    assert.equal(count(g),capacity(g));
    assert.ok(full(g));
    assert.equal(sum(site.depths),units);
    assert.ok(site.depth(-.06,0)>0 && site.depth(.06,0)>0);
    assert.ok(site.depth(0,0) < SHOVELS[0].bite/1000);
    assert.equal(site.dig(g,0,0),null);
    assert.equal(sum(site.depths),units);
    assert.equal(g.strokes,1);
    unload(g);
    const next = site.dig(g,0,0);
    assert.equal(sum(site.depths),units+next.units);
  }
});

test('the bench pays once for soil and ore, even when the pack is only partly filled', () => {
  const g = makeGame();
  g.pack = [1000,1000,1000,1000,1000]; // 0.9 L each at $1, $9, $16, $36 and $85 per L.
  const initial = g.pack.slice();
  assert.equal(full(g),false);
  assert.deepEqual(unload(g),{items:initial,earnings:132});
  assert.equal(count(g),0);
  assert.equal(unload(g),null);
  assert.equal(g.cash,132);
  assert.equal(g.trips,1);
  assert.deepEqual(g.delivered,initial);
});

test('upgrades require the exact budget, progress a single tier and stop at the final tier', () => {
  const g = makeGame();
  assert.equal(purchase(g,'unknown'),false);
  for (const [kind,gear] of [['pack',PACKS],['shovel',SHOVELS]]) {
    for (let i=1;i<gear.length;i++) {
      g.cash = gear[i].price-1;
      assert.equal(purchase(g,kind),false);
      assert.equal(g.cash,gear[i].price-1);
      assert.equal(g[kind+'Level'],i-1);
      g.cash++;
      assert.ok(purchase(g,kind));
      assert.equal(g.cash,0);
      assert.equal(g[kind+'Level'],i);
    }
    g.cash = 1000;
    assert.equal(purchase(g,kind),false);
    assert.equal(g.cash,1000);
  }
});

test('successive shovels cut wider, deeper and faster on fresh soil', () => {
  let previous = {width:0, depth:0, seconds:Infinity};
  for (const [level,tool] of SHOVELS.entries()) {
    const g = makeGame(), site = new DigSite();
    g.shovelLevel = level;
    g.packLevel = PACKS.length-1;
    const {units} = site.dig(g,0,0);
    const width = site.depths.filter(mm=>mm>0).length;
    assert.equal(units,sum(site.depths));
    assert.equal(units,count(g));
    assert.ok(width>previous.width && site.deepest>previous.depth && tool.seconds<previous.seconds);
    previous = {width,depth:site.deepest,seconds:tool.seconds};
  }
});

test('old saves retain the site, elapsed time, cash, carried soil and equipment credit', () => {
  const old = {site:{lat:-23,lon:-68},seconds:17,started:true,loaded:4.5,volume:33.3,
    loads:6,cash:72,auger:true};
  const g = fromOld(old);
  assert.deepEqual(g.site,old.site);
  assert.ok(g.started);
  assert.deepEqual([g.seconds,g.trips,g.cash],[17,6,72]);
  assert.equal(count(g),5000);
  assert.equal(sum(g.delivered),32000);
  assert.deepEqual([g.packLevel,g.shovelLevel],[1,1]);
  assert.equal(fromOld({}).shovelLevel,0);
});

test('a saved heightmap resumes to the millimeter and corrupt depths are bounded', () => {
  const g = makeGame(), site = new DigSite();
  site.dig(g,-.42,.54);
  site.dig(g,AREA,-AREA);
  assert.equal(site.dig(g,AREA+CELL,-AREA),null);
  assert.equal(site.depth(-AREA,AREA),0);
  const saved = JSON.parse(JSON.stringify(Array.from(site.depths)));
  const restored = new DigSite(saved);
  assert.deepEqual(restored.depths,site.depths);
  assert.equal(restored.deepest,site.deepest);
  assert.equal(restored.depth(restored.low.x,restored.low.z),restored.deepest);
  restored.dig(g,-.42,.54);
  assert.ok(restored.deepest>site.deepest);
  const center = (SIDE*SIDE-1)/2;
  saved.splice(center,3,-6,132.7,70000);
  const repaired = new DigSite(saved);
  assert.equal(repaired.depth(0,0),0);
  assert.equal(repaired.depth(CELL,0),.133);
  assert.equal(repaired.depth(2*CELL,0),MAX_DEPTH);
  assert.equal(new DigSite([12]).deepest,0);
});

test('the aim ray follows a descent, intersects the sidewall and cannot reach a deep floor from above', () => {
  const g = makeGame(), site = new DigSite(), top = {x:0,y:1.64,z:0};
  g.shovelLevel = SHOVELS.length-1;
  g.packLevel = PACKS.length-1;
  assert.equal(site.aim(top,{x:0,y:0,z:1}),null);
  assert.equal(site.aim({...top,x:AREA+CELL},down),null);
  for (let n=0; n<120 && site.depth(0,0)<MAX_DEPTH; n++) {
    if (full(g)) unload(g);
    const d = site.depth(0,0);
    const hit = site.aim({...top,y:top.y-d},down);
    assert.ok(hit && Math.abs(hit.y+d)<.017);
    assert.ok(site.dig(g,hit.x,hit.z));
    assert.ok(count(g)<=capacity(g));
  }
  assert.equal(site.depth(0,0),MAX_DEPTH);
  assert.equal(site.aim(top,down),null);
  const wall = site.aim({x:0,y:-.5,z:0},{x:.8,y:-.6,z:0});
  assert.ok(wall && wall.x>0 && wall.x<.4 && wall.y<-.5 && wall.y>-1);
  assert.equal(sum(site.depths),sum(g.delivered)+count(g));
  assert.ok(g.delivered.every((qty,i)=>qty+g.pack[i]>0));
});
