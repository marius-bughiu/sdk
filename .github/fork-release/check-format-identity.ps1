[CmdletBinding()]
param([Parameter(Mandatory)][string]$Assembly)
$ErrorActionPreference = 'Stop'
$file = (Get-Item -LiteralPath $Assembly).FullName
$name = [Reflection.AssemblyName]::GetAssemblyName($file)
$token = [Convert]::ToHexString($name.GetPublicKeyToken()).ToLowerInvariant()
$fileVersion = [Diagnostics.FileVersionInfo]::GetVersionInfo($file).FileVersion
if ($name.Name -cne 'dotnet-format' -or $name.Version -ne [version]'8.1.13.7407' -or
    $token -ne '31bf3856ad364e35' -or $fileVersion -ne '8.1.13.7407') {
    throw "Unexpected formatter identity $name, file version $fileVersion"
}
Write-Host "$name, file version $fileVersion"
