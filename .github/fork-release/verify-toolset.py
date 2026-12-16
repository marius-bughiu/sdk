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
    keys = ('NuGet.Configuration', 'NuGet.Protocol', 'NuGet.Commands', 'NuGet.Credentials', 'NuGet.Build.Tasks', 'NuGet.Packaging')
    result = {}
    with zipfile.ZipFile(toolset) as archive:
        for stamp in ('.toolsetversion', '.version'):
            lines = archive.read(stamp).decode('utf-8-sig').splitlines()
            if lines[:2] != [source, version]:
                raise ValueError(f'Unexpected SDK {stamp}: {lines[:2]}')
        for name in keys:
            filename = name + '.dll'
            copies = [path for path in archive.namelist() if path.rsplit('/',1)[-1].lower() == filename.lower()]
            if filename not in copies:
                raise ValueError(f'The main SDK implementation {filename} is missing')
            with zipfile.ZipFile(feed / f'{name}.{nuget}.nupkg') as nupkg:
                candidates = {p:sha(nupkg.read(p)) for p in nupkg.namelist() if p.rsplit('/',1)[-1].lower() == filename.lower()}
            for path in copies:
                digest = sha(archive.read(path))
                matches = [p for p, value in candidates.items() if value == digest]
                if not matches:
                    raise ValueError(f'{path} does not match the pinned NuGet candidate')
                if path == 'NuGet.Packaging.dll' and 'lib/net8.0/NuGet.Packaging.dll' not in matches:
                    raise ValueError('Main SDK NuGet.Packaging.dll must match the serviced net8.0 package asset')
                result[path] = {'sha256':digest, 'package':name, 'assets':matches}
        versions = {}
        for path in archive.namelist():
            if path.endswith('.deps.json'):
                libraries = json.loads(archive.read(path)).get('libraries', {})
                for name in ('NuGet.Configuration','NuGet.Protocol'):
                    selected = [key for key in libraries if key.split('/')[0] == name]
                    if selected and selected != [f'{name}/{nuget}']:
                        raise ValueError(f'{path} pins unexpected versions of {name}: {selected}')
                    if selected:
                        versions.setdefault(name, []).append(path)
        if set(versions) != {'NuGet.Configuration','NuGet.Protocol'}:
            raise ValueError('Missing reviewed NuGet identities in the SDK dependency manifests')
    pin=json.loads(Path('.github/fork-release/windows-candidate.json').read_text())['nuget']
    data={'sdk': version, 'sdkSource': source, 'nuget':nuget, 'nugetInput':pin, 'assemblies':result, 'dependencyManifests':versions}
    receipt.write_text(json.dumps(data,indent=2)+'\n')
    print(json.dumps(data,indent=2))

if __name__=='__main__':
    verify(Path(sys.argv[1]),Path(sys.argv[2]),sys.argv[3],sys.argv[4],Path(sys.argv[5]))
