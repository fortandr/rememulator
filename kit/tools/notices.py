#!/usr/bin/env python3
# Rememulator. Copyright (C) 2026 Andrew Fort. GPL-3.0-or-later, with added terms: see COPYRIGHT.md.
"""notices.py: writes THIRD-PARTY-NOTICES.txt, the licenses of everything the player is built with.

Run it after any change to player/bridge/Cargo.lock or to the Godot version, with the packages already downloaded (a build
does that). It fails if a package's license text cannot be found, so that nothing is left out unseen."""
import collections, json, os, subprocess, sys, tempfile
top = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
meta = json.loads(subprocess.run(['cargo', 'metadata', '--format-version', '1', '--locked', '--offline'], cwd=top + '/player/bridge', check=True, capture_output=True, text=True).stdout)
packages = sorted((p for p in meta['packages'] if p['source']), key=lambda p: p['name'])
def texts(p):
    d = os.path.dirname(p['manifest_path'])
    return [open(f'{d}/{f}', errors='replace').read().strip() for f in sorted(os.listdir(d)) if f.upper().startswith(('LICEN', 'COPYING', 'UNLICENSE', 'NOTICE')) and os.path.isfile(f'{d}/{f}')]
by_name = {p['name']: p for p in packages}
groups = collections.OrderedDict()
for p in packages:
    found = texts(p) or (texts(by_name[p['name'][:-7]]) if p['name'].endswith('-derive') and p['name'][:-7] in by_name else [])
    if not found:  # published without its license file: the standard text of one it may be used under
        for name in ('MPL-2.0', 'Apache-2.0'):
            if name in (p['license'] or ''): found = [f'(Used under {name}.)\n\n' + open(f'{top}/licenses/{name}.txt').read().strip()]; break
    if not found: sys.exit(f"no license text for {p['name']} {p['version']} ({p['license']})")
    for t in found: groups.setdefault(t, []).append(p)
# Godot itself, and what is inside it, as Godot tells it.
with tempfile.TemporaryDirectory() as d:
    open(d + '/n.gd', 'w').write('''extends SceneTree
func _init():
	var f = FileAccess.open("%s/out.txt", FileAccess.WRITE)
	f.store_string("Godot Engine " + Engine.get_version_info().string + "\\n\\n" + Engine.get_license_text() + "\\n\\nParts inside Godot\\n\\n")
	for c in Engine.get_copyright_info():
		f.store_string(c.name + "\\n")
		for part in c.parts: f.store_string("  Copyright: " + "; ".join(part.copyright) + "\\n  License: " + part.license + "\\n")
	var all = Engine.get_license_info()
	for n in all: f.store_string("\\n--- " + n + " ---\\n\\n" + all[n] + "\\n")
	f.close(); quit()
''' % d)
    subprocess.run(['godot', '--headless', '--path', d, '-s', d + '/n.gd'], check=True, capture_output=True, timeout=60)
    godot = open(d + '/out.txt').read()
line = '=' * 100
with open(top + '/THIRD-PARTY-NOTICES.txt', 'w') as f:
    f.write("What Rememulator is built with, and the licenses of each. Written by kit/tools/notices.py.\n\nRust packages (the source of each is at https://crates.io/crates/<name>/<version>)\n\n")
    for p in packages: f.write(f"  {p['name']} {p['version']}: {p['license']}{' by ' + ', '.join(a.split(' <')[0] for a in p['authors']) if p['authors'] else ''}\n")
    for t, ps in groups.items(): f.write(f"\n{line}\n{', '.join(p['name'] for p in ps)}\n{line}\n\n{t}\n")
    f.write(f"\n{line}\nGodot Engine\n{line}\n\n{godot}")
print(f'{len(packages)} packages, {len(groups)} texts')
