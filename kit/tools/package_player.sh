#!/bin/zsh
# Rememulator. Copyright (C) 2026 Andrew Fort. GPL-3.0-or-later, with added terms: see COPYRIGHT.md.
# package_player.sh <mac|windows>: build the player as a stand-alone app to hand to testers. It makes a folder and
# sends nothing anywhere. Output: <working folder>/player-<platform>/, and the same zipped beside it.
#
# Godot's export templates need not be installed: if <working folder>/godot-templates/templates.tpz exists (or
# $GODOT_TEMPLATES names a folder holding it) the one template needed is taken from it.
# windows needs, once, on this Mac:  rustup target add x86_64-pc-windows-gnu   and   brew install mingw-w64
# mac needs, once:  rustup target add x86_64-apple-darwin   (the app runs on Apple silicon and Intel Macs)
# The Windows build cannot be run here. Until someone has run it on Windows, say so to whoever gets it.
set -e
root="${0:A:h:h:h}"; cd "$root"
[[ "$1" == mac || "$1" == windows ]] || { echo "usage: package_player.sh <mac|windows>"; exit 1 }
export PATH="/opt/homebrew/opt/rustup/bin:$PATH"
work="$(kit/tools/workdir.sh)"; out="$work/player-$1"; tpl="${GODOT_TEMPLATES:-$work/godot-templates}"
# The libraries would otherwise hold this computer's folder names, and so the account name.
export RUSTFLAGS="--remap-path-prefix=$HOME=/build --remap-path-prefix=$root=/build/player"
rm -rf "$out"; mkdir -p "$out/templates"
name="$(sed -n 's/^config\/name="\(.*\)"$/\1/p' player/project.godot)"; [[ -n "$name" ]] || { echo "no config/name in player/project.godot"; exit 1 }

# 1. The player's library, release build.
if [[ $1 == windows ]]; then
  rustup target list --installed | grep -q x86_64-pc-windows-gnu || { echo "missing: rustup target add x86_64-pc-windows-gnu"; exit 1 }
  whence -p x86_64-w64-mingw32-gcc >/dev/null || { echo "missing: brew install mingw-w64"; exit 1 }
  (cd player/bridge && CARGO_TARGET_X86_64_PC_WINDOWS_GNU_LINKER=x86_64-w64-mingw32-gcc cargo build --release --target x86_64-pc-windows-gnu)
  # console.gdextension names the library where a build on Windows itself would leave it
  mkdir -p player/bridge/target/release; cp player/bridge/target/x86_64-pc-windows-gnu/release/player_bridge.dll player/bridge/target/release/
  x86_64-w64-mingw32-strip --strip-all player/bridge/target/release/player_bridge.dll # its symbols spell out the build folder, with _ for /
  preset="Windows Desktop"; template=windows_release_x86_64.exe; app="$out/$name.exe"
else
  rustup target list --installed | grep -q x86_64-apple-darwin || { echo "missing: rustup target add x86_64-apple-darwin"; exit 1 }
  (cd player/bridge && cargo build --release --target aarch64-apple-darwin --target x86_64-apple-darwin)
  # One library holding both, where console.gdextension looks. Made beside it and moved, so a half-made one is never there.
  lib=libplayer_bridge.dylib; t=player/bridge/target; mkdir -p $t/release
  lipo -create $t/aarch64-apple-darwin/release/$lib $t/x86_64-apple-darwin/release/$lib -output $t/release/$lib.new
  install_name_tool -id "@rpath/$lib" $t/release/$lib.new # else it is the folder it was built in
  codesign -f -s - $t/release/$lib.new 2>/dev/null; mv -f $t/release/$lib.new $t/release/$lib
  preset="macOS"; template=macos.zip; app="$out/$name.app"
fi

# 2. Which build this is, for the line on screen and the F9 report. Removed again afterwards.
stamp="$(git rev-parse --short HEAD)$([[ -n "$(git status --porcelain --untracked-files=no)" ]] && echo '+changes') $(date +%Y-%m-%d)"
cp player/export_presets.cfg "$out/presets.bak"
trap 'cp "$out/presets.bak" player/export_presets.cfg; rm -f player/build.txt' EXIT
print -r -- "$stamp" > player/build.txt

# 3. The template, if it is not installed: named in a copy of the presets that is put back at the end.
if [[ -f "$tpl/templates.tpz" ]]; then
  unzip -o -q -j "$tpl/templates.tpz" "templates/$template" -d "$out/templates"
  python3 - "$preset" "$out/templates/$template" <<'PY'
import sys
name, path = sys.argv[1:]; p = "player/export_presets.cfg"; lines = open(p).read().split("\n"); n = None
for i, l in enumerate(lines):
    if l.startswith("[preset.") and not l.endswith(".options]"): n = l[8:-1]; mine = False
    if l == 'name="%s"' % name: mine = True
    if n is not None and l == "[preset.%s.options]" % n and mine: lines.insert(i + 1, 'custom_template/release="%s"' % path); break
else: sys.exit("no preset named " + name)
open(p, "w").write("\n".join(lines))
PY
fi

# 4. Export. Godot must know the project's classes first.
godot --headless --path player --import >/dev/null 2>&1 || true
godot --headless --path player --export-release "$preset" "$app" 2>&1 | grep -vE "^$|Godot Engine|savepack|^\[" | tail -15
[[ -e "$app" ]] || { echo "export failed"; exit 1 }
cp "$out/presets.bak" player/export_presets.cfg; rm -f player/build.txt; trap - EXIT
rm -rf "$out/templates" "$out/presets.bak"

for f in "$out"/**/*(.N); do ! strings - "$f" | grep -q -F -e "$HOME/" -e "$root/" -e "${root//[^A-Za-z0-9]/_}" -e "${HOME//[^A-Za-z0-9]/_}" || { echo "$f holds this computer's folder names"; exit 1 }; done

# The terms go with every copy.
cp LICENSE COPYRIGHT.md THIRD-PARTY-NOTICES.txt "$out/"

# 5. What a tester reads first, and on Windows a way to start a pack without typing a command.
cat > "$out/READ ME.txt" <<TXT
$name, test build $stamp
Created by Andrew Fort, Lukantan Games. Free software under the GNU GPL, version 3 or later: see COPYRIGHT.md and LICENSE.
Source: https://github.com/fortandr/rememulator

You need your own ROM file of the game. None is included and none will be supplied.
Load only packs from people you trust: a pack is script that runs with your own rights.

Esc, or the left shoulder button, pauses the game and opens the menu: sound, picture, controls for each player, restart, main
menu, help. The game also pauses when you switch to another window.
Keys: arrows move, X is A, Z is B, Enter is START, Tab or Shift is SELECT. Controllers work too; with no pack loaded, a second
one is player two.
Opening the app shows a start screen: choose Play a ROM, or Play with a pack. Continue goes back to your last game.
To change games, open the menu (Esc) and choose Main menu. If the game runs slowly, choose Low graphics under Picture.
F11 is full screen.
A game that saves on its cartridge keeps its saves in the app's own folder.
F1, or the right shoulder button, switches between the original picture and the new view. If the new view looks wrong, F1 lets you keep playing.
F9 copies a fault report (this build, your graphics card and driver, any errors) and saves a picture.
Paste the report into your message whenever something looks wrong. It does not name you or your files.
The app also keeps a list of the buttons pressed in each session, on your computer only. F9 puts a copy beside the picture:
send both, and the fault can be played back.
TXT
if [[ $1 == windows ]]; then
  cat <<BAT | sed $'s/$/\r/' > "$out/Play a pack.bat"
@echo off
rem Drop a .pack.zip file onto this, or keep one in this folder and double-click.
set "PACK=%~1"
if "%PACK%"=="" for %%f in ("%~dp0*.pack.zip") do set "PACK=%%f"
if "%PACK%"=="" (start "" "%~dp0$name.exe") else (start "" "%~dp0$name.exe" -- --pack "%PACK%")
BAT
  sed -i '' "1a\\
\\
Extract the whole zip first (right-click it, Extract All). Opened from inside the zip, the app cannot find its files.
" "$out/READ ME.txt"
  echo "Windows warns about an app it does not know: choose More info, then Run anyway." >> "$out/READ ME.txt"
  echo "You can also drop a .pack.zip file onto \"Play a pack.bat\" to start it directly." >> "$out/READ ME.txt"
else
  echo "macOS blocks an app it does not know: open System Settings, Privacy & Security, and choose Open Anyway." >> "$out/READ ME.txt"
  echo "It runs on Apple silicon and Intel Macs." >> "$out/READ ME.txt"
fi
(cd "$work" && rm -f "player-$1.zip" && zip -q -r -y "player-$1.zip" "player-$1")
echo "made $out"; ls -la "$out"; du -sh "$work/player-$1.zip"
