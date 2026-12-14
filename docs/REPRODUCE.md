# Reproduce the Milestone 1 checks

Use a fresh checkout or project ZIP. Keep test output outside the project. All commands below start in the directory containing `project.godot`. The reference runs used Linux x86-64, standard [Godot 4.7.2 stable](https://godotengine.org/download/archive/4.7.2-stable/) with matching export templates, Bash, Python 3.12 and standard FFmpeg with H.264 and AAC. No model API, paid map token or account sign-in is needed to run or test the game. A system Godot install can be selected via `GODOT_BIN`.

## Physics, controls and through runs

```bash
export GODOT_BIN=godot
"$GODOT_BIN" --version
out="$(mktemp -d ../afterglow-check.XXXXXXXX)"
mkdir -p "$out/quick" "$out/full"
set -o pipefail
bash cloud/check.sh "$out/quick" 2>&1 | tee "$out/quick/checks.log"
CHECK_HANDLING=1 FULL_ROUTE=1 bash cloud/check.sh "$out/full" 2>&1 | tee "$out/full/checks.log"
python3 tests/audit_results.py "$out/full" "$out/quick"
```

On a clean checkout `cloud/check.sh` imports the project headlessly. It checks the original location digest, graph directions, seams, restrictions and terrain, compares the selected way ledger, starts the main scene, runs the supplied reference checks, then exercises the vehicle and road fixtures. The long command adds three process cadences and four full road traversals. It may take several minutes. Look for `ALL_REQUESTED_CHECKS_OK` as well as a zero exit code. A timeout, missing termination marker, engine error or assertion failure should be investigated before trusting the data.

| Evidence | What it measures |
| --- | --- |
| `map.json`, `axes.json` | Horizontal station distances, height, turn geometry, source offsets, directions, study points and terrain checks. The optional projection audit creates the second file. |
| `dynamics.json`, `telemetry.csv` | Controlled fixtures. One sensor line per car per recorded tick. `vz` is negative when travelling along local forward on level ground. Column suffixes carry units. Compression is absolute spring compression in metres. Subtract the static sag to obtain additional bump. |
| `condition.json` | A deliberately injected misalignment and one cosmetic mark for a test-only repair round trip. |
| `road.json`, `road.csv` | Integrated scene tests. Most exercises have 120 Hz samples. The pickup uses its own closed-loop driver and summary record. |
| `session30.json`, `session60.json`, `session120.json`, `cadence.json` | Identical arrow-key schedules with three fixed process rates, simulated button events, camera changes, scene switches, recovery, closures and a rail strike. Only the timed lane correction is compared sample for sample. |
| `routes.json`, `routes.csv` | Four continuous drives from 12 m inside one closure to 12 m inside the other. Position, controls and speed are recorded every 12 physics ticks. Error is measured against the controller's chosen lane. |
| `timing_smoke.json` | Short fixed-step test of the local profiler's write path. Exclude this file from all real frame-rate conclusions. |
| `audit.json` | Separate recomputation from the CSVs. With the optional second directory, SHA-256 equality of the two short trace files. Deterministic replay is a local regression tool. Cross-platform bit identity is not promised. |

The nine-point study and the two cube control cases originate in the starter ZIP. The game adds the new tests. For projections and terrain, use the [geography guide](../tools/geo/README.md). The compact clips permit independent axis comparisons without redownloading a zone.

## Graphics timing

For a graphical desktop, use the existing X display. On a Linux server, install Xvfb and Mesa in the environment, or set `XVFB_ROOT` to the directory containing the unpacked `usr/bin/Xvfb`, `usr/lib/x86_64-linux-gnu` tree. The wrapper starts an isolated, non-listening display when needed. Run the following **without a simultaneous recording, build or other heavy job**.

```bash
bash cloud/benchmark.sh "$out/full" 120
python3 tests/audit_results.py "$out/full" "$out/quick"
```

The benchmark drives each road at 1280 x 720 with the HUD visible, dummy audio and a request for vsync off. Fourteen draws warm up each case, then 120 wall-clock intervals are measured after draw. The health check uses elapsed frame time, without fixed-fps mode. See `platform.txt`, `performance.log`, `performance.json` and `frames.csv`. The modes share a process and run in Mumbai quality, Mumbai economy, NH 305 quality and NH 305 economy order. Memory high-water values are cumulative. The city and hill cases start at stations 807 and 2,754 respectively. A slow software renderer can reach the 16-step catch-up limit. Headless tick throughput and Movie Maker frame timing are separate quantities.

On a Mac, start at the same view in the same window size, press **B** and drive for 15 seconds. The instrument shows mean FPS and the 95th percentile in milliseconds. Keep a copy of `user://Afterglow-last-run.json` before the next run. Repeat with **P**, then repeat on road 3. This in-app check runs with normal audio and user input. It deliberately measures a different workload from the cloud benchmark.

## Stills and gameplay footage

```bash
bash cloud/stills.sh "$out/frames"
for scene in city hill trials; do
  VIDEO_CRF=19 bash cloud/record.sh "$out/movie" "$scene" 1920x1080
done
bash cloud/assemble.sh "$out/movie"
```

The photo harness stores distinct 1920 x 1080 JPEGs, selected views and a checksum list. Fixed poses allow the same sightlines to be compared after a geometry update. The film is [Godot Movie Maker](https://docs.godotengine.org/en/stable/tutorials/animation/creating_movies.html) output. It uses a temporary project copy with a 1080p viewport, 30 output frames per simulated second and four 120 Hz steps per output frame. Allow several gigabytes for intermediate AVI files and captures. For a short smoke test use `bash cloud/record.sh "$out/sample" sample 960x540`.

`tests/capture.gd` starts each take at a declared station, camera and speed. `tests/pilot.gd` supplies pedal and steering requests on the road. Impact, braking and kerb takes run the same demo controls available in the game. Check the capture log for `flags=0`. The assembly script removes leader/trailer frames, copies the encoded video packets and derives chapter positions from the drive CSVs. It resamples the recorded audio to 48 kHz through the recording step and trims it to the video durations. It decodes the result and checks stream duration, frame count and chapters. `takes.json` maps the chapter cut points to the source logs. The resulting frame rate describes playback.

## Build and check the release

Start with the official Godot 4.7.2 export template archive. Keep it outside the repository. The export script checks its SHA-256 and selects only the two required templates. Run the following commands in Linux with the graphical tools above.

```bash
tpz="../Godot_v4.7.2-stable_export_templates.tpz"
bash cloud/export.sh "$tpz" "$out/build"
RENDER=1 bash cloud/check_pack.sh "$out/build" "$out/export-tests"
python3 cloud/package.py "$out/build" "$out/review"
```

Release tests boot the Linux binary with each resource pack, including the one extracted from the Mac archive. A matching full Godot runtime then loads each pack from an isolated directory and injects a held W key and view, study, exercise and route commands. No editable source directory is used as a resource fallback. Without RENDER=1 the same harness runs headlessly. Mac packaging is universal and ad-hoc signed. The Linux tests cannot execute a Mach-O binary. See [Godot's macOS export notes](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_macos.html).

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
