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
