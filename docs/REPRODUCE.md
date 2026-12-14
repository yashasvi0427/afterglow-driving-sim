# Reproduce the Milestone 1 checks

Use a fresh checkout of the milestone-1 tag or its project ZIP. The m1-drive-build tag holds the exact source of the supplied apps. The earlier m1-verified-build tag predates serial imports and the one-tick impact indicator. Keep test output outside the project. All commands below start in the directory containing `project.godot`. The reference runs used Linux x86-64, standard [Godot 4.7.2 stable](https://godotengine.org/download/archive/4.7.2-stable/) with matching export templates, Bash, Python 3.12 and standard FFmpeg with H.264 and AAC. No model API, paid map token or account sign-in is needed to run or test the game. A system Godot install can be selected via `GODOT_BIN`.

## Physics, controls and through runs

```bash
export GODOT_BIN=godot
"$GODOT_BIN" --version
out="$(mktemp -d ../afterglow-check.XXXXXXXX)"
mkdir -p "$out/quick" "$out/full"
set -o pipefail
bash cloud/check.sh "$out/quick" 2>&1 | tee "$out/quick/checks.log"
CHECK_CORNERING=1 CHECK_HANDLING=1 FULL_ROUTE=1 bash cloud/check.sh "$out/full" 2>&1 | tee "$out/full/checks.log"
python3 tests/audit_results.py "$out/full" "$out/quick"
```

On a clean checkout `cloud/check.sh` imports the project headlessly. The import helper checks each typeface and icon against the source and output stamps in Godot’s cache before reusing it. An incomplete directory causes a fresh import. Source imports run serially through [Godot's per-project editor setting](https://docs.godotengine.org/en/stable/classes/class_projectsettings.html#class-projectsettings-property-editor-import-use-multiple-threads). This has no effect on the 120 Hz simulation. If an individual import fails the underlying log remains in the requested results folder. The main command checks the original location digest, graph directions, seams, restrictions and terrain, compares the selected way ledger, starts the main scene, runs the supplied reference checks, then exercises the vehicle and road fixtures. It also runs the short two-take capture without graphics at fixed 30 fps. The PAIR line in restart.log reports both impact magnitudes, event counts, contact regions, the sum of the vectors in N·s and whether each reading uses the estimate. The reproducible scene change places the two moving vehicles on a different stretch while the capture is running. Look for flags=0. The long command adds three process cadences, a nine-run cornering and traction session and four full road traversals. It may take several minutes. Look for `ALL_REQUESTED_CHECKS_OK` as well as a zero exit code. A timeout, missing termination marker, engine error or assertion failure should be investigated before trusting the data.

| Evidence | What it measures |
| --- | --- |
| `map.json`, `axes.json` | Horizontal station distances, height, turn geometry, source offsets, directions, study points and terrain checks. The optional projection audit creates the second file. |
| `dynamics.json`, `telemetry.csv` | Controlled fixtures. One sensor line per car per recorded tick. `vz` is negative when travelling along local forward on level ground. Column suffixes carry units. Compression is absolute spring compression in metres. Subtract the static sag to obtain additional bump. |
| `cornering.csv`, `cornering.json` | Nine 10-second flat-pad runs with vehicle velocity, roll, torque limiting, contact, forces and slip for all four tyres. See the test definition below. |
| `condition.json` | A deliberately injected misalignment and one cosmetic mark for a test-only repair round trip. |
| `road.json`, `road.csv` | Integrated scene tests. Most exercises have 120 Hz samples. The pickup uses its own closed-loop driver and summary record. |
| `session30.json`, `session60.json`, `session120.json`, `cadence.json` | Identical arrow-key schedules with three fixed process rates, simulated button events, camera changes, scene switches, recovery, closures and a rail strike. Only the timed lane correction is compared sample for sample. |
| `routes.json`, `routes.csv` | Four continuous drives from 12 m inside one closure to 12 m inside the other. Position, controls and speed are recorded every 12 physics ticks. Error is measured against the controller's chosen lane. |
| `timing_smoke.json` | Short fixed-step test of the local profiler's write path. Exclude this file from all real frame-rate conclusions. |
| `audit.json` | Separate recomputation from the CSVs. With the optional second directory, SHA-256 equality of the two short trace files. Deterministic replay is a local regression tool. Cross-platform bit identity is not promised. |

The nine-point study and the two cube control cases originate in the starter ZIP. The game adds the new tests. For projections and terrain, use the [geography guide](../tools/geo/README.md). The compact clips permit independent axis comparisons without redownloading a zone.

### Stress-test first launch

```bash
python3 tests/import_replay.py "$out/first-launch" 20
```

Each iteration copies the source inputs to a new temporary project, imports all three fonts and the game icon, compares generated font SHA-256 values and boots the main scene. Successful runs must print `IMPORT_REPLAY_OK`. The script saves individual engine logs and a JSON summary, then removes its temporary projects. Avoid running this job alongside the wall-clock benchmark.

### Cornering and wheel grip

Use `CHECK_CORNERING=1 bash cloud/check.sh "$out/quick"` for this group with the normal short tests. To repeat the calculations on saved data, run `python3 tests/cornering.py "$out/quick"`. The extra checks use an unbanked plane. Each run starts with a fresh copy of the game chassis. The two acceleration runs apply full throttle from rest. The wet grip multiplier is 0.605. A limited tick means that at least one front tyre capped drive torque.

The turning runs begin at 40 km/h. A proportional pedal controller aims for this speed. Steering ramps from zero at one second to the requested fraction of the speed-dependent rack limit at 1.5 seconds. Over the last four seconds the audit averages yaw speed, lateral acceleration approximated by speed × yaw rate, outer and inner loads and body roll. Three centre-of-mass positions at seconds 6, 8 and 10 give a separate planar circumradius. At the moderate steering request we compare this with mean speed divided by yaw rate. Half of outer minus inner load is compared with a level quasi-static estimate given by mass × lateral acceleration × centre height / track. The two 80% runs explore saturation. They do not enforce a circular path.

For the two lift-off cases steering is held at 34% after the ramp. At seven seconds the driver releases the accelerator. One case adds a 66-tick rear brake input. Rear lock counts samples with both rear treads below 0.25 m/s and the chassis moving faster than 2 m/s. The audit skips the transition sample when checking the pulse. All cases test tyre forces against the per-wheel friction limit. The comparison is internal to the model.

## Graphics timing

For a graphical desktop, use the existing X display. On a Linux server, install Xvfb and Mesa in the environment, or set `XVFB_ROOT` to the directory containing the unpacked `usr/bin/Xvfb`, `usr/lib/x86_64-linux-gnu` tree. The wrapper starts an isolated, non-listening display when needed. Run the following **without a simultaneous recording, build or other heavy job**.

```bash
bash cloud/benchmark.sh "$out/full" 120
bash cloud/benchmark.sh "$out/960x540" 120 960x540
bash cloud/benchmark.sh "$out/640x360" 120 640x360
python3 tests/audit_results.py "$out/full" "$out/quick"
```

The benchmark defaults to 1280 x 720 and can repeat with a smaller game window. It drives each road with the HUD visible, dummy audio and a request for vsync off. Fourteen draws warm up each case, then 120 wall-clock intervals are measured after draw. The health check uses elapsed frame time, without fixed-fps mode. See `platform.txt`, `performance.log`, `performance.json` and `frames.csv`. A separate audit checks the chosen resolution, four profile names, moving car, frame intervals, quantiles, draw counts and the number of frames at the physics step limit. Each resolution has its own process. Within that process the modes run in Mumbai quality, Mumbai economy, NH 305 quality and NH 305 economy order. Memory high-water values are cumulative. The city and hill cases start at stations 807 and 2,754 respectively. A slow software renderer can reach the 16-step catch-up limit. Headless tick throughput and Movie Maker frame timing are separate quantities.

On a Mac, start at the same view in the same window size, press **B** and drive for 15 seconds. The instrument shows mean FPS and the 95th percentile in milliseconds. Keep a copy of `user://Afterglow-last-run.json` before the next run. Repeat with **P**, then repeat on road 3. This in-app check runs with normal audio and user input. It deliberately measures a different workload from the cloud benchmark.

## Stills and gameplay footage

```bash
bash cloud/stills.sh "$out/frames"
for scene in city hill trials; do
  VIDEO_CRF=19 bash cloud/record.sh "$out/movie" "$scene" 1920x1080
done
bash cloud/assemble.sh "$out/movie"
python3 tests/audit_video.py "$out/movie"
python3 tests/audit_cuts.py "$out/movie"
```

The photo harness stores distinct 1920 x 1080 JPEGs, selected views and a checksum list. Fixed poses allow the same sightlines to be compared after a geometry update. The film is [Godot Movie Maker](https://docs.godotengine.org/en/stable/tutorials/animation/creating_movies.html) output. It uses a temporary project copy with a 1080p viewport, 30 output frames per simulated second and four 120 Hz steps per output frame. Allow several gigabytes for intermediate AVI files and captures. For a short smoke test use `bash cloud/record.sh "$out/sample" sample 960x540`.

`tests/capture.gd` starts each take at a declared station, camera and speed. `tests/pilot.gd` supplies pedal and steering requests on the road. Impact, braking and kerb takes run the same demo controls available in the game. Check the capture log for `flags=0`. The assembly script removes leader/trailer frames, copies the encoded video packets and derives chapter positions from the drive CSVs. It resamples the recorded audio to 48 kHz through the recording step and trims it to the video durations. The assembly anchors the first picture at timestamp zero to remove the initial AAC encoder delay in the concatenated video stream. It decodes the result and checks stream starts, duration, frame count and chapters. `takes.json` maps the chapter cut points to the source logs. The resulting frame rate describes playback. The independent log check compares frame indices, event order, expected impact and stop outcomes, planar distance and integrated speed, chapter order and stream metadata. It reads the sidecar logs. The FFmpeg decode in the assembly step tests the actual media. The optional pixel audit decodes every picture at 160 × 90 luma resolution and checks that the 13 largest changes occur at the 13 indexed transitions. This check is specific to the hard cuts in these takes. On a new edit, inspect the differences before accepting the result.

## Build and check the release

Start with the official Godot 4.7.2 export template archive. Keep it outside the repository. The export script checks its SHA-256 and selects only the two required templates. Run the following commands in Linux with the graphical tools above.

```bash
tpz="../Godot_v4.7.2-stable_export_templates.tpz"
bash cloud/export.sh "$tpz" "$out/build"
RENDER=1 bash cloud/check_pack.sh "$out/build" "$out/export-tests"
bash cloud/check_switches.sh "$out/build/mac.pck" "$out/unload" 6
python3 cloud/package.py "$out/build" "$out/review"
```

Release tests boot the Linux binary with each resource pack, including the one extracted from the Mac archive. A matching full Godot runtime then loads each pack from an isolated directory and injects a held W key and view, study, exercise and route commands. No editable source directory is used as a resource fallback. Without RENDER=1 the same harness runs headlessly. Mac packaging is universal and ad-hoc signed. The Linux tests cannot execute a Mach-O binary. See [Godot's macOS export notes](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_macos.html).

The separate scene-switch test loads the extracted Mac pack with graphics under Linux. It makes six round trips, tests release of weak references to the previous route, scenery and road, validates that the two cars stay usable and checks retained node counts. It records per-change memory snapshots in `switches.json` with fixed simulation timing. Run this separately from the real-time performance test.

To compare clean exports, run the export step again from a separate fresh source copy with the same templates and a new output path. Retain the complete output directories, including mac.log, both PCKs and the Linux release binary. With the engine still on PATH, run

```bash
python3 tests/compare_packs.py "$out/build" "$out/second-build" "$out/comparison"
```

The script first requires identical Mac and Linux game data within each export. It reads the exported member list from each mac.log, mounts each pack using Godot, checks each member's bytes and compares loaded application, display, physics and rendering settings. In the two single-node scenes it checks whether replacing only the generated 32-bit root node ID explains the entire byte difference. It also recognises an added false editor/import/use_multiple_threads record for comparison to an earlier export. Inspect comparison.json, including any changed member names, and require PACK_COMPARE_OK. Executable signature and packaging checks are separate.

On macOS, `bash cloud/verify_mac.sh ../Afterglow-Mac.zip` verifies the release's bundle identifier, Apple Silicon and Intel binary slices, signature and resource pack digest in a temporary folder. It does not start the game or modify system security. A copy inside the synced workspace acquired a FinderInfo attribute. Strict verification rejected that copy despite the seven app files matching. Extract into a fresh unsynced directory and use the source project if the app is blocked.

## Read the supplied evidence

Extract the separate evidence ZIP. From the folder containing `review.py`, run `python3 review.py` to verify the hashes, recompute sensor summaries, compare repeated traces and check movie chapter records. This is an offline check of stored measurements. The script writes to a temporary folder. Give it an optional directory containing the other deliverables to check the individual export and media files against `artifacts.json`. See the evidence README for the directory layout.

## Recover source

The Git bundle carries complete main history and the milestone tags. In a separate parent folder with the delivered bundle, run the following commands.

```bash
git clone -b main Afterglow-M1.bundle Afterglow-restored
cd Afterglow-restored
git fsck --full
git tag -n
git log --oneline --decorate -10
git diff --stat starter milestone-1
```

To explore an earlier state while retaining the release, create a new branch in the restored repository with `git switch -c inspect-valley m1-valley`. The project ZIP also works directly without Git. The bundle omits any untracked files, raw extracts, caches, archived graphics, movie intermediates and unsigned local configuration. Gameplay and tests use the committed data. Keep the separate footage and evidence package for review.
