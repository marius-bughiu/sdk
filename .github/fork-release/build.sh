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

# Match the upstream Linux CI path. Signing and uploading are separate jobs.
./eng/common/build.sh --restore --build --pack --ci --configuration Release -p:Test=false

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
    candidates=("$out"/Shipping/"$id".[0-9]*.nupkg)
    if (( ${#candidates[@]} != 1 )); then
        echo "Expected one shipping package for $id." >&2
        exit 1
    fi
    unzip -tq "${candidates[0]}"
    packages+=("${candidates[0]}")
done

mkdir "$stage/files" "$stage/packages"
cp -- "${toolsets[0]}" "$stage/files/"
cp -- "${packages[@]}" "$stage/packages/"
