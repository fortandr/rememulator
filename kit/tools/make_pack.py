#!/usr/bin/env python3
# Rememulator. Copyright (C) 2026 Andrew Fort. GPL-3.0-or-later, with added terms: see COPYRIGHT.md.
"""make_pack.py <pack folder> [<more folders>...] <out.zip>: builds the one file a pack is shared as.

The pack folder is the pack's Godot project, opened or imported by Godot at least once. Everything in it goes in
except what belongs to the player or to the maker's own machine: the kit, the console, the project's settings, its
tests, Git's files, the ROM's path, and the maker's own papers (the look book, art, docs, scripts, the brief and logs). Nothing is compressed, so the player reads it as fast as loose files.
More folders are laid over the first; a file in a later one wins.
"""
import os, re, sys, zipfile
import machine  # letters of any language can be printed, on Windows too
*folders, out = sys.argv[1:]
skip = {'kit', 'console', 'tests', 'bridge', 'project.godot', '.gitignore', '.git', 'rom-path.local', 'pack_classes.cfg',
        'lookbook', 'art', 'docs', 'scripts', 'tools', 'AGENTS.md', 'CLAUDE.md', 'RULES.md', 'HANDOFF.md', 'README.md'}  # the maker's own papers
files = {}; left_out = []
def here(name): return os.path.normpath(name).replace(os.sep, '/')  # the same names on every system
for folder in folders:
    for root, dirs, names in os.walk(folder):
        rel = os.path.relpath(root, folder)
        if rel == '.':
            # Godot files in a folder that is left out would vanish from the pack without a word
            for d in [d for d in dirs if d in skip and d not in ('kit', 'console', '.git', 'tests', 'bridge')]:
                left_out += [here(os.path.relpath(os.path.join(r, f), folder)) for r, _, fs in os.walk(os.path.join(folder, d)) for f in fs if f.endswith(('.gd', '.tscn', '.tres', '.gdshader'))]
            dirs[:] = [d for d in dirs if d not in skip and d != '.godot']
        for f in names:
            if rel == '.' and (f in skip or '.gdextension' in f or f.endswith('.pack.zip')): continue
            files[here(os.path.join(rel, f))] = os.path.join(root, f)
    cache = os.path.join(folder, '.godot', 'global_script_class_cache.cfg')
    if os.path.exists(cache): files['pack_classes.cfg'] = cache
    # Of Godot's imported copies, only those the pack's own files point to: not copies of private pictures, nor
    # of files since deleted.
    for name in [n for n in files if n.endswith('.import')]:
        for copy in set(re.findall(r'res://(\.godot/imported/[^"\]]+)', open(files[name], encoding='utf-8').read())):
            if os.path.exists(os.path.join(folder, copy)): files[here(copy)] = os.path.join(folder, copy)
# The one mistake that cannot be taken back: a ROM in a file that is given away. By what is in the file, whatever its name.
def holds_rom(path):
    with open(path, 'rb') as f: start = f.read(4)
    if start in (b'NES\x1a', b'FDS\x1a', b'UNIF') or path.lower().endswith(('.nes', '.fds', '.unf', '.unif', '.sav')): return True
    if not zipfile.is_zipfile(path): return False
    with zipfile.ZipFile(path) as z: return any(n.lower().endswith(('.nes', '.fds', '.unf', '.unif')) or z.open(n).read(4) == b'NES\x1a' for n in z.namelist() if not n.endswith('/'))
roms = sorted(n for n, p in files.items() if holds_rom(p))
if roms: sys.exit('Nothing was made. A pack must never hold a ROM or a saved game; move these out of the pack folder: ' + ', '.join(roms))
private = sorted(n for n in files if n.endswith('.local'))
if private: sys.exit('Nothing was made. These are notes for this computer only; move them out of the pack folder: ' + ', '.join(private))
if left_out: sys.exit('These are in a folder that is not packed; move them out of it: ' + ', '.join(sorted(left_out)))
assert 'pack.json' in files, 'no pack.json in ' + ', '.join(folders)
assert 'pack_classes.cfg' in files, 'open the pack in Godot once (or run godot --headless --path <pack> --import) before packing it'
with zipfile.ZipFile(out, 'w', zipfile.ZIP_STORED) as z:
    for name, path in sorted(files.items()):
        text = open(path, encoding='utf-8').read() if name == 'main.gd' else None
        if text and re.search(r'func _new_game\(\)[^\n]*\w+\.new\(\)', text): z.writestr(name, re.sub(r'(func _new_game\(\)[^\n]*return )\w+\.new\(\)', r'\1null', text))
        else: z.write(path, name)
print(f'{len(files)} files, {os.path.getsize(out) // 2**20} MB: {out}')
