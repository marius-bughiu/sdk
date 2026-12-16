#!/usr/bin/env bash
set -euo pipefail

cd "$(git rev-parse --show-toplevel)"
stage=${RELEASE_STAGE:?Set RELEASE_STAGE to an empty absolute directory}
[[ "$stage" == /* && -d "$stage" && -z "$(ls -A -- "$stage")" ]] || {
    echo "Expected an empty, absolute RELEASE_STAGE directory." >&2
    exit 1
}
[[ "$(uname -s)-$(uname -m)" == Linux-x86_64 ]] || {
    echo "This SDK build targets native Linux x64." >&2
    exit 1
}

# Restore the fork's code-bearing NuGet packages in the candidate checkout. The
# NuGet.Localization satellite package keeps its independent upstream version.
input=${FOREVER_NUGET_INPUT:?Set FOREVER_NUGET_INPUT to the verified original-ID NuGet package directory}
[[ -f "$input/receipt.json" ]] || { echo 'Missing NuGet source receipt.' >&2; exit 1; }
format_package="${RUNNER_TEMP:?}/format-pack/dotnet-format.8.1.657407-forever.1160.nupkg"
[[ -s "$format_package" ]] || { echo 'Missing source-built formatter.' >&2; exit 1; }
original_config=$(mktemp "${RUNNER_TEMP:-/tmp}/forever-nuget-config.XXXXXXXX")
cp -- NuGet.config "$original_config"
trap 'cp -- "$original_config" NuGet.config; rm -f -- "$original_config"' EXIT
python3 - "$input" "$(dirname "$format_package")" <<'PYTHON'
from pathlib import Path
import sys
from xml.etree import ElementTree as ET
path=Path('NuGet.config')
tree=ET.parse(path)
ET.SubElement(tree.getroot().find('packageSources'),'add',key='forever-clr-candidate',value=str(Path(sys.argv[1]).resolve()))
ET.SubElement(tree.getroot().find('packageSources'),'add',key='forever-clr-formatter',value=str(Path(sys.argv[2]).resolve()))
tree.write(path,encoding='utf-8',xml_declaration=True)
PYTHON
./eng/common/build.sh --restore --build --pack --ci --configuration Release -p:Test=false -p:DotNetUseShippingVersions=true \
    -p:DotnetFormatVersion=8.1.657407-forever.1160 -p:ForeverNuGetVersion=6.8.2-forever.1160 -p:Version=8.0.134-forever.1160 \
    -p:PreReleaseVersionLabel=forever -p:PreReleaseVersionIteration=1160

shopt -s nullglob
out=artifacts/packages/Release
toolsets=("$out"/NonShipping/dotnet-toolset-internal-8.0.*.zip)
if (( ${#toolsets[@]} != 1 )); then
    echo "Expected one SDK toolset ZIP from src/Layout/redist." >&2
    exit 1
fi
unzip -tq "${toolsets[0]}"

# These projects explicitly set IsShippingPackage. Installer transport ZIPs
# are release files; only the selected consumable packages go to package feeds.
packages=()
for id in Microsoft.NET.Build.Containers Microsoft.DotNet.ApiCompat.Tool Microsoft.DotNet.ApiCompat.Task; do
    package="$out/Shipping/$id.8.0.134-forever.1160.nupkg"
    if [[ ! -f "$package" ]]; then
        echo "Expected one shipping package for $id." >&2
        exit 1
    fi
    unzip -tq "$package"
    packages+=("$package")
done

mkdir "$stage/files" "$stage/packages"
cp -- "${toolsets[0]}" "$stage/files/"
cp -- "${packages[@]}" "$stage/packages/"
