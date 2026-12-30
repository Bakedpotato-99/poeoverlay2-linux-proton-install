#!/bin/bash
APP="$HOME/Games/PoEOverlay2"                 # app folder
LOG="$HOME/poe2-overlay.log"                  # log file
WORK="$HOME/Games/.poe2-overlay-update"       # temporary folder for updates
FEED_URL="https://electron-updates.overwolf.com/electron-updates/electron/kgdolpbpfckffokojingdppngfhhkonkanmgfgoj/latest.yml"  # update server

CRASHES="$HOME/poe2-overlay-crashes"          # folder with crash history and crash logs
PIDFILE="$HOME/.poe2-overlay-watch.pid"       # process number of the crash monitor
EXE="PoE Overlay II Standalone.exe"           # program to start
CHECK=${CHECK:-5}                             # check the overlay every 5 seconds
FREEZE=${FREEZE:-150}                         # no sign of life for 150 seconds = frozen
MAX=3                                         # give up after 3 crashes...
WINDOW=600                                    # ...within 600 seconds
MEM_LIMIT=${MEM_LIMIT:-10000}                  # restart the overlay if it uses more than this many MB of RAM + swap
MEMLOG="$CRASHES/memory.txt"                  # memory use, one line per minute

say() { echo "$1"; notify-send "PoE Overlay II" "$1" 2>/dev/null; }  # show a desktop message

stop_all() {                                  # stop the crash monitor first, then the overlay
  W=$(cat "$PIDFILE" 2>/dev/null); rm -f "$PIDFILE"
  [ -n "$W" ] && tr '\0' ' ' < "/proc/$W/cmdline" 2>/dev/null | grep -q 'launch_poe2_overlay.sh --watch' && kill "$W"
  pkill -f "[P]oE Overlay II" || return 0     # ask it to close; nothing more to do if it isn't running
  for _ in 1 2 3 4 5; do pgrep -f "[P]oE Overlay II" >/dev/null || return 0; sleep 1; done  # wait up to 5 seconds
  pkill -9 -f "[P]oE Overlay II"              # force it if it's stuck
  return 0
}

overlay_memory() {                            # RAM + swap used by all overlay processes together, in MB
  for P in $(pgrep -f "[P]oE Overlay II"); do cat "/proc/$P/status" 2>/dev/null; done | awk '/^(RssAnon|VmSwap):/ {s += $2} END {print int(s / 1024)}'
}

protect_game() {                              # if the PC runs out of RAM, Linux closes the overlay first, not the game
  for P in $(pgrep -f "[P]oE Overlay II"); do { echo 500 > "/proc/$P/oom_score_adj"; } 2>/dev/null; done
}

log_memory() {                                # write one line to the memory log, keep the newest 3000 lines
  FREE=$(awk '/^MemAvailable:/ {print int($2 / 1024)}' /proc/meminfo)
  echo "$(date '+%Y-%m-%d %H:%M:%S') | overlay $MEM MB | free RAM $FREE MB | running $((($(date +%s) - STARTED) / 60)) min" >> "$MEMLOG"
  [ "$(wc -l < "$MEMLOG")" -gt 3500 ] && { tail -n 3000 "$MEMLOG" > "$MEMLOG.tmp" && mv -f "$MEMLOG.tmp" "$MEMLOG"; }
}

start_overlay() {                             # start the overlay and remember its process number
  [ -f "$LOG" ] && mv -f "$LOG" "$LOG.old"    # keep the log of the previous start
  "$PROTON_DIR/files/bin/wine" "$EXE" --no-sandbox > "$LOG" 2>&1 &
  PID=$!; STARTED=$(date +%s)
}

watch_overlay() {                             # crash monitor: runs in the background while the overlay is open
  echo $$ > "$PIDFILE"; mkdir -p "$CRASHES"
  source "$HOME/.poe2-env"                    # load the saved paths and the sync setting
  export WINEPREFIX="$POEPFX"                 # use PoE 2's own prefix
  export WINEDLLOVERRIDES="d3d11,d3d10core,d3d9,dxgi=n,b"  # draw through DXVK, as Proton games do
  export DXVK_LOG_PATH=none                   # don't create extra log files
  cd "$APP" || exit 1                         # go to the app folder
  TIMES=()                                    # times of recent crashes
  while true; do
    start_overlay; LAST=0; QUIET=0; REASON=""; PEAK=0; HIGH=0; NEXTLOG=0
    while kill -0 "$PID" 2>/dev/null; do      # repeat while the overlay is running
      sleep "$CHECK"
      NOW=$(grep -ac '(main) >' "$LOG")       # the app writes at least one such line every minute
      if [ "$NOW" != "$LAST" ]; then LAST=$NOW; QUIET=0; else QUIET=$((QUIET + CHECK)); fi
      if [ "$NOW" -gt 0 ] && [ "$QUIET" -ge "$FREEZE" ]; then REASON="frozen"; break; fi
      protect_game; MEM=$(overlay_memory); [ "$MEM" -gt "$PEAK" ] && PEAK=$MEM  # measure memory, remember the highest value
      [ "$(date +%s)" -ge "$NEXTLOG" ] && { log_memory; NEXTLOG=$(($(date +%s) + 60)); }  # write it down once a minute
      if [ "$MEM" -gt "$MEM_LIMIT" ]; then HIGH=$((HIGH + 1)); else HIGH=0; fi
      if [ "$HIGH" -ge 3 ]; then log_memory; REASON="used too much memory ($MEM MB)"; break; fi  # over the limit 3 checks in a row
    done
    if [ -z "$REASON" ]; then                 # it ended by itself: find out how
      wait "$PID"; CODE=$?
      if [ "$CODE" = 137 ] && journalctl -k --since "@$STARTED" --no-pager 2>/dev/null | grep "Killed process $PID " >/dev/null; then
        REASON="closed by Linux, PC out of RAM"  # Linux closed it to free memory: count it as a crash
      else
        case $CODE in 0|130|137|143) rm -f "$PIDFILE"; exit 0;; esac  # closed normally or stopped by you: not a crash
        REASON="crashed (code $CODE)"
      fi
    fi
    pkill -9 -f "[P]oE Overlay II"; wait "$PID" 2>/dev/null  # remove everything that is left of it
    T=$(date +%s); STAMP=$(date '+%Y-%m-%d %H:%M:%S'); FILE="$CRASHES/$(date '+%Y-%m-%d_%H-%M-%S').log"
    cp "$LOG" "$FILE"; ls -1t "$CRASHES"/20*.log | tail -n +21 | xargs -r -d '\n' rm -f  # save the log, keep the newest 20
    REND=$(grep -aoE '"detectedRenderer":"[^"]*"' "$LOG" | tail -1 | cut -d'"' -f4)  # Vulkan or DirectX 12
    TIMES+=("$T"); RECENT=0; for X in "${TIMES[@]}"; do [ $((T - X)) -le "$WINDOW" ] && RECENT=$((RECENT + 1)); done
    if ! pgrep -f 'PathOfExile.*[.]exe' >/dev/null; then NEXT="not restarted, game closed"
    elif [ "$RECENT" -ge "$MAX" ]; then NEXT="not restarted, too many crashes"
    else NEXT="restarted"; fi
    echo "$STAMP | $REASON | ran $(((T - STARTED) / 60)) min | peak $PEAK MB | v$(cat version.txt 2>/dev/null) | ${REND:-no game} | $NEXT" >> "$CRASHES/history.txt"
    say "Overlay $REASON, $NEXT"
    [ "$NEXT" = "restarted" ] || { rm -f "$PIDFILE"; exit 1; }
    sleep 3
  done
}

check_version() {                             # compare the installed version with the latest one
  FEED=$(curl -fsS --max-time 10 "$FEED_URL") # ask for the latest version, wait 10 seconds at most
  NEW=$(echo "$FEED" | grep -m1 '^version:' | cut -d' ' -f2 | tr -d "\"'\r")  # latest version
  CUR=$(cat "$APP/version.txt" 2>/dev/null)   # installed version
}

update() {                                    # download, verify and unpack version $NEW
  URL=$(echo "$FEED" | grep -m1 'url:' | sed 's/.*url: *//' | tr -d "\"'\r")           # download link
  SUM=$(echo "$FEED" | grep -m1 'sha512:' | sed 's/.*sha512: *//' | tr -d "\"'\r")     # expected checksum
  case "$URL" in https://*.overwolf.com/*) ;; *) echo "Unexpected download address"; return 1;; esac  # accept only Overwolf's own server
  rm -rf "$WORK"; mkdir -p "$WORK/app" || return 1                                     # start with an empty work folder
  echo "[1/5] Downloading"
  curl -fL --progress-bar -o "$WORK/setup.exe" "$URL" || return 1                      # download the full setup
  echo "[2/5] Checking the download"
  [ "$(openssl dgst -sha512 -binary "$WORK/setup.exe" | base64 -w0)" = "$SUM" ] || { echo "The download is damaged"; return 1; }  # stop if the file is damaged
  echo "[3/5] Unpacking"
  7z x -y -bso0 -bsp1 -o"$WORK/setup" "$WORK/setup.exe" || return 1                    # unpack the setup
  7z x -y -bso0 -bsp1 -o"$WORK/app" "$WORK/setup/\$PLUGINSDIR/app-64.7z" || return 1   # unpack the app
  [ -f "$WORK/app/$EXE" ] || return 1                                                  # make sure the app is there
  echo "[4/5] Backing up the current version"
  rm -rf "$APP-old"; cp -a "$APP" "$APP-old" || return 1                               # keep the current version as a backup
  echo "[5/5] Installing"
  cp -a "$WORK/app/." "$APP/" || return 1                                              # put the new files in place
  echo "$NEW" > "$APP/version.txt"                                                     # remember the installed version
}

has_window() {                                # is the overlay's window open?
  for W in $(xprop -root _NET_CLIENT_LIST 2>/dev/null | grep -oE '0x[0-9a-f]+'); do
    xprop -id "$W" WM_CLASS _NET_WM_NAME 2>/dev/null | tr '\n' ' ' | grep -q 'steam_proton.*PoE Overlay' && return 0
  done
  return 1
}

wait_for_window() {                           # show progress until the window opens, 60 seconds at most
  for S in $(seq 1 60); do
    printf '\rLoading PoE Overlay II... %s s ' "$S"
    sleep 1
    has_window && { echo; echo "Ready."; sleep 1; return 0; }
    [ "$S" -gt 3 ] && ! pgrep -f "[P]oE Overlay II" >/dev/null && [ ! -f "$PIDFILE" ] && { echo; echo "The overlay closed while loading. Log: $LOG"; sleep 5; return 1; }
  done
  echo; echo "Still loading in the background."; sleep 3
}

case "$1" in
  --watch) watch_overlay; exit;;              # used internally
  stop) stop_all; exit;;                      # close the overlay and the crash monitor
  memory) [ -f "$MEMLOG" ] && tail -n 30 "$MEMLOG" || echo "No memory records yet"; exit;;  # show the last 30 memory records
  crashes) cat "$CRASHES/history.txt" 2>/dev/null || echo "No crashes recorded"; exit;;  # show the crash history
esac

if [ "$1" != "--console" ] && [ ! -t 1 ] && command -v gnome-terminal >/dev/null; then  # started from the icon
  exec gnome-terminal --title="PoE Overlay launcher" --geometry=70x12 -- "$APP/launch_poe2_overlay.sh" --console  # continue in a console window
fi

exec 9>"$HOME/.poe2-overlay.lock"             # lock file
flock -n 9 || { say "Already starting, please wait"; sleep 2; exit 0; }  # ignore a second click while starting or updating

echo "PoE Overlay II"; echo
pgrep -f "[P]oE Overlay II" >/dev/null && echo "Closing the old copy..."
stop_all                                      # close an old copy first, if there is one

echo "Checking for updates..."
check_version
if [ -z "$NEW" ]; then echo "Could not check, starting version ${CUR:-unknown}."
elif [ "$NEW" = "$CUR" ]; then echo "Version $CUR is up to date."
else                                          # the versions differ: update
  echo "Updating ${CUR:-unknown version} to $NEW"
  if update; then say "Updated to $NEW"
  else say "Update failed, starting the current version"; [ -t 0 ] && read -t 30 -rp "Press Enter to continue (or wait 30 seconds). "; fi
  rm -rf "$WORK"                              # delete the temporary files
fi

setsid "$APP/launch_poe2_overlay.sh" --watch </dev/null >/dev/null 2>&1 9>&- &  # start the overlay with the crash monitor, detached
disown                                        # let it keep running after this script ends
wait_for_window                               # keep the console open until the overlay appears
