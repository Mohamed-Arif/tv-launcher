# Push tv\theme\config.json (and an optional wallpaper.jpg next to it) to the launcher and restart it.
# The launcher reads config.json as an overlay over its built-in config.xml; no rebuild is needed.
# `am force-stop` also switches the Home helper off, so this script enables it again.
#
# Usage: .\tv\scripts\push-theme.ps1 -TvHost <tv ip> [-Wallpaper C:\path\to\wallpaper.jpg]
#        (a 1280x720 JPEG under ~300 KB is plenty on a TV with 1.4 GB of RAM)
param(
    [Parameter(Mandatory = $true)][string]$TvHost,
    [string]$Wallpaper = ''
)
$ErrorActionPreference = 'Stop'
$target = "${TvHost}:5555"
$dir = '/sdcard/Android/data/com.gathin.tvhome/files'
& adb connect $target
& adb -s $target shell "mkdir -p $dir"
& adb -s $target push (Join-Path $PSScriptRoot '..\theme\config.json') "$dir/config.json"
if ($Wallpaper) { & adb -s $target push $Wallpaper "$dir/wallpaper.jpg" }
& adb -s $target shell am force-stop com.gathin.tvhome
& adb -s $target shell "settings put secure enabled_accessibility_services com.gathin.tvhome/.HomeKeyService; settings put secure accessibility_enabled 1"
Start-Sleep -Seconds 3
& adb -s $target shell am start -n com.gathin.tvhome/.MainActivity
