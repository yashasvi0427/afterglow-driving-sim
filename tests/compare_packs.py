"""Read Godot's own release file list and mounted contents for two exports.

Run after cloud/export.sh in two external build directories.
The templates, operating system and release binary are checked separately.
"""
import os, sys, json, subprocess, re, hashlib, shutil, tempfile
from pathlib import Path

MANIFEST=r"""extends SceneTree
func _initialize() -> void:
	var args:=OS.get_cmdline_user_args()
	var files:=FileAccess.get_file_as_string(args[0]).split("\n",false)
	var items:={}
	for key in files:
		items[key]=FileAccess.get_sha256(key)
	var settings:={}
	for p in ProjectSettings.get_property_list():
		var key:String=p.name
		if key.begins_with("application/") or key.begins_with("display/") or key.begins_with("rendering/") or key.begins_with("physics/"):
			settings[key]=var_to_str(ProjectSettings.get_setting(key))
	var out:=FileAccess.open(args[1],FileAccess.WRITE)
	out.store_line(JSON.stringify({"resources":items,"settings":settings},"  ",true,false))
	out.close()
	quit()
"""

def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def extract(engine,path,folder,label):
    ansi=re.compile(r'\x1b\[[;0-9]*m')
    log=ansi.sub("",(path/'mac.log').read_text())
    entries=sorted(set(line.split("Storing File: ",1)[1].strip() for line in log.splitlines() if "Storing File: " in line))
    if len(entries)<20 or any(not name.startswith('res://') for name in entries):
        raise ValueError("Missing pack inventory in mac.log")
    mac=sha(path/'mac.pck')
    linux=sha(path/'Afterglow.pck')
    if mac!=linux:
        raise ValueError("Linux and Mac resource bytes differ within "+label)
    with tempfile.TemporaryDirectory(dir=folder) as tmp:
        p=Path(tmp)
        (p/"inventory.gd").write_text(MANIFEST)
        (p/"files.txt").write_text("\n".join(entries))
        dest=p/'manifest.json'
        proc=subprocess.run([engine,"--headless","--main-pack",str(path/'mac.pck'),"--script",
            str(p/"inventory.gd"),"--",str(p/"files.txt"),str(dest)],cwd=p,timeout=120,text=True,
            stderr=subprocess.STDOUT,stdout=subprocess.PIPE)
        if proc.returncode or 'ERROR:' in proc.stdout or 'SCRIPT ERROR' in proc.stdout:
            raise RuntimeError(proc.stdout[-1200:])
        m=json.loads(dest.read_text())
    if sorted(m["resources"])!=entries or any(len(v)!=64 for v in m["resources"].values()):
        raise ValueError("Unreadable pack member")
    if len(m["settings"])<30:
        raise ValueError("Missing runtime settings")
    m["pack_sha256"]=mac
    m["executable_sha256"]=sha(path/'Afterglow.x86_64')
    return m

def compare(a,b,out):
    engine=shutil.which(os.environ.get("GODOT_BIN","godot"))
    if not engine:
        raise ValueError("Set GODOT_BIN")
    out.mkdir(parents=True,exist_ok=True)
    first,second=[extract(engine,src,out,key) for src,key in [(a,"first"),(b,"second")]]
    def changes(part):
        aa,bb=first[part],second[part]
        return sorted(k for k in set(aa)|set(bb) if aa.get(k)!=bb.get(k))
    summary={"first_pack":first["pack_sha256"],"second_pack":second["pack_sha256"],
             "settings_count":len(first["settings"]),"settings_changes":changes("settings"),
             "members_first":len(first["resources"]),"members_second":len(second["resources"]),
             "resource_changes":changes("resources"),"same_linux_binary":first["executable_sha256"]==second["executable_sha256"]}
    for k,document in [('comparison',summary),('before',first),('after',second)]:
        (out/(k+'.json')).write_text(json.dumps(document,indent=2,sort_keys=True)+"\n")
    print(json.dumps(summary))
    exceptional={"res://project.binary","res://.godot/uid_cache.bin"}
    if set(summary["resource_changes"])-exceptional or summary["settings_changes"] or not summary["same_linux_binary"]:
        raise ValueError("Inspect differences between the two releases")
    print("PACK_COMPARE_OK")

if __name__=="__main__":
    compare(*[Path(q).resolve() for q in sys.argv[1:4]])
