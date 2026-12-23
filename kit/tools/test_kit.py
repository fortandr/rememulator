#!/usr/bin/env python3
# Rememulator. Copyright (C) 2026 Andrew Fort. GPL-3.0-or-later, with added terms: see COPYRIGHT.md.
"""test_kit.py: goes the whole way a newcomer goes, on a ROM made here: links, a new pack, a replay, the shared file, the player
and the prototype, with no window. Run it after changing the kit's tools, on every system there is. It makes the pack
packs/kit-self-test and removes it at the end. Prints 'all ok' at the end. A few minutes the first time, for the builds."""
import os, shutil, stat, subprocess, sys, tempfile, zipfile
from pathlib import Path
import machine
from machine import KIT, TOP
sys.path.insert(0, str(KIT / 'guides/templates'))

HASH = "93151c3e1b868a29"  # what the script below must give, on every system
def tiny_rom():
    """Counts at $6001 on a battery cartridge."""
    prg = bytearray(b'\xEA' * 0x4000); prg[:6] = bytes([0xEE, 0x01, 0x60, 0x4C, 0x00, 0xC0])
    for v in (0x3FFA, 0x3FFC, 0x3FFE): prg[v:v + 2] = b'\x00\xC0'
    return bytes([0x4E, 0x45, 0x53, 0x1A, 1, 1, 2]) + bytes(9) + bytes(prg) + bytes(0x2000)
def run(*command, ok=True, **more):
    r = subprocess.run([str(c) for c in command], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, encoding='utf-8', errors='replace', timeout=1500, **more)
    assert (r.returncode == 0) == ok, f'{command}\nended with {r.returncode}:\n{r.stdout}'
    return r.stdout
def tool(name, *args, **more): return run(sys.executable, KIT / 'tools' / name, *args, **more)
def result(text):
    assert 'effects in step true' in text and 'ERROR' not in text, text
    return next(l for l in text.splitlines() if l.startswith('frames '))
def remove(folder):
    def writable(f, path, _): os.chmod(path, stat.S_IWRITE); f(path)  # Git's own files are read-only, which stops Windows
    for l in ('kit', 'console'):
        if machine.is_link(folder / l): machine.remove_link(folder / l)
    shutil.rmtree(folder, onerror=writable)

def links(d):
    a = d / 'real folder'; a.mkdir(); (a / 'x').write_text('x'); l = d / 'link'
    assert machine.link(l, a) and (l / 'x').read_text() == 'x' and machine.is_link(l) and not machine.link(l, a)
    b = d / 'moved'; a.rename(b); assert machine.link(l, b) and (l / 'x').exists(), 'a broken link is made again'
    machine.remove_link(l); assert (b / 'x').exists(), 'removing the link must leave the folder'
    l.write_text('../kit/godot'); assert machine.link(l, b) and (l / 'x').exists(), "Git's text file is replaced"
    c = d / 'not a link'; c.mkdir()
    try: machine.link(c, b); assert False, 'a real folder must be left alone'
    except SystemExit: pass
    print('links ok', flush=True)
def finding(d):
    for v in ('4.8', '4.10', '4.9.1'):
        p = d / f'pk/GodotEngine.GodotEngine_x{v}'; p.mkdir(parents=True); (p / f'Godot_v{v}-stable_win64_console.exe').write_text('')
    assert '4.10' in machine.winget_godot(d / 'pk') and machine.winget_godot(d / 'none') is None; print('finding ok', flush=True)

def main():
    pack = TOP / 'packs/kit-self-test'
    if pack.exists(): sys.exit(f'{pack} is there already. If a test that was stopped left it, remove it and run this again.')
    godot = machine.need('godot'); d = Path(tempfile.mkdtemp(prefix='kit test é 日本 ')); links(d); finding(d)
    rom = d / 'Tiny Game é.nes'; rom.write_bytes(tiny_rom()); script = d / 'walk.txt'; machine.write(script, '30 -\n20 RIGHT+A\n10 LEFT | B\n')
    try:
        print(tool('new_pack.py', rom, 'KitSelfTest'), flush=True)
        assert '"uses_cart_ram": true' in (pack / 'pack.json').read_text(encoding='utf-8') and machine.read_path(pack / 'rom-path.local') == str(rom)
        assert '<name>' not in (pack / 'AGENTS.md').read_text(encoding='utf-8')
        run('git', 'init', '-q', cwd=pack); run('git', 'add', '-A', cwd=pack); held = run('git', 'ls-files', cwd=pack).splitlines()
        assert 'main.gd' in held and not [f for f in held if f.split('/')[0] in ('kit', 'console', 'rom-path.local')], held
        print('new pack ok', flush=True)

        shutil.copy(script, pack / 'scripts'); check = pack / 'tools/check_replays.py'; expected = pack / 'scripts/expected.txt'
        print(run(sys.executable, check, '--record', 'walk')); assert run(sys.executable, check).startswith('ok        walk')
        good = expected.read_text(encoding='utf-8'); row = [c.strip() for c in good.splitlines()[-1].split('|')]
        assert row[2] == '60' and row[4] == '0' and row[3] == HASH, row
        machine.write(expected, good.replace(row[3], '0' * 16)); assert 'DIFFERENT walk' in run(sys.executable, check, ok=False)
        machine.write(expected, good); main_gd = (pack / 'main.gd').read_text(encoding='utf-8')
        assert 'stopped after' in run(sys.executable, check, ok=False, env={**os.environ, 'LIMIT': '0.05'}), 'a run is stopped in time'
        machine.write(pack / 'main.gd', main_gd + '\nfunc _ready():\n\tsuper._ready()\n\tpush_error("on purpose")\n')
        assert 'on purpose' in run(sys.executable, check, ok=False), 'a run that prints an error fails'
        machine.write(pack / 'main.gd', main_gd); print('replays ok', flush=True)

        shared = d / 'shared é.pack.zip'; print(tool('make_pack.py', pack, shared))
        names = zipfile.ZipFile(shared).namelist(); assert 'main.gd' in names and not [n for n in names if '\\' in n or n.split('/')[0] in ('kit', 'console', 'tools')], names
        played = lambda *a: result(run(godot, '--headless', '--path', TOP / 'player', '--', *a, '--rom', rom, '--script', script))
        assert played('--pack', shared).split()[3] == row[3]; print('shared pack ok', flush=True)

        zipped = d / 'Tiny.zip'
        with zipfile.ZipFile(zipped, 'w') as z: z.writestr('__MACOSX/._Tiny.nes', 'x'); z.write(rom, 'in here/Tiny.nes')
        for r in (rom, zipped): result(tool('prototype.py', r, '--headless', '--script', script))
        still = d / 'title.png'; run(KIT / 'core/target/release/rom', 'report', rom, '--still', still); assert still.exists()
        print('prototype ok', flush=True)
    finally:
        if pack.exists(): remove(pack)
        shutil.rmtree(d, ignore_errors=True)
    print('hash', row[3]); print('all ok')
if __name__ == '__main__': main()
