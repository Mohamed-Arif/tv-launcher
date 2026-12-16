# Undo what was done to the TV: re-enable the disabled packages, switch the Home helper off and,
# with -RemoveLauncher, uninstall the launcher. Needs `adb` on PATH and USB/network debugging on the TV.
#
# Usage: .\tv\scripts\restore.ps1 -TvHost <tv ip> [-RemoveLauncher]
param(
    [Parameter(Mandatory = $true)][string]$TvHost,
    [switch]$RemoveLauncher
)
$ErrorActionPreference = 'Stop'
$target = "${TvHost}:5555"
& adb connect $target
$packages = Get-Content (Join-Path $PSScriptRoot '..\docs\disabled-packages.txt') |
    Where-Object { $_ -match '^[A-Za-z0-9_.]+$' }
foreach ($p in $packages) {
    & adb -s $target shell pm enable $p     # one pm command per shell call
}
# The Home helper was the only accessibility service enabled before; the original value was "null".
& adb -s $target shell "settings put secure enabled_accessibility_services null; settings put secure accessibility_enabled 0"
& adb -s $target shell "rm -rf /sdcard/Android/data/com.gathin.tvhome/files/config.json /sdcard/Android/data/com.gathin.tvhome/files/wallpaper.jpg"
if ($RemoveLauncher) { & adb -s $target shell pm uninstall com.gathin.tvhome }
& adb -s $target shell "pm list packages -d"
Write-Host 'Done. Reboot the TV, then turn debugging off again.'
