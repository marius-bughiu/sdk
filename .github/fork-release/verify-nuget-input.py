"""Validate the package receipt against the pinned source build before restore."""
import hashlib
import json
from pathlib import Path
import sys

folder, pins = map(Path, sys.argv[1:])
receipt = json.loads((folder/'receipt.json').read_text(encoding='utf-8-sig'))
pin = json.loads(pins.read_text())['nuget']
if receipt['version']!='6.8.2-forever.1160' or receipt['commit']!=pin['source']:
    raise SystemExit('NuGet receipt version or checked-out source disagrees with pin')
observed = {path.name:hashlib.sha256(path.read_bytes()).hexdigest() for path in folder.glob('*.nupkg')}
expected = {entry['file']:entry['sha256'].lower() for entry in receipt['packages']}
if not observed or len(expected)!=len(receipt['packages']) or observed!=expected:
    raise SystemExit('NuGet package set or hash disagrees with its source receipt')
print(f'Verified {len(expected)} original-ID NuGet packages from {receipt["commit"]}')
