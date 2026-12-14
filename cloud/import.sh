#!/usr/bin/env bash
# An interrupted first import may leave a directory with zero-byte temporary
# outputs. Treat only complete Godot cache entries as ready.
set -euo pipefail
cd "$(dirname "$0")/.."
engine="${GODOT_BIN:-godot}"
log="${1:?Supply a log filename outside the project}"
check_imports() {
  python3 - <<'PY'
from pathlib import Path
import hashlib, re, sys
assets=sorted(Path('assets').rglob('*.ttf'))+[Path('assets/brand/afterglow.svg')]
if len(assets)<4:
    sys.exit('The source assets are incomplete')
cache=Path('.godot/imported')
def identical(f,stamp):
    return f.is_file() and f.stat().st_size>0 and hashlib.md5(f.read_bytes(),usedforsecurity=False).hexdigest()==stamp
def present(source):
    mapping=Path(str(source)+'.import')
    if not mapping.is_file():
        return False
    result=re.search(r'^path="res://(\.godot/imported/[^"/]+)"',mapping.read_text(),re.M)
    if not result:
        return False
    dest=Path(result.group(1))
    tags=dest.with_suffix('.md5')
    if not tags.is_file() or dest.parent!=cache:
        return False
    values=dict(re.findall(r'(source_md5|dest_md5)="([0-9a-f]+)"',tags.read_text()))
    return identical(source,values.get("source_md5")) and identical(dest,values.get("dest_md5"))
if not all(map(present,assets)):
    sys.exit(1)
print("IMPORT_CACHE_OK",len(assets),"assets")
PY
}
if check_imports; then exit 0; fi
echo "Preparing Godot resources"
if ! "$engine" --headless --path . --import >"$log" 2>&1; then
  tail -16 "$log"
  echo "Godot import did not finish. Inspect the log, then retry the check in a clean copy." >&2
  exit 1
fi
if grep -E '^(SCRIPT ERROR|ERROR:|SHADER ERROR)' "$log"; then exit 1; fi
if ! check_imports; then
  echo "The engine did not generate complete matching asset files." >&2
  exit 1
fi
