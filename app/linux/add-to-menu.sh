#!/bin/sh
# Adds Kabinett to the menu of the desktop. Run it again if you move the folder.
set -eu
folder=$(cd "$(dirname "$0")" && pwd)
menu=${XDG_DATA_HOME:-$HOME/.local/share}/applications
mkdir -p "$menu"
cat > "$menu/io.github.stivengjekaj.kabinett.desktop" <<TEXT
[Desktop Entry]
Type=Application
Name=Kabinett
Comment=A manager for your collections
Exec="$folder/kabinett"
Icon=$folder/data/kabinett.png
Categories=Utility;
TEXT
echo "Kabinett is in the menu."
