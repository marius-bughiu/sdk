"""Pack, restore and run a local net8.0 package with the built SDK and its serviced NuGet.Packaging asset."""
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import zipfile


SDK_VERSION = '8.0.134-forever.1160'
NUGET_VERSION = '6.8.2-forever.1160'


def main():
    root = Path(sys.argv[1]).resolve()
    feed = Path(sys.argv[2]).resolve()
    dotnet = root / ('dotnet.exe' if os.name == 'nt' else 'dotnet')
    assembly = root / 'sdk' / SDK_VERSION / 'NuGet.Packaging.dll'
    with zipfile.ZipFile(feed / f'NuGet.Packaging.{NUGET_VERSION}.nupkg') as package:
        expected = package.read('lib/net8.0/NuGet.Packaging.dll')
    if assembly.read_bytes() != expected:
        raise ValueError('The running SDK did not select the net8.0 NuGet.Packaging implementation')
    print('Running SDK NuGet.Packaging net8.0 SHA-256:', hashlib.sha256(expected).hexdigest(), flush=True)
    with tempfile.TemporaryDirectory() as scratch:
        tmp = Path(scratch)
        env = dict(os.environ, DOTNET_ROOT=str(root), DOTNET_CLI_HOME=str(tmp / 'cli'),
                   NUGET_PACKAGES=str(tmp / 'cache'), DOTNET_MULTILEVEL_LOOKUP='0',
                   DOTNET_NOLOGO='1', DOTNET_CLI_TELEMETRY_OPTOUT='1', DOTNET_SKIP_FIRST_TIME_EXPERIENCE='1',
                   DOTNET_CLI_WORKLOAD_UPDATE_NOTIFY_DISABLE='true')
        (tmp / 'global.json').write_text(json.dumps({'sdk': {'version': SDK_VERSION, 'rollForward': 'disable'}}))
        version = subprocess.check_output([dotnet, '--version'], cwd=tmp, env=env, text=True).strip()
        if version != SDK_VERSION:
            raise ValueError(f'Unexpected selected SDK: {version}')
        (tmp / 'feed').mkdir()
        (tmp / 'NuGet.Config').write_text('<configuration><packageSources><clear/><add key="local" value="feed"/></packageSources></configuration>')
        for project in ['Library', 'App']:
            (tmp / project).mkdir()
        (tmp / 'Library/Library.csproj').write_text('<Project Sdk="Microsoft.NET.Sdk"><PropertyGroup>'
            '<TargetFramework>net8.0</TargetFramework><PackageId>Forever.Tests.LocalLibrary</PackageId>'
            '<Version>1.0.0</Version></PropertyGroup></Project>')
        (tmp / 'Library/Library.cs').write_text('public static class Library { public static string Text() => "Local package restored."; }')
        (tmp / 'App/App.csproj').write_text('<Project Sdk="Microsoft.NET.Sdk"><PropertyGroup>'
            '<TargetFramework>net8.0</TargetFramework><OutputType>Exe</OutputType><UseAppHost>false</UseAppHost></PropertyGroup>'
            '<ItemGroup><PackageReference Include="Forever.Tests.LocalLibrary" Version="1.0.0"/></ItemGroup></Project>')
        (tmp / 'App/Program.cs').write_text('System.Console.WriteLine(Library.Text());')
        for args in [['pack', 'Library/Library.csproj', '-c', 'Release', '-o', 'feed'],
                     ['restore', 'App/App.csproj', '--configfile', 'NuGet.Config'],
                     ['build', 'App/App.csproj', '-c', 'Release', '--no-restore']]:
            subprocess.run([dotnet, *args], cwd=tmp, env=env, check=True)
        output = subprocess.check_output([dotnet, 'App/bin/Release/net8.0/App.dll'], cwd=tmp, env=env, text=True)
        if output.strip() != 'Local package restored.':
            raise ValueError('The SDK package consumer did not run successfully')
        print(output.strip())


if __name__ == '__main__':
    main()
