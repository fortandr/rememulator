#!/bin/zsh
# Rememulator. Copyright (C) 2026 Andrew Fort. GPL-3.0-or-later, with added terms: see COPYRIGHT.md.
# workdir.sh: prints the folder that captures, recordings and other working files go in. That is the path in
# work-path.local at the project's top level if there is one, else captures/ in the project.
root="${0:A:h:h:h}"
if [[ -s "$root/work-path.local" ]]; then print -r -- "$(<"$root/work-path.local")"; else print -r -- "$root/captures"; fi
