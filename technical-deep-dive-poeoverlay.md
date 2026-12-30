# PoE Overlay II on Linux via Steam Proton — Technical Reference

**Purpose:** paste this into an LLM if you use a different distro, desktop
environment or Steam setup, or if something doesn't work. It separates what was
observed from what is only suspected, so the assistant can adapt the procedure
instead of guessing.

**Status: proof of concept.** The overlay works, but memory use is far too high
and the cause is unknown (Section 7).

**Last updated:** 30 December 2026. PoE Overlay II Standalone 1.84.0 and newer,
Path of Exile 2 patch 1.0.1 (Steam app 2694490), Proton Experimental, Linux Mint
22.3 Cinnamon on X11.

Companion files:

- [README.md](https://github.com/Bakedpotato-99/poeoverlay2-linux-proton-install/blob/main/README.md): basic install
- [launcher-guide.md](https://github.com/Bakedpotato-99/poeoverlay2-linux-proton-install/blob/main/launcher-guide.md): how to install and use the launcher
- [launch_poe2_overlay.sh](https://github.com/Bakedpotato-99/poeoverlay2-linux-proton-install/blob/main/launch_poe2_overlay.sh): launcher with crash and memory monitor
- [login-helper.sh](https://github.com/Bakedpotato-99/poeoverlay2-linux-proton-install/blob/main/login-helper.sh): catches the account login link

---

## Instructions for the assisting LLM

1. **Ask for the OS, desktop environment, display server (X11 or Wayland), GPU,
   RAM size and Steam install type before giving commands.**
2. **Start every block with `source ~/.poe2-env`.** Empty variables in a new
   terminal were the most common failure.
3. **Keep `WINEDLLOVERRIDES` in the start command.** Without it the app draws
   through WineD3D and can freeze on a white window (Section 4).
4. **Do not run `proton run` in the game's prefix while the game is open**
   (Section 5).
5. **Closing the overlay is not a clean test.** Its DLLs stay in the game process.
   Restart the game before comparing performance (Section 3.2).
6. **Never ask for the full OAuth link** or the address after approval. Strip the
   query string first (Section 9).
7. **Do not suggest .NET, `msdelta` or other winetricks verbs by default.** They
   were needed for Hearthstone Deck Tracker (HDT), not here.
8. **Make commands print a result.** Silent commands confused the user.
9. **State uncertain things as uncertain.** Several theories in this project were
   wrong at first. Section 12 lists what is still open.

---

## 1. What was verified

- the app starts under Proton's wine and attaches to the game
- price check works with the hotkey (Alt + E) and with Shift + Alt + click
- it works with the game's Vulkan renderer
- it survives closing the terminal when started detached
- it works again after a full PC restart, with the DXVK override
- account login worked once, with the link opened by hand (Section 9)
- the launcher updates the app and starts it

## 2. Reference environment

- Linux Mint 22.3 Cinnamon, **X11**, native Steam package, two 1080p monitors
- AMD Ryzen 7 9700X, NVIDIA RTX 5070 Ti, driver 595
- 32 GB RAM (about 30 GB usable), 2 GB swap at the time of the crash in Section 7
- Proton Experimental, build `experimental-11.0-20261221`
- the game's environment had `WINEFSYNC=1`, and it held no ntsync handles
- game config: `fullscreen=false`, `borderless_windowed_fullscreen=true`, 1920×1080

---

## 3. Core architecture

The overlay must run **in the same Wine prefix as the game**, with the same Proton
build and sync mode, so both share one wineserver. The app's files can live
anywhere, here `~/Games/PoEOverlay2`.

The app is built on ow-electron, Overwolf's version of Electron. It does **not**
need the Overwolf client. It keeps its data in the prefix, under
`drive_c/users/steamuser/AppData/Roaming/`:

| Folder | Content |
|---|---|
| `PoE Overlay II Standalone` | settings, cache, login |
| `ow-electron` | Overwolf packages, including the DLLs loaded into the game |

### 3.1 Is it attached?

This log line is the best check:

```
Overlay diagnostics: {"platform":"electron", ... "isOverlaySupported":true,
"injection":"injected", ... "detectedRenderer":"vulkan", ...}
```

With Vulkan the log also shows:

```
Shared texture: {"graphics":"vulkan","supported":false,"available":false}
Shared texture unavailable, using CPU copy: unsupportedGraphicsApi
```

So with Vulkan the overlay's picture is copied by the CPU. The app's log suggests
that other renderers may support a faster path. This was not confirmed for
DirectX 12.

### 3.2 The overlay's code stays in the game

After the overlay was closed, five of its DLLs were still loaded in the running
game: `owe-client-x64.dll`, `gep_poe2.dll`, `libowgameevents.dll`,
`gep-loader.dll` and `GEPPlugin64.dll`. Only a game restart removes them.

```bash
GPID=$(pgrep -f 'PathOfExileSteam[.]exe' | while read p; do readlink -f /proc/$p/exe | grep -q '/files/' && echo $p; done | tail -1)  # find the game process
grep -oiE '[^/]*(ow-electron|overwolf|owepm)[^ ]*' /proc/$GPID/maps | sort -u; echo "=== DONE"  # list overlay files loaded in the game; nothing before DONE means none
```

A picture of the overlay that stays on the game after closing it may have the same
cause. That was not confirmed.

### 3.3 Finding the prefix and Proton

Several processes mention `PathOfExile...exe`, including Steam's wrappers, so a
plain `pgrep -f` returns more than one PID. The guide keeps the one whose
`/proc/<pid>/exe` is inside Proton's `files` directory, then reads `WINEPREFIX`
from its environment.

---

## 4. Start command and the white window

```bash
source ~/.poe2-env  # prefix path, Proton path, sync setting
cd ~/Games/PoEOverlay2  # app folder
export WINEPREFIX="$POEPFX"  # the game's prefix
export WINEDLLOVERRIDES="d3d11,d3d10core,d3d9,dxgi=n,b"  # use DXVK from the prefix
export DXVK_LOG_PATH=none  # no log files in the app folder
setsid "$PROTON_DIR/files/bin/wine" "PoE Overlay II Standalone.exe" --no-sandbox > ~/poe2-overlay.log 2>&1 &  # start detached
```

**Why the override is needed.** Proton's start script sets these overrides for
games. Calling Proton's `wine` binary directly skips that, so the app got WineD3D,
which draws through OpenGL. Its GPU process then crashed:

```
X Error of failed request:  BadMatch (invalid parameter attributes)
  Minor opcode of failed request:  31 (X_GLXCreateWindow)
err:d3d:wined3d_device_gl_get_backup_dc Failed to get a DC.
```

At first the app recovered after about 10 seconds of white window, which hid the
problem. Later it froze on the white window at every start, also after a PC
restart and with a fresh app profile. With the override it started normally.

- The DLLs are already in the prefix. Check with
  `grep -ac DXVK "$POEPFX/drive_c/windows/system32/d3d11.dll"` (above 0 is good).
- `WINEFSYNC=1` must match the game. A mismatch caused crashes in HDT, so the same
  rule is used here. The guide copies the setting from the running game.
- `--no-sandbox` was used from the first start. Running without it was not tested.

---

## 5. What did not work

| Tried | Result |
|---|---|
| `--disable-gpu` | app opened at once, but the in-game overlay didn't work, with heavy lag and tearing |
| `proton run` in the game's prefix while the game was open | the script tried to update prefix files and failed on `nvngx_update.exe`; the overlay never started, and the game closed with `File not found: Data/Balance/CustomSocketArt.datc64`. The timing suggests a link, but it is not proven |
| fresh app profile | did not fix the white window |
| the app's own updater | "Update failed", "Unknown error" |

---

## 6. Getting the app without its installer

The installer from the website is a 3 MB NSIS web downloader. Running it under Wine
was not tested. It carries the app's ID as plain text:

```bash
tr -d '\000' < "PoE Overlay II Standalone - Installer.exe" | grep -aoE 'Extension=[a-p]{40}'  # show the app's ID
```

Result: `kgdolpbpfckffokojingdppngfhhkonkanmgfgoj`. The Overwolf store version has a
different ID. The ID gives the update feed:

```
https://electron-updates.overwolf.com/electron-updates/electron/<ID>/latest.yml
```

The feed holds the version, the link to the full `setup.exe` and its SHA-512 in
base64. The app is inside the setup at `$PLUGINSDIR/app-64.7z`. If the feed stops
working, get the current installer and read the ID again.

---

## 7. Memory use — the main open problem

**Observed** (29 December 2026, RAM and swap of all overlay processes together):

- about 5 GB within 5–10 seconds of starting
- 6–7 GB within 30 seconds
- 7.4–9.4 GB at the time of the crash

**The crash:** the PC froze for about 2 minutes, then Linux closed the game because
RAM and swap were full. The kernel log showed no GPU or driver errors.

| Program | RAM at the crash |
|---|---|
| Path of Exile 2 | 11.2 GB |
| PoE Overlay II | 7.4–9.4 GB |
| Chrome | 3.4 GB |
| GPU Screen Recorder (replay buffer) | 3.2 GB |

**Not known:**

- which of the overlay's processes uses the memory
- if it levels off or keeps growing, so "memory leak" is only a suspicion
- if the DXVK override causes it: memory was never measured before that change
- if it is the same on Windows

**Next step for anyone who wants to investigate.** This shows the memory of each
part. Run it 1, 5 and 30 minutes after the start and compare:

```bash
for P in $(pgrep -f "[P]oE Overlay II"); do T=$(tr '\0' ' ' < /proc/$P/cmdline | grep -oE -- '--type=[a-z-]+|--utility-sub-type=[a-zA-Z.]+' | tr '\n' ' '); awk -v p=$P -v t="${T:-main}" '/^RssAnon:/{r=$2} /^VmSwap:/{s=$2} END{printf "%6d MB  pid %s  %s\n",(r+s)/1024,p,t}' /proc/$P/status; done | sort -rn; echo "=== DONE"  # memory per overlay process
```

- `gpu-process` biggest: look at DXVK and the driver
- `renderer` biggest: look at the app's own windows and features
- `main` or `utility` biggest: look at the app's background work

---

## 8. FPS drops

**Observed:** from about 120 to 40 FPS after some time, once right after a map boss
died. During one drop the GPU ran at full clock with about 50% load and 68 W, and
no CPU core or memory limit was visible. That measurement was taken while a
terminal had the focus, so the game's background FPS limit may have affected it.

**What helped:** leaving the map or going to character selection. The drop belonged
to the map instance, and the overlay was still running when the FPS returned.

**Overlay log at that moment:** only routine once-a-minute tasks.

**Not known:** if the overlay is involved. The test that would show it, the same
content after a game restart **without** the overlay, was not done. A player in a
[Steam thread](https://steamcommunity.com/app/2694490/discussions/0/569290039426570938/)
describes the same symptom, and another player there blames a PoE 2 overlay.

There was also one case of screen tearing after a PC restart. Restarting the game
and the overlay fixed it. The cause is unknown.

---

## 9. Account login

The login button does nothing visible. With `WINEDEBUG=+winebrowser` the log shows
that Wine passes the link on:

```
trace:winebrowser:launch_app Trying "xdg-open" "https://www.pathofexile.com/oauth/authorize?..."
```

No browser opened, and the cause was not found. HDT showed the same symptom.

**What works:** a stand-in for `xdg-open`, first in the overlay's `PATH`, that saves
the link. Opening that link from a normal terminal and pressing Authorize connected
the app. How the result gets back to the app was not checked.

This was done once, on 27 December, with a longer stand-in. The shorter
[login-helper.sh](https://github.com/Bakedpotato-99/poeoverlay2-linux-proton-install/blob/main/login-helper.sh) in this repo has only been tested outside the app.

---

## 10. The launcher

[launch_poe2_overlay.sh](https://github.com/Bakedpotato-99/poeoverlay2-linux-proton-install/blob/main/launch_poe2_overlay.sh) starts the overlay and leaves a monitor in the background
(`--watch`). Every 5 seconds the monitor checks:

- **Crash:** the wine process ended with a code other than 0, 130, 137 or 143.
  Those four count as closed normally or by the user.
- **Freeze:** no new `(main) >` line in the app's log for 150 seconds. The app
  normally writes at least one per minute.
- **Memory:** `RssAnon` plus `VmSwap` of all overlay processes above `MEM_LIMIT`
  (default 10000 MB) three times in a row.

It also sets `oom_score_adj` to 500 for the overlay, so Linux prefers to close it
before the game. It stops after 3 crashes in 600 seconds. Updates are accepted only
from an `overwolf.com` address and only with a matching SHA-512.

**Known limits:**

- A white window with a running main process is not detected.
- If Linux closes one of the overlay's bigger processes because RAM is full, the
  monitor may not recognise it. It looks for the PID of the small starter process,
  which is not the one that uses the memory.
- If a future version writes less to its log, a healthy overlay can look frozen.
  Raise `FREEZE` in that case.
- Without `gnome-terminal` there is no console, only notifications.
- The window detection needs X11 (`xprop`). On Wayland the console may count to 60
  seconds even if the overlay is open.

---

## 11. Log noise — safe to ignore

- `SIO_ADDRESS_LIST_SORT failed 10045`
- `Fontconfig error: ... out of memory` (this is not about the PC's RAM)
- `err:ole:marshal_object`, `err:ole:com_get_class_object`
- anything containing `fixme:`
- `Heartbeat skipped`, `Skipped. Not connected.`

**Not noise:** `BadMatch`, `X_GLXCreateWindow`, `wined3d` and
`GPU process exited unexpectedly`. They mean that the DXVK override is missing or
doesn't work.

---

## 12. Open questions and untested setups

**Open questions**

- the cause of the high memory use (Section 7)
- if the overlay causes the FPS drops (Section 8)
- why the browser doesn't open by itself (Section 9)
- one overlay crash with the game's DirectX 12 renderer; its log was not analysed

**Untested**

- **Wayland.** One [report](https://github.com/CachyOS/wine-cachyos/issues/65) has
  version 1.79.0 running on CachyOS, started with `proton run` in the game's prefix.
  It describes a cursor problem with several monitors.
- AMD and Intel graphics cards
- Flatpak Steam, Lutris, Steam Deck, distros other than Linux Mint 22.3
- exclusive fullscreen
- restoring the prefix backup

---

## 13. Differences from the HDT setup

| | HDT | PoE Overlay II |
|---|---|---|
| Framework | .NET / WPF | Electron |
| winetricks | dotnet472, dotnet48, corefonts, msdelta | none |
| DXVK override | not used | needed |
| Runs in the game's prefix | yes | yes |
| `WINEFSYNC=1` | needed | set to match the game |
| Login | token copied from Windows | link opened by hand on Linux |

---

## 14. References

- PoE Overlay II: https://www.poeoverlay.com/poe2
- HDT on Linux: https://github.com/Bakedpotato-99/Hearthstone-Deck-Tracker-linux-proton-install
- Linuxwolf, an early project for running Overwolf apps natively on Linux. The feed
  address and archive layout were learned from it:
  https://github.com/niklasschaeffer/linuxwolf
- Exiled Exchange 2, an open-source PoE 2 price checker with a Linux version:
  https://github.com/Kvan7/Exiled-Exchange-2
