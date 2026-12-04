# Copies SipCheck into your World of Warcraft AddOns folder (WoW Forever by default).
#
#   .\install.ps1                                       # WoW Forever (_forever_)
#   .\install.ps1 -WowPath 'G:\Games\World of Warcraft'
#   .\install.ps1 -Flavor _forever_, _classic_era_
#
# A new addon (or a new .lua file) needs a full game restart, not just /reload.
param(
    [string]$WowPath,
    [string[]]$Flavor = @('_forever_')
)
$ErrorActionPreference = 'Stop'

function Test-WowRoot($p) { $p -and (Test-Path (Join-Path $p '.build.info')) }

if (-not $WowPath) {
    # Battle.net keeps install paths in product.db
    $db = 'C:\ProgramData\Battle.net\Agent\product.db'
    if (Test-Path $db) {
        $text = [IO.File]::ReadAllText($db, [Text.Encoding]::ASCII)
        $WowPath = [regex]::Matches($text, '[A-Za-z]:/[ -~]*?World of Warcraft') |
            ForEach-Object { $_.Value -replace '/', '\' } |
            Where-Object { Test-WowRoot $_ } | Select-Object -First 1
    }
}
if (-not $WowPath -and (Test-WowRoot 'G:\Games\World of Warcraft')) { $WowPath = 'G:\Games\World of Warcraft' }
if (-not (Test-WowRoot $WowPath)) {
    throw "Could not find World of Warcraft. Re-run with -WowPath 'X:\path\to\World of Warcraft'"
}

$source = Join-Path $PSScriptRoot 'SipCheck'
foreach ($f in $Flavor) {
    $flavorDir = Join-Path $WowPath $f
    if (-not (Test-Path $flavorDir)) {
        Write-Warning "No $f folder in $WowPath - skipped."
        continue
    }
    $addons = Join-Path $flavorDir 'Interface\AddOns'
    New-Item -ItemType Directory -Force $addons | Out-Null
    $target = Join-Path $addons 'SipCheck'
    if (Test-Path $target) { Remove-Item $target -Recurse -Force }
    Copy-Item $source $target -Recurse
    Write-Host "Installed SipCheck to $target"
}
if (Get-Process -Name 'Wow*' -ErrorAction SilentlyContinue) {
    Write-Warning "WoW is running: exit the game fully and start it again to load SipCheck (/reload is not enough for a new addon)."
}
