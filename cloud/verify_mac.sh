#!/usr/bin/env bash
# Static validation using native macOS tools. This script never starts the app,
# changes its signature, removes quarantine or alters security settings.
set -euo pipefail
zip="${1:?Pass the packaged Mac ZIP}"
[[ "$(uname -s)" == Darwin ]] || { echo "Run this check on macOS."; exit 2; }
python3 - "$zip" <<'PY'
from pathlib import Path
from tempfile import TemporaryDirectory
import hashlib,plistlib,subprocess,sys
archive=Path(sys.argv[1]).resolve()
with TemporaryDirectory(prefix="Afterglow-verify.") as t:
    subprocess.run(["/usr/bin/ditto","-x","-k",archive,t],check=True)
    app=Path(t)/"Afterglow.app"
    plist=app/"Contents/Info.plist"
    meta=plistlib.loads(plist.read_bytes())
    assert meta["CFBundleIdentifier"]=="games.afterglow.drives"
    assert meta["CFBundleExecutable"]=="Afterglow"
    print(meta["CFBundleIdentifier"],meta["CFBundleShortVersionString"])
    assert meta["LSApplicationCategoryType"]=="public.app-category.simulation-games"
    if meta["CFBundleShortVersionString"]=="1.6.0":
        assert meta["CFBundleVersion"]=="160"
    print("Mac metadata",meta["CFBundleVersion"],meta["LSApplicationCategoryType"])
    exe=app/"Contents/MacOS/Afterglow"
    subprocess.run(["/usr/bin/lipo","-archs",exe],check=True)
    subprocess.run(["/usr/bin/lipo",exe,"-verify_arch","arm64","x86_64"],check=True)
    subprocess.run(["/usr/bin/codesign","--verify","--deep","--strict","--all-architectures",app],check=True)
    pack=app/"Contents/Resources/Afterglow.pck"
    print("SHA256",hashlib.sha256(pack.read_bytes()).hexdigest(),pack.name)
    print("MAC_PACKAGE_OK")
PY
