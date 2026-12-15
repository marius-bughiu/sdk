"""Verify the built SDK's NuGet implementation and source/version stamps."""
import hashlib
import json
from pathlib import Path
import subprocess
import sys
import zipfile


def sha(data):
    return hashlib.sha256(data).hexdigest()


def verify(toolset, feed, version, nuget, receipt):
    source = subprocess.check_output(['git', 'rev-parse', 'HEAD'], text=True).strip()
    keys = ('NuGet.Configuration', 'NuGet.Protocol', 'NuGet.Commands', 'NuGet.Credentials', 'NuGet.Build.Tasks')
    result = {}
    with zipfile.ZipFile(toolset) as archive:
        for stamp in ('.toolsetversion', '.version'):
            lines = archive.read(stamp).decode('utf-8-sig').splitlines()
            if lines[:2] != [source, version]:
                raise ValueError(f'Unexpected SDK {stamp}: {lines[:2]}')
        for name in keys:
            filename = name + '.dll'
            digest = sha(archive.read(filename))
            with zipfile.ZipFile(feed / f'{name}.{nuget}.nupkg') as nupkg:
                matches = [p for p in nupkg.namelist() if p.rsplit('/',1)[-1].lower() == filename.lower() and sha(nupkg.read(p)) == digest]
            if not matches:
                raise ValueError(f'{filename} does not match the pinned NuGet candidate')
            result[filename] = {'sha256':digest, 'package':name, 'assets':matches}
        manifests = [n for n in archive.namelist() if '/' not in n and n.endswith('.deps.json')]
        for name in ('NuGet.Configuration','NuGet.Protocol'):
            if not any(f'{name}/{nuget}' in json.loads(archive.read(m))['libraries'] for m in manifests):
                raise ValueError(f'SDK dependency manifests do not pin {name}/{nuget}')
    pin=json.loads(Path('.github/fork-release/windows-candidate.json').read_text())['nuget']
    data={'sdk': version, 'sdkSource': source, 'nuget':nuget, 'nugetInput':pin, 'assemblies':result}
    receipt.write_text(json.dumps(data,indent=2)+'\n')
    print(json.dumps(data,indent=2))

if __name__=='__main__':
    verify(Path(sys.argv[1]),Path(sys.argv[2]),sys.argv[3],sys.argv[4],Path(sys.argv[5]))
