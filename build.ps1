# Packages SipCheck into dist\SipCheck-<version>.zip with one top-level SipCheck folder.
$ErrorActionPreference = 'Stop'

$root    = $PSScriptRoot
$addon   = Join-Path $root 'SipCheck'
$toc     = Join-Path $addon 'SipCheck.toc'
$version = (Select-String -Path $toc -Pattern '^## Version:\s*(.+)$').Matches[0].Groups[1].Value.Trim()

$dist = Join-Path $root 'dist'
New-Item -ItemType Directory -Force $dist | Out-Null
$zip = Join-Path $dist "SipCheck-$version.zip"
if (Test-Path $zip) { Remove-Item $zip -Force }

Compress-Archive -Path $addon -DestinationPath $zip
Write-Host "Built $zip"
