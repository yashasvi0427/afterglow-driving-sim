# Afterglow | Cloud starter

An original driving game set on the Mumbai waterfront and the road between Jibhi and Shoja in Himachal Pradesh. This is the project foundation for the first development chat. The existing browser game remains a separate visual reference.

## First run

1. Extract the archive into a new workspace. Open the folder containing `project.godot`.
2. Run `bash cloud/check.sh`. The script finds Godot 4 on PATH or uses the executable named by `GODOT_BIN`. It needs no downloads, account tokens, display or model API. Initial baseline tested on Linux with Godot 4.7.2.
3. In a graphical Godot session, run the project and press Tab to alternate between the two location studies. Distances are shown at a different scale in each region. Each point represents a reference only.
4. Read [the first task](FIRST_TASK.md) and [the design brief](docs/Afterglow-Design-Brief.md). Keep the design proposal distinct from actual completed capabilities.

## Contents

| Item | Purpose |
| --- | --- |
| `data/Afterglow-Locations.geojson` | Nine approximate map positions with source links and no verified vehicle access |
| `src/reference_data.gd` | Offline loader and an approximate regional projection for the study view |
| `src/locations.tscn` | Developer reference scene for both regions |
| `tests/cloud_check.gd` | GeoJSON validation and two physical contact tests |
| `cloud/check.sh` | Startup check and test command |
| `docs/BASELINE.md` | Observed results, assumptions and limits |
| `AGENTS.md` | Conventions for future coding sessions |

Keep working in the same cloud task to retain its files. For a new task, bring in the latest project archive or use a private repository with the changes committed. A reusable environment holds setup configuration and its prepared starting state. See [Cloud environments](https://learn.chatgpt.com/docs/environments/cloud-environments).

The default scene is a reference viewer. A playable car, street mesh, shops and missions are upcoming work. All controls and physical measurements in the brief are proposals except where the baseline reports a measured result.

Map data © OpenStreetMap contributors, ODbL 1.0. Reference positions via Mapcarta. See [OpenStreetMap copyright](https://www.openstreetmap.org/copyright) and the per-feature sources in the GeoJSON.
