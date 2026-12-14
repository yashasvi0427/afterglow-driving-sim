"""Check all three original upstream inputs before regenerating the regions."""
import hashlib
from pathlib import Path
import sys

ZONE_HASHES={
    'northern-zone-latest.osm.pbf':'c062acec8ae35a51ee0a346bbb35f304be52406962ec0bfd3560475f5065cd9d',
    'western-zone-latest.osm.pbf':'ccc472f7b90c70661b4e82968ecb6fe44db0bd4b3bffff8fdb162da6081c00a9',
}
TILE_SHA256='6ee70595fcc9d54c96667be743e42252ba5ea68a2d013b3c4edc4a097e8d1605'

def verify(path,expected):
    h=hashlib.sha256()
    with path.open('rb') as f:
        for block in iter(lambda:f.read(1<<20),b''): h.update(block)
    if h.hexdigest()!=expected:
        sys.exit(f"{path.name} differs from the December 2026 snapshot. Got {h.hexdigest()}")
    print('OK',path.name,h.hexdigest())

if __name__=='__main__':
    folder,tile=map(Path,sys.argv[1:3])
    for name,sha in ZONE_HASHES.items(): verify(folder/name,sha)
    verify(tile,TILE_SHA256)
