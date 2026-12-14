"""Add launch instructions and notices beside the exported apps.
Usage: python3 cloud/package.py /path/to/export /path/to/delivery
"""
from pathlib import Path
import hashlib, shutil, sys, zipfile

ROOT=Path(__file__).resolve().parents[1]


def sidecars(z):
    z.write(ROOT/'docs'/'Start here.txt','Start here.txt')
    for p in sorted((ROOT/'assets'/'notices').glob('*.txt')):
        z.write(p,'Notices/'+p.name)
    for p in sorted((ROOT/'assets'/'type').glob('*/OFL.txt')):
        z.write(p,'Notices/'+p.parent.name+'-OFL.txt')


def package(source, out):
    if any(ROOT==p or p.is_relative_to(ROOT) for p in (source,out)):
        raise SystemExit('Choose separate directories outside the repository')
    out.mkdir(exist_ok=True,parents=True)
    mac=out/'Afterglow-Mac.zip'
    linux=out/'Afterglow-Linux.zip'
    # Keep the export and all Unix modes untouched inside the app bundle.
    shutil.copyfile(source/'Afterglow.zip',mac)
    with zipfile.ZipFile(mac,'a',compression=zipfile.ZIP_DEFLATED) as z:
        if 'Afterglow.app/Contents/MacOS/Afterglow' not in z.namelist():
            raise SystemExit('Unexpected app structure')
        sidecars(z)
    with zipfile.ZipFile(linux,'w',compression=zipfile.ZIP_DEFLATED,compresslevel=7) as z:
        for binary in ['Afterglow.x86_64','Afterglow.pck']:
            z.write(source/binary,binary)
        sidecars(z)
    for p in [mac,linux]:
        with zipfile.ZipFile(p) as z:
            assert z.testzip() is None
            assert 'Start here.txt' in z.namelist()
            assert len([entry for entry in z.namelist() if entry.endswith('-OFL.txt')])==3
            entry='Afterglow.x86_64' if p==linux else 'Afterglow.app/Contents/MacOS/Afterglow'
            assert z.getinfo(entry).external_attr>>16 & 0o111
        print(p.name,p.stat().st_size,hashlib.sha256(p.read_bytes()).hexdigest())
    print('PACKAGE_OK')


if __name__=='__main__':
    package(*[Path(s).resolve() for s in sys.argv[1:3]])
