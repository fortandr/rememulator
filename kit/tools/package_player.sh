#!/bin/sh
# Rememulator. Copyright (C) 2026 Andrew Fort. GPL-3.0-or-later, with added terms: see COPYRIGHT.md.
# The old name of package_player.py, kept for older notes. The tools are in Python now, the same on every system.
exec python3 "$(dirname "$0")/package_player.py" "$@"
