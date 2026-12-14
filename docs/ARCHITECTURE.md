# Extending the drive

## Contracts in use

| Layer | Modules | Responsibility |
| --- | --- | --- |
| Session | `src/game/drive.gd`, `controls.gd` | Spawn and recover, switch one active region, maintain two vehicles, route input, run short demonstrations. |
| Operator | `driver.gd`, `pursuit.gd` | Convert keys, trigger and stick input or a pursuit target into normalised throttle, brake, rack and parking brake requests. The replay uses these same controls. |
| Physics | `src/vehicle/hatch_spec.gd`, `car.gd`, `wheel.gd` | SI parameters, rigid chassis, contact probes, torque, grip and impulse observations at 120 Hz. |
| Vehicle art | `src/vehicle/hatch_art.gd` | Procedural panels, trim, wheels, lights, glass and cheaper distant representations. Reads suspension stroke and wheel rotation. |
| Navigation | `src/world/course.gd`, `src/reference_data.gd` | Convert metres along the road to a 3D frame. Keep approximate study points out of vehicle navigation. |
| Contact geometry | `road.gd`, `boulevard.gd` | Ground ribbons, shoulder surfaces, walls, end closures and selected street furniture. |
| Scene | `marine.gd`, `hotel.gd`, `soona.gd`, `hills.gd`, `forest.gd`, `cottages.gd` | Place landmarks, building clusters, street details, landscape, vegetation and water. |
| Presentation | `src/presentation/` | Camera interpolation, shaders, instrument layout, procedural audio, lighting and opt-in frame sampling. |
| Small objectives | `stop_practice.gd`, `condition.gd` | Check a separate stopping envelope. Exercise a versioned wheel-alignment condition and cosmetic marks in the test fixture. |

The main scene is deliberately small. It builds one road at a time, reuses the chassis and clears the previous area. The car starts in a held state until the first deliberate pedal input. A change of view never owns the physics transform. `drive.gd` publishes `route_loaded` and `recovered`. A chassis publishes `struck` with its collision partner, region, impulse in N·s and world contact point. Event consumers must tolerate a missing partner and treat the event as transient.

## Coordinate and collision conventions

* Metres, kilograms, seconds and radians internally. Convert speed by multiplying by 3.6 for km/h. The road frame is +X east, +Y up, -Z north. Local forward is -Z. Wheel order is front left, front right, rear left, rear right.
* Positive lateral distance is right of the increasing station axis. This convention stays fixed on return. Road direction, heading and lane choice are separate. A recovery projects to the current corridor before choosing a lane.
* Collision layer 1 contains the tyre support surfaces. Layer 2 contains vehicle bodies. Layer 4 contains side and terminal obstacles. Wheel queries only read layer 1. The camera boom probes layers 1 and 4. The visible terrain cut is separate from vehicle support so passing a terrace cannot kick the chassis.
* Each wheel has an unloaded spring length, capped bump travel, asymmetric damper, anti-roll contribution, angular inertia, tyre slip and a common longitudinal and lateral friction budget. Ground support uses 23 samples around the rolling envelope. The most intrusive valid support wins. The response normal tilts towards the hub at a step. This remains an approximation, without individual unsprung rigid masses or a deformable carcass.
* The impact monitor groups impulse vectors by the other body within each integration step. It uses a magnitude-weighted world point to identify the struck region. `impact_peak` is the largest resultant seen since placement. A 0.24-second debounce prevents an ongoing pressed contact from repeatedly firing the event. The game never invoices an impact.
* When a manifold exists for only one tick the engine can return zero for every contact, even when the velocities change. If no solver impulse arrives before separation, a limited fallback uses the car’s momentum change minus the preceding gravity, aerodynamic, suspension and tyre impulses. It requires one rigid partner, no other contacts, settled history, at least 0.3 m/s of velocity change and a residual of at least 360 N·s. The HUD adds a tilde to an estimated peak. The centre in that case is the mean of the contact points. Placement clears the pending sample. No additional impulse is applied. Unmodelled external forces could bias this estimate. An extension that adds towing or force fields must also account for them here.

## Next changes and their acceptance tests

1. **More streets and cities.** Extract the current two-way selection in `load_road` into a region registry when adding a third area. Give each route its own projection, metadata, source IDs, lane directions, clipping limits and art factory. Retain a clean separation between through lanes, legal junction connections, building records, verified entrances and game objectives. Add an end-to-end test for each direction. A branching city needs a directed graph and local candidate selection around crossings. A single monotone station index cannot route an entire city.
2. **More vehicles.** Give a four-wheeled variant a new specification and art factory. Refactor construction to receive that specification before creating inertia and colliders. Keep the common controls, speed, contact and recovery interfaces. A motorcycle needs its own lean, countersteer, balance and combined braking model. Add roll stability and low-speed tests before sharing traffic control.
3. **Traffic.** The cab and replay already share pursuit. Add a list of agents, lane occupancy, right-of-way, visibility and stopping distance checks. Use coarse simulation at distance. Test queues, overtakes, yielding and contacts before permitting a vehicle to respawn near the player.
4. **Missions and economy.** Extract practice into a small objective interface with entry, dwell, completion and cancellation signals. Reject wrong carriageways and impossible stops. Run reward calculations in a separate, idempotent ledger. Free drive remains cost-free. Existing alignment persistence is an experiment with JSON version checks.
5. **Events.** Add ordered checkpoints and a closed-road session clock that counts physics ticks while unpaused. Store vehicle specification, build, surface conditions, resets and results with each time. Verify that missed gates, reversed crossings and resets cannot win. Add pit choices only after a reliable timing baseline.
6. **M2 acceptance.** Keep a copy of the 15-second sample immediately after each profile. Run long enough to observe heat and memory pressure. Compare the same station, view, resolution and conditions at equal tick rate. Optimise visible tree batches, shadow distances and building draw calls before changing contact sampling.

## Regression entry points

Use `bash cloud/check.sh` before and after changes. Add `CHECK_HANDLING=1` for the input and stability suite, `CHECK_CORNERING=1` for instrumented skidpad checks and `FULL_ROUTE=1` for all four through runs. Recheck source alignment after any road or projection edit. Use the graphical pack tests before delivery so a working editor copy cannot hide missing resources in the app. See [reproduction](REPRODUCE.md).
