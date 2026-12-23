# Rememulator. Copyright (C) 2026 Andrew Fort. GPL-3.0-or-later, with added terms: see COPYRIGHT.md.
"""python3 kit/tools/test_tools.py: checks the capture tools on made-up captures. Prints 'all ok' at the end."""
import os, sys, tempfile, subprocess, numpy as np
here = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, here)
d = tempfile.mkdtemp(); N = 400
rng = np.random.default_rng(1)
ram = rng.integers(0, 256, (N, 2048), dtype=np.uint8); ram[:, 0x300:0x400] = 0
oam = np.full((N, 64, 4), 0xFF, np.uint8); nt = np.zeros((N, 4, 1024), np.uint8)
level = rng.integers(1, 200, (30, 120), dtype=np.uint8)  # 120 columns of 30 tiles
for f in range(N):
    x = 40 + (f * 3) % 150; y = 60 + (f * 2) % 90
    oam[f, 3] = [y, 7, 2, x]; oam[f, 4] = [y, 8, 2, x + 8]      # a two-sprite object in palette 2
    oam[f, 9] = [100, 1, 1, (f * 5) % 256]                       # something else in palette 1
    ram[f, 0x310] = (x + 4) % 256; ram[f, 0x311] = (y - 1) % 256
    ram[f, 0x320] = (f >= 10) + (f >= 20) * 4                    # changes at frames 10 and 20 only
    ram[f, 0x321] = 9 if f in (50, 60) else 3
    ram[f, 0x330] = f // 7 % 256                                  # counts up
    cam = min(f * 2, 600); ram[f, 0x340] = cam % 256; ram[f, 0x341] = cam // 256
    ram[f, 0x312] = (x + cam + 2) % 256                           # where it is in the level, low byte
    ram[f, 0x313] = (40 + ((f + 1) * 3) % 150 + cam + 2) % 256    # the same, held a frame before the sprite shows it
    for c in range(cam // 8, cam // 8 + 33):
        if c < 120: nt[f, c // 32 % 2, np.arange(30) * 32 + c % 32] = level[:, c]
ram[:-1, 0x700:0x800] = oam[1:].reshape(N - 1, 256)               # the game's own copy of the sprite table, a frame ahead
held = np.zeros(N, np.uint16)
for k, f in enumerate((100, 180, 260, 340)): held[f:f + 6] = 1; ram[f + 1:, 0x350] = k + 1; ram[:f + 1, 0x350] = np.minimum(ram[:f + 1, 0x350], k)  # goes up one a frame after A goes down
ram[:101, 0x350] = 0
ram.tofile(f'{d}/ram.bin'); oam.tofile(f'{d}/oam.bin'); nt.tofile(f'{d}/nt.bin'); held.tofile(f'{d}/inputs.bin')

import mem, find_address, stage_map, approval_page
c = mem.load(d)
assert c['ram'].shape == (N, 2048) and c['oam'].shape == (N, 64, 4) and c['nt'].shape == (N, 4, 1024) and c['cart'].shape == (N, 0)
found = find_address.follows_sprite(c, palette=2)
assert ('x', 0x310, 4, 0) in [(a, addr, off, lag) for a, addr, off, lag, _ in found], found
assert ('y', 0x311, 255, 0) in [(a, addr, off, lag) for a, addr, off, lag, _ in found], found
inlevel = find_address.follows_sprite(c, palette=2, scroll=[0x340, 0x341])
assert ('x', 0x312, 2, 0) in [r[:4] for r in inlevel] and ('x', 0x310, 4, 0) not in [r[:4] for r in inlevel], inlevel
late = [r for r in inlevel if r[:2] == ('x', 0x313)]  # a frame behind: the scroll to add is that frame's too
assert late and late[0][2:4] == (2, 1) and late[0][4] > 0.95, late
# agrees: every frame checked, and the stretches that do not fit listed, for the write-up a memory map needs
assert find_address.agrees(c, 2, 'y', [0x311]) == (255, N - 1, N - 1, []), find_address.agrees(c, 2, 'y', [0x311])
assert find_address.agrees(c, 2, 'x', [0x313], lag=1, scroll=[0x340, 0x341])[3] == []
odd = dict(c); odd['ram'] = c['ram'].copy(); odd['ram'][200:205, 0x311] = 0; odd['ram'][300, 0x311] = 0
assert find_address.agrees(odd, 2, 'y', [0x311]) == (255, N - 7, N - 1, [(200, 204), (300, 300)]), find_address.agrees(odd, 2, 'y', [0x311])
assert find_address.changes_at(c, [10, 20]) == [0x320], find_address.changes_at(c, [10, 20])
assert 0x321 in find_address.equals(c, {50: 9, 60: 9, 55: 3})
assert 0x330 in find_address.counts(c, 'up') and 0x330 not in find_address.counts(c, 'down')
m, changed = stage_map.build(c, lo=0x340, hi=0x341, lag=0)
assert changed == 0, changed
seen = [k for k in range(m.shape[0]) if m[k, 0] >= 0]
assert len(seen) > 90 and all((m[k] == level[:, k]).all() for k in seen), len(seen)
# A level that scrolls both ways: 80 columns by 90 rows of tiles, the view moving down-right then back up.
tall = rng.integers(1, 200, (80, 90), dtype=np.uint8); M = 300
ram2 = np.zeros((M, 2048), np.uint8); nt2 = np.zeros((M, 4, 1024), np.uint8)
for f in range(M):
    cx = min(f * 2, 380); cy = min(f * 2, 470) if f < 250 else 470 - (f - 250) * 3
    ram2[f, 0x40] = cx % 256; ram2[f, 0x41] = cx // 256; ram2[f, 0x42] = cy % 240; ram2[f, 0x43] = cy // 240   # the high byte counts screens of 240
    for col in range(cx // 8, cx // 8 + 33):
        for row in range(cy // 8, cy // 8 + 31):
            if col < 80 and row < 90: nt2[f, col // 32 % 2 + 2 * (row // 30 % 2), row % 30 * 32 + col % 32] = tall[col, row]
c2 = {'ram': ram2, 'nt': nt2, 'oam': np.zeros((M, 64, 4), np.uint8), 'cart': np.zeros((M, 0), np.uint8), 'inputs': np.zeros(M, np.uint16)}
m2, changed2 = stage_map.build(c2, lo=0x40, hi=0x41, lag=0, ylo=0x42, yhi=0x43)
assert changed2 == 0 and m2.shape[1] > 80, (changed2, m2.shape)
known = m2 >= 0
assert known.sum() > 3000 and (m2[known] == tall[:m2.shape[0], :m2.shape[1]][known]).all(), known.sum()
p = f'{d}/a.png'; open(p, 'wb').write(b'\x89PNG fake'); w = f'{d}/a.wav'; open(w, 'wb').write(b'RIFF fake')
html = approval_page.page('stills', [('First one', p), ('Second <b>', p)])
assert html.count('<img') == 2 and 'First one' in html and 'Second &lt;b&gt;' in html and 'data:image/png;base64,' in html
html = approval_page.page('audio', [('Laser A', w), ('Laser B', w), ('Laser C', w)])
assert html.count('<audio') == 3 and 'Laser C' in html and 'data:audio/wav;base64,' in html
out = subprocess.run([sys.executable, f'{here}/find_address.py', 'changes-at', d, '10', '20'], capture_output=True, text=True).stdout
assert '0x0320' in out, out
subprocess.run([sys.executable, f'{here}/approval_page.py', 'stills', f'{d}/page.html', f'One={p}'], check=True)
assert '<img' in open(f'{d}/page.html', encoding='utf-8').read()
import discover
found = discover.find(c)
assert found['sprite_table'] == 0x700, found['sprite_table']
assert not [r for axes in found['sprites'].values() for rows in axes.values() for r in rows if 0x700 <= r[0] < 0x800], found['sprites']
two = found['sprites'][2]
assert two['x'][0][:3] == (0x310, 4, 0) and two['y'][0][:3] == (0x311, 255, 0), two
assert 3 not in found['sprites'], 'no sprite uses palette 3'
assert found['buttons']['A'][0][0] == 0x350, found['buttons']
text = discover.draft(found, frames=N)
assert '| `$0700`-`$07FF` |' in text and '| `$0310` |' in text and 'candidate' in text and 'Not yet known' in text and '`$0350`' in text, text
out = subprocess.run([sys.executable, f'{here}/discover.py', d, '--out', f'{d}/draft.md'], capture_output=True, text=True)
assert out.returncode == 0 and '$0310' in open(f'{d}/draft.md', encoding='utf-8').read(), out.stderr
import json
marks = discover.marks(found)
two = [m for m in marks if m['name'] == 'sprite palette 2'][0]
assert (two['x'], two['y'], two['dx'], two['dy']) == ('0x0310', '0x0311', -4, 1), two   # memory is x + 4 and y - 1
out = subprocess.run([sys.executable, f'{here}/discover.py', d, '--marks', f'{d}/marks.json'], capture_output=True, text=True)
assert out.returncode == 0 and json.load(open(f'{d}/marks.json')) == marks, out.stderr
# make_pack: only what the pack's own files use goes in. Imported copies of pictures that are private, or of files
# since deleted, must not; nor the maker's papers; and Godot files in a folder that is left out are an error.
import zipfile
pk = tempfile.mkdtemp(); mk = lambda name, text='x': (os.makedirs(os.path.dirname(f'{pk}/{name}'), exist_ok=True), open(f'{pk}/{name}', 'w').write(text))
mk('pack.json', '{}'); mk('facts.gd'); mk('.godot/global_script_class_cache.cfg', 'list=[]'); mk('rom-path.local'); mk('AGENTS.md'); mk('docs/memory-map.md')
mk('models/a.png'); mk('models/a.png.import', '[remap]\npath="res://.godot/imported/a.png-11.ctex"\n[deps]\ndest_files=["res://.godot/imported/a.png-11.ctex", "res://.godot/imported/a.png-11.md5"]\n')
mk('.godot/imported/a.png-11.ctex'); mk('.godot/imported/a.png-11.md5'); mk('.godot/imported/gone.png-22.ctex')
mk('tools/check_replays.py')  # the maker's own checker is not part of the pack
mk('lookbook/private/scan.png'); mk('lookbook/private/scan.png.import', 'path="res://.godot/imported/scan.png-33.ctex"'); mk('.godot/imported/scan.png-33.ctex')
out = subprocess.run([sys.executable, f'{here}/make_pack.py', pk, f'{pk}/out.pack.zip'], capture_output=True, text=True)
assert out.returncode == 0, out.stderr
got = sorted(zipfile.ZipFile(f'{pk}/out.pack.zip').namelist())
assert not any(n.startswith('tools/') for n in got), got
assert got == ['.godot/imported/a.png-11.ctex', '.godot/imported/a.png-11.md5', 'facts.gd', 'models/a.png', 'models/a.png.import', 'pack.json', 'pack_classes.cfg'], got
for name, data in [('models/odd.bin', b'NES\x1a' + bytes(20)), ('game.nes', b'x'), ('models/work.local', b'x')]:
    open(f'{pk}/{name}', 'wb').write(data)
    out = subprocess.run([sys.executable, f'{here}/make_pack.py', pk, f'{pk}/rom.pack.zip'], capture_output=True, text=True)
    assert out.returncode != 0 and name in out.stderr and not os.path.exists(f'{pk}/rom.pack.zip'), (name, out.stderr)
    os.remove(f'{pk}/{name}')
with zipfile.ZipFile(f'{pk}/models/inside.zip', 'w') as z: z.writestr('a/Game.NES', 'x')
out = subprocess.run([sys.executable, f'{here}/make_pack.py', pk, f'{pk}/rom.pack.zip'], capture_output=True, text=True)
assert out.returncode != 0 and 'inside.zip' in out.stderr, out.stderr
os.remove(f'{pk}/models/inside.zip')
mk('scripts/helper.gd')
out = subprocess.run([sys.executable, f'{here}/make_pack.py', pk, f'{pk}/out2.pack.zip'], capture_output=True, text=True)
assert out.returncode != 0 and 'scripts/helper.gd' in out.stderr and not os.path.exists(f'{pk}/out2.pack.zip'), out.stderr
print('all ok')
