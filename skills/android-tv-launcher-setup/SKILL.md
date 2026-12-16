---
name: android-tv-launcher-setup
description: Debloat an Android TV / Google TV over ADB and give it a clean Apple TV style home screen (the CleanYourTV reference launcher), step by step on the real TV. Use when asked to clean up, debloat or re-skin an Android TV, install or customise its launcher, set a dock, wallpaper or tile order, or undo it all. Not for Samsung Tizen, LG webOS, Roku or Fire TV.
---

# Android TV: debloat and launcher setup

Procedure from a real session on a Google TV set (Android 14, 1.4 GB RAM, managed Windows laptop). The upstream
project is https://github.com/Gathin23/cleanyourtv (MIT): read its `PROMPT.md` and `AGENTS.md` first and follow them. This
skill adds the order of work and the traps found in practice. Replace example values with the TV in front of you.

## Ground rules

- Work on the real device and verify every step with a screenshot pulled from the TV, then look at it.
- **Ask before any download, any publish, and anything that depends on a preference** (apps to keep, dock size and apps,
  USB devices, whether the network comes over a USB Ethernet adapter).
- **Disable, never uninstall system packages** (`pm disable-user --user 0`, one `pm` command per shell call, small batches).
  Never disable: core Android packages (permission controller, package installer, ext services, module metadata,
  `com.android.providers.*`, systemui, shell, settings, `android`), TV middleware (HDMI, tuner, input services), remote and
  Bluetooth pairing, the keyboard, Play Store and Play Services. Never launch a package named factory, production or test.
- Treat the TV's identifiers as private: serial, Android ID, MAC, IP, Wi-Fi name. **Never commit `getprop`/settings dumps or
  screenshots to a public repo**; keep backups local. Use `<tv ip>` in anything written down.
- Keep nothing on a managed or office computer that the person didn't want there: build in the cloud, clean up after.

## Order of work

1. **Connect.** `adb connect <tv ip>:5555` (USB debugging on, TV awake). `unauthorized` means the person must accept the
   on-screen prompt with "Always allow". Get Google platform-tools if `adb` is missing (ask first; verify it runs).
2. **Read the device.** `getprop` (manufacturer, model, `ro.build.version.sdk`), `pm list users`, `wm size`, `wm density`,
   `pm list packages`, and the HOME claimants: `cmd package query-activities -a android.intent.action.MAIN -c android.intent.category.HOME`.
   Stop if SDK is below the launcher's `minSdk` (26) or the TV is not Android TV.
3. **Back up** package list, disabled list, getprop and settings to a local folder and write a restore script *before*
   changing anything.
4. **Ask**, with a checklist: USB devices, USB Ethernet, which streaming apps, voice assistant and Cast to keep.
5. **Debloat** telemetry, recommendation/content services, demos and feedback packages only. Read `dumpsys package <pkg>`
   for unclear names. Screenshot between batches. Wait ~15 s, `sync`, reboot once, and compare `pm list packages -d`.
6. **Launcher guard.** If a second user exists AND a vendor service like `com.smartdevice.global.service` is installed, do
   **not** disable `com.google.android.apps.tv.launcherx`; keep it and use `stock_home_redirect` instead.
   Check `dumpsys wifi | grep -o 'cname=[^ ]*'` before ever disabling the setup wizard.
7. **Build the APK in the cloud** (see "Building"). Install: `adb push` to `/data/local/tmp` then `pm install -r` (plain
   `adb install` can hang on Android 14). A same-package APK with another signature needs `pm uninstall` first.
8. **Make it Home.** `cmd package set-home-activity` can print `Success` and change nothing. What works: set
   `stock_home_redirect` to the stock launcher's package and enable the launcher's own `HomeKeyService`:
   `settings put secure enabled_accessibility_services <pkg>/.HomeKeyService` and `settings put secure accessibility_enabled 1`.
   The stock home flashes for about a second on Home; that is normal. **`am force-stop <launcher>` switches the helper off:**
   re-enable it every time. An injected `input keyevent HOME` is no proof: ask the person to press the real button.
9. **Theme** with no rebuild: push `config.json` (and `wallpaper.jpg`) to
   `/sdcard/Android/data/com.gathin.tvhome/files/`, force-stop, re-enable the helper, start the launcher.
   `tv/scripts/push-theme.ps1` (at the root of this repository) does this. Keys: upstream `themes/README.md`.
10. **Tile order** (the grid is alphabetical and has no config key): drive the on-TV reorder mode, see below.
11. **Restart test.** `sync`, `reboot`, wait for `sys.boot_completed`, then check `mFocusedApp`, that the accessibility
    service is bound, and a screenshot. If the TV shows the stock home, read `logcat` for a crash in the launcher's `Application`.
12. **Finish.** Ask the person to press the remote's app, Input and Settings buttons. Then close ADB: `settings put global
    adb_wifi_enabled 0; settings put global adb_enabled 0` (schedule `reboot` a few seconds later in the same call, the
    connection drops), then confirm with the upstream `tools/adb-closed.py <tv ip>` that port 5555 refuses. The shell cannot
    revoke USB debugging authorisations: tell the person to do it in Developer options. Delete everything you created locally.

## Building the APK (no JDK on the PC)

Java's NIO needs loopback sockets; on a managed Windows laptop `Selector.open()` fails with "Unable to establish loopback
connection" (JDK 17 and 21 alike) and Gradle cannot start. Don't turn security software off. Build in GitHub Actions instead:
a repo with the launcher's `launcher/` folder plus a `workflow_dispatch` workflow (JDK 17, `./gradlew assembleRelease`,
`upload-artifact` of `app/build/outputs/apk/release/*.apk`). The person runs it and downloads the artifact; you verify and
install. Push with `git` from a clone (a shallow clone cannot seed an empty repo: make an orphan commit). Corporate TLS
inspection also breaks Java's downloads: use `-Djavax.net.ssl.trustStoreType=Windows-ROOT` when something must run locally.
Third-party forks (for example Matcher) may be built the same way, but check their workflow: one had a broken
`ic_*.xml` copy glob, and one had a launcher crash at boot (below).

## Boot-time crash to look for

An accessibility service can start the app process before the user's storage is unlocked. Any `SharedPreferences` read in
`Application.onCreate` then throws "credential encrypted storage are not available until after user 0 is unlocked", the process
dies and Android delays the service restart by 30 minutes: after a reboot the stock home shows. Fix: defer initialisation until
`Intent.ACTION_USER_UNLOCKED` when `UserManager.isUserUnlocked()` is false. The upstream launcher handled this; test every fork.

## Reordering tiles by remote keys

Hold OK on a tile (or use the top-bar reorder button, `"reorder_button": true`): Move picks the tile up, arrows move it
(UP/DOWN by one row, LEFT/RIGHT by one slot), OK drops it, Back saves. The order lives in the launcher's private
`order.txt`, which `adb` cannot write, so inject keys. `skills/android-tv-launcher-setup/scripts/reorder-tiles.ps1` computes the moves, does one pick-up per
tile, and stops if the launcher is no longer in front. Before running it:

- Screenshot the real grid first and list the keys in on-screen order (dock first). **Extra tiles shift every position**:
  tiles added through the App library (a stray OK there adds them) and entries from packages that declare a plain LAUNCHER
  activity. Remove them first (App library on, hold OK, Remove from Home), or the plan will be wrong.
- Never change `dock_apps` afterwards: the saved order is discarded when it changes.
- An injected OK on a tile outside reorder mode launches the app. The script's check catches that; still screenshot after
  the first move.

## Don't

- Don't use `Set-Content -Encoding utf8` for files other tools read on Windows PowerShell 5.1: it adds a byte-order mark.
  Use `[IO.File]::WriteAllText($path, $text, (New-Object Text.UTF8Encoding $false))`, and read with an explicit encoding
  (reading UTF-8 with the default ANSI codepage mangles non-ASCII text in config comments).
- Don't screenshot Live TV, HDMI or Netflix and expect pixels; check `mResumedActivity` instead.
- Don't leave network ADB open, and don't leave keys, APKs or build tools on a computer that isn't the person's own.