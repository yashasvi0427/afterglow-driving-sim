"""Compare bundled OSM way IDs, tags and node order with the delivery ledger."""
from pathlib import Path
import hashlib, json, sys

DATA=Path(__file__).resolve().parents[1]/'data'/'roads'


def check(report):
    count, refs = 0, 0
    for name in ("marine","jibhi"):
        records=report[name]
        source=json.loads((DATA/(name+".osm.json")).read_text())
        layer=json.loads((DATA/(name+".json")).read_text())
        selected=set(layer["ways"] if name=="jibhi" else layer["northbound"]+layer["southbound"])
        assert selected == {int(k) for k in records["matches"]}
        assert records["geofabrik_osm_time"] == source["osm_timestamp"]
        for key, entry in records["matches"].items():
            way=source["ways"][key]
            nodes=way["nodes"]
            assert len(nodes) == entry["count"]
            locations=[source["nodes"][str(n)] for n in nodes]
            tags={k:v for k,v in way["tags"].items() if k in records["compared_attributes"]}
            encoded=json.dumps([nodes,locations,tags],sort_keys=True,separators=(",",":")).encode()
            if hashlib.sha256(encoded).hexdigest()!=entry["sha256"]:
                raise ValueError("Mismatched way "+key)
            count+=1
            refs+=len(nodes)
    print("SOURCE_MATCH_OK",count,"ways",refs,"node references")


if __name__=="__main__":
    check(json.loads(Path(sys.argv[1]).read_text()))
