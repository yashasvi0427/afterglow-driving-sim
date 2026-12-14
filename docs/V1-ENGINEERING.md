# Afterglow · Mumbai branch

Use Godot 4.7.2 stable ed1daf0bf, GDScript and Godot Physics with 120 physics steps per simulated second. The original two-region director, study viewer and full terrain inputs remain available in the source. The V1 game has an independent launch scene and uses the same driving session base. `cloud/v1_stage.py` builds a dedicated production tree, and `cloud/v1_export.sh` checks both package logs and boots the Mac pack and Linux game on the Cloud worker. Every checkpoint is private. This is an original, non-networked game.

## V1.1 · 30b22a9

Title traffic, stereo wind and surf, garage, paint, lighting, engine preview, display controls, city choice, four two-direction coastal previews, fly-in and free drive. The single passing cab is physical. Cars passing the parked hero on the title are a visual sequence. A separate test suite covered 46 conditions twice, without a display and with injected mouse, keyboard and controller events under software OpenGL. Both passed, including traffic-off recovery, the original drive checks and a separate complete pack boot. The private tag is `v1.1`.

## V1.2 · Fleet

Each entry in `data/mumbai/fleet.json` specifies an original design. Dimensions are width, height, nose reach and tail reach in metres. Stations describe longitudinal position relative to the centre of mass, width fraction, shoulder height and upper skin height. The mesh generator places wheel wells, suspension hubs, lamps, plates, seams and the cabin from this description. The procedural trim varies with the design. Exterior surfaces occupy a separate visual layer from the driver's view. The driver sees a right-hand cockpit, animated needles and wheel, a matching bonnet and a limited-rate reflection from a second camera. The bonnet view and rear look are additional cameras. Fuel consumption estimates change the gauge only.

Kiran retains its original torque envelope and shift behaviour. Other cars use control points in rpm and Nm, forward ratios, final drive, front drive fraction, engine braking, clutch interruption and a rev limit. Some newer entries also taper engine torque over the final 3 km/h of their electronic speed setting. No governor sets linear velocity. Transmission behaviour approximates an automatic even in the vintage cars. Suspension springs, damping, axle geometry, mass and pitch, yaw and roll moments are estimated. Tyres resolve forces subject to per-contact friction, slip and combined demand. Individual brake modulation and drive-torque trimming approximate ABS and traction control. There is no structural crash simulation. Impulse estimates are flagged in the JSON when no readable solver impulse survives.

### Reproduction

Work from a clean source copy, with a results directory outside the project. Provide Godot on PATH or set GODOT_BIN to the matching executable. The camera tests use a display or Xvfb. All tests are offline.

```sh
FLEET_SPEEDS=1 bash cloud/check.sh ../results
bash cloud/display.sh godot --path . --resolution 640x360 --audio-driver Dummy --fixed-fps 30 --script res://tests/v1_flow.gd --quit-after 1400 -- ../results
bash cloud/v1_capture.sh ../screen stills-collection 1280x720
bash cloud/v1_capture.sh ../screen collection 1280x720
bash cloud/v1_export.sh /path/to/godot-4.7.2-templates.tpz ../build
```

The 180-second full-throttle runway is a separate flat fixture with one independent lane per vehicle. `speeds.csv` reports linearly interpolated threshold times, highest speed, terminal speed, variation during the final ten seconds, observed gears, estimated shaft power from the torque curve, traction-control ticks, peak pitch and drift. A zero threshold time means the speed was never reached. `powertrain.csv` contains 5 Hz samples. Braking starts at 60 km/h without reaction time and ends below 0.14 m/s. The wet friction multiplier is 0.605. The corner test begins at 64 km/h with a repeatable ramp in steering. The second run adds a parking-brake input. The road tests use a 127 mm step and a 55 mm physical depression. The collision starts a driven model at 40 km/h behind a coasting 1,200 kg Kiran at 10 km/h. `cars-trace.csv`, `cars.csv` and `cars.json` carry the results.

## V1.3 · Motorcycles

Five additional fictional entries use the same engine, transmission and per-patch slip solver with their own two-track-point dynamics. The catalogue's total motorcycle masses include a 72 kg geared rider. The drive ratios include a primary reduction. Holding reverse at a stop moves the machine backwards slowly. Each design has its own torque curve, suspension rates, fork rake, wheel size, headlight, seat, instruments and bar locations. Engine sound is synthesized. The two sports designs are twins and inline fours respectively. The adventure, commuter and classic bikes use singles.

At 120 Hz a single collision body rolls in response to tyre forces, steering and rider torque. Each rounded tyre probes the ground under the migrating crown and shoulder. The front arm shortens with fork compression. Above walking speed, requested lean initiates a brief bar movement opposite the intended turn. The bars steer into the bank after roll develops. The controller applies bounded stabilising torque to the body, based on support load, measured roll rate and lean error. No invisible side wheels. The mechanical approximation uses a specified roll inertia and virtual rider torque instead of a full multibody gyroscopic model. Low-speed assistance remains even with electronic aids off. Assists reduce target lean on wet asphalt and under braking, limit launch pitch and enable ABS and traction control. The rider pose uses inverse kinematics for both arms and legs, switches to foot support near a stop, and shifts against longitudinal acceleration and into a turn. A crash keeps the rider in the rig. There is no injury simulation or detached ragdoll. In both first-person views the mirrors sample two parts of one live, low-resolution rear camera. The external view uses a reflection shader.

`tests/v1_bikes.gd` exercises each model on a level fixture at 11, 48, 56, 67 and 72 km/h with repeatable inputs. Tests include full lean requests on dry and wet surfaces, isolated brake lever and rear pedal runs, wet traction loss without electronics, recovery and a car impact. `bikes.csv` reports 60 km/h stops, front compression, rear extension relative to the static pose, the 56 km/h countersteer and peak lean, impact and wet loss time. Detailed JSON and CSV traces record the individual runs. The headless and graphical journey tests use real production nodes and injected controls, including synthetic joypad events. They do not assess ergonomics with physical controls.

```sh
bash cloud/v1_capture.sh ../screen stills-bikes 1280x720
bash cloud/v1_capture.sh ../screen bikes 1280x720
```

## Source and scope

Geographic data © OpenStreetMap contributors under ODbL 1.0, from Geofabrik's western zone. See `assets/notices/MUMBAI.txt` and the reproducible extraction under `tools/mumbai`. A database feature is not by itself a claim of driveable coverage. Only the original coastal corridor is available through V1.3. Body and engine specifications are authored estimates. Recorded results describe the simulation. Movie playback cadence and headless steps per second do not establish native M2 frame rate.

## V1.4 · Interactive map

The local map uses the saved OpenStreetMap crop. The exact input hash is checked in `tools/mumbai/cartography.py`. The script projects the data to the same local metric frame as both Marine Drive ways, then compresses 3,210 groups of road segments and triangles. Run `python tools/mumbai/cartography.py /path/to/empty/output` with the prerequisites in the geographic notes. Compare the two chart files in `data/mumbai`. A nominal point can represent a neighbourhood or a landmark. The seven quick starts label convenient positions along Marine Drive. Those names indicate nearby districts or attractions. They do not identify exact entrances.

The V1.4 display marks the coastal strip in gold. An off-road pin first offers the nearest suitable position on the selected carriageway. The map displays the offset when it is significant. A mapped-only choice needs a separate clear-road preview before confirmation. In free drive the map preserves the existing vehicle while browsing. The preview inset then shows the current vehicle, and the orientation marker shows the proposed position. The selected vehicle's body, roof and overhangs are checked by a box against static and dynamic bodies. Six downward probes test level ground. Lane-width and junction tests precede the overlap query. A second check at confirmation protects against changed conditions. The guard refuses changes if there is no suitable candidate. It is conservative near junctions and boundaries.

`tests/v1_map.gd` samples both directions and all vehicles, rechecks altered poses, inserts physical obstacles and settles the vehicles on seven marked starts. The graphical flow additionally tests drag and scroll targets, synthetic gamepad inputs and keyboard search.

```sh
bash cloud/v1_capture.sh ../screen stills-map 1280x720
bash cloud/v1_capture.sh ../screen mapping 1280x720
```

## V1.5 · South Mumbai streets

The South slice starts with the same OSM snapshot and metric projection as V1.4. It contains 363.66 km of physical road parts counted once, including divided carriageways. This is the length of the included geometry in the dataset. A driving session cannot verify all of it. The seven coastal shortcuts plus twelve inland or harbour choices give 19 starts on this version. The other 15 place names are retained as map references. Search also includes named roads. Availability depends on vehicle access. The full local source stays inside the project.

### Rebuild the map assets

The tested compiler used Python with NumPy 2.3.5, SciPy 1.17, pyproj 3.8.0 and Shapely 2.2.0. The Geofabrik input was cropped once with pyosmium. The compressed, licence-preserving intermediate in tools/mumbai/source is enough for a rebuild. Use a fresh destination.

```sh
python tools/mumbai/blocks.py ../bake-south south
python tools/mumbai/cartography.py ../bake-chart
```

The runtime consumes the network index, permitted strokes, streets, ocean and architecture in data/mumbai. The compiler also emits audit.json and footprints.json for developer inspection. Compare those with the geography ledgers under tools/mumbai. Index keys reference OSM way and node identifiers. Place and street names come from mapped records when present. Class descriptions such as Local street and Service lane are fallback labels. District names use a weighted nearest-place estimate. A street's name may briefly switch near a divided crossing.

The graph admits road classes and modes separately, discards disconnected components and follows directed ways. Turn restrictions retain incoming history through via ways. The southern graph resolves 63 of 66 candidate restrictions. An unresolved conditional or missing member is recorded in the audit. Intersections need a common OSM node. Crossing shapes alone do not create links. Driver warnings cover supported permissions and turns when the matching incoming edge is known. They do not prevent a driver from ignoring the road rules. Widths, driving lines, grade profiles, surface materials without tags and geometric tolerances are estimates.

The game loads independent compressed 192 m cells. The near physics ring stays ahead of rendering. Mesh construction, instanced detail and the horizon have separate distance budgets. Architectural detail near Marine Drive, the Gateway, Taj Mahal Palace, CSMT, High Court, Rajabai Clock Tower, Wankhede, Flora Fountain and Regal Cinema is original game art. Mapped anchors, footprint adaptations and tagged heights are tracked separately from fictional infill, roofs, vehicles, vegetation, lights, signs, shop fronts and ferries. Not every mapped building survives clearance checks. Facades are stylized, with no traversable interiors.

### Traffic and collision model

A coastal encounter uses the original four-wheel car. Additional traffic follows short paths on the permitted graph. Lane sampling and steering updates thin out with distance. A shared two-phase clock controls lamps and stops. Red, amber, green and the all-red clearance are authored. Far-side duplicate lights are filtered where a short outgoing approach would otherwise stop a vehicle in the intersection. Multi-lane merging, yielding, signal phasing and stop distances are approximate. Other drivers can obstruct a junction. They do not simulate citywide trips or a bus timetable. Ambient vehicles have simpler bodies than the player's 120 Hz tyre model. The guide relinquishes control to the rigid-body solver on a dynamic impact. An observed change in momentum can precede a reported contact. A fallback event impulse is always labelled as inferred.

### Repeatable checks

```sh
FLEET_SPEEDS=1 bash cloud/check.sh ../results
bash cloud/v1_capture.sh ../screens stills-south 1280x720
bash cloud/v1_capture.sh ../screens south 1280x720
```

The map and dynamics checks run along with the earlier regression suite. The network test verifies index and join consistency, direction, permissions, known routes, grade and turn examples. The surface test casts into actual game collision tiles along each default lane at intervals no greater than four metres, with additional two-metre waterfront samples and direct depression probes. This samples tyre support at discrete positions. It cannot establish exhaustive clearance, route legality or city accuracy. The district test launches every available model and place combination, checks unsupported destinations, settles the body and exercises resets on representative vehicles.

The traffic fixture compares a stationary taxi with a stationary bus on a selected road. A Kiran starts 16 m behind at 51 km/h. The trace includes velocity, contact event and model mass, plus a displacement measured at the end of 314 solver ticks. The driver starts braking 33 ticks after guide release. The tests also log an approach through a red-to-green cycle and exercise four density settings. AI vehicles have box collision proxies, no deformation and approximate mass properties.

The Churchgate loop uses A* over directed ways and the ordinary player controls. Inputs are computed at 120 Hz with a curve-dependent target bounded by 50 km/h. The test starts at 699 m, leaves the waterfront, follows Dinshaw Wachha Road, Jamshedji Tata Road and Veer Nariman Road, and rejoins Marine Drive on the return carriageway. Traffic is off to isolate steering and road contact. Reports record resets, contacts, peak tracking error, street names, streaming, speed, lean and wheel loss. The gameplay recording uses the same controller over a shorter route with traffic enabled. A fixed film cadence reports playback speed. Measure interactive frame rate separately on target hardware.

## V1.6 · Mumbai

The production scene covers the connected Mumbai crop. Search includes the coast, South Mumbai, central districts, the Sea Link, western suburbs and eastern suburbs. All vehicles are available from launch. There are 34 named positions for a car and 33 for a bike. The Sea Link is the car-only selection. Seven of the positions are coastal shortcuts. A bookmark can identify a district instead of the exact destination of a street entrance.

### Which roads are available

The chart uses the December 13, 2026 OpenStreetMap extract. Roads displayed for orientation can be outside the playable graph. The gold layer uses the selected vehicle class. The driving graph filters access, unconnected components and blocked road classes. It retains 29,583 mapped ways, split into 65,515 physical parts and 104,898 directed edges with 248,451 joins. The 4,427.82 km figure counts a two-way part once and counts separately mapped carriageways separately. The city contains 26,132 one-way edges. Of 244 candidate turn restrictions the compiler resolves 235. Eight had conditional, filtered or unresolved parts and one lacked members. The detailed counts, restrictions and exclusions accompany the source in `tools/mumbai/mumbai-audit.json`.

Real data supplies plan-view alignments, available street names, selected land use, water outlines, crossings, tags and footprint geometry. The runtime searches 3,148 street entries and uses 695 mapped place records for neighbourhood estimates. Width, lateral line, absolute height, slope, bridge structure, deck profile, pavement transitions, kerbs, local surface noise, 1,028 depressions, signal phases and untagged materials are authored or inferred. The original Marine Drive section retains its denser, separately fitted alignment. The game simplifies grade separation. An ambiguous crossing can be flattened to keep the two roads accessible. Only graph connections admit legal turns.

The grade solver uses a bounded slope and shared height constraints at junctions and on overlapping ramps. Inside spans, the compiler rounds changes in slope with parabolic profiles. It retains horizontal corners, endpoint elevations and intersection locks. Special treatment covers the Sea Link approaches, Marine Lines and the matching twin Gokhale ramps. An early pass produced a 75 ms loss of both tyre contacts on the Kaze at a sharp transition. Two short ramps also unloaded the tyres on cars. The final comparison uses the same unmodified controller limits and measures contact on every physics tick.

### City and traffic

The 192 m tile archives separate roads and buildings. This bake contains 11,160 road cells and 9,880 architecture cells. The ledger records 91,838 adapted footprints and 75,909 procedural buildings. Collision loads extend beyond the near visual ring. Instanced facades, roofs, trim, roadside objects, simplified distant towers and a low ground horizon serve different distance ranges. The waterfront silhouettes, Haji Ali, Sea Link pylons and cables, Nehru Centre, skyline, railway platforms and Powai shoreline are artistic interpretations. The southern core uses more mapped architectural detail. Outer streets rely more heavily on procedural infill. `mumbai-footprints.json` records the architectural source ledger. No imagery, interiors, brands or city services are fetched at runtime.

The coastal taxi encounter still has four physical wheels. Simplified local cars, taxis, buses, scooters and auto-rickshaws populate nearby streets when traffic is on. Local drivers check permitted turns, yield at conflicts, follow the shared light cycle, avoid a stopped player and release their rigid bodies on impact. These behaviours are approximations. Their routes are local, and a busy intersection can jam. `v1_traffic_starts.gd` repeats all named positions and a moving Lower Parel run with three seeds. There are 1,200 physics ticks per run. The stationary phase leaves the controls released. Holding the combined brake/reverse input would actually select reverse.

### Directions

G or the minimap opens the map during a drive. Pick a location and press N or Guide me. The session resumes without moving the vehicle. A worker uses its own read-only network view and private cache. The routing state retains approach history for turn restrictions. The cost favours higher-class roads and accounts for short, sharp returns across medians. A car can use different roads from a bike. A dead-end destination can be reached on entry at the requested pin unless the player specifically turns the arrival direction. A missed turn requests a fresh path. The GPS ribbon, next cue and mint map line update from the remaining route. Signals and the route are game aids only.

### Rebuild without network access

Use the pinned cropped data in `tools/mumbai/source` with the Python packages listed under V1.5. Generate the complete chart, roads and architecture into a new directory. The game already includes the built files.

```sh
mkdir ../bake-mumbai
python3 tools/mumbai/cartography.py ../bake-mumbai
python3 tools/mumbai/blocks.py ../bake-mumbai mumbai
```

Retain the generated `*.bin`, `chart.json`, `roads.json`, `blocks.json`, `network.json` and `skyline.json` together. Compare the archives, counts and audit ledgers before replacing a data set. Keep `fleet.json` when updating the map. The game reads its archives by filename.

### Reproduce this checkpoint

Use Godot 4.7.2 stable, Python 3, Git, Bash and separate output folders. Linux video capture uses a display or Xvfb, Mesa and FFmpeg with H.264, AAC and ffprobe. Use the matching Godot export templates for packaging. The export script requires the release signing and archive dependencies described in the build scripts.

```sh
CHECK_HANDLING=1 CHECK_CORNERING=1 FULL_ROUTE=1 FLEET_SPEEDS=1 FRAME_SAMPLES=1 bash cloud/check.sh ../results
python3 tests/audit_results.py ../results
bash cloud/display.sh godot --path . --resolution 640x360 --fixed-fps 30 --audio-driver Dummy --script res://tests/v1_flow.gd --quit-after 1400 -- ../results
bash cloud/v1_capture.sh ../screen stills-finish 1280x720
bash cloud/v1_capture.sh ../screen stills-garage 1280x720
bash cloud/v1_capture.sh ../screen link 1280x720
bash cloud/compare.sh ../comparison
bash cloud/v1_export.sh /path/to/godot-4.7.2-templates.tpz ../build
```

* The optional handling, cornering and full-route runs check the old test fixtures and the two-region development scene. They use the archived Himachal files in the source tree. Packaging uses the separate Mumbai-only production stage.
* `v1_surface` casts against the actual game collision tiles. `v1_clearance` searches along the default line at two-metre intervals for obstacles extending into a roughly 1.8 m by 1.87 m envelope. It probes both tyre tracks on elevated or submerged links. The Sea Link test adds 891,744 rays on 74,312 cross sections, including approaches. Gaps between probes remain possible.
* `v1_crossing` drives the seven cars across the Sea Link in both directions. `v1_tour` drives six trips through the normal player controls with the guide running. The trips run from Churchgate to the Gateway, Worli to Bandra in two different vehicles, Juhu to Powai, Nariman Point to Borivali and Chembur to Mulund. Their caps are 44, 54, 62, 55, 68 and 61 km/h respectively. The test controller slows for bends, short returns and the destination. No traffic is enabled for these contact and streaming checks. Inspect `tour.json`, `tour-edges.csv` and the corresponding vehicle traces. A partial tyre unloading and complete loss of support are separate counters. The player can exceed the speeds tested.
* The speed card in the garage rounds the independent runway results. `v1_launch` starts the same vehicles at rest at station 189 m on dry Marine Drive with no surrounding traffic. The test holds full throttle for seven seconds through the real session. `compare_launch.py` checks matching speeds at 35 times per vehicle against `powertrain.csv`. The 1.1 km/h tolerance covers the ordinary driver input update and the change of tyre fixture. The side-by-side clip has 12 frames of pre-roll followed by 210 frames from each run, with the four original audio tracks mixed. The titles are a capture overlay.
* `cloud/frames.sh` takes a fresh process for each graphics preset, 23 warm-up frames after spawn and 60 uncapped samples in Lower Parel at 1280 × 720 with normal traffic and the middle draw distance. It records time between actual completed draws, render counts, physics ticks, Linux resident memory samples and Godot memory counters. Use `render-*.json` for summaries. Cloud uses software rendering. A 30 fps film is exported at a fixed cadence. Neither result predicts Apple Silicon performance. B starts an in-game hardware sample on a real device.

## Mac build 160

The gameplay checkpoint is `v1.6`. Tag `v1.6-mac.1` corrects the 1.6.0 build number to 160 and the simulation-games category. The exporter adds the category prefix itself. Both the Cloud export and the read-only macOS verifier check the resulting Info.plist. Run `bash cloud/verify_mac.sh /path/to/Afterglow-Mac.zip` on a Mac to verify the identifiers, universal executable, signature and pack hash without opening the game.

The root of the production scene now carries the node identifier from the original V1.6 pack. An omitted ID was regenerated on clean scene conversion, which changed the compiled scene by four bytes across two otherwise matching exports. For Godot 4.7.2, the expected SHA-256 of both runtime data files for this release is `ac3ce71a8782499cb351855a6b3b964b9aaba6af26bb97336de49bfd91d5bba6`. The archive and signed application have their own digests. Build 160 keeps the same vehicle tuning, game code and map.
