# My setup: launcher for PoE Overlay II on Linux

This is the launcher script I use myself. It is for people who read the **[main guide](https://github.com/Bakedpotato-99/poeoverlay2-linux-proton-install/blob/main/README.md)**, know about the problems, and still want to use the overlay every day.

**It does not fix the memory use or the FPS drops.** It watches the overlay and restarts it before it takes all your memory. Use it at your own risk. It is tested on one Linux Mint PC with 32 GB of RAM.

**What it does:**

- starts the overlay from an icon and shows a small console while it loads
- checks for a new version at every start and installs it
- restarts the overlay if it crashes or freezes, and shows a notification
- restarts the overlay if it uses more than 10 GB of memory
- asks Linux to close the overlay before the game if the PC runs out of memory
- keeps a history of crashes and memory use

The script: **[launch_poe2_overlay.sh](https://github.com/Bakedpotato-99/poeoverlay2-linux-proton-install/blob/main/launch_poe2_overlay.sh)**. Please read it before you run it. Every important line has a comment.

---

## Step 1. Do the basic install

Follow **Steps 1–5 of the [main guide](https://github.com/Bakedpotato-99/poeoverlay2-linux-proton-install/blob/main/README.md)** first and make sure the overlay works. Then close the overlay.

Install the extra tools (many distros already have them):

```bash
sudo apt install icoutils libnotify-bin x11-utils gnome-terminal  # icon tools, notifications, window detection, console window
```

---

## Step 2. Download the launcher

```bash
curl -fL -o ~/Games/PoEOverlay2/launch_poe2_overlay.sh https://raw.githubusercontent.com/Bakedpotato-99/poeoverlay2-linux-proton-install/main/launch_poe2_overlay.sh && chmod +x ~/Games/PoEOverlay2/launch_poe2_overlay.sh && echo "OK: launcher installed" || echo "FAILED: launcher not installed"  # download the script and allow it to run
```

---

## Step 3. Set the memory limit

The limit is 10 GB, because 6 GB closed the overlay during normal use on my PC. If you have less than 32 GB of RAM, use a lower number. This example sets 7 GB:

```bash
sed -i 's/MEM_LIMIT:-[0-9]*/MEM_LIMIT:-7000/' ~/Games/PoEOverlay2/launch_poe2_overlay.sh  # change the limit, the number is in MB
grep -m1 'MEM_LIMIT:-' ~/Games/PoEOverlay2/launch_poe2_overlay.sh  # show the new limit
```

With a very low limit the overlay will restart all the time.

---

## Step 4. Create an icon

Take the real icon out of the app:

```bash
cd ~/Games/PoEOverlay2 && mkdir -p icons  # folder for the extracted icons
wrestool -x -t 14 -o icons/ "PoE Overlay II Standalone.exe"  # take the icon out of the app
icotool -x -o icons/ icons/*.ico  # convert it to PNG images
cp "$(ls -S icons/*.png | head -1)" icon.png && echo "OK: icon created" || echo "FAILED: no icon, the shortcut will still work"  # keep the largest one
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
cp ~/.local/share/applications/poe2-overlay.desktop "$(xdg-user-dir DESKTOP)/" && chmod +x "$(xdg-user-dir DESKTOP)/poe2-overlay.desktop" && echo "OK: shortcuts created" || echo "FAILED: could not create the desktop shortcut"  # copy it to the desktop and allow double-click
```

---

## Step 5. Use it

Start **Path of Exile 2** first, load a character, then click the **PoE Overlay II** icon. A small console shows the progress and closes when the overlay's window opens. The window can stay white for a few more seconds.

If the overlay is already open, clicking the icon closes the old copy and starts a new one.

| Command | What it does |
|---|---|
| `~/Games/PoEOverlay2/launch_poe2_overlay.sh stop` | closes the overlay and the crash monitor (prints nothing) |
| `~/Games/PoEOverlay2/launch_poe2_overlay.sh crashes` | shows all crashes and restarts |
| `~/Games/PoEOverlay2/launch_poe2_overlay.sh memory` | shows the memory use of the last 30 minutes |

**Good to know:**

- A freeze is detected after about 2.5 minutes. If only the window is white but the app still runs, the launcher doesn't notice it. Click the icon to restart it.
- After 3 crashes in 10 minutes it stops restarting.
- It doesn't restart the overlay when the game is closed.
- If you close the overlay yourself, it stays closed.
- Logs of the last 20 crashes are in `~/poe2-overlay-crashes`.
- The previous version of the app is kept in `~/Games/PoEOverlay2-old`.

**To lower the risk of running out of memory:** close the browser while you play, make the replay buffer of your recorder shorter, and add more swap if your PC has only a little.

---

## Connect your Path of Exile account (optional)

Price checks work without this. The login button in the app doesn't open the browser on Linux. The small **[login-helper.sh](https://github.com/Bakedpotato-99/poeoverlay2-linux-proton-install/blob/main/login-helper.sh)** catches the login link, so you can open it yourself. Only the overlay uses it.

Download the helper and restart the overlay with it:

```bash
mkdir -p ~/Games/PoEOverlay2/bin  # folder for the helper
curl -fL -o ~/Games/PoEOverlay2/bin/xdg-open https://raw.githubusercontent.com/Bakedpotato-99/poeoverlay2-linux-proton-install/main/login-helper.sh && chmod +x ~/Games/PoEOverlay2/bin/xdg-open && echo "OK: helper installed" || echo "FAILED: helper not installed"  # download the helper
PATH="$HOME/Games/PoEOverlay2/bin:$PATH" ~/Games/PoEOverlay2/launch_poe2_overlay.sh  # restart the overlay so that it uses the helper
```

In the app, start connecting your Path of Exile account. When the window says to authorize on the website, leave it open and run:

```bash
cut -d'?' -f1 ~/poe2-login-url.txt  # must show https://www.pathofexile.com/oauth/authorize
```

If it shows exactly that address, open the link:

```bash
xdg-open "$(cat ~/poe2-login-url.txt)"  # open the login link in your normal browser
```

Sign in, press **Authorize** and go back to the app. It should say that you are connected.

**Never share the full link**, it belongs to your login. Clean up when you are done:

```bash
rm -rf ~/poe2-login-url.txt ~/Games/PoEOverlay2/bin && echo "OK: helper and link deleted"  # delete the saved link and the helper
```

---

## Remove the launcher

```bash
~/Games/PoEOverlay2/launch_poe2_overlay.sh stop  # close the overlay and the crash monitor
rm -f ~/Games/PoEOverlay2/launch_poe2_overlay.sh ~/.local/share/applications/poe2-overlay.desktop "$(xdg-user-dir DESKTOP)/poe2-overlay.desktop"  # delete the launcher and the shortcuts
rm -rf ~/poe2-overlay-crashes ~/Games/PoEOverlay2-old ~/.poe2-overlay.lock ~/.poe2-overlay-watch.pid ~/poe2-overlay.log.old  # delete its history, the old app version and its small files
[ -e ~/Games/PoEOverlay2/launch_poe2_overlay.sh ] && echo "FAILED: the launcher is still there" || echo "OK: launcher removed"  # check the result
```

The overlay itself stays installed. To remove it too, follow the uninstall section of the [main guide](https://github.com/Bakedpotato-99/poeoverlay2-linux-proton-install/blob/main/README.md).
