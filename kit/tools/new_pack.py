#!/usr/bin/env python3
# Rememulator. Copyright (C) 2026 Andrew Fort. GPL-3.0-or-later, with added terms: see COPYRIGHT.md.
"""new_pack.py <rom> <Name>: starts a pack for a game, in packs/<name>/ beside kit/ and player/.
<Name> is the game's name as one word starting with a capital, letters and digits only (SuperMario).

A pack is a Godot project while it is being made: open it in Godot, or run it with
  godot --path packs/<name> -- --rom <rom>
It starts as the prototype (pixel art in 3D; F3 plain blocks; F1 the original). It holds pack.json (which ROM
it is for), facts.gd (what the game's memory means: nothing yet), and a main script. The kit and the player's
console are linked in, not copied, so every pack runs on the same ones; Git ignores the links, and setup.py makes them
again wherever the pack is put. The ROM is read where it is and never copied; its path goes in rom-path.local in the
pack, which Git ignores."""
import os, re, shutil, subprocess, sys
import machine
from machine import KIT, PYTHON, TOP, write

FACTS = '''extends RefCounted
## What this game's memory means. `w` is the console's 2 KB of RAM ($0000-$07FF) after a frame; return what is
## happening as named values. Nothing is known yet. Every address read here must have a row in docs/memory-map.md
## saying how it was found. For example, once confirmed:
##   return {"complete": true, "player": {"x": w[0x00A3] + 256 * w[0x00A4], "y": w[0x00A6]}, "enemies": []}
func snapshot(w: PackedByteArray) -> Dictionary:
	return {"complete": true}
'''
MAIN = '''extends Prototype
## NAME. It starts as the prototype: the game's pixel art stood out in 3D (F3 for plain blocks, F1 for
## the original). Take things over a kind at a time: draw them in _draw(state, steps) after super._draw(state,
## steps), under the `level` node, and return their rectangles from _own_shapes() so they get no block.
## The player supplies the game; `state` is what facts.gd returns.
'''
PACK = '''{
 "name": "%s",
 "rom_sha1": ["%s"],
 "uses_cart_ram": %s,
 "player": 1,
 "facts": "facts.gd"
}
'''
def main(args):
    if len(args) != 2 or not os.path.isfile(args[0]) or not re.fullmatch('[A-Z][A-Za-z0-9]*', args[1]):
        sys.exit('usage: new_pack.py <rom.nes> <Name>   (Name: one word, capital first, letters and digits)')
    rom, name = os.path.abspath(args[0]), args[1]; player = TOP / 'player'
    if not player.is_dir(): sys.exit(f'player/ must be beside kit/; looked in {TOP}.')
    slug = re.sub('([a-z0-9])([A-Z])', r'\1-\2', name).lower(); pack = TOP / 'packs' / slug
    if pack.exists(): sys.exit(f'{pack} is already there; nothing was changed.')
    godot = machine.need('godot')
    print('Building the tools (a few minutes the first time)...', flush=True)
    machine.build(KIT / 'core', '--release', '--bin', 'rom'); machine.build(player / 'bridge')
    machine.link(player / 'kit', KIT / 'godot')
    r = subprocess.run([str(KIT / 'core/target/release/rom'), 'report', rom, '--frames', '1'], capture_output=True, text=True, encoding='utf-8', errors='replace')
    if r.returncode: sys.exit(r.stdout + r.stderr)
    sha = next(l for l in r.stdout.splitlines() if l.startswith('SHA-1')).split(': ')[-1].strip()

    pack.mkdir(parents=True); read = lambda p: p.read_text(encoding='utf-8')
    write(pack / 'rom-path.local', rom + '\n')
    write(pack / '.gitignore', '.godot/\nrom-path.local\n*.pack.zip\n__pycache__/\n# links to the engine, made by kit/tools/setup.py\n/kit\n/console\n')
    machine.link_pack(pack)
    write(pack / 'pack.json', PACK % (name, sha, 'true' if 'battery: yes' in r.stdout else 'false'))
    write(pack / 'facts.gd', FACTS); write(pack / 'main.gd', MAIN.replace('NAME', name))
    shutil.copy(KIT / 'prototype/main.tscn', pack / 'main.tscn')
    p = re.sub('(?m)^config/name=.*', f'config/name="{name} pack"', read(player / 'project.godot'))
    p = re.sub('(?m)^boot_splash/.*\n', '', p)  # the player's own startup picture, which a pack does not have
    write(pack / 'project.godot', re.sub('(?m)^run/main_scene=.*', 'run/main_scene="res://main.tscn"', p))
    write(pack / 'console.gdextension', read(player / 'console.gdextension').replace('res://bridge/target/', 'res://console/'))
    for d in ('docs', 'scripts', 'tools', 'tests', 'models', 'audio', 'art'): (pack / d).mkdir()
    write(pack / 'art/.gdignore', '')  # art: what models are made from, which Godot must not import
    t = KIT / 'guides/templates'
    shutil.copy(t / 'check_replays.py', pack / 'tools')
    write(pack / 'scripts/expected.txt', '# name | extra options | frames | hash | changed tiles\n')
    shutil.copytree(KIT / 'lookbook-template', pack / 'lookbook')  # reference material for the look; lookbook/private is ignored by Git
    # The project's papers, from the guides' templates, with the names already in them. The agent fills in the rest.
    here = lambda s: s.replace('packs/<name>', f'packs/{slug}')
    write(pack / 'AGENTS.md', here(read(t / 'project-brief.md')).replace('<Name of the project>', name))
    write(pack / 'docs/memory-map.md', read(t / 'memory-map.md').replace('<game name>', name).replace('<from rom report>', sha))
    write(pack / 'RULES.md', read(t / 'rules.md')); write(pack / 'HANDOFF.md', here(read(t / 'handoff.md')))
    write(pack / 'CLAUDE.md', '# For agents\n\nRead `HANDOFF.md` before anything else, at the start of every prompt. Then read `AGENTS.md`.\n')
    machine.import_project(pack)
    r = subprocess.run([godot, '--headless', '--path', str(pack), '--quit-after', '2'], capture_output=True, text=True, encoding='utf-8', errors='replace')
    wrong = [l for l in (r.stdout + r.stderr).splitlines() if 'ERROR' in l]
    if wrong: sys.exit('The pack was made, but does not load:\n' + '\n'.join(wrong))
    if not (player / '.godot').is_dir(): machine.import_project(player)  # so that it can play the pack file
    print(f'Made {pack}')
    print(f'Run it:        {os.path.basename(godot).removesuffix(".exe").removesuffix(".EXE")} --path packs/{slug} -- --rom "$(cat packs/{slug}/rom-path.local)" --work "$({PYTHON} kit/tools/workdir.py)"')
    print(f'Share it:      {PYTHON} kit/tools/make_pack.py packs/{slug} packs/{slug}/{slug}.pack.zip   (then: godot --path player -- --pack <that file> --rom <rom>)')
if __name__ == '__main__': main(sys.argv[1:])
