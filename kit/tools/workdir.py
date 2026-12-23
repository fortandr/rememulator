#!/usr/bin/env python3
# Rememulator. Copyright (C) 2026 Andrew Fort. GPL-3.0-or-later, with added terms: see COPYRIGHT.md.
"""workdir.py: prints the folder that captures, recordings and other working files go in. That is the path in
work-path.local in the engine folder if there is one, else captures/ there."""
import machine
print(machine.workdir())
