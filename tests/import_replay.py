"""Check independent editor imports and first starts in disposable copies.
Use Python 3.10+ with GODOT_BIN set or the standard godot binary on PATH.
"""
from pathlib import Path
import shutil, sys, subprocess, tempfile, os, json, re, hashlib

ROOT=Path(__file__).resolve().parents[1]
ANSI=re.compile(r'\x1b\[[;0-9]*m')
def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def run(out, count):
    if out.is_relative_to(ROOT) or not 1<=count<=100:
        raise ValueError("Choose an external output folder and 1–100 iterations")
    out.mkdir(parents=True,exist_ok=True)
    engine=shutil.which(os.environ.get("GODOT_BIN","godot"))
    if not engine:
        raise ValueError("Godot executable missing")
    version=subprocess.check_output([engine,"--version"],text=True).strip()
    base=None
    all_runs=[]
    def observe(action, args, stage, i):
        result=subprocess.run([engine,"--headless","--path",".",*args],cwd=stage,stdout=subprocess.PIPE,
                              stderr=subprocess.STDOUT,text=True,errors="replace",timeout=180)
        text=ANSI.sub("",result.stdout).replace(str(stage),'<isolated copy>')
        (out/f"{i:02d}-{action}.log").write_text(text)
        ok=result.returncode==0 and not re.search(r"^(?:ERROR:|SCRIPT ERROR|SHADER ERROR|FAIL |handle_crash:)",text,re.M)
        if action=="boot":ok &= "AFTERGLOW_DRIVE_READY" in text
        return {"exit":result.returncode,"ok":bool(ok)}
    for i in range(1,count+1):
        with tempfile.TemporaryDirectory(prefix="import-",dir=out) as folder:
            stage=Path(folder)
            for name in ["project.godot","export_presets.cfg"]:
                shutil.copyfile(ROOT/name,stage/name)
            for name in ["assets","data","src","tests"]:
                shutil.copytree(ROOT/name,stage/name,ignore=shutil.ignore_patterns("raw","__pycache__"))
            initial=observe("import",["--import"],stage,i)
            cache=stage/".godot/imported"
            fonts={f.name:sha(f) for f in sorted(cache.glob("*.fontdata")) if f.stat().st_size}
            if base is None and initial["ok"] and len(fonts)==3:
                base=fonts
            ok=initial['ok'] and len(fonts)==3 and fonts==base and any(cache.glob("*.ctex"))
            boot=observe("boot",["--quit-after","9"],stage,i) if ok else {"exit":None,"ok":False}
            entry={"iteration":i,"import":initial,"font_hashes":fonts,"boot":boot,"pass":bool(ok and boot['ok'])}
            all_runs.append(entry)
            print("IMPORT_REPLAY",i,entry["pass"],len(fonts),"fonts",initial['exit'],boot['exit'],flush=True)
            report={"godot":version,"runs":all_runs,"project_sha256":sha(stage/"project.godot")}
            (out/"imports.json").write_text(json.dumps(report,indent=2)+"\n")
    failures=[r['iteration'] for r in all_runs if not r["pass"]]
    if failures:
        raise ValueError(f"Review copies {failures}")
    print("IMPORT_REPLAY_OK",len(all_runs),"fresh starts")

if __name__=="__main__":
    run(Path(sys.argv[1]).resolve(),int(sys.argv[2]) if len(sys.argv)>2 else 10)
