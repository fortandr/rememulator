#!/bin/zsh
# Rememulator. Copyright (C) 2026 Andrew Fort. GPL-3.0-or-later, with added terms: see COPYRIGHT.md.
# prototype.sh <rom> [runner options]: plays any NES ROM with its pixel art stood out in 3D. F3 (or --blocks) shows
# plain blocks, one for each background tile and each sprite, where the game draws them. F1 switches to the original picture and back; F2 lays the original
# over the blocks. Arrow keys, Z (B), X (A), Enter (START) and Tab or Shift (SELECT) play, or a connected pad. Esc opens the menu. The ROM may be a .zip.
# The first run builds the prototype's part, which takes a few minutes.
kit="${0:A:h:h}"
[[ -n "$1" && -r "$1" ]] || { print -u2 "usage: prototype.sh <rom> [--script file] [--original]"; exit 1; }
rom="${1:A}"; shift
if [[ "${rom:l}" == *.zip ]]; then # a zipped ROM is unpacked to a temporary folder, never into the project
  tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
  unzip -q -o "$rom" -d "$tmp" || exit 1
  rom=("$tmp"/**/*.nes(N[1]))
  [[ -n "$rom" ]] || { print -u2 "No .nes file was found in that zip."; exit 1; }
fi
# Rust is often installed without being put on the PATH: look where rustup and Homebrew leave it.
for d in "$HOME/.cargo/bin" /opt/homebrew/opt/rustup/bin /usr/local/opt/rustup/bin; do [[ -x "$d/cargo" ]] && path+=("$d"); done
command -v cargo >/dev/null || { print -u2 "Rust's 'cargo' was not found. Run kit/tools/check_machine.sh to see what is missing."; exit 1; }
command -v godot >/dev/null || { print -u2 "'godot' was not found. Run kit/tools/check_machine.sh to see what is missing."; exit 1; }
print "Building the prototype's part (a few minutes the first time)..."
(cd "$kit/prototype/bridge" && cargo build --quiet) || { print -u2 "The build failed; the messages above say why."; exit 1; }
[[ -d "$kit/prototype/.godot" ]] || godot --headless --path "$kit/prototype" --import >/dev/null 2>&1
print "Opening the game window. F1 switches between the new view and the real game; Esc opens the menu."
# Recordings go in the project's working folder unless --work says otherwise.
(( ${@[(I)--work]} )) || set -- --work "$("$kit/tools/workdir.sh")" "$@"
godot --path "$kit/prototype" -- --rom "$rom" "$@"
