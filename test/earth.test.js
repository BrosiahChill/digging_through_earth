import { readFileSync } from 'node:fs';
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { Scene } from 'three';
import { initTerrain, elevation, radius, route } from '../src/elevation.js';
import { isLand } from '../src/map.js';
import { createHorizon } from '../src/horizon.js';

await initTerrain(readFileSync(new URL('../data/etopo1-4m.gz', import.meta.url)), isLand);

function close(actual, expected, tolerance = 1e-6) {
  assert.ok(Math.abs(actual - expected) <= tolerance,
    `Expected ${actual} to be within ${tolerance} m of ${expected}`);
}

test('WGS 84 gives different equatorial, midlatitude and polar distances in meters', () => {
  close(radius(0), 6_378_137);
  close(radius(45), 6_367_489.544, .001);
  close(radius(90), 6_356_752.314, .001);
  close(radius(-90), radius(90));
  close(radius(-45), radius(45));
  close(route(0, 37, 0).total, 12_756_274);
  close(route(-90, 0, 0).total, 12_713_504.628, .001);
});

test('coastlines distinguish land, open water and invalid starting coordinates', () => {
  for (const point of [[40.02, -105.27], [-23, -68], [-90, 0], [31.86, 35.50]]) {
    assert.equal(isLand(...point), true, String(point));
  }
  for (const point of [[0, -150], [11.35, 142.2], [0, 180], [0, -180], [90.1, 0], [0, 180.1], [NaN, 0]]) {
    assert.equal(isLand(...point), false, String(point));
  }
});

test('the relief grid preserves mountains, valleys and deep ocean in both hemispheres', () => {
  // Tolerances refer to the bundled 4 arcminute samples, not surveyed peaks.
  close(elevation(27.9881, 86.925), 7256, 10);
  close(elevation(-23, -68), 2924, 5);
  close(elevation(31.86, 35.5), -315, 10);
  close(elevation(11.35, 142.2), -10237, 20);
});

test('terrain interpolates between neighboring samples and wraps at the date line', () => {
  const step = 1 / 15;
  const corners = [[40, -105], [40, -105 + step], [40 + step, -105], [40 + step, -105 + step]];
  const mean = corners.reduce((acc, point) => acc + elevation(...point) / 4, 0);
  close(elevation(40 + step / 2, -105 + step / 2), mean);
  close(elevation(-17, 180), elevation(-17, -180));
  close(elevation(-17, 180.25), elevation(-17, -179.75));
  close(elevation(-90, 0), elevation(-90, 165));
});

test('a land start with an ocean exit reaches the seafloor before the sea surface', () => {
  const trip = route(40.02, -105.27);
  assert.equal(trip.ocean, true);
  assert.equal(trip.start, Math.round(elevation(40.02, -105.27)));
  assert.equal(trip.end, Math.round(elevation(-40.02, 74.73)));
  close(trip.start, 1682, 1);
  close(trip.end, -3969, 1);
  close(trip.center, 6_371_019.52, .01);
  close(trip.total, 12_740_357.04, .01);
  close(trip.solid, trip.center + radius(40.02) + trip.end);
  close(trip.water, -trip.end);
  close(trip.solid + trip.water, trip.total);
});

test('at the same latitude, moving uphill changes the center distance and exit profile', () => {
  const foothills = route(40.02, -105.27);
  const mountains = route(40.02, -105.68);
  const climb = mountains.start - foothills.start;
  assert.ok(climb > 1500);
  assert.equal(mountains.ocean, true);
  assert.notEqual(mountains.water, foothills.water);
  close(mountains.center - foothills.center, climb);
  close(mountains.total - foothills.total, climb);
  close(mountains.solid - foothills.solid, climb + mountains.end - foothills.end);
});

test('a below-sea-level valley in Argentina is land at either end of a crossing', () => {
  const fromValley = route(-49.58, -68.35);
  const toValley = route(49.58, 111.65);
  assert.equal(fromValley.ocean, false);
  assert.equal(toValley.ocean, false);
  assert.equal(toValley.water, 0);
  assert.equal(fromValley.water, 0);
  close(fromValley.start, -84, 2);
  close(fromValley.end, 1047, 2);
  assert.equal(fromValley.start, toValley.end);
  assert.equal(fromValley.end, toValley.start);
  close(fromValley.total, toValley.total);
  close(fromValley.center + toValley.center, fromValley.solid);
  close(fromValley.total, 2 * radius(49.58) + fromValley.start + fromValley.end);
});

test('zero, negative and fractional height overrides change only the starting end', () => {
  for (const [lat, lon, height] of [[40.02, -105.27, 0], [-49.58, -68.35, -103.5], [27.9881, 86.925, 8848.86]]) {
    const auto = route(lat, lon);
    const custom = route(lat, lon, height);
    assert.equal(custom.start, height);
    assert.equal(custom.end, auto.end);
    assert.equal(custom.water, auto.water);
    for (const key of ['center', 'solid', 'total']) close(custom[key] - auto[key], height - auto.start);
  }
});

test('the rendered Colorado horizon rises toward the Rockies, west of the yard', () => {
  const scene = new Scene();
  const group = createHorizon(scene, {lat: 40.02, lon: -105.27});
  assert.equal(group.parent, scene);
  let east = -Infinity, west = -Infinity;
  group.traverse(mesh => {
    if (!mesh.isMesh) return;
    const positions = mesh.geometry.getAttribute('position');
    for (let i = 0; i < positions.count; i++) {
      const x = positions.getX(i), y = positions.getY(i), z = positions.getZ(i);
      assert.ok(Number.isFinite(x + y + z));
      if (x > Math.abs(z)) east = Math.max(east, y);
      if (-x > Math.abs(z)) west = Math.max(west, y);
    }
    mesh.geometry.dispose();
    mesh.material.dispose();
  });
  assert.ok(Number.isFinite(east) && west > east + 1);
});
