#!/usr/bin/env python3
# Rememulator. Copyright (C) 2026 Andrew Fort. GPL-3.0-or-later, with added terms: see COPYRIGHT.md.
"""prototype.py <rom> [runner options]: plays any NES ROM with its pixel art stood out in 3D. F3 (or --blocks) shows plain
blocks, one for each background tile and each sprite, where the game draws them. F1 switches to the original picture and back;
F2 lays the original over the blocks. Arrow keys, Z (B), X (A), Enter (START) and Tab or Shift (SELECT) play, or a connected pad.
Esc opens the menu. The ROM may be a .zip. --headless opens no window (for --script).
The first run builds the prototype's part, which takes a few minutes."""
import os, subprocess, sys, tempfile, zipfile
import machine
from machine import KIT

def unpacked(rom, folder):
    """A zipped ROM is unpacked to a temporary folder, never into the project."""
    with zipfile.ZipFile(rom) as z:
        inside = sorted(n for n in z.namelist() if n.lower().endswith('.nes') and not n.startswith('__MACOSX/') and not os.path.basename(n).startswith('._'))
        if not inside: sys.exit('No .nes file was found in that zip.')
        return z.extract(inside[0], folder)

def main(args):
    if not args or not os.path.isfile(args[0]): sys.exit('usage: prototype.py <rom> [--script file] [--original]')
    rom, args = os.path.abspath(args[0]), args[1:]
    engine = ['--headless'] if '--headless' in args else []; args = [a for a in args if a != '--headless']
    cargo, godot = machine.need('cargo'), machine.need('godot'); proto = KIT / 'prototype'
    machine.link(proto / 'kit', KIT / 'godot')
    with tempfile.TemporaryDirectory() as tmp:
        if rom.lower().endswith('.zip'): rom = unpacked(rom, tmp)
        print("Building the prototype's part (a few minutes the first time)...", flush=True)
        machine.build(proto / 'bridge')
        if not (proto / '.godot').is_dir(): machine.import_project(proto)
        if not engine: print('Opening the game window. F1 switches between the new view and the real game; Esc opens the menu.', flush=True)
        if '--work' not in args: args = ['--work', str(machine.workdir()), *args]
        return subprocess.run([godot, *engine, '--path', str(proto), '--', '--rom', rom, *args]).returncode
if __name__ == '__main__': sys.exit(main(sys.argv[1:]))
