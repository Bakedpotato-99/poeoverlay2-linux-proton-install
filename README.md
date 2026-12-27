# PoE Overlay II on Linux (Path of Exile 2, Steam Proton)
 
POE Overlay 2 officially does not support Linux. I was able to make poeoverlay work on Linux Mint 22.3 – Cinnamon 64-bit (X11) with Path of Exile 2 running via Steam Proton. 
 
If you are running different distro, please copy **[technical deep dive](https://github.com/Bakedpotato-99/poeoverlay2-linux-proton-install/blob/main/technical-deep-dive-poeoverlay.md)** to LLM of your choice to tailor setup to your system.
 
Overlay fully works. Hotkeys, market, price check, login (with extra steps explained in Step 8).
I saw no FPS drops or mouse problems.
 
The Overwolf client is **not** needed and is not installed. No Windows machine is needed either.
 
**Important:**
 
This setup was tested on one Linux Mint PC with an NVIDIA card, PoE Overlay II Standalone 1.84.0 and Proton Experimental, in December 2026.
 
The developer of PoE Overlay II supports Windows only, so don't send them Linux bug reports. This guide is unofficial and is not connected to PoE Overlay, Overwolf or Grinding Gear Games. Use it at your own risk.
 
Start the game first, then the overlay.
 
The app window stays **white for about 10 seconds** when it starts. This is normal.
 
Copy only the commands from the code blocks.
 
LLM Disclaimer. All the steps were done by me personally. Claude Opus 5.6 was used to troubleshoot, structure the guide and write the technical deep dive.
 
_Repo contents: README.md (this guide), technical-deep-dive-poeoverlay.md (LLM reference doc). All commands are meant to be copy-pasted manually._
 
---
 
## Step 1. Prepare
 
You need Steam installed as a normal package (not Flatpak) and Path of Exile 2 working through Proton.
 
In the game's graphics settings, set the window mode to **Windowed Fullscreen**.
 
7zip is needed to complete all the steps. Install if it is not installed:
 
```bash
sudo apt install p7zip-full icoutils curl openssl  # unpacking tool, icon tools, downloader, checksum tool
```
 
---
 
## Step 2. Find the game's Wine prefix
 
Start **Path of Exile 2** via Steam. Then run the commands below in one terminal. They find where the game's prefix and Proton live.
 
```bash
PID=$(for p in $(pgrep -f 'PathOfExile.*[.]exe'); do readlink -f /proc/$p/exe | grep -q '/files/' && echo $p; done | tail -1)  # find the process ID of the running game
export POEPFX=$(tr '\0' '\n' < /proc/$PID/environ | grep -m1 '^WINEPREFIX=' | cut -d= -f2- | sed 's|/$||')  # read the game's Wine prefix path
export PROTON_DIR=$(readlink -f /proc/$PID/exe | sed 's|/files/.*||')  # work out which Proton version runs the game
echo "$POEPFX"  # print the prefix path so you can check it
echo "$PROTON_DIR"  # print the Proton path so you can check it
```
 
The first path should end with `compatdata/2694490/pfx`. If a line is empty, don't continue: make sure the game is running and try again.
 
If both paths are there, save them. The second command also saves the game's thread-sync setting, so the overlay runs in the same mode as the game.
 
```bash
printf 'export POEPFX=%q\nexport PROTON_DIR=%q\n' "$POEPFX" "$PROTON_DIR" > ~/.poe2-env  # save both paths for later use
tr '\0' '\n' < /proc/$PID/environ | grep -E '^WINE[A-Z]*SYNC=' | sed 's/^/export /' >> ~/.poe2-env  # save the game's thread-sync setting
cat ~/.poe2-env  # show what was saved
```
 
After that, **close the game**.
 
---
 
## Step 3. Back up the prefix
 
This copies the whole prefix (about 1.4 GB for me), so you can go back if something breaks.
 
```bash
source ~/.poe2-env  # load the paths saved in Step 2
pgrep -af "[.]exe"  # list running Windows programs; must print nothing before you continue
```
 
```bash
[ -e ~/poe2-pfx-backup ] && echo "Backup already exists" || cp -a "$POEPFX" ~/poe2-pfx-backup  # copy the prefix once
du -sh ~/poe2-pfx-backup  # show the size of the backup
```
 
---
 
## Step 4. Download and unpack the overlay
 
The installer from the website is only a small downloader. These commands skip it, take the full app from the same update server and unpack it. The app is **not** installed into POE2 folder.
 
Run the blocks one by one **in the same terminal**:
 
```bash
APPID=kgdolpbpfckffokojingdppngfhhkonkanmgfgoj  # ID of PoE Overlay II Standalone
FEED=$(curl -fsS "https://electron-updates.overwolf.com/electron-updates/electron/$APPID/latest.yml")  # ask the update server for the latest version
URL=$(echo "$FEED" | grep -m1 'url:' | sed 's/.*url: *//' | tr -d '\r')  # download link
SUM=$(echo "$FEED" | grep -m1 'sha512:' | sed 's/.*sha512: *//' | tr -d '\r')  # expected checksum
echo "$FEED" | grep '^version:'; echo "$URL"  # show the version and the link
```
 
```bash
curl -fL -o ~/Downloads/poe2-overlay-setup.exe "$URL"  # download the app (about 136 MB)
[ "$(openssl dgst -sha512 -binary ~/Downloads/poe2-overlay-setup.exe | base64 -w0)" = "$SUM" ] && echo OK || echo MISMATCH  # verify the download
```
 
Continue only if it says `OK`.
 
```bash
mkdir -p ~/Games/PoEOverlay2  # create the app folder
7z x -y -o/tmp/poe2-overlay ~/Downloads/poe2-overlay-setup.exe | tail -5  # unpack the setup file
7z x -y -o"$HOME/Games/PoEOverlay2" '/tmp/poe2-overlay/$PLUGINSDIR/app-64.7z' | tail -5  # unpack the app itself
ls ~/Games/PoEOverlay2/*.exe  # should show "PoE Overlay II Standalone.exe"
```
 
---
 
## Step 5. Create a launcher
 
Run this as a single command (copy the whole block):
 
```bash
cat > ~/Games/PoEOverlay2/launch_poe2_overlay.sh <<'EOF'
#!/bin/bash
source "$HOME/.poe2-env"                      # load the saved paths and the sync setting
export WINEPREFIX="$POEPFX"                   # use PoE 2's own prefix
cd "$HOME/Games/PoEOverlay2" || exit 1        # go to the app folder
pkill -f "[P]oE Overlay II" && sleep 5        # close an old copy first, if there is one
setsid "$PROTON_DIR/files/bin/wine" "PoE Overlay II Standalone.exe" --no-sandbox > "$HOME/poe2-overlay.log" 2>&1 &  # start detached and write a log
disown                                        # let it keep running after this script ends
EOF
chmod +x ~/Games/PoEOverlay2/launch_poe2_overlay.sh  # make the launcher executable
```
 
---
 
## Step 6 (Optional). Create a desktop icon
 
Take the real icon out of the app:
 
```bash
cd ~/Games/PoEOverlay2 && mkdir -p icons  # folder for the extracted icons
wrestool -x -t 14 -o icons/ "PoE Overlay II Standalone.exe"  # take the icon out of the app
icotool -x -o icons/ icons/*.ico  # convert it to PNG images
cp "$(ls -S icons/*.png | head -1)" icon.png  # keep the largest one
```
 
Create the shortcut in the menu and on the desktop (copy the whole block):
 
```bash
cat > ~/.local/share/applications/poe2-overlay.desktop <<EOF
[Desktop Entry]
Type=Application
Name=PoE Overlay II
Exec="$HOME/Games/PoEOverlay2/launch_poe2_overlay.sh"
Icon=$HOME/Games/PoEOverlay2/icon.png
Terminal=false
Categories=Game;
EOF
cp ~/.local/share/applications/poe2-overlay.desktop "$(xdg-user-dir DESKTOP)/"  # copy it to the desktop
chmod +x "$(xdg-user-dir DESKTOP)/poe2-overlay.desktop"  # allow it to start by double-click
```
 
---
 
## Step 7. First start
 
1. Start **Path of Exile 2** and load a character into town or your hideout.
2. Double-click the **PoE Overlay II** icon, or run `~/Games/PoEOverlay2/launch_poe2_overlay.sh` in a terminal if you skipped Step 6. Wait until the white window loads.
3. Hover over an item and press the **Evaluate** hotkey (**Alt + E**), or hold **Shift + Alt** and click the item to open market overlay.
 
### Delete the backup
 
If the game and the overlay both work, you can delete the backup from Step 3 to free up space. This can't be undone.
 
```bash
rm -rf ~/poe2-pfx-backup  # delete the backup copy of the prefix
```
 
---
 
## Step 8 (optional). Connect your Path of Exile account
 
Price checks work without this. The login button in the app does not open the browser on Linux. The fix is to catch the login link and open it yourself.
 
Create a small temporary replacement for `xdg-open`, the program Wine uses to open links. It only saves the link to a file, and only the overlay will use it (copy the whole block):
 
```bash
mkdir -p ~/Games/PoEOverlay2/bin  # folder for the replacement
cat > ~/Games/PoEOverlay2/bin/xdg-open <<'EOF'
#!/bin/bash
echo "$1" > "$HOME/poe2-login-url.txt"  # save the link the app wants to open
EOF
chmod +x ~/Games/PoEOverlay2/bin/xdg-open  # allow it to run
PATH="$HOME/Games/PoEOverlay2/bin:$PATH" ~/Games/PoEOverlay2/launch_poe2_overlay.sh  # restart the overlay so that it uses the replacement
```
 
In the app, start connecting your Path of Exile account. When the window says to authorize on the website, leave it open and run:
 
```bash
cut -d'?' -f1 ~/poe2-login-url.txt  # must show https://www.pathofexile.com/oauth/authorize
```
 
```bash
xdg-open "$(cat ~/poe2-login-url.txt)"  # open the login link in your normal browser
```
 
Sign in, press **Authorize** and go back to the app. It should say that you are connected.
 
**Never share the full link**, it belongs to your login. Clean up when you are done:
 
```bash
rm -r ~/poe2-login-url.txt ~/Games/PoEOverlay2/bin  # delete the saved link and the replacement
```
 
---
 
## Updating
 
I have not tested the app's own updater yet. It may put a second copy inside the prefix, while the icon keeps opening the old one. The manual way is to close the overlay and repeat **Step 4**.
 
---
 
## Problems
 
- **White window:** wait at least 10–15 seconds. If it stays white, start it from the icon again. If that doesn't help, restart the game too.
- **`No such file or directory` with an incomplete path like `/files/bin/wine`:** the saved paths are not loaded in this terminal. Run `source ~/.poe2-env`.
- **Overlay stopped working after you changed the Proton version of the game:** repeat Step 2.
- **Anything else:** check the log:
 
```bash
grep -avE 'fixme|address_sorter' ~/poe2-overlay.log | tail -60  # last log lines without the usual noise
```
 
---
 
## Uninstall the overlay
 
This removes the overlay only. The game is not affected.
 
```bash
pkill -f "[P]oE Overlay II"  # close the overlay
rm -rf ~/Games/PoEOverlay2 ~/.poe2-env ~/poe2-overlay.log  # delete the app, the saved paths and the log
rm -f ~/.local/share/applications/poe2-overlay.desktop "$(xdg-user-dir DESKTOP)/poe2-overlay.desktop"  # delete the shortcuts, if you made them
```
 
The app's settings stay in the game's prefix, in `drive_c/users/steamuser/AppData/Roaming`. If you kept the backup from Step 3, it is still in `~/poe2-pfx-backup`.
 
---
 
## References
 
PoE Overlay II: https://www.poeoverlay.com/poe2
 
Hearthstone Deck Tracker guide this method comes from: https://github.com/Bakedpotato-99/Hearthstone-Deck-Tracker-linux-proton-install
