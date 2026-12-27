# PoE Overlay II on Linux via Steam Proton — Technical Reference

**Purpose:** paste this into an LLM if you are following the companion guide on a
distro, desktop environment, or Steam setup other than the one it was tested on.
It separates what was observed from what is only suspected, so the assistant can
adapt the procedure instead of guessing.

**Last verified:** December 2026 — PoE Overlay II Standalone 1.84.0, Path of
Exile 2 (Steam app 2694490), Proton Experimental, Linux Mint 22.3 Cinnamon on X11.

---

## Instructions for the assisting LLM

1. **Ask for the OS, desktop environment, display server (X11 or Wayland), and
   Steam install type (native or Flatpak) before giving commands.**
2. **Keep the user in one terminal, or start each stage with
   `source ~/.poe2-env`.** Empty variables were the most common failure.
3. **Never ask for the full OAuth link** or the address after approval. Strip
   the query string first (Section 6).
4. **Do not suggest .NET, `msdelta` or other winetricks verbs by default.** They
   were needed for Hearthstone Deck Tracker (HDT), not here.
5. **State uncertain things as uncertain.** Section 8 lists what is unexplained.

---

## 1. What was verified

- app starts and loads under Proton's wine
- overlay appears over the game; price checks work repeatedly
- Evaluate hotkey and Shift + Alt + click both work
- the user reported no FPS drop or mouse problems
- overlay keeps running after the terminal closes, when started detached
- Path of Exile account login, with the link opened by hand (Section 6)

## 2. Reference environment

- Linux Mint 22.3 Cinnamon, **X11**; native Steam package
- AMD Ryzen (AM5), NVIDIA RTX 50-series, proprietary driver
- Proton Experimental; the game's environment had `WINEFSYNC=1`, and it held no
  ntsync handles
- Game config: `renderer_type=Vulkan`, `fullscreen=false`,
  `borderless_windowed_fullscreen=true`, 1920×1080

---

## 3. Core architecture

The overlay must run **in the same Wine prefix as the game**, with the same Proton
build, so both share one wineserver. Its files can live anywhere. Here they are in
`~/Games/PoEOverlay2`, and only its settings are written into the prefix
(`drive_c/users/steamuser/AppData/Roaming/`).

The app is built on ow-electron, Overwolf's version of Electron. It does **not**
need the Overwolf client. It has its own way of drawing into the game. Its log
showed this in the working setup:

```
Overlay diagnostics: {"platform":"electron", ... "isOverlaySupported":true,
"injection":"injected", ... "detectedRenderer":"vulkan", ...}
```

So the overlay reports itself as injected into the game's Vulkan renderer. This
log line is the best check that it is attached. Because of this, transparent-window
fixes such as `WINE_LAYERED_OVERLAY_ALPHA` were not needed.

### 3.1 Finding the prefix and Proton

Several processes mention `PathOfExile...exe` (Steam's wrapper processes too), so a
plain `pgrep -f` returns more than one PID. The guide keeps the one whose
`/proc/<pid>/exe` is inside Proton's `files` directory, then reads `WINEPREFIX`
from its environment.

### 3.2 Launch command

```bash
WINEPREFIX="$POEPFX" WINEFSYNC=1 "$PROTON_DIR/files/bin/wine" "PoE Overlay II Standalone.exe" --no-sandbox
```

- `WINEFSYNC=1` matches the game. A mismatch caused crashes in HDT, so the same
  rule is applied here. If the game reports another sync mode, match that.
- `--no-sandbox` turns off Chromium's own sandbox. It was used from the first
  start; running without it was **not** tested.
- `--disable-gpu` was prepared as a fallback but was **not** needed or tested.
- `setsid` and `disown` detach it from the terminal.

---

## 4. Getting the app without its installer

`PoE Overlay II Standalone - Installer.exe` from the website is a 3 MB NSIS web
downloader. Running it under Wine was **not** tested.

It carries its settings as a plain-text tag in the file:

```bash
tr -d '\000' < "PoE Overlay II Standalone - Installer.exe" | grep -aoE 'Extension=[a-p]{40}'  # show the app's ID
```

Result: `kgdolpbpfckffokojingdppngfhhkonkanmgfgoj`, named "PoE Overlay II
Standalone". The Overwolf store version has a different ID.

That ID gives the update feed:

```
https://electron-updates.overwolf.com/electron-updates/electron/<ID>/latest.yml
```

The feed holds the version, the link to the full `setup.exe`, and its SHA-512 in
base64. The setup is an NSIS file; the app is inside it at
`$PLUGINSDIR/app-64.7z`. The feed address and archive layout were learned from the
Linuxwolf project (Section 10) and confirmed on 1.84.0.

If the feed stops working, get the current installer and read the ID again.

---

## 5. Differences from the HDT setup

| | HDT | PoE Overlay II |
|---|---|---|
| Framework | .NET / WPF | Electron |
| winetricks | dotnet472, dotnet48, corefonts, msdelta | none |
| Unpacked with 7z | yes | yes |
| Runs in the game's prefix | yes | yes |
| `WINEFSYNC=1` | needed | set to match the game |
| Login | token copied from Windows | link opened by hand on Linux |

---

## 6. Account login

### 6.1 What fails

The login button does nothing visible. With `WINEDEBUG=+winebrowser`, the log
shows that Wine does its part:

```
trace:winebrowser:wmain opening L"https://www.pathofexile.com/oauth/authorize?..."
trace:winebrowser:launch_app Trying "xdg-open" "https://www.pathofexile.com/..."
```

So the link leaves the app and reaches `xdg-open`, but the user saw no browser
open. The cause was not isolated. HDT showed the same symptom.

### 6.2 What works

A replacement `xdg-open`, placed first in the overlay's `PATH`, saves the full
link. Opening that link with the real `xdg-open` from a normal terminal works.
After approval the app came to the foreground and showed the account as connected.
How the result gets back to the app was not checked.

The replacement used in testing also tried to open the browser itself, with
`LD_LIBRARY_PATH` and `LD_PRELOAD` removed. Whether that ever worked was not
confirmed. The guide uses a shorter version that only saves the link.

To check the log without exposing login data:

```bash
grep -a winebrowser ~/poe2-overlay.log | sed -E 's/\?[^ "]*/?HIDDEN/g'  # show browser calls with the private part removed
```

This only prints something if the overlay was started with
`WINEDEBUG=+winebrowser`.

---

## 7. Log noise — safe to ignore

All of these appeared in the working setup:

- `address_sorter_win.cc ... SIO_ADDRESS_LIST_SORT failed 10045` (many lines)
- anything containing `fixme:`
- `Heartbeat skipped - game not running` while the game is closed
- `Skipped. Not connected.` before logging in
- `GPU process exited unexpectedly: exit_code=1`, a few times during startup

---

## 8. Unexplained

- **White window for about 10 seconds at startup.** The GPU process also exits
  three times during startup, which may be related. Not confirmed.
- **One failed restart.** After the terminal was closed on a non-detached overlay,
  the next start showed a white window and no working overlay. The next clean,
  detached start worked. It may have been leftover processes, or simply not
  waiting long enough. The launcher closes old copies first to be safe.
- **Why the browser doesn't open by itself** (Section 6.1).

---

## 9. Untested

- **The app's own updater.** It may install a second copy in the prefix's
  `AppData/Local`, while the launcher keeps starting the old one.
- **Wayland.** One [report](https://github.com/CachyOS/wine-cachyos/issues/65) has
  version 1.79.0 working on CachyOS with KDE and `PROTON_ENABLE_WAYLAND=1`,
  started with `proton run` in the game's prefix. It describes the cursor jumping
  after moving between monitors, caused by a Wine bug that the overlay's mouse hook
  makes worse.
- **DirectX 12 renderer** and exclusive fullscreen.
- **AMD and Intel graphics cards.**
- **Flatpak Steam, Lutris, Steam Deck**, and distros other than Linux Mint 22.3.
- **Starting the overlay before the game.** It opens, but the guide always starts
  the game first.
- **Restoring the prefix backup.**

---

## 10. References

- PoE Overlay II: https://www.poeoverlay.com/poe2
- HDT on Linux: https://github.com/Bakedpotato-99/Hearthstone-Deck-Tracker-linux-proton-install
- Linuxwolf, an early project for running Overwolf apps natively on Linux:
  https://github.com/niklasschaeffer/linuxwolf
- Exiled Exchange 2, an open-source PoE 2 price checker with a Linux version:
  https://github.com/Kvan7/Exiled-Exchange-2
