"""Read Godot's own release file list and mounted contents for two exports.

Run after cloud/export.sh in two external build directories.
The templates, operating system and release binary are checked separately.
"""
import os, sys, json, subprocess, re, hashlib, shutil, tempfile, struct
from pathlib import Path

MANIFEST=r"""extends SceneTree
func _initialize() -> void:
	var args:=OS.get_cmdline_user_args()
	var files:=FileAccess.get_file_as_string(args[0]).split("\n",false)
	var items:={}
	var compiled:={}
	for key in files:
		items[key]=FileAccess.get_sha256(key)
		if key.ends_with(".scn") or key=="res://project.binary":
			compiled[key]=FileAccess.get_file_as_bytes(key).hex_encode()
	var scene_ids:={}
	for path in ["res://src/game/drive.tscn","res://src/locations.tscn"]:
		var scene:PackedScene=load(path)
		var ids:PackedInt32Array=scene.get("_bundled").node_ids
		assert(ids.size()==1 and scene.get_state().get_node_count()==1)
		scene_ids[path.get_file().get_basename()]=ids[0]
	var settings:={}
	for p in ProjectSettings.get_property_list():
		var key:String=p.name
		if key.begins_with("application/") or key.begins_with("display/") or key.begins_with("rendering/") or key.begins_with("physics/"):
			settings[key]=var_to_str(ProjectSettings.get_setting(key))
	var out:=FileAccess.open(args[1],FileAccess.WRITE)
	out.store_line(JSON.stringify({"resources":items,"settings":settings,"compiled":compiled,"root_node_ids":scene_ids},"  ",true,false))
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

def decoded_binary(blob):
    # Godot 4.7 project.binary uses length-prefixed key and encoded Variant records.
    def value(offset):
        return struct.unpack_from("<I",blob,offset)[0]
    if blob[:4]!=b'ECFG':
        raise ValueError("Unexpected settings header")
    entries={}
    pos=8
    for i in range(value(4)):
        length=value(pos)
        name=blob[pos+4:pos+4+length].decode()
        pos+=4+length
        size=value(pos)
        entries[name]=blob[pos+4:pos+4+size]
        pos+=4+size
    if len(entries)!=value(4) or pos!=len(blob):
        raise ValueError("Corrupt or duplicate settings")
    return entries

def explained_differences(first,second):
    a,b=first["compiled"],second["compiled"]
    if a.keys()!=b.keys():
        raise ValueError("Changed scene list")
    explained={}
    for path in a:
        left,right=bytes.fromhex(a[path]),bytes.fromhex(b[path])
        if left==right:continue
        if path=="res://project.binary":
            before,after=decoded_binary(left),decoded_binary(right)
            key="editor/import/use_multiple_threads"
            if before==after:
                explained[path]={"records":"same values"}
            elif key not in before and after.pop(key,None)==struct.pack("<II",1,0) and before==after:
                explained[path]={"added":key,"value":False,"unchanged_keys":len(before)}
            else:
                raise ValueError("Unexplained settings changes")
        else:
            # Our two root-only scenes have no stored node IDs in the .tscn.
            # The same Godot instance tells us the generated value in each file.
            name=Path(path).stem.split("-")[-1]
            a_id,b_id=[obj["root_node_ids"][name] for obj in (first,second)]
            a_bytes,b_bytes=struct.pack("<I",a_id),struct.pack("<I",b_id)
            i=left.find(a_bytes)
            if i<0 or left.count(a_bytes)!=1 or left[:i]+b_bytes+left[i+4:]!=right:
                raise ValueError("Scene changed beyond its generated root ID "+path)
            explained[path]={"root_node_id":[a_id,b_id],"byte_offset":i,"size":len(left)}
    return explained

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
    summary["explained"]=explained_differences(first,second)
    for k,document in [('comparison',summary),('before',first),('after',second)]:
        (out/(k+'.json')).write_text(json.dumps(document,indent=2,sort_keys=True)+"\n")
    print(json.dumps(summary))
    if set(summary["resource_changes"])!=set(summary["explained"]) or summary["settings_changes"] or not summary["same_linux_binary"]:
        raise ValueError("Inspect differences between the two releases")
    print("PACK_COMPARE_OK")

if __name__=="__main__":
    compare(*[Path(q).resolve() for q in sys.argv[1:4]])
