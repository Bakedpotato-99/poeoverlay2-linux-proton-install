#!/bin/bash
# Stand-in for xdg-open, the program Wine uses to open links.
# It does not open anything. It only saves the login link of PoE Overlay II to a file.
# How to use it, see "Connect your Path of Exile account" here:
# https://github.com/Bakedpotato-99/poeoverlay2-linux-proton-install/blob/main/launcher-guide.md
umask 077                                 # only your user can read the file
echo "$1" > "$HOME/poe2-login-url.txt"    # save the link the app wants to open
