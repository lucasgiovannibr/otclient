# Runs the Lua unit tests of tests/lua/* inside the client (headless enough: it opens and closes the window).
# Usage: powershell -File tools\run_lua_tests.ps1 [-Exe otclient.exe]
# The test module is copied to mods/zz_lua_tests only for the run and removed afterwards.
param([string]$Exe = "otclient.exe", [string]$Suite = "proficiency")
$root = Split-Path -Parent $PSScriptRoot
$mod = Join-Path $root "mods\zz_lua_tests"
$cfgDir = Join-Path $env:APPDATA "otcr\otclient\otclient"
$logFile = Join-Path $cfgDir "otclient.log"
if (-not (Test-Path $logFile)) { $logFile = Join-Path $root "otclient.log" }

Remove-Item $mod -Recurse -Force -ErrorAction SilentlyContinue
New-Item -ItemType Directory $mod | Out-Null
Get-ChildItem (Join-Path $root "tests\lua\$Suite") -Recurse -File | Where-Object { $_.Name -like "zz_lua_tests*" } |
    ForEach-Object { Copy-Item $_.FullName $mod -Force }

# keep the user's files untouched: a suite that fires g_game.onGameEnd makes game_minimap save an empty
# minimap.otmm over the map the user explored
$backups = @{}
foreach ($file in @("config.otml", "minimap.otmm", "minimap\minimapmarkers.bin", "settings\clientoptions.json")) {
    $path = Join-Path $cfgDir $file
    if (Test-Path $path) {
        $copy = Join-Path $env:TEMP ("otc_lua_tests_" + ($file -replace "\\", "_") + ".bak")
        Copy-Item $path $copy -Force -ErrorAction Stop
        $backups[$path] = $copy
    }
}
try {
    $p = Start-Process (Join-Path $root $Exe) -WorkingDirectory $root -PassThru
    if (-not $p.WaitForExit(90000)) { $p.Kill(); Write-Host "TIMEOUT"; $timeout = $true }
} finally {
    Remove-Item $mod -Recurse -Force -ErrorAction SilentlyContinue
    foreach ($path in $backups.Keys) { Copy-Item $backups[$path] $path -Force }
}

$lines = Get-Content $logFile | Where-Object { $_ -match "LUATEST" }
$lines | ForEach-Object { Write-Host $_ }
$summary = $lines | Where-Object { $_ -match "LUATEST SUMMARY" } | Select-Object -Last 1
if ($timeout -or -not $summary -or $summary -notmatch "failed=0") { exit 1 }
exit 0
