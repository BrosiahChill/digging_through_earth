# From a backyard to the antipodes

The prototype lets players dig freeform and use a powered auger. Its extended reach to 8 m is a gameplay abstraction. The stages, prices and later machinery below are design suggestions for playtesting.

## The first eight meters

The [USDA soil profile guide](https://www.nrcs.usda.gov/resources/education-and-teaching-materials/a-soil-profile) distinguishes topsoil, subsoil, parent material and bedrock. Actual depths vary. A backyard can contain compacted fill, brick or other buried material, as described in the [USDA Urban Soil Primer](https://www.nrcs.usda.gov/sites/default/files/2022-10/urban_soil_primer.pdf#page=15).

| Example depth in one yard | Material and feedback | Player action to test |
| --- | --- | --- |
| 0–0.25 m | Dark topsoil, roots and crumbly clods | Lift turf, tip a shovel load into a tray and label a sample. |
| 0.25–1 m | Ochre clay loam that sticks to the blade | Try the powered auger. Hear the motor slow under load. |
| 1–3 m | Compacted silt with occasional pebbles | Compare the cuttings against the first sample. Feel a brief vibration as the material changes. |
| 3–8 m | Sandy sediment with gravel lenses | Identify the gravel from its rattle, then log the final sample at the bench. |

Vary these layers by site. Save bedrock for a meaningful equipment change. The [STIHL BT 131](https://www.stihlusa.com/en/p/earth-augers-bt-131-gasoline-earth-auger-1027231) provides a visual reference for a handheld power head, padded frame, brake and bit up to 12 inches across. For later versions, put the player at a mast rig's feed lever and sample tray for deeper work. [EPA guidance on hollow-stem augers](https://www.epa.gov/sites/default/files/2014-03/documents/appendix_m_monitor_well_installation.pdf#page=8) describes how the spiral carries cuttings upward. A [1.2 m piling rig](https://casagrandegroup.com/piling-rigs/c-series/c20-hydraulic-piling-rig/) would need a much larger work site.

## What the player earns

For a cylindrical cut, `volume = π × (diameter / 2)² × depth`. The estimates use [USDA's example dry bulk density](https://www.nrcs.usda.gov/sites/default/files/2023-01/Soil%20Quality-Indicators-Bulk%20Density.pdf#page=1) of 1,330 kg/m³ throughout for comparison. Actual density, moisture and loose pile volume vary.

| Diameter | In-place volume per meter | Volume at 8 m | Dry mass at 8 m |
| --- | ---: | ---: | ---: |
| 0.30 m pilot bore | 70.7 L | 0.565 m³ | 752 kg |
| 1.20 m shaft | 1,131 L | 9.048 m³ | 12,034 kg |

Four times the width means 16 times the material. For freeform digging, count only the volume newly removed. Reward depth separately so widening the hole is a choice.

**Trial economy in fictional credits.** A 5 L shovel load weighs about 6.7 kg dry. Award 1 credit per 5 L of new excavation and 20 for the first labeled sample. A 25-credit auger becomes affordable after five loads and that sample. At 0.30 m diameter, each new meter earns about 14 credits before a proposed 2-credit operating cost. Pay 40 for the 8 m survey. Keep the shovel free so an empty balance never blocks progress.

## A full crossing

* **Distance.** Use a center-crossing line through the [WGS 84 ellipsoid](https://earth-info.nga.mil/?action=wgs84&dir=wgs84). Its diameters span about 12,714 km at the poles to 12,756 km at the equator. Track cumulative travel in meters and render a small region around the player. Sample [NOAA ETOPO](https://www.ncei.noaa.gov/news/world-relief-etopo) at both ends for approximate relief. Its roughly 0.5 km grid cannot resolve a backyard. Use finer shoreline data for land eligibility and show a generated yard as an approximation.
* **Materials.** The [USGS explains why most mantle rock is solid](https://www.usgs.gov/faqs/are-tectonic-plates-floating-magma). Change to liquid metal roughly [2,900 km below the surface](https://www.usgs.gov/programs/geomagnetism/introduction-geomagnetism), then solid metal within [1,221 km of the center](https://science.nasa.gov/earth/facts/). Treat equipment surviving those conditions as speculative. Reverse the sequence on ascent and track water separately if the exit is on the seabed.
* **Pace.** A 12,742 km crossing in 4–6 hours averages 590–885 m per second of play. Give the player a shift lever that speeds up the calendar during stable drilling. Return to normal time for a sample, a tool change or an alarm. Keep the depth counter and the calendar visible together.
