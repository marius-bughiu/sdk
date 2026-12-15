[CmdletBinding()]
param([Parameter(Mandatory)][string]$Toolset, [Parameter(Mandatory)][string]$Version)
$ErrorActionPreference = 'Stop'
$assemblyVersion = ($Version -split '-', 2)[0] + '.0'
$archive = [IO.Compression.ZipFile]::OpenRead($Toolset)
try {
    foreach ($name in @('dotnet', 'Microsoft.DotNet.Cli.Utils', 'Microsoft.NET.Sdk.WorkloadManifestReader')) {
        $path = [IO.Path]::GetTempFileName()
        try {
            $entry = $archive.GetEntry("$name.dll")
            if ($null -eq $entry) { throw "Missing $name.dll" }
            [IO.Compression.ZipFileExtensions]::ExtractToFile($entry, $path, $true)
            $identity = [Reflection.AssemblyName]::GetAssemblyName($path)
            $token = [Convert]::ToHexString($identity.GetPublicKeyToken()).ToLowerInvariant()
            $file = [Diagnostics.FileVersionInfo]::GetVersionInfo($path)
            if ($identity.Name -cne $name -or $identity.Version.ToString() -ne $assemblyVersion -or
                $token -ne 'adb9793829ddae60' -or $file.FileMajorPart -ne $identity.Version.Major) {
                throw "Unexpected SDK binding or file identity: $identity, file version $($file.FileVersion)"
            }
            Write-Host "$identity, file version $($file.FileVersion)"
        } finally { Remove-Item -LiteralPath $path -ErrorAction SilentlyContinue }
    }
} finally { $archive.Dispose() }
