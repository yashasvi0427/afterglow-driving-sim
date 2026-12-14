# Where the two roads come from

Reviewed 14 December 2026. This is a map-based game with interpreted streetscapes. Its closed sections and stopping places are unsuitable for navigation. The original nine reference points are unchanged and remain separate from the road data and artwork.

## How to read the map

A station measures horizontal metres along the **outbound** centre line, increasing from the southern limit in Mumbai and from the Jibhi end of NH 305. Offsets go right as station increases. Heading back decreases station. Because the Mumbai return line follows its own curve, its metric length differs from the outbound station range. Each region has a local WGS84 azimuthal equidistant projection. A reversible transform takes longitude and latitude to east and south. Y stores height above the region's local base.

| Section | Start and end, longitude first | Source plan | Game plan | Largest sampled game-to-source distance |
| --- | --- | ---: | ---: | ---: |
| Waterfront outbound | 72.8185616, 18.9256749 to 72.8125574, 18.9556383 | 3,919.112 m | 3,918.672 m | 0.368 m |
| Waterfront return | 72.8126120, 18.9557647 to 72.8186612, 18.9255985 | 3,945.697 m | 3,945.036 m | 0.562 m |
| NH 305 uphill | 77.3527783, 31.5931384 to 77.3709560, 31.5660730 | 7,722.882 m | 7,648.157 m | 4.063 m |

The sources here are OSM polylines. The final column measures distance from the generated line sampled at roughly one-metre intervals to the raw polyline in the same projection. In the reverse comparison the largest distances from original vertices to game lines were 0.394 m, 0.628 m and 4.673 m respectively. Horizontal station totals and distances from rounded 3D points can differ by a millimetre. Map agreement says nothing about survey error, current conditions or legal access.

## What the markers establish

Each entry below uses the [supplied points and their source links](../data/Afterglow-Locations.geojson). Offsets are unsigned distances to the closest point on each generated axis. For Mumbai they are listed outbound / return. A small distance cannot establish a usable entrance.

| Marker | Nearest station | Offset in m | Decision |
| --- | ---: | ---: | --- |
| M01 Tata Theatre | 17.8 | 68.2 / 54.7 | No theatre entrance or pickup. The seafront figures are invented. |
| M02 Trident | 333.3 | 63.0 / 50.0 | Model the tower from a road-facing footprint. Start in a travel lane. |
| M03 Soona Mahal | 994.4 | 42.1 / 26.8 | Use the building outline for a landmark. The stop exercise has its own geometry. |
| M04 Wankhede | 1,585.0 | 165.1 / 153.1 | Reference only. No stadium gate. |
| H01 Jibhi | 88.1 | 40.9 | Set the hill start on the through road. No routing to the village centroid. |
| H02 Namaste Jibhi Cafe | 174.8 | 2.5 | The point is close to NH 305. No pull-off verified. The yellow tea shop is fictional. |
| H03 Jibhi waterfall | 651.9 | 259.7 | No direct vehicle approach. Do not snap a destination to the falls. |
| H04 Shoja | 7,470.2 | 9.6 | Represent a hillside settlement. No hostel entrance. |
| H05 Ailyak Stays and Cafe | 5,301.7 | 124.4 | A separate property. No linkage to a hostel or vehicle stop. |

All nine points retain their unverified vehicle-access flags. The original M02–M03 marker distance is approximately 681 m. H01–H04 is about 3.56 km in a straight line. Neither is a driving distance. The fuel forecourt, theatre queue, hotel drop-off, café pull-off and guest-house access require separate work.

## Mumbai

* **Mapped** · 21 directed way entries outbound and 24 on return. One short shared way appears in both lists, clipped to separate spans. All 44 distinct ways are tagged one-way. The raw outbound distance consists of 544.86 m on Sir Dorab Tata Road and 3,374.25 m on Marine Drive. The return follows about 3,397.78 m on Marine Drive, 45.57 m on Barrister Rajni Patel Marg and 502.34 m on Sir Dorab Tata Road.
* **Turns** · Consecutive source ways must share their actual end nodes in travel order. Five mapped no-U-turn relations touch this selection. The through sequences do not traverse their forbidden movements. Lane arrows exist on only 15 of the 44 ways. The game uses through lanes, simplifies openings and visually suggests side streets. Turns into other roads, business entrances, traffic signals and live permissions are outside this milestone. T is an explicit game reset to another legal-direction lane.
* **Boundary fix** · A preliminary build carried the offset at the northern end 23.1 m beyond the last selected return node. The wider extract supplies [way 40444798](https://www.openstreetmap.org/way/40444798), a three-lane one-way continuation into 1138675561. The final approach starts 1.427% along that source segment at the perpendicular through the outbound endpoint. Twelve station rows from 3,885.688 m to the end changed. The compiler now rejects unsupported extrapolation there.
* **Estimated** · No selected Mumbai way carries a width tag. Two omit lane counts. The compiler defaults missing counts to two and smooths widths at transitions. Nominal half widths of 4.28, 5.25 and 6.35 m for two, three and four lanes narrow where necessary to leave a 1.15 m median. The level road, 127 mm outer kerbs, 164 mm median, 8.6 m promenade, roughly 0.74 m sea wall, crossings, 31.35 m lamp rhythm and planters are game choices. Tagged surface changes are simplified. Wet mode changes art and grip globally.
* **Buildings** · The [Trident](https://www.openstreetmap.org/way/753875938), [Oberoi](https://www.openstreetmap.org/way/753875937) and [Soona Mahal](https://www.openstreetmap.org/way/137188112) envelopes guide hand-authored geometry. The interpreted corner centre is at station 996.6. For the separate practice stop the target is 988.6, on the landward carriageway, 1.79 m inside the estimated kerb. The game tests heading, upright attitude, lateral alignment, distance, speed and dwell time. It rejects the opposite carriageway, footway, wrong direction and a moving pass. No customer, transaction, verified door or lawful parking claim is implied.
* **Scenery** · The extra bay layer holds 368 footprint records and 15 coastline segments. Some are simplified masses. Gaps, heights, facades, distant skyline, lettering, shops, street furniture, people, greenery, boats, tetrapods and lighting use original or procedural art. The sea and sunset are stylized.

## Himachal Pradesh

[526945823](https://www.openstreetmap.org/way/526945823), [526945822](https://www.openstreetmap.org/way/526945822), [45748784](https://www.openstreetmap.org/way/45748784) and [45748779](https://www.openstreetmap.org/way/45748779) connect through NH 305. All four lack a one-way tag, lane count and width. The game assumes two-way left-hand travel, a 6.68 m carriageway and gravel edges. One segment carries a bridge tag. A parapet marks the transition from station 145.78 to 166.01. Only one segment explicitly identifies asphalt.

A short spatial filter and a curvature limit soften map kinks. The tightest generated bend has a 6.30 m centre-line radius. The uphill in-game path measures 7,694.87 m in three dimensions. It rises 767.03 m relative to the filtered starting surface. The grade ranges from -5.56% to +16.62%. These numbers describe the model. Tree cover, buildings, cliffs and bridge spans influence the surface raster.

Height samples come from the N31 E077 Copernicus DSM. A long smoothing window, slope limits, integrated height profile and separate 45 m terrain grid keep the road independent of rough surface samples. The runtime uses contact ribbons for the road, shoulders and railings. Terrain clearance was probed at 290,643 locations. The smallest sampled gap below the road was 0.181 m. Pitched-roof cottages, timber details, terraces and tree positions are invented. No real property, hazard or passing bay is certified.

## Acquisition and attribution

* [Geofabrik India extracts](https://download.geofabrik.de/asia/india.html) supplied the Western and Northern zone PBFs dated 13 December 2026, 21:20:59 UTC. We checked MD5 sidecars and pinned the SHA-256 digests in [verify_sources.py](../tools/geo/verify_sources.py). Only the small local clips and adapted layers are in source control.
* Cross-checks used OpenStreetMap via Overpass at 11:41:41 UTC for Mumbai and 11:43:48 UTC for NH 305 on 14 December, plus the [OSM API record for the northern approach](https://api.openstreetmap.org/api/0.6/way/40444798/full.json). IDs, coordinates, node order and selected route tags matched for 44 + 4 ways, 890 node references including shared and untrimmed portions. These are multiple delivery paths to the same underlying map. The evidence package includes reproducible per-way hashes.
* © OpenStreetMap contributors. [Copyright and licence](https://www.openstreetmap.org/copyright) · [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/) · [attribution guidance](https://osmfoundation.org/wiki/Licence/Attribution_Guidelines). The adapted OSM database is included with the project under ODbL 1.0, along with the processing tools. Keep the credit, terms and data offer with any subsequent release.
* [Copernicus DEM GLO-30](https://registry.opendata.aws/copernicus-dem/) · [licence text](https://dataspace.copernicus.eu/sites/default/files/media/files/2025-06/copernicus_contributing_mission_data_access_v2_cop_dem_licenses.pdf). This build contains a modified surface product. The required credit appears in [CREDITS.txt](../assets/notices/CREDITS.txt) and applies to the elevation graphics in the accompanying report.
* Godot is supplied under the MIT licence. Engine licences are included in `assets/notices`. Barlow, Barlow Condensed and Noto Sans Devanagari are supplied under SIL OFL 1.1 with each font's licence. The [Google Fonts source revision](https://github.com/google/fonts/tree/97b86ff6f36da243cc5de16185f9e82eebec2970/ofl) is recorded for traceability.
* See [the rebuild instructions](../tools/geo/README.md) for the raw inputs, projection, comparison method and processing commands. The source photos below were used for visual comparison only. No photo pixels, real commercial branding, web tiles or external recordings ship in the game.

## Driver-height visual review

The following cameras in `tests/shots.gd` are fixed at 1.53 m above the local road station. These are comparisons of forms, placement and sightlines from actual Godot frames. They do not reconstruct a photograph's lens or season.

| View | Reference reviewed | What can be seen in the game and what remains inferred |
| --- | --- | --- |
| Hotel approach, station 242 | [Trident gallery](https://www.tridenthotels.com/hotels-in-mumbai-nariman-point/photo-gallery/), undated, consulted 14 December 2026 | A tall repeated window grid rises behind the tree line with a long horizontal neighbour. The two mapped building envelopes remain distinct. Lobby glazing, bays, storey heights and the apparent setback are interpretations. |
| Corner, station 1,036 | [Art Deco Mumbai inventory](https://www.artdecomumbai.com/inventory/soona-mahal/), 21 June 2017, and its [corner photograph](https://artdecomumbai.com/wp-content/uploads/2017/06/INN_Marine-Drive_Soona-Mahal_9a.jpg) | The turret, horizontal balcony ribbons, warm parapets and paired darker vertical accents make the corner readable across the crossing. Recessed dark windows and the Bay Window café sign stand in for the retail frontage. A current tenant or door position was never assumed. |
| Promenade, station 2,327 | [Marine Drive in Mumbai, Jishnu12684](https://commons.wikimedia.org/wiki/File:Marine_drive_in_Mumbai.jpg), 24 May 2025 | A low light-coloured wall and broad walk keep the water visible on the left. Distant towers, the turning road and the sequence of lights suggest Back Bay. Tree positions, light spacing, tide, silhouette and cloud colour are scenic choices. |
| Up the valley, station 100 | [Himachal Tourism valley image](https://himachaltourism.gov.in/wp-content/uploads/2019/04/Shoja-Kullu.jpg), April 2019 media path, photograph date unconfirmed, reviewed 14 December 2026 | The rising road passes between wooded slopes with a bright distant ridge. This is a regional atmosphere comparison. Forest density and rails are deliberately simplified. The Jibhi start, the yellow tea shop and the chalet views show the original timber and roof modules. |

The two regions have different world origins. Mountain and waterfront positions must remain independent when adding travel between them.
