# Development baseline

The current branch opens **Afterglow V1.6 · Mumbai**. The [driver’s guide](V1.txt) covers the twelve vehicles, controls and map. See [V1 engineering and checkpoint results](V1-ENGINEERING.md) for the data model, instrumentation and reproducible tests. The `v1.1` through `v1.6` tags hold separate playable snapshots. Use `milestone-1` for the original two-region release. This branch keeps the Himachal sources in the project archive and excludes that region from the exported game.

The following December 14 reference describes the original Milestone 1 build.

# Afterglow Milestone 1

Measured on 14 December 2026. The [reproduction guide](REPRODUCE.md) lists commands, evidence files and release checks. [Map evidence](EVIDENCE.md) records the extents, geographic limitations, dated reference comparisons and data terms. The full [proposal](Afterglow-Design-Brief.md) remains a longer-term design.

## What is playable

An original hatchback, one independently simulated black and yellow cab, free drive on the Mumbai waterfront and NH 305 in both directions, the Soona Mahal stop exercise and three live demonstrations. Two bounded road sections load separately. The usable length includes connections to Marine Drive and the climb beyond Jibhi. A closed end and a deliberate change-of-direction shortcut prevent invented connections. No public release, account setup or online services are required for play.

The [transferable source](../project.godot) starts at the waterfront. The exact code used for both delivered app exports is tagged `m1-drive-build`. The source handoff adds verification instructions. All files under src, assets and data, the export presets and project.godot match the app source. The earlier `m1-verified-build` tag retains the first export before the short-contact display correction and serial import setting. A private Git bundle and tagged revisions preserve earlier states, including the original submitted project under `starter`.

## Test conditions

Godot 4.7.2 stable official ed1daf0bf, Linux x86-64, 120 physics ticks per simulated second, 1/120 s integration step. The car is a fictional 1,200 kg front-drive five-speed with 2.43 m wheelbase, 1.482 m track, 0.535 m nominal centre-of-mass height, 0.307 m tyre radius, 34.2 / 29.2 kN/m front / rear springs, separate bump and rebound damping, and 0.665 nominal front brake bias. The basic tyre friction coefficient is 0.99 with sensitivity to load. Wet grip scales it by 0.605. Torque limiting, a combined friction budget and per-wheel brake modulation are approximations.

The first-stage checks still load the original four Mumbai and five Himachal points and run the two cube impacts. The current main scene also has 107 vehicle assertions, 42 driving checks and a 33-check session repeated at three process rates. An independent Python pass recomputes selected results from the logged values. Always pair measurements with the version, rates and scenario. All numerical results below describe the game.

## Drive, stop and turn

With throttle held on a level fixture, the empty car reached 60 km/h in 5.075 s and 91.82 km/h at 10 s. In a separate arrow-key lane correction the rack crossed centre, reached +0.103 and -0.100 radians and returned to neutral. Peak speed was 47.21 km/h. The car stopped in forward drive. The 67 decimated samples across 804 physics ticks matched at fixed process rates of 30, 60 and 120. This experiment tests input consistency independently of real display throughput.

Straight stops use a 70-tick settling period. Wheel speed and forward velocity are then set to the target. The braking interval ends when the magnitude of longitudinal speed falls below 0.14 m/s. Reaction distance is excluded. The control column uses the formula v² / (2 × 6) for constant 6 m/s² deceleration.

| Start | Grip | Distance | Time | Mean equivalent deceleration | Control |
| --- | --- | ---: | ---: | ---: | ---: |
| 30 km/h | Dry | 3.954 m | 0.933 s | 8.78 m/s² | 5.79 m |
| 30 km/h | Wet | 6.380 m | 1.508 s | 5.44 m/s² | 5.79 m |
| 60 km/h | Dry | 15.699 m | 1.867 s | 8.85 m/s² | 23.15 m |
| 60 km/h | Wet | 25.301 m | 3.017 s | 5.49 m/s² | 23.15 m |

The 60 km/h dry stop transferred load forward from 6,635 to 9,786 N at peak. The rear minimum was 2,358 N and peak pitch 2.03°. The wet counterpart required an extra 9.60 m. The separate key 5 scene started on the real curved drive, used a 0.1 m/s threshold and displayed 15.71 m dry and 25.32 m wet. Frame quantisation can change the last digits.

At the same 60 km/h start, the dry stop took 14.16 m on a 10% uphill grade and 17.53 m downhill. Adding 240 kg on level ground yielded 16.28 m. The 32% steering request on the unloaded dry run produced 1.84 m lateral displacement. The wet, steered, loaded test displaced 2.96 m laterally. This last comparison changes two variables, so it cannot isolate one cause.

## Turning and traction

A separate [level-pad test](REPRODUCE.md#cornering-and-wheel-grip) logged 10,800 ticks over nine runs. Each of the 43,200 tyre observations stayed within its load-dependent friction budget to within a relative tolerance of 0.0001. Drive torque on at least one front wheel was limited for 1.117 s of a ten-second dry start and 4.733 s with wet grip. Wet 0–60 took 6.650 s. Speed after 10 s was 83.71 km/h wet versus 91.82 dry.

The pedal driver aimed at 40 km/h in each turn. The percentages below refer to requested steering, before speed sensitivity and the unequal front wheel angles. The averages cover seconds 6 through 10. Path radii use three positions. Lateral acceleration is estimated from the product of speed and yaw rate.

| Request and grip | Mean km/h | Path radius | Lateral acceleration | Load gained outside | Roll |
| --- | ---: | ---: | ---: | ---: | ---: |
| Left 28%, dry | 39.42 | 38.32 m | 3.13 m/s² | 1.45 kN | 1.30° |
| Right 28%, dry | 39.42 | 38.32 m | 3.13 m/s² | 1.45 kN | 1.30° |
| Right 28%, wet | 39.42 | 38.32 m | 3.13 m/s² | 1.45 kN | 1.30° |
| Right 80%, dry | 38.18 | 14.39 m | 7.82 m/s² | 3.62 kN | 3.24° |
| Right 80%, wet | 38.57 | 20.86 m | 5.50 m/s² | 2.55 kN | 2.29° |

At 28% steering, the dry right turn gave a 38.32 m radius independently from speed divided by yaw rate. The outside wheels carried 7.33 kN together and the inside pair carried 4.43 kN. A simple moment estimate predicted 1.36 kN shift, about 7% below the observed 1.45 kN. The simulation includes body roll and moving contact points. Below saturation the tyre model uses the same lateral stiffness in wet and dry conditions. This explains the identical moderate-turn results. The grip limit changes the tighter turn, whose speed also differed slightly.

In two further 34% turns, lifting off at 39.36 km/h produced a peak yaw rate of 0.355 rad/s. Adding the rear brake for 0.55 s produced 0.382 rad/s, with both rear treads locked in 63 sampled ticks versus zero in the control. The speeds three seconds later were 33.84 and 27.90 km/h. The brake can slow the car while changing its rotation. No scripted slide is applied.

## Kerb and suspension

Each wheel independently probes 23 points across a rolling tyre envelope. The wheel's maximum additional compression is 116 mm. Results are front-left peak displacement above static sag. The synthetic obstacle angle rotates the step. The second column compares a perpendicular hit with a 25° skew at each speed.

| Height and approach speed | Bump, 0° / 25° | Peak body roll, 0° / 25° | Peak steering kick, 0° / 25° |
| --- | ---: | ---: | ---: |
| 50 mm at 12 km/h | 46.2 / 43.5 mm | 1.35 / 1.37° | 1.25 / 1.50° |
| 50 mm at 30 km/h | 49.8 / 48.8 mm | 1.25 / 1.16° | 0.47 / 0.72° |
| 120 mm at 12 km/h | 103.2 / 100.0 mm | 3.29 / 3.35° | 3.75 / 4.11° |
| 120 mm at 30 km/h | 115.6 / 113.7 mm | 3.40 / 3.31° | 2.07 / 2.44° |

For the straight 120 mm step at 30 km/h, the multi-probe model detected the step while the hub was 0.175 m short of it. A single central ray saw it 0.030 m **after** the hub passed. Peak load was 13.46 kN against 16.62 kN with one ray. The opposite front wheel's peak bump was 48.3 mm. The struck wheel fully extended on rebound, about 96.0 mm below its static compression. Tyre compliance, contact shape and high-speed damper forces remain approximations. A discrete tyre can miss sufficiently thin obstacles.

The separate **6** demonstration crosses a 127 mm promenade kerb at 30 km/h and 7° to the kerb. Peak front-left bump was 109.6 mm, peak body roll 5.67°. The body cleared the edge. A kerb transfers load through the tyre model and does not count as a bumper strike.

## Two-body contact

The supplied baseline uses two ideal 1,200 kg boxes on one axis. No gravity, drag, rebound or rotation. The 40/30 km/h pair left at 35 km/h each, losing 2.315 kJ. The 40/10 pair left at 25 km/h each, losing 20.833 kJ. These control cases agree with the [perfectly inelastic reference](https://openstax.org/books/college-physics-2e/pages/8-5-inelastic-collisions-in-one-dimension).

The full vehicle test has gravity, tyre forces, coasting losses, front and rear collision shapes and free rotation. Positions and speeds come from two rigid bodies. Entry is the last pre-contact velocity, exit is three ticks after first observed contact. Speeds below are longitudinal.

| Nominal conditions | Entry A / B, km/h | Exit A / B, km/h | Longitudinal loss | Peak impulse | Peak yaw rate |
| --- | ---: | ---: | ---: | ---: | ---: |
| 40 / 30 centred | 39.11 / 29.36 | 33.85 / 34.52 | 2.501 kJ | 1,807 N·s | 0.001 rad/s |
| 40 / 10 centred | 39.71 / 9.67 | 23.61 / 25.67 | 21.038 kJ | 5,567 N·s | 0.003 rad/s |
| 40 / 10 offset by 1.08 m | 39.71 / 9.67 | 24.30 / 24.94 | 21.202 kJ | 5,401 N·s | 0.531 rad/s |

The offset run labelled the following car's front-right corner and the lead car's rear-left. Each car reported one event. The glancing front-right to left-door trial changed the longitudinal impulse component from 0 N·s with zero material friction to 343.45 N·s at friction 0.37. The vectors were equal and opposite within the audit tolerance of 1 N·s. The key **4** road demo has more room to coast and a different contact point. It registered approximately 5,607 N·s.

Each measured peak is a per-tick resultant over the reported manifold for the strongest partner. It is sensitive to the solver and reporting interval. It cannot determine injury, peak force, structural damage or cost. There is no soft-body crash validation.

## Grades, repairs and stopping practice

* On a 10% test slope, brake-hold drift over 1.5 s was 15.4 mm empty and about 18 mm at +240 kg. The next two unbraked seconds produced 1.541 m and 1.574 m rollback. Running full throttle for 440 ticks then gave 34.39 and 25.36 km/h respectively.
* The versioned fixture saved an injected 0.01972 rad steering bias and one cosmetic wing mark. The loaded fault displaced the car 1.694 m sideways. Correcting alignment restored the straight-line result to 0 m and preserved the mark. No repair fee or persistent damage is applied during free drive.
* The pickup replay used steering and pedals from station 1,092.6. The separate southbound practice target is at 988.6. The car settled about 3 cm from the target in the test and held 1.25 s. The black and yellow cab travelled 138 m without contact. The box excludes wrong-side, reverse-heading, footway, moving and upturned approaches.

## Failures found and corrected

* An end-of-road comparison exposed a 23.1 m overrun on the northern return line. Adding the actual OSM approach and clipping to a common transverse line brought the return maximum to 0.562 m. All four end-to-end drives were repeated.
* A thin mesh stopped the car at the closures but sometimes reported zero impulse. A separate solid end shape now registers one event per strike. At a nominal 40 km/h approach the north and south checks measured approximately 13.33 and 13.34 kN·s. Each was within 10% of mass times the largest measured longitudinal speed change. A grazing rail can report multiple events and small individual impulses while slowing the car. Do not sum reported peaks into damage.
* The rear-view check initially read a process frame too early when rendering fewer frames than the number of physics ticks. The test waits for the view update. A forced drop 18 m below the road triggered exactly one recovery and restored all four contacts.
* In the original gallery run an open study screen swallowed the region shortcut. The capture harness now exits the study first, checks the requested region and rejects duplicate frames. All 23 views were inspected.

* The first 960 × 540 timing run reported one ObjectDB instance at shutdown. Three short verbose attempts did not reproduce it. The test harness now silences its audio stream after measurement and waits eight frames before quitting. The separate 480-interval retest and three shorter runs ended without the warning. Its exact cause remains unconfirmed. Future runs fail on a leak indicator. Retest data is kept separate from the window-size sweep.
* Two development imports aborted before gameplay. One reported a memory allocator error, then run eight in a ten-copy test reported a thread violation during import. An incomplete font cache was present in each case. Both caches were repaired by the import helper. It checks the source and destination digests before reuse. The [editor setting](REPRODUCE.md#stress-test-first-launch) now serialises imports. Twenty fresh imports and boots on revision `c1524bf` and another twenty on the final build passed. All three font hashes matched in all 40. These tests establish the outcome of the change. They cannot prove the underlying engine cause or exclude rare failures.
* In the short capture test the cars exchanged momentum during a one-tick contact but separated before the impulse became readable. Both meters stayed at zero, even though the solver changed the velocities. A separate repeat test from 13 starts had usable solver readings. For a single rigid partner with a sufficiently large change and no impulse before separation, the meter now estimates the impulse from momentum after subtracting the external forces. It marks the result with **~**. It applies no extra force. The same 103 captured samples matched in every other column. The short retest registered one event per car at approximately 5,611 N·s. The norm of the sum of the impulse vectors was 0.0022 N·s. The full film’s contact and the fixture results above use solver readings. The small replay is in `release/sample.mp4` inside the evidence archive.

## Full routes and repeated observations

The programmed driver steers and applies the two pedals through the normal input interface. It does not set velocity or pose during each through run. The start and goal are 12 m inside each closure. Lane error is the distance to the driver's chosen target line. The player remains free to leave it. The reported frame-rate tests below are separate.

| Direction | Start to goal station | Simulated seconds | Peak speed | RMS lateral error | Largest lateral error |
| --- | --- | ---: | ---: | ---: | ---: |
| Mumbai outbound | 12.00 to 3,906.67 m | 206.97 | 69.71 km/h | 0.069 m | 0.425 m |
| Mumbai return | 3,906.67 to 12.00 m | 209.18 | 69.71 km/h | 0.071 m | 0.404 m |
| Jibhi to Shoja | 12.00 to 7,636.16 m | 684.88 | 49.28 km/h | 0.197 m | 0.713 m |
| Shoja to Jibhi | 7,636.16 to 12.00 m | 678.76 | 49.36 km/h | 0.200 m | 0.845 m |

All four passed with zero wrong-side ticks under the centre-of-car test, zero reported impacts, zero recoveries and no all-wheels-airborne ticks. The largest lane error came on the downhill hairpin around station 6,262 m. Each finish was within 0.13 m of its goal station. Junction openings are excluded from the wrong-side test in Mumbai. No legal manoeuvre or all-tyres-in-lane claim follows from that check.

The final verification used a clean archive of revision `c9815ad`. Its four drives ran 213,575 ticks in 377.581 wall seconds while separate release and graphics checks ran for part of that interval. That is about 566 physics ticks per second, or 4.71 times real time, without drawing the road. This is a workload-specific throughput figure. In the earlier `6558fba` run, they took 449.235 seconds alongside recording. The route, fixture, driving and cornering CSVs agreed byte for byte with the corresponding earlier files. The independent audit covered 11,744 fixture sensor lines. The repeat comparison, logs and checks are included in the evidence archive.

## Frame times and memory

The 1280 × 720 benchmark ran in the Cloud workspace after the final through drives, exports and other graphical tests. The Linux machine exposed five logical CPUs with a four-CPU quota on an AMD EPYC 9V74, a 16 GiB cgroup memory limit and a 31.45 GiB workspace volume. Godot Compatibility used X11 via Xvfb with OpenGL 4.5 on Mesa 25.0.7 llvmpipe. Rendering was done on the CPU. V-Sync off was requested. The driver warned that switching V-Sync was unsupported. The scripted driver controls the hatchback with normal inputs while the HUD and second car stay active. Audio used the dummy device.

Each row covers 120 post-draw intervals after 14 warm-up draws. Percentiles are nearest rank. Draws and primitives are medians. Resident memory is the process snapshot at the end of each row. All four profiles shared one process, with a peak resident set of 637.76 MiB.

| 1280 × 720 | Mean fps | p50 ms | p95 ms | p99 ms | Draw calls | Primitives | RSS MiB | Ticks per wall second |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Mumbai, Quality | 2.31 | 406.44 | 579.69 | 902.26 | 366 | 304,051 | 587.02 | 37.01 |
| Mumbai, Economy | 7.95 | 122.34 | 155.01 | 209.51 | 324 | 245,236 | 576.58 | 116.53 |
| NH 305, Quality | 1.11 | 900.03 | 1,079.34 | 1,185.76 | 313 | 386,339 | 637.44 | 17.75 |
| NH 305, Economy | 8.41 | 108.10 | 179.63 | 213.74 | 259 | 220,014 | 637.76 | 112.93 |

The two Quality drives both spent all 120 intervals at the 16-tick catch-up limit. This slows game time in the Cloud session. Economy ran closer to the 120 Hz target with 34 Mumbai and 28 mountain intervals at the limit. None of the four timed runs had an impact. The Economy mode disables MSAA, asks for 0.78 internal 3D scale and reduces lighting and vegetation costs. The two modes start at the same stations but reach different positions because the number of physics ticks per frame varies. Throughput ratios therefore describe these scripted drives. The Compatibility backend may handle scaling differently across devices.

The earlier window-size sweep preceded the impact indicator change. All four profiles ran at 1280 × 720, 960 × 540 and 640 × 360. The 1,440 intervals in that sweep, the final 480 intervals above and a separate 480-interval shutdown retest are preserved in the evidence ZIP. These are single samples in a shared cloud environment. Their spread cannot be attributed to a code change. Each cell shows the measured rate and 95th-percentile interval.

| Window size | Mumbai Quality | Mumbai Economy | NH 305 Quality | NH 305 Economy |
| --- | ---: | ---: | ---: | ---: |
| 1280 × 720 | 2.54 fps / 490.54 ms | 8.60 fps / 139.37 ms | 1.22 fps / 930.04 ms | 9.55 fps / 116.95 ms |
| 960 × 540 | 3.07 fps / 445.94 ms | 9.92 fps / 123.83 ms | 1.60 fps / 746.45 ms | 11.06 fps / 111.03 ms |
| 640 × 360 | 4.68 fps / 256.47 ms | 11.76 fps / 121.33 ms | 2.12 fps / 617.14 ms | 12.33 fps / 108.01 ms |

A small Economy window worked for inspecting steering, visuals and input in the CPU renderer. Even those runs are too slow to judge fluid manual driving. The Mac has a different graphics stack and processor. Use **B** for a device sample. The 30 fps recorded clip is offline output.

In a separate graphics run with the exported Mac resource pack loaded in the Linux runtime, six round trips changed regions 12 times. Each steady snapshot contained 2,990 nodes and 5,488 objects in Mumbai or 3,687 nodes and 8,272 objects on the hill. Every sample had zero orphan nodes. Peak process memory was 678.21 MiB. Resident memory changed between cycles and this short experiment cannot exclude a longer-term leak. The test used fixed timing during a separate headless drive. Its scene-switch times should not be used as a loading benchmark.

## Release verification

Godot's official export template ZIP was verified with SHA-256 before export. The build uses the Compatibility renderer, 1280 x 720 starting window and 120 Hz physics with interpolation. Both games include the study data. The graphical pack harness checked the scene and text, held W, changed roads, entered and left the study, and started a collision and pickup. Six paired images from the Linux and extracted Mac resource packs matched byte for byte under the same X11 runtime. Both packs also booted beside a Linux release binary with no editable source checkout in their working directory.

The final build was exported twice, from two separate source directories. All 325 application, display, physics and rendering settings agreed. Of the 108 packed files, 106 matched exactly. Each of the two single-node Godot scenes differed only in the four bytes of its generated root node ID. Replacing that ID with the value from the second export reproduces each entire scene. The Linux executables matched, as did the Mac and Linux game data within each export.

The Mac app is a universal Mach-O with ARM64 and x86-64 slices and an ad-hoc signature. Native static `lipo`, property-list and `codesign --verify --all-architectures --deep --strict` checks passed. The packaged game data SHA-256 is `c99fe7fbf210d75bbbba09346fd340c742005b70f45d19f30b1c00cd4d78711e`. A separate extraction inside a synced Documents workspace gained a FinderInfo attribute and failed strict verification. The seven archived app files were identical in both copies. Two checks in unsynced temporary storage passed. Extract into a fresh unsynced folder. No Apple Developer ID or notarization was used. The Mac executable was not launched. A native M2 Air playtest, controller hardware, actual audio output, heat and sustained frame pacing are outstanding. Leave macOS protections in place if launch is blocked and use the editable project in Godot.

The 1080p film uses deterministic controls and camera moves on the real rigid bodies. The source for the takes is `7f95708`. The later north-cap alignment change is beyond all filmed Mumbai stations and the revised terminal solids are outside the recorded action. The release and screenshot revisions are listed separately. All 14 takes were replayed without graphics using the final build. The three files of per-frame input, pose, suspension and contact readings were identical to the original film records. The gameplay intercuts short sessions with scripted inputs. Between takes the harness restarts the car at a defined station and speed. It never substitutes a pre-rendered journey for player input. A stopped car on a selected camera and the live chapter footage are intentionally different kinds of evidence.

The finished film has 2,595 frames at 1920 × 1080 with 48 kHz stereo game audio, 86.50 s duration and 14 indexed takes. The two regions start at 0 and 48.2 s. Contact, the promenade edge and braking start at 75.0, 79.033 and 82.933 s. Video time and the in-game 120 Hz clock advance in a 1:4 frame-to-tick ratio. A contact impulse of 5,606.5 N·s appears in the impact log. The final stop HUD shows 15.71 m. The trace samples begin after the first physics steps. The last take's measured displacement between logged frames alone is 15.32 m.

We detected a 21 ms timestamp offset in the first assembled video. The final assembly (`f8c6b01`) shifts its first presentation timestamp to zero. Compressed video and audio packet hashes match those before the fix. All 13 visual cuts were detected at the exact indexed frame by ranking the differences between consecutive 160 × 90 luma frames. Across each source take, planar distance inferred from the speed samples differed from logged displacements by at most 0.076 m in total and 0.020 m per frame interval.

## Next steps

1. Measure steering response, sound and sustained frame pacing on the 8 GB M2 Air with the device sampler and a physical controller. Keep the 120 Hz handling baseline for comparison.
2. Verify the next legal turns, refuge widths, venue gates and loading areas before making side streets or real pickups playable. Profile the two most expensive views first, at the hotel approach and on the wooded hillside.
3. Extend the current practice stop into a complete trip after entrance and arrival checks. The [system guide](ARCHITECTURE.md) describes how to add another city, separate two-wheeler dynamics, traffic, missions and closed-road events.
