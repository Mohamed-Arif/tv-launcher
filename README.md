# tv-launcher

A clean, Apple TV style home screen for an Android TV, plus the notes and scripts from setting it up on
one set: a **Croma 2K NSTV** (made by Skyworth, Google TV, Android 14, 1280x720, about 1.4 GB of RAM).

The launcher itself is **not my work**. It is the reference launcher from
[Gathin23/cleanyourtv](https://github.com/Gathin23/cleanyourtv) (MIT, see [LICENSE](LICENSE)), copied here
unchanged except for one config value (`stock_home_redirect`). Fonts and icons keep their own licences:
[FONT-LICENSE-OFL.txt](FONT-LICENSE-OFL.txt) and [ICONS-LICENSE-FLUENT-EMOJI.txt](ICONS-LICENSE-FLUENT-EMOJI.txt).

## What is here

| Path | What it is |
|---|---|
| `app/`, `gradle/`, `build.gradle`, ... | The launcher's source (package `com.gathin.tvhome`). |
| `.github/workflows/build.yml` | Builds the APK on GitHub (Actions, run by hand). No JDK or SDK needed on your own PC. |
| `tv/theme/config.json` | My layout: a 6-app dock, 6 columns, frosted dock, no glow, apps hidden. Pushed to the TV as a theme overlay, no rebuild. |
| `tv/docs/disabled-packages.txt` | The 8 packages I disabled on this TV. Nothing was uninstalled. |
| `tv/scripts/restore.ps1` | Undoes it: re-enables those packages, clears the Home helper, optionally removes the launcher. |
| `tv/scripts/push-theme.ps1` | Pushes `config.json` (and an optional wallpaper) to the TV and restarts the launcher. |

## Build the APK

1. Open the **Actions** tab, choose **Build launcher** and run it.
2. Download the `launcher-apk` artifact and unzip it.
3. Install it: `adb install -r app-release.apk`. On Android 14 a stuck install can be done with
   `adb push app-release.apk /data/local/tmp/` then `adb shell pm install -r /data/local/tmp/app-release.apk`.

The APK is debug-signed, which is fine for sideloading. A launcher with the same package name but a different
signature has to be uninstalled first.

## Make it Home

On this TV `cmd package set-home-activity` answers `Success` and changes nothing. What works is the launcher's own
accessibility helper, which sends the stock launcher's home screen back here:

1. `stock_home_redirect` is already set to `com.google.android.apps.tv.launcherx` in `app/src/main/res/values/config.xml`.
2. Enable the helper:
   `adb shell settings put secure enabled_accessibility_services com.gathin.tvhome/.HomeKeyService`
   and `adb shell settings put secure accessibility_enabled 1`.

Things to expect:

- Pressing Home shows the stock home for about a second before the launcher returns. That is how the redirect works.
- `am force-stop com.gathin.tvhome` switches the helper off. Enable it again (`push-theme.ps1` does).
- The stock launcher stays enabled on purpose: this TV has a second user profile and `com.smartdevice.global.service`,
  and with the stock launcher disabled the remote's app buttons can crash until Android resets settings.

## Customise

Copy or edit `tv/theme/config.json`, then run `tv/scripts/push-theme.ps1 -TvHost <tv ip>`.
The keys are documented in the upstream [themes README](https://github.com/Gathin23/cleanyourtv/blob/main/themes/README.md).
Two that matter:

- `dock_apps` sets the dock. **If you change it, the launcher throws away your saved grid order**, so set it first.
- The grid is alphabetical by default and has no config key for order. Reorder on the TV: use the reorder button in the top
  bar (or hold OK on a tile, then Move), pick a tile up with OK, move it with the arrows, drop it with OK, and press Back to save.
- A wallpaper is a `wallpaper.jpg`: 1280x720 and under about 300 KB suits a 1.4 GB TV. The launcher has no live blur, so any
  blur has to be baked into the picture.

## Undo everything

```powershell
.\tv\scripts\restore.ps1 -TvHost <tv ip> -RemoveLauncher
```

Then reboot the TV and turn USB and network debugging off.

## Safety notes

- Debugging over the network (port 5555) is plaintext. Turn it off when you are done, and revoke the USB debugging
  authorisations in Developer options.
- Don't commit device backups. `getprop` and settings dumps contain the serial number, Android ID and MAC address,
  and a screenshot can show an IP address or Wi-Fi name. `.gitignore` excludes `backup/` and `shots/`.

## Claude Code skill

`skills/android-tv-launcher-setup/` is a [Claude Code](https://claude.com/claude-code) skill that captures the whole procedure:
connect, back up, debloat, build the APK in the cloud, make the launcher Home, theme it, reorder the grid, test a reboot, close ADB.
It also lists the traps found along the way. To use it, copy that folder to `~/.claude/skills/`. It contains no device identifiers.
## Credits

The launcher and tools: [Gathin23/cleanyourtv](https://github.com/Gathin23/cleanyourtv), MIT. This repo only adds the
notes, scripts and one config file above.
