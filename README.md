# Afterglow · Mumbai V1.6

**Start → Car or Bike → Vehicle → India / Mumbai → Map → Start Here**. All seven cars and five motorcycles are unlocked. On the map, search with / or drop a pin on a gold line. Use G during a drive to pick a destination, then N for directions. Return to the map to change route or end guidance.

| Try this drive | What to look for |
| --- | --- |
| Meher ’68 or Tara ’74 from Churchgate towards the Gateway | The two vintage cars have very different gearing, grip and acceleration. |
| Agni V8 or Vayu RS on the Bandra–Worli Sea Link | Switch from the chase view to the right-hand cockpit with C. |
| Ghat 450 from Juhu towards Powai | Watch the front forks work over the flyover approaches. |
| Kaze 900R from Worli towards Bandra | Try the inland route and compare it with a car. Bikes cannot use the Sea Link. |

WASD or arrows drive. Space is the handbrake in cars and the rear brake on bikes. Shift applies the motorcycle front brake, S applies both, Q looks back, R recovers and Esc pauses. Open Settings to adjust traffic, road grip, bike assists or graphics. B measures frame times on the current device.

The private `v1/mumbai` branch continues the original build. The normal entry point is now **src/v1/afterglow.tscn**. Use Godot 4.7.2 and F5 or `godot --path .`. See [current controls](docs/V1.txt), [V1 checkpoints](docs/V1-ENGINEERING.md) and the [production export script](cloud/v1_export.sh). Only Mumbai is packaged for V1.

Run the full Cloud suite with `FLEET_SPEEDS=1 FRAME_SAMPLES=1 bash cloud/check.sh ../results` in a clean checkout with the documented tools. The [build and test notes](docs/V1-ENGINEERING.md) describe what was measured, the estimated parameters and how to regenerate the city. The physical map is a game interpretation of a dated extract. Use it only for play.

The earlier release is preserved at `milestone-1`. To use its development scene from this source tree, run `godot --path . res://src/game/drive.tscn`. Press G within that scene for the two-region study viewer. The following original guide describes that earlier scene and its associated release only.

---

**Milestone 1 · The first two drives · Godot 4.7.2 · GDScript**

Start beside the hotels at Nariman Point. A teal Kiran 1.3 S is waiting with its footbrake on. The coast is on your left. Follow the shoreline towards Chowpatty, try a kerbside stop outside the rounded Soona Mahal block, or head for the hairpins above Jibhi. The two regions load separately and work offline.

## Play

* On a Mac, extract the packaged build into a fresh folder outside synced Documents or Desktop storage and open **Afterglow.app**. The private build is ad-hoc signed and has no Apple notarization. If it is blocked, keep system security enabled and use the source project.
* For source, extract the project ZIP into a fresh folder. Import `Afterglow/project.godot` in the standard build of Godot 4.7.2 and press **F5**. The main scene is `src/game/drive.tscn`. A first import needs time to build font and shader caches. An existing Godot executable can also launch it using `godot --path .` from this folder.
* On Linux x86-64, extract the separate Linux ZIP and leave `Afterglow.pck` beside `Afterglow.x86_64`. Run `./Afterglow.x86_64` in a graphical session.

| Input | Action |
| --- | --- |
| W / S or Up / Down | Throttle and brake. Holding brake after stopping selects reverse. Press throttle to return to forward drive. |
| A / D or Left / Right | Steer with a speed-sensitive rack. |
| Space | Rear handbrake. Hold this when stopping for pickup practice. |
| C, Q, mouse | Cycle chase, low chase, bonnet and wide views. Hold Q for a rear view. Drag to orbit and scroll to zoom. |
| R / T | Recover where you are or respawn on the other side facing back. |
| Esc or F1 | Pause and read the Roadbook. |
| 1 / 2 / 3 | Nariman Point, Soona Mahal approach, Jibhi towards Shoja. |
| 4 / 5 / 6 | Coast into a second car, test a 60 km/h stop or cross the left kerb at 30 km/h. |
| 7 | Stop in the marked practice box. Repeat with 7. |
| H / F3 | Hide instruments or show suspension, speed, engine and impact telemetry. |
| V / M | Wet grip and wet asphalt, or mute. |
| P / F / B | Economy graphics, full screen or a 15-second performance sample on this device. |
| G, then Tab | Open the original location study, then swap regions. G returns to driving. |

For gamepad mappings and the Mac launch notes see [Start here](docs/Start%20here.txt). On some Mac keyboards hold Fn with F1 or F3. Choose **P** before **B** to evaluate Economy. The most recent completed sample stays on the device at `user://Afterglow-last-run.json`. On a standard Mac build this is under `~/Library/Application Support/Godot/app_userdata/Afterglow/`. Starting another run and finishing it replaces the file.

## A first session

1. Hold **W**. Try short steering corrections with **A** and **D**. The black and yellow car makes one oncoming pass. At the far closures, **T** returns you to the other side.
2. Press **2** for the landward carriageway, then **7** for a separate 104 m stopping exercise. Ease up to the amber marks, stop within the box and hold **Space** for 1.25 seconds. A pass on the other carriageway cannot satisfy the stop.
3. Press **F3**, release the driving keys and press **5**. Read the stopping distance. Toggle **V** and repeat **5**. Try **4** and **6**. Driving input interrupts each demo. Press **V** again for dry grip.
4. Press **3** to climb NH 305. Keep left, brake before the switchbacks and try the downhill return with **T**.

## Scope

Two bounded road sections, one original front-drive vehicle design, a second simulated vehicle, four independent suspension and tyre contacts, live instruments, procedural engine and tyre sound, a stop exercise and repeatable demos. Driving distances follow the mapped axes through the road network. Mumbai uses a 3.919 km outbound axis including the Nariman Point approach. The return axis measures 3.945 km. The hill road is 7.648 km in plan and 7.695 km along its estimated profile.

Side streets and entrances are scenic. The pickup marker is fictional. The project has no fare economy, branching street network, full traffic system or tournament yet. The ride, impact and alignment models are game parameters. An impact reading with a tilde (for example, ~5611 N·s) comes from a momentum estimate on a very brief contact. See [scope, measurements and known limits](docs/BASELINE.md) and [the evidence map](docs/EVIDENCE.md).

## Develop and verify

From this project folder, with a compatible Godot executable on PATH and Python 3.10 or later, run the following commands. Use a different results folder for each comparison. Baseline checks and gameplay are offline.

```bash
export GODOT_BIN=godot
bash cloud/check.sh ../check
CHECK_CORNERING=1 CHECK_HANDLING=1 FULL_ROUTE=1 bash cloud/check.sh ../full
python3 tests/audit_results.py ../full ../check
```

The complete run includes both directions on both roads, steering at three process rates and nine traction and cornering trials. For wall-clock measurements, graphics, Movie Maker, export and recovery see the [reproduction guide](docs/REPRODUCE.md). Read the [system guide](docs/ARCHITECTURE.md) before adding new cities or vehicle types. [The design proposal](docs/Afterglow-Design-Brief.md), [starter task](FIRST_TASK.md), [conventions](AGENTS.md) and original nine reference points are retained in the project.

Map data © OpenStreetMap contributors under [ODbL 1.0](https://www.openstreetmap.org/copyright). Modified Copernicus DEM GLO-30. See [credits and data terms](assets/notices/CREDITS.txt). Code and original art remain in private version control. Third-party materials retain their own terms.
