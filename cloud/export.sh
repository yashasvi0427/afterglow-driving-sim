#!/usr/bin/env bash
# Offline, project-only release. The matching official template bundle is
# expected at an external, previously verified path, never inside the project.
set -euo pipefail
cd "$(dirname "$0")/.."
engine="${GODOT_BIN:-godot}"
tpz="${1:?Supply the official 4.7.2 Godot template bundle}"
output="${2:?Supply a separate build directory}"
arch="$("$engine" --version)"
case "$arch" in
  4.7.2.stable.official.ed1daf0bf*) ;;
  *) echo "Use the matching official 4.7.2 release. Found $arch" >&2; exit 2;;
esac
mkdir -p "$output"
output="$(cd "$output" && pwd)"
export XDG_DATA_HOME="$output/engine"
export XDG_CONFIG_HOME="$output/config"
export XDG_CACHE_HOME="$output/cache"
templates="$XDG_DATA_HOME/godot/export_templates/4.7.2.stable"
mkdir -p "$templates"
python3 - "$tpz" "$templates" <<'PY'
import sys,zipfile,hashlib,shutil,pathlib
tpz,templates=sys.argv[1:]
digest=hashlib.sha256()
with open(tpz,'rb') as f:
    for chunk in iter(lambda:f.read(1024**2),b''): digest.update(chunk)
if digest.hexdigest()!="f298490b8d44d934be425a5a65a51bf15f422428b229a06a6e11d9ffea248011":
    sys.exit("Template checksum mismatch")
with zipfile.ZipFile(tpz) as z:
    for name in ['macos.zip','linux_release.x86_64']:
        path=pathlib.Path(templates)/name
        with z.open('templates/'+name) as src, path.open('wb') as dest: shutil.copyfileobj(src,dest)
        if name.startswith('linux'): path.chmod(0o755)
print("Verified matching templates.")
PY
run_engine(){
  local log="$1"
  shift
  "$engine" --headless --path . "$@" >"$output/$log.log" 2>&1 || { tail -18 "$output/$log.log" >&2; return 1; }
}
run_engine import --import
run_engine mac --export-release "macOS" "$output/Afterglow.zip"
run_engine linux --export-release "Linux" "$output/Afterglow.x86_64"
if grep -hE '(^ERROR:|SCRIPT ERROR|SHADER ERROR)' "$output"/{import,mac,linux}.log; then exit 3; fi
test -s "$output/Afterglow.zip"
test -s "$output/Afterglow.x86_64"
test -s "$output/Afterglow.pck"
"$output/Afterglow.x86_64" --headless --fixed-fps 120 --quit-after 30 >"$output/standalone.log" 2>&1
grep -E 'AFTERGLOW_(DRIVE|V1)_READY' "$output/standalone.log"
if grep -E '(^ERROR:|SCRIPT ERROR|SHADER ERROR)' "$output/standalone.log"; then exit 4; fi
python3 - "$output" <<'PY'
import sys,zipfile,pathlib,plistlib,hashlib
root=pathlib.Path(sys.argv[1])
with zipfile.ZipFile(root/'Afterglow.zip') as zip:
    assert zip.testzip() is None
    files=zip.namelist()
    info=plistlib.loads(zip.read(next(n for n in files if n.endswith('Contents/Info.plist'))))
    print("Bundle", info['CFBundleIdentifier'],info['CFBundleShortVersionString'],info['CFBundleExecutable'])
    assert info['CFBundleIdentifier']=='games.afterglow.drives'
    assert info['LSApplicationCategoryType']=='public.app-category.simulation-games'
    if info['CFBundleShortVersionString']=='1.6.0':
        assert info['CFBundleVersion']=='160'
    print("Mac metadata",info['CFBundleVersion'],info['LSApplicationCategoryType'])
    pck=next(n for n in files if n.endswith('.pck'))
    data=zip.read(pck)
    assert len(data)>700000
    print(pck,len(data),hashlib.sha256(data).hexdigest())
    (root/'mac.pck').write_bytes(data)
    exe=next(n for n in files if n.endswith('/MacOS/'+info['CFBundleExecutable']))
    assert zip.getinfo(exe).external_attr >> 16 & 0o111
    print('macOS zip bytes',(root/'Afterglow.zip').stat().st_size)
PY
echo EXPORT_OK
