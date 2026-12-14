"""Copy only the Mumbai game's production dependencies into an empty export tree."""
from pathlib import Path
import hashlib, re, shutil, sys

root = Path(__file__).resolve().parents[1]
dest = Path(sys.argv[1]).resolve()
assert not dest.is_relative_to(root) and not dest.exists()
excluded = re.compile(r"(?i)(jibhi|himachal|shoja|jalori|/hills[.]|/slate[.]|/cottages[.]|/forest[.]|reference_data|locations[.]|/drive[.]|study_hud|[.]osm[.]|__pycache__|/CREDITS[.])")
paths = ["project.godot", "export_presets.cfg", "cloud/export.sh", "assets", "cloud/package.py",
         "data/roads/marine.json", "data/roads/bay.json", "data/mumbai", "src"]
for name in paths:
    path = root / name
    assert path.exists(), path
    for f in sorted(path.rglob("*") if path.is_dir() else [path]):
        rel = f.relative_to(root)
        if not f.is_file() or excluded.search(str(rel)) or f.name.startswith("."):
            continue
        assert not f.is_symlink()
        if f.suffix in (".gd",".tscn",".json",".txt"):
            assert not re.search(rb"(?i)(jibhi|himachal|shoja|jalori)",f.read_bytes()), rel
        (dest / rel).parent.mkdir(exist_ok=True, parents=True)
        shutil.copy2(f, dest / rel)
(dest / "docs").mkdir()
shutil.copy2(root/"docs/V1.txt", dest/"docs/Start here.txt")
files = sorted(p for p in dest.rglob("*") if p.is_file())
(dest.parent / "production-files.sha256").write_text("".join(
    f"{hashlib.sha256(p.read_bytes()).hexdigest()}  {p.relative_to(dest)}\n" for p in files))
print("MUMBAI_ONLY_STAGE_OK",len(files),"files")
