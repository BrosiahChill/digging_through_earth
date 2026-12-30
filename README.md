# Digging Through Earth — Field trial 02

Double-click **Play.html** in Edge or Chrome on a desktop computer with WebGL 2 enabled. The game works offline and saves progress in the same browser at the same file path when local storage is available.

## Dig, sell and upgrade

1. Enter the yard or choose a different land location. You start with a garden spade and a 32 L pack.
2. Look around by moving the mouse. No button is needed. If the browser blocks mouse capture, move toward an edge of the view to keep turning. The arrow keys also turn the camera.
3. Aim inside the orange stakes. Click for a scoop, or hold the left button or Space to keep digging. Move with **WASD** and sprint with **Shift**.
4. Follow exposed seams of quartz, copper, turquoise and gold to collect more valuable material. Soil and mineral finds go straight into your backpack. Press **B** to check contents. A full pack stops you from digging. A partial scoop only takes what fits.
5. Walk to the workbench marked with a green pack. Press **E** to empty your pack, sell its contents and open the upgrade menu. Click an upgrade or use **1** for a shovel and **2** for a backpack. You can empty a partial pack at any time.
6. Dig deeper by stepping into the excavation, then looking down. Press **R** to climb back to the rim and **F** for the headlamp. At 8 m, return to the workbench for a final sale.

Press **Esc** or **P** to pause, **M** for the map and **H** for help. The sound toggle is in the pause menu. The outdoor ambience fades and becomes muffled as you descend. The game includes edited sound effects from [ElevenLabs](https://elevenlabs.io), with sources listed in the [credits](THIRD-PARTY.txt). All sounds work offline.

When loading a Field trial 01 save, the game carries forward terrain, cash, site and any soil on the blade. A previous machine purchase converts into the first shovel and pack upgrades. The earlier save is retained separately.

## Terrain and scope

This prototype covers the first 8 m, with four shovel tiers and four pack sizes. The prices, carrying capacity and mineral discoveries are gameplay abstractions. The full 4–6 hour crossing and offshore progression are future work. Changing sites keeps your progress.

The map estimates a center-crossing distance using the WGS 84 ellipsoid and adds local elevations as approximate radial offsets at both ends. For an ocean exit it reports the distance to the seabed separately from the distance through the water to the opposite surface. The land mask comes from Natural Earth. The [NOAA ETOPO1 grid](https://coastwatch.pfeg.noaa.gov/erddap/griddap/etopo180.html) is sampled at 4 arcminute spacing, about 7.4 km at the equator, then interpolated. Small peaks, valleys and shorelines can be inaccurate. Enter a known start height in meters for a local correction. Distances are estimates even when displayed to the meter.

The nearby sets are illustrative. The regional horizon mesh uses geographic elevations with compressed distances and enhanced relief. The dig area itself is level. The two California presets share a latitude and both exit at sea level. Their total travel distances differ by 3,631 m in the model.

## Development

With Node 22 installed, run `npm ci`, `npm test` and `npm run build` from this folder. The compiled game is Play.html. The prepacked relief data lives in data/ and can be regenerated with tools/pack-relief.mjs using the NOAA download documented there.

See [equipment and geology research](docs/research.md), [design influences](docs/inspiration.md) and [third-party notices](THIRD-PARTY.txt).
