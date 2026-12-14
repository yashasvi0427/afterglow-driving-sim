# Corridor build

The project already includes the two playable road files, source clips and terrain. A normal launch or headless test needs no map download. Full upstream extracts are large. Keep them outside the repository. The map compiler ran in the Cloud workspace on Linux x86-64 with Python 3.12.14.

## Inspect the bundled data offline

The standard-library check reads the original nine points, source clips, projected driving surfaces and binary terrain. The optional audit also compares the delivered geometry against the original OSM axes in each direction.

```bash
python3 tests/check_map.py ../measurements
python3 -m venv ../geo-env
../geo-env/bin/python -m pip install -r tools/geo/requirements.txt
../geo-env/bin/python tools/geo/audit.py ../measurements/axes.json
```

Install the dependencies only once. With them in place, the audit reads no network data. The on-road centre lines are distinct from the reference markers.

## Optional rebuild from upstream

Work in a disposable clone. The commands replace the derived layers in that clone. Preserve the original layers if a dated upstream file is no longer available. The fetch script uses the archived Geofabrik zone names and verifies their sidecar checksums. The separate SHA-256 check pins the exact inputs we used, including the elevation tile.

```bash
raw="$(cd .. && pwd)/afterglow-inputs"
mkdir -p "$raw"
bash tools/geo/fetch.sh "$raw" northern 261213
bash tools/geo/fetch.sh "$raw" western 261213
tile=Copernicus_DSM_COG_10_N31_00_E077_00_DEM
curl -fLsS --retry 3 "https://copernicus-dem-30m.s3.amazonaws.com/$tile/$tile.tif" -o "$raw/$tile.tif"
python3 tools/geo/verify_sources.py "$raw" "$raw/$tile.tif"
python=../geo-env/bin/python
"$python" tools/geo/clip.py "$raw"
"$python" tools/geo/compile.py "$raw/$tile.tif"
"$python" tools/geo/backdrop.py "$raw/western-zone-latest.osm.pbf"
"$python" tools/geo/hills.py
python3 tests/check_map.py ../measurements
"$python" tools/geo/audit.py ../measurements/axes.json
FULL_ROUTE=1 bash cloud/check.sh ../measurements
```

Inspect the diff before retaining a rebuild. Rolling upstream URLs, new OSM node order, refreshed DSM heights or library changes can alter the result. Recheck connectivity, directed travel and permitted access on each refresh. The original editor scene reads the study points independently.

## Reading the data

* The clipper keeps whole selected ways touching each area and the OSM identifiers and coordinates of all their nodes, including nodes outside the selection box. Coordinates use WGS84 integers in units of 1e-7 degrees. Selected tags and turn relations remain in the compact clips.
* The compiler walks hand-reviewed road way sequences with explicit shared nodes and source limits. Each region stores its own azimuthal equidistant projection. Coordinates are east, up and south in metres. Use the full `projection` string from the layer for inverse conversion, with the sign of Z reversed. Road stations are cumulative horizontal metres.
* The city stores one forward alignment plus the transverse displacement to the return alignment at every station. Widths are game parameters. Lane and surface transitions are simplified. The projected measurement audit reports both raw-vertex to built-polyline and metre-spaced built to raw-polyline distances.
* Mountain heights are smoothed, grade-limited and relative to the first filtered elevation. The compiler places the bridge over a short tagged segment. The visual terrain is a separate mesh with a road cut. The car probes only physical road and shoulder ribbons. The binary format starts with AGH1 and is defined in `hills.py` and `src/world/hills.gd`.
* Details of known gaps, artwork and attribution are in [the evidence notes](../../docs/EVIDENCE.md) and [credits](../../assets/notices/CREDITS.txt).
