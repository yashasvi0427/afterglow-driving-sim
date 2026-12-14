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
bash cloud/display.sh godot --path . --resolution 640x360 --audio-driver Dummy --fixed-fps 30 --script res://tests/v1_flow.gd --quit-after 560 -- ../results
bash cloud/v1_capture.sh ../screen stills-collection 1280x720
bash cloud/v1_capture.sh ../screen collection 1280x720
bash cloud/v1_export.sh /path/to/godot-4.7.2-templates.tpz ../build
```

The 180-second full-throttle runway is a separate flat fixture with one independent lane per vehicle. `speeds.csv` reports linearly interpolated threshold times, highest speed, terminal speed, variation during the final ten seconds, observed gears, estimated shaft power from the torque curve, traction-control ticks, peak pitch and drift. A zero threshold time means the speed was never reached. `powertrain.csv` contains 5 Hz samples. Braking starts at 60 km/h without reaction time and ends below 0.14 m/s. The wet friction multiplier is 0.605. The corner test begins at 64 km/h with a repeatable ramp in steering. The second run adds a parking-brake input. The road tests use a 127 mm step and a 55 mm physical depression. The collision starts a driven model at 40 km/h behind a coasting 1,200 kg Kiran at 10 km/h. `cars-trace.csv`, `cars.csv` and `cars.json` carry the results.

## Source and scope

Geographic data © OpenStreetMap contributors under ODbL 1.0, from Geofabrik's western zone. See `assets/notices/MUMBAI.txt` and the reproducible extraction under `tools/mumbai`. A database feature is not by itself a claim of driveable coverage. Only the original coastal corridor is available through V1.2. Body and engine specifications are authored estimates. Recorded results describe the simulation. Movie playback cadence and headless steps per second do not establish native M2 frame rate.
