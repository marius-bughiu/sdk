[CmdletBinding()]
param([Parameter(Mandatory)][string]$InputDirectory,[Parameter(Mandatory)][string]$Stage)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$version = '8.0.134-forever.1160'
$nuget = '6.8.2-forever.1160'
$root = (Get-Location).Path
$feed = (New-Item -ItemType Directory -Path (Join-Path $env:RUNNER_TEMP 'sdk-candidate-feed')).FullName
$packages = @(Get-ChildItem -LiteralPath $InputDirectory -Recurse -File -Filter "*.$nuget.nupkg")
$required = @('NuGet.Protocol','NuGet.Configuration','NuGet.Commands','NuGet.Build.Tasks','NuGet.Build.Tasks.Console','NuGet.Build.Tasks.Pack','NuGet.CommandLine.XPlat','Microsoft.Build.NuGetSdkResolver')
foreach ($id in $required) {
    if (@($packages | Where-Object Name -eq "$id.$nuget.nupkg").Count -ne 1) { throw "Missing or ambiguous source-built $id" }
}
foreach ($pkg in $packages) { Copy-Item -LiteralPath $pkg.FullName -Destination (Join-Path $feed $pkg.Name) -ErrorAction Stop }
$format = Get-Item -LiteralPath (Join-Path $env:RUNNER_TEMP 'format-pack/dotnet-format.8.1.657407-forever.1160.nupkg')
Copy-Item -LiteralPath $format.FullName -Destination $feed
# The private fork versions are resolved from this local Actions artifact on a clean runner.
$configPath = Join-Path $root 'NuGet.config'
$originalConfig = [IO.File]::ReadAllBytes($configPath)
[xml]$config = Get-Content -Raw -LiteralPath $configPath
$source = $config.CreateElement('add'); $source.SetAttribute('key', 'forever-clr-candidate'); $source.SetAttribute('value', $feed)
$config.configuration.packageSources.AppendChild($source) | Out-Null
try {
    $config.Save($configPath)
    & powershell -NoProfile -File eng/common/build.ps1 -restore -build -pack -ci -configuration Release /p:Test=false /p:DotnetFormatVersion=8.1.657407-forever.1160 /p:DotNetUseShippingVersions=true "/p:ForeverNuGetVersion=$nuget" "/p:Version=$version" /p:PreReleaseVersionLabel=forever /p:PreReleaseVersionIteration=1160
    if ($LASTEXITCODE) { throw "SDK build failed with $LASTEXITCODE" }
} finally { [IO.File]::WriteAllBytes($configPath, $originalConfig) }
$tool = Get-Item -LiteralPath "artifacts/packages/Release/NonShipping/dotnet-toolset-internal-$version.zip"
$output = New-Item -ItemType Directory -Path (Join-Path $Stage 'files') -Force
Copy-Item -LiteralPath $tool.FullName -Destination $output.FullName
& ./.github/fork-release/check-sdk-identities.ps1 -Toolset $tool.FullName -Version $version
python .github/fork-release/verify-toolset.py $tool.FullName $feed $version $nuget (Join-Path $Stage 'toolset-receipt.json')
if ($LASTEXITCODE) { throw 'SDK/NuGet product verification failed.' }
python .github/fork-release/verify-sdk-payloads.py $tool.FullName --format-package $format.FullName --receipt (Join-Path $Stage 'sdk-trust-format.json')
if ($LASTEXITCODE) { throw 'SDK formatter or trust list verification failed.' }
