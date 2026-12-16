# Reorder the launcher's grid tiles by injecting remote keys over ADB (the order file is private to the app).
#
# Before running: the launcher is in front, the reorder button is enabled ("reorder_button": true), and you have a screenshot
# of the real grid. -Current is the tile keys in on-screen order AFTER the dock (left to right, top to bottom); -Wanted is the
# order you want. Keys are only labels for this script (any unique strings). Tiles you don't list must not exist on the grid.
#
# Usage:
#   .\reorder-tiles.ps1 -Target <tv ip>:5555 -Current aha,castplay,emanual -Wanted emanual,aha,castplay
#   add -DryRun to print the plan without sending any key
#
# Assumptions (check on your TV): 6 columns and a 6-tile dock row, the top bar's leftmost pill is focused after UP x3 and the
# reorder button is -ButtonRights slots to its right, UP moves a picked tile back one row and LEFT one slot.
param(
    [Parameter(Mandatory = $true)][string]$Target,
    [Parameter(Mandatory = $true)][string[]]$Current,
    [Parameter(Mandatory = $true)][string[]]$Wanted,
    [string]$Adb = 'adb',
    [string]$Package = 'com.gathin.tvhome',
    [int]$Columns = 6,
    [int]$DockSize = 6,
    [int]$ButtonRights = 2,
    [switch]$DryRun
)
$ErrorActionPreference = 'Stop'
if ((($Current | Sort-Object) -join ',') -ne (($Wanted | Sort-Object) -join ',')) { throw '-Current and -Wanted must hold the same tiles.' }
if ($Current.Count -gt ($Columns * 3 - 1)) { throw 'More than 3 rows below the dock: extend the anchor key presses first.' }

function Send([string]$cmd) { & $Adb -s $Target shell $cmd | Out-Null }
function InFront { ("$(& $Adb -s $Target shell 'dumpsys activity activities | grep mFocusedApp')") -match [regex]::Escape($Package) }

$plan = @(); $list = [System.Collections.ArrayList]@($Current)
for ($i = 0; $i -lt $Wanted.Count; $i++) {
    $p = $list.IndexOf($Wanted[$i]); if ($p -eq $i) { continue }
    $plan += , @($i, $p, $Wanted[$i]); $x = $list[$p]; $list.RemoveAt($p); $list.Insert($i, $x)
}
"{0} moves" -f $plan.Count
$plan | ForEach-Object { '{0}: slot {1} -> {2}' -f $_[2], ($_[1] + $DockSize), ($_[0] + $DockSize) }
if ($DryRun -or $plan.Count -eq 0) { return }

# Enter reorder mode: UP to the top bar, right to the reorder button, OK.
Send 'input keyevent KEYCODE_DPAD_UP KEYCODE_DPAD_UP KEYCODE_DPAD_UP'; Start-Sleep 1
if ($ButtonRights -gt 0) { Send ('input keyevent ' + ((1..$ButtonRights | ForEach-Object { 'KEYCODE_DPAD_RIGHT' }) -join ' ')); Start-Sleep 1 }
Send 'input keyevent KEYCODE_DPAD_CENTER'; Start-Sleep 2

foreach ($mv in $plan) {
    if (-not (InFront)) { throw "Stopped before $($mv[2]): $Package is no longer in front (a key may have opened an app)." }
    $to = $mv[0] + $DockSize; $from = $mv[1] + $DockSize
    $k = @('input keyevent KEYCODE_DPAD_UP KEYCODE_DPAD_UP KEYCODE_DPAD_UP KEYCODE_DPAD_UP', 'sleep 0.5',
        'input keyevent KEYCODE_DPAD_DOWN', 'sleep 0.5',
        ('input keyevent ' + ((1..$Columns | ForEach-Object { 'KEYCODE_DPAD_LEFT' }) -join ' ')), 'sleep 0.4')   # tile 0
    for ($n = 0; $n -lt [math]::Floor($from / $Columns); $n++) { $k += 'input keyevent KEYCODE_DPAD_DOWN'; $k += 'sleep 0.3' }
    for ($n = 0; $n -lt ($from % $Columns); $n++) { $k += 'input keyevent KEYCODE_DPAD_RIGHT'; $k += 'sleep 0.3' }
    $k += 'input keyevent KEYCODE_DPAD_CENTER'; $k += 'sleep 0.6'                                                     # pick up
    $dist = $from - $to
    for ($n = 0; $n -lt [math]::Floor($dist / $Columns); $n++) { $k += 'input keyevent KEYCODE_DPAD_UP'; $k += 'sleep 0.6' }
    for ($n = 0; $n -lt ($dist % $Columns); $n++) { $k += 'input keyevent KEYCODE_DPAD_LEFT'; $k += 'sleep 0.6' }
    $k += 'input keyevent KEYCODE_DPAD_CENTER'; $k += 'sleep 0.8'                                                     # drop
    Send ($k -join '; ')
    "done $($mv[2])"
}
if (-not (InFront)) { throw "$Package is not in front at the end; the order may not be saved." }
Send 'input keyevent KEYCODE_BACK'   # leaves reorder mode and saves the order
'Saved. Take a screenshot and check the grid.'