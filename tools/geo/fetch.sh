#!/usr/bin/env bash
# Optional rebuild. The game itself makes no network requests.
set -euo pipefail
root="${1:?Use an external working directory for the raw PBFs}"
side="${2:?western or northern}"
[[ "$side" == western || "$side" == northern ]]
name="$side-zone"
stamp="${3:-261213}"
url="https://download.geofabrik.de/asia/india/$name/$name-$stamp.osm.pbf"
mkdir -p "$root"; cd "$root"
target="$name-latest.osm.pbf"
curl -fsSL --max-time 90 "$url.md5" -o "$target.md5"
checksum="$(awk 'NR==1{print $1}' "$target.md5")"
check(){ echo "$checksum  $target" | md5sum -c -; }
if [[ ! -f "$target" ]] || ! check; then
  curl -fLsS --retry 3 --retry-delay 8 -C - --max-time 2400 -o "$target" "$url"
  check
fi
sha256sum "$target"
