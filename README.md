# PoE Overlay II on Linux (Path of Exile 2, Steam Proton)

POE Overlay 2 officially does not support Linux. This guide shows how I made it work on Linux Mint 22.3 – Cinnamon 64-bit (X11) with Path of Exile 2 running via Steam Proton.

**This is a proof of concept.** The overlay starts, attaches to the game, and hotkeys, market and price check work. But it has performance problems that I have not solved. Please read the next section before you install it.

**Working Setup.** This guide also contains script that I run. That works around the issues. If you are looking for easy working setup, use the **[script](https://github.com/Bakedpotato-99/poeoverlay2-linux-proton-install/blob/main/launcher-guide.md)**.

The Overwolf client is **not** needed and is not installed. No Windows machine is needed either.

---

## Known problems

- **Very high memory use, possibly a memory leak.** On my PC the overlay takes 5–7 GB of RAM within the first 30 seconds, and I have seen more than that. I don't know the cause.
- **It can freeze the whole PC.** With 32 GB of RAM, the game, the overlay, a browser and a replay recorder filled all the memory. The PC froze for about 2 minutes and Linux closed the game.
- **FPS drops.** I had drops from about 120 to 40 FPS, for example after killing a map boss. Going back to the hideout fixed it. I don't know if the overlay or the game causes this.
- **The overlay can freeze or crash.**
- **Closing the overlay does not remove it from the game.** Part of it stays loaded inside Path of Exile 2 until you restart the game.

I don't recommend it with 16 GB of RAM. Save your work in other programs before you try it.

---

## Which guide do you need?

| | What it is |
|---|---|
| **This page** | Basic install. You start the overlay by hand with a few commands. |
| **[Launcher guide](https://github.com/Bakedpotato-99/poeoverlay2-linux-proton-install/blob/main/launcher-guide.md)** | My own setup: a script that starts the overlay from an icon, updates it, restarts it after a crash and limits its memory. **It does not fix the problems above, it only makes them easier to live with.** Use it at your own risk. |
| **[Technical deep dive](https://github.com/Bakedpotato-99/poeoverlay2-linux-proton-install/blob/main/technical-deep-dive-poeoverlay.md)** | Everything I found out, written for LLMs. If you use a different distro or something doesn't work, copy it to the LLM of your choice. |

---

## Before you start

- **Tested on one PC only:** Linux Mint 22.3 (X11), NVIDIA card, 32 GB of RAM, Proton Experimental, Path of Exile 2 patch 1.0.1, PoE Overlay II Standalone 1.84.0 and newer, December 2026.
- This guide is unofficial and is not connected to PoE Overlay, Overwolf or Grinding Gear Games. **Use it at your own risk.** The overlay loads its own code into the game.
- The developer of PoE Overlay II supports Windows only, so don't send them Linux bug reports.
- Copy only the commands from the code blocks. Don't paste terminal output back into the terminal.

LLM Disclaimer. All testing was done by me personally on my own PC. Claude Opus 5.6 was used to troubleshoot, write the launcher script, structure the guides and write the technical deep dive.

---

## Step 1. Prepare

You need Steam installed as a normal package (not Flatpak) and Path of Exile 2 working through Proton.

In the game's graphics settings, set the window mode to **Windowed Fullscreen**.

Install the tools used in this guide (Linux Mint, Ubuntu, Debian):

```bash
sudo apt install p7zip-full curl openssl  # unpacking tool, downloader, checksum tool
```

---

## Step 2. Find the game's Wine prefix

Start **Path of Exile 2** via Steam. Then run the commands below in one terminal. They find where the game's prefix and Proton live.

```bash
PID=$(for p in $(pgrep -f 'PathOfExile.*[.]exe'); do readlink -f /proc/$p/exe | grep -q '/files/' && echo $p; done | tail -1)  # find the process ID of the running game
export POEPFX=$(tr '\0' '\n' < /proc/$PID/environ | grep -m1 '^WINEPREFIX=' | cut -d= -f2- | sed 's|/$||')  # read the game's Wine prefix path
export PROTON_DIR=$(readlink -f /proc/$PID/exe | sed 's|/files/.*||')  # work out which Proton version runs the game
echo "Prefix: $POEPFX"; echo "Proton: $PROTON_DIR"  # show both paths
```

The first path should end with `compatdata/2694490/pfx`. Now save both paths, together with the game's thread-sync setting:

```bash
if [ -d "$POEPFX" ] && [ -d "$PROTON_DIR" ]; then  # continue only if both folders exist
  printf 'export POEPFX=%q\nexport PROTON_DIR=%q\n' "$POEPFX" "$PROTON_DIR" > ~/.poe2-env  # save both paths
  tr '\0' '\n' < /proc/$PID/environ | grep -E '^WINE[A-Z]*SYNC=' | sed 's/^/export /' >> ~/.poe2-env  # save the thread-sync setting
  cat ~/.poe2-env; echo "OK: saved"  # show what was saved
else echo "FAILED: start the game and run the previous block again"; fi
```

After that, **close the game**.

---

## Step 3. Back up the prefix

This copies the whole prefix (about 1.4 GB for me), so you can go back if something breaks. The game must be closed.

```bash
source ~/.poe2-env  # load the paths saved in Step 2
if pgrep -f 'PathOfExile.*[.]exe' >/dev/null; then echo "FAILED: close the game first"  # the game must not be running
elif [ -e ~/poe2-pfx-backup ]; then echo "OK: a backup already exists"  # don't copy twice
elif cp -a "$POEPFX" ~/poe2-pfx-backup; then echo "OK: backup created, size $(du -sh ~/poe2-pfx-backup | cut -f1)"  # copy the prefix
else echo "FAILED: could not create the backup"; fi
```

---

## Step 4. Download and unpack the overlay

The installer from the website is only a small downloader. These commands skip it, take the full app from the same update server and unpack it to `~/Games/PoEOverlay2`. The app is **not** installed into the game folder.

Run the blocks one by one **in the same terminal**.

Find the latest version:

```bash
FEED=$(curl -fsS "https://electron-updates.overwolf.com/electron-updates/electron/kgdolpbpfckffokojingdppngfhhkonkanmgfgoj/latest.yml")  # ask the update server
VER=$(echo "$FEED" | grep -m1 '^version:' | cut -d' ' -f2 | tr -d '\r')  # version number
URL=$(echo "$FEED" | grep -m1 'url:' | sed 's/.*url: *//' | tr -d '\r')  # download link
SUM=$(echo "$FEED" | grep -m1 'sha512:' | sed 's/.*sha512: *//' | tr -d '\r')  # expected checksum
echo "Version: $VER"; echo "Link: $URL"  # the link should start with https://appsdl.overwolf.com/
```

Download it (about 140 MB) and check that the file is not damaged:

```bash
curl -fL -o ~/Downloads/poe2-overlay-setup.exe "$URL"  # download the app
[ "$(openssl dgst -sha512 -binary ~/Downloads/poe2-overlay-setup.exe | base64 -w0)" = "$SUM" ] && echo "OK: the download is fine" || echo "FAILED: the download is damaged, don't continue"  # compare the checksum
```

Unpack it:

```bash
rm -rf /tmp/poe2-overlay; mkdir -p ~/Games/PoEOverlay2  # clean temporary folder, app folder
7z x -y -o/tmp/poe2-overlay ~/Downloads/poe2-overlay-setup.exe | tail -3  # unpack the setup file
7z x -y -o"$HOME/Games/PoEOverlay2" '/tmp/poe2-overlay/$PLUGINSDIR/app-64.7z' | tail -3  # unpack the app itself
[ -f ~/Games/PoEOverlay2/"PoE Overlay II Standalone.exe" ] && echo "$VER" > ~/Games/PoEOverlay2/version.txt && echo "OK: version $VER is ready" || echo "FAILED: the app was not unpacked"  # check the result
```

---

## Step 5. Start the overlay

Start **Path of Exile 2** first and load a character into town or your hideout. Then run this block. You need it **every time** you want to start the overlay:

```bash
source ~/.poe2-env  # load the saved paths and the sync setting
cd ~/Games/PoEOverlay2  # go to the app folder
export WINEPREFIX="$POEPFX"  # use the game's own prefix
export WINEDLLOVERRIDES="d3d11,d3d10core,d3d9,dxgi=n,b"  # draw through DXVK; without this the window can stay white
export DXVK_LOG_PATH=none  # don't create extra log files
setsid "$PROTON_DIR/files/bin/wine" "PoE Overlay II Standalone.exe" --no-sandbox > ~/poe2-overlay.log 2>&1 &  # start it in the background
disown; echo "The overlay is starting, wait about 10-15 seconds"  # detach it from this terminal
```

You can close the terminal after that.

To check a price, hover over an item and press **Alt + E**, or hold **Shift + Alt** and click the item to open the market overlay.

If you want an icon instead of commands, see the **[launcher guide](https://github.com/Bakedpotato-99/poeoverlay2-linux-proton-install/blob/main/launcher-guide.md)**. Connecting your Path of Exile account is described there too. Price checks work without it.

---

## Watch the memory

Run this while the overlay is open. It shows how much memory the overlay uses and how much is still free:

```bash
for P in $(pgrep -f "[P]oE Overlay II"); do cat /proc/$P/status; done | awk '/^(RssAnon|VmSwap):/ {s += $2} END {print "Overlay: " int(s / 1024) " MB"}'  # memory of all overlay processes
awk '/^MemAvailable:/ {print "Free RAM: " int($2 / 1024) " MB"}' /proc/meminfo  # memory that is still available
```

If the free RAM gets low, close the overlay.

---

## Close the overlay

```bash
pkill -f "[P]oE Overlay II"; sleep 5; pkill -9 -f "[P]oE Overlay II"; sleep 1  # ask it to close, then force it
pgrep -f "[P]oE Overlay II" >/dev/null && echo "FAILED: it is still running" || echo "OK: the overlay is closed"  # check the result
```

If you still see a part of the overlay over the game, or the game stays slow, **restart the game**. That is the only way to remove the overlay's code from it.

---

## Updating

The app's own updater does not work in this setup. It shows "Update failed". Close the overlay and repeat **Step 4**.

---

## Problems

- **White window:** wait 10–15 seconds. If it stays white, close the overlay, then start it again with the full block from Step 5. The `WINEDLLOVERRIDES` line is important.
- **`No such file or directory` with an incomplete path like `/files/bin/wine`:** run `source ~/.poe2-env` in this terminal first.
- **FPS drops:** go back to your hideout or to character selection. If it doesn't help, restart the game.
- **It stopped working after you changed the Proton version of the game:** repeat Step 2.
- **Anything else:** look at the log and copy it to an LLM together with the **[technical deep dive](https://github.com/Bakedpotato-99/poeoverlay2-linux-proton-install/blob/main/technical-deep-dive-poeoverlay.md)**:

```bash
grep -avE 'fixme|address_sorter|marshal_object|Fontconfig|err:ole' ~/poe2-overlay.log | tail -60 || echo "No log found"  # last log lines without the usual noise
```

---

## Delete the backup

If the game and the overlay both work, you can delete the backup from Step 3. This can't be undone.

```bash
rm -rf ~/poe2-pfx-backup && echo "OK: backup deleted"  # delete the backup copy of the prefix
```

---

## Uninstall the overlay

Close the game first. This removes the overlay, the saved paths and the log. The game is not affected.

```bash
source ~/.poe2-env  # load the saved paths
pkill -9 -f "[P]oE Overlay II"  # close the overlay
rm -rf "${POEPFX:?}/drive_c/users/steamuser/AppData/Roaming/PoE Overlay II Standalone" "${POEPFX:?}/drive_c/users/steamuser/AppData/Roaming/ow-electron"  # delete the app's settings and add-ons from the prefix
rm -rf ~/Games/PoEOverlay2 ~/.poe2-env ~/poe2-overlay.log ~/Downloads/poe2-overlay-setup.exe  # delete the app, the saved paths, the log and the download
[ -e ~/Games/PoEOverlay2 ] && echo "FAILED: the app folder is still there" || echo "OK: the overlay is removed"  # check the result
```

If you used the launcher, also follow the last section of the [launcher guide](https://github.com/Bakedpotato-99/poeoverlay2-linux-proton-install/blob/main/launcher-guide.md).

---

## References

_Repo contents: README.md (this guide), [launcher-guide.md](https://github.com/Bakedpotato-99/poeoverlay2-linux-proton-install/blob/main/launcher-guide.md) (my own setup), [launch_poe2_overlay.sh](https://github.com/Bakedpotato-99/poeoverlay2-linux-proton-install/blob/main/launch_poe2_overlay.sh) (the launcher script), [login-helper.sh](https://github.com/Bakedpotato-99/poeoverlay2-linux-proton-install/blob/main/login-helper.sh) (used once for the account login), [technical-deep-dive-poeoverlay.md](https://github.com/Bakedpotato-99/poeoverlay2-linux-proton-install/blob/main/technical-deep-dive-poeoverlay.md) (LLM reference doc)._

PoE Overlay II: https://www.poeoverlay.com/poe2

Exiled Exchange 2, an open-source PoE 2 price checker with an official Linux version: https://github.com/Kvan7/Exiled-Exchange-2

Hearthstone Deck Tracker guide this method comes from: https://github.com/Bakedpotato-99/Hearthstone-Deck-Tracker-linux-proton-install
