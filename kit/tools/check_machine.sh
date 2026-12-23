#!/bin/zsh
# Rememulator. Copyright (C) 2026 Andrew Fort. GPL-3.0-or-later, with added terms: see COPYRIGHT.md.
# check_machine.sh: says which of the programs the kit uses are on this machine, and at what version.
# Rust, Godot, Python with numpy, git and unzip are needed to run anything. Blender (models) and ffmpeg (clips and sound
# samples) are needed only when that work starts. Exit status 1 if a needed one is missing.
missing=0
# Rust is often installed without being put on the PATH: look where rustup and Homebrew leave it.
for d in "$HOME/.cargo/bin" /opt/homebrew/opt/rustup/bin /usr/local/opt/rustup/bin; do [[ -x "$d/cargo" ]] && path+=("$d"); done
have() { # name, needed (1/0), command that prints a version
  local v; v=$(eval "$3" 2>/dev/null | head -1)
  if [[ -n "$v" ]]; then print -r -- "found    $1: $v"
  elif [[ $2 == 1 ]]; then print -r -- "MISSING  $1 (needed): $4"; missing=1
  else print -r -- "missing  $1 (needed later): $4"; fi
}
have Rust 1 "cargo --version" "install rustup from https://rustup.rs, then: rustup default stable"
have Godot 1 "godot --version" "install Godot 4.8 or newer from https://godotengine.org and put 'godot' on the PATH"
v=$(godot --version 2>/dev/null | head -1)
if [[ "$v" == <->.<->* ]] && { (( ${v%%.*} < 4 )) || { (( ${v%%.*} == 4 )) && (( ${${v#*.}%%[.-]*} < 8 )) } }; then print -r -- "TOO OLD  Godot $v: the kit needs 4.8 or newer"; missing=1; fi
have Python 1 "python3 --version" "install Python 3"
have numpy 1 "python3 -c 'import numpy; print(numpy.__version__)'" "python3 -m pip install numpy (if it says externally managed: brew install numpy)"
have git 1 "git --version" "install git (on a Mac: xcode-select --install)"
have unzip 1 "unzip -v" "install unzip"
have Blender 0 "blender --version" "install Blender from https://www.blender.org and put 'blender' on the PATH"
have ffmpeg 0 "ffmpeg -version" "install ffmpeg (on a Mac: brew install ffmpeg)"
exit $missing
