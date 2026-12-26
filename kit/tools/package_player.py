#!/usr/bin/env python3
# Rememulator. Copyright (C) 2026 Andrew Fort. GPL-3.0-or-later, with added terms: see COPYRIGHT.md.
"""package_player.py <mac|windows>: build the player as a stand-alone app to hand to testers. It makes a folder and
sends nothing anywhere. Output: <working folder>/player-<platform>/, and the same zipped beside it.

Godot's export templates need not be installed: if <working folder>/godot-templates/templates.tpz exists (or
$GODOT_TEMPLATES names a folder holding it) the one template needed is taken from it.
windows: made on Windows as it is, or on a Mac after, once:  rustup target add x86_64-pc-windows-gnu   and   brew install mingw-w64
mac: made on a Mac only, after, once:  rustup target add x86_64-apple-darwin   (the app runs on Apple silicon and Intel Macs)
Until someone has run a build on the system it is for, say so to whoever gets it."""
import datetime, os, re, shutil, subprocess, sys, zipfile
from pathlib import Path
import machine
from machine import KIT, MAC, TOP, WINDOWS

READ_ME = '''{name}, test build {stamp}
{extract}
{credit}You need your own ROM file of the game. None is included and none will be supplied.
Load only packs from people you trust: a pack is script that runs with your own rights.

Esc, or the left shoulder button, pauses the game and opens the menu: sound, picture, controls for each player, restart, main
menu, help. The game also pauses when you switch to another window.
Keys: arrows move, X is A, Z is B, Enter is START, Tab or Shift is SELECT. Controllers work too; with no pack loaded, a second
one is player two.
Opening the app shows a start screen: choose Play a ROM, or Play with a pack. Continue goes back to your last game.
To change games, open the menu (Esc) and choose Main menu. If the game runs slowly, choose Low graphics under Picture.
A ROM played without a pack is shown in pixel 3D. Picture in the menu, or in Settings, changes that to blocks, or off.
F11 is full screen.
A game that saves on its cartridge keeps its saves in the app's own folder.
F1, or the right shoulder button, switches between the original picture and the new view. If the new view looks wrong, F1 lets you keep playing.
F9 copies a fault report (this build, your graphics card and driver, any errors) and saves a picture.
Whenever something looks wrong, post the report on the Rememulator Discord server, in the game's own channel if it has one,
or in #help. It does not name you or your files.
The app also keeps a list of the buttons pressed in each session, on your computer only. F9 puts a copy beside the picture:
post both with the report, and the fault can be played back.
'''
CREDIT = '''Created by Andrew Fort, Lukantan Games. Free software under the GNU GPL, version 3 or later: see COPYRIGHT.md and LICENSE.
Source: https://github.com/fortandr/rememulator
'''
EXTRACT = '\nExtract the whole zip first (right-click it, Extract All). Opened from inside the zip, the app cannot find its files.\n'
BAT = '''@echo off
rem Drop a .pack.zip file onto this, or keep one in this folder and double-click.
set "PACK=%~1"
if "%PACK%"=="" for %%f in ("%~dp0*.pack.zip") do set "PACK=%%f"
if "%PACK%"=="" (start "" "%~dp0NAME.exe") else (start "" "%~dp0NAME.exe" -- --pack "%PACK%")
'''
player = TOP / 'player'; target = player / 'bridge/target'

def run(*command, **more):
    if subprocess.run([str(c) for c in command], **more).returncode: sys.exit(f'failed: {command[0]} {command[1]}')
def installed(name): return name in subprocess.run(['rustup', 'target', 'list', '--installed'], capture_output=True, text=True).stdout.split()

def library(windows):
    """The player's library, release build, where console.gdextension looks for it."""
    # It would otherwise hold this computer's folder names, and so the account name.
    flags = [f'--remap-path-prefix={Path.home()}=/build', f'--remap-path-prefix={TOP}=/build/player']
    if WINDOWS: flags += ['-Ctarget-feature=+crt-static', '-Cstrip=symbols']  # needs no Microsoft run-time files on the tester's PC
    env = {**os.environ, 'CARGO_ENCODED_RUSTFLAGS': '\x1f'.join(flags)}; cargo = machine.need('cargo'); there = target / 'release'
    if windows and WINDOWS: run(cargo, 'build', '--release', cwd=player / 'bridge', env=env)
    elif windows:
        gnu = 'x86_64-pc-windows-gnu'
        if not installed(gnu): sys.exit(f'missing: rustup target add {gnu}')
        if not shutil.which('x86_64-w64-mingw32-gcc'): sys.exit('missing: brew install mingw-w64')
        run(cargo, 'build', '--release', '--target', gnu, cwd=player / 'bridge', env={**env, 'CARGO_TARGET_X86_64_PC_WINDOWS_GNU_LINKER': 'x86_64-w64-mingw32-gcc'})
        there.mkdir(parents=True, exist_ok=True); shutil.copy(target / gnu / 'release/player_bridge.dll', there)
        run('x86_64-w64-mingw32-strip', '--strip-all', there / 'player_bridge.dll')  # its symbols spell out the build folder, with _ for /
    else:
        both = ['aarch64-apple-darwin', 'x86_64-apple-darwin']
        if not installed(both[1]): sys.exit(f'missing: rustup target add {both[1]}')
        run(cargo, 'build', '--release', '--target', both[0], '--target', both[1], cwd=player / 'bridge', env=env)
        # One library holding both. Made beside it and moved, so a half-made one is never there.
        lib = 'libplayer_bridge.dylib'; new = there / (lib + '.new'); there.mkdir(parents=True, exist_ok=True)
        run('lipo', '-create', *[target / b / 'release' / lib for b in both], '-output', new)
        run('install_name_tool', '-id', '@rpath/' + lib, new)  # else it is the folder it was built in
        subprocess.run(['codesign', '-f', '-s', '-', str(new)], stderr=subprocess.DEVNULL); os.replace(new, there / lib)

def with_template(presets, preset, path):
    """The presets, naming the export template to use for one of them."""
    lines = presets.split('\n'); n = next((re.match(r'\[preset\.(\d+)\]', lines[j])[1] for i, l in enumerate(lines) if l == f'name="{preset}"'
        for j in range(i, -1, -1) if re.match(r'\[preset\.(\d+)\]', lines[j])), None)
    if n is None: sys.exit('no preset named ' + preset)
    lines.insert(lines.index(f'[preset.{n}.options]') + 1, f'custom_template/release="{path.as_posix()}"'); return '\n'.join(lines)

def names_here(data):
    """Whether a file holds this computer's folder names, spelled any of the ways a program spells them."""
    data = data.lower()
    for p in (str(Path.home()), str(TOP)):
        spelled = {p + os.sep, p.replace('\\', '/') + '/', p.replace('\\', '\\\\') + '\\\\', re.sub('[^A-Za-z0-9]', '_', p)}
        if any(s.lower().encode(e) in data for s in spelled for e in ('utf-8', 'utf-16-le')): return True
    return False

def main(args):
    if args not in (['mac'], ['windows']): sys.exit('usage: package_player.py <mac|windows>')
    windows = args[0] == 'windows'
    if not windows and not MAC: sys.exit('The Mac app can only be made on a Mac.')
    work = machine.workdir(); out = work / f'player-{args[0]}'; godot = machine.need('godot'); machine.link_all()
    name = re.search(r'(?m)^config/name="(.*)"$', (player / 'project.godot').read_text(encoding='utf-8'))[1]
    if out.exists(): shutil.rmtree(out)
    (out / 'templates').mkdir(parents=True); library(windows)
    preset, template, app = ('Windows Desktop', 'windows_release_x86_64.exe', out / f'{name}.exe') if windows else ('macOS', 'macos.zip', out / f'{name}.app')

    # Which build this is, for the line on screen and the F9 report; and the template, if it is not installed. Both are put back afterwards.
    git = lambda *a: subprocess.run(['git', *a], cwd=TOP, capture_output=True, text=True).stdout.strip()
    stamp = f"{git('rev-parse', '--short', 'HEAD')}{'+changes' if git('status', '--porcelain', '--untracked-files=no') else ''} {datetime.date.today()}"
    presets = player / 'export_presets.cfg'; before = presets.read_bytes(); tpz = Path(os.environ.get('GODOT_TEMPLATES') or work / 'godot-templates') / 'templates.tpz'
    try:
        machine.write(player / 'build.txt', stamp + '\n')
        if tpz.exists():
            with zipfile.ZipFile(tpz) as z, z.open('templates/' + template) as a, open(out / 'templates' / template, 'wb') as b: shutil.copyfileobj(a, b)
            machine.write(presets, with_template(before.decode(), preset, (out / 'templates' / template).resolve()))
        machine.import_project(player)
        r = subprocess.run([godot, '--headless', '--path', str(player), '--export-release', preset, str(app.resolve())], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, encoding='utf-8', errors='replace')
        print('\n'.join([l for l in r.stdout.splitlines() if l and not re.match(r'\[|.*(Godot Engine|savepack)', l)][-15:]))
        if not app.exists(): sys.exit('export failed')
    finally: presets.write_bytes(before); (player / 'build.txt').unlink(missing_ok=True)
    shutil.rmtree(out / 'templates')
    for f in out.rglob('*'):
        if f.is_file() and names_here(f.read_bytes()): sys.exit(f"{f} holds this computer's folder names")

    # What a tester reads first, the terms, and on Windows a way to start a pack without typing a command.
    terms = [f for f in ('LICENSE', 'COPYRIGHT.md', 'THIRD-PARTY-NOTICES.txt') if (TOP / f).exists()]
    for f in terms: shutil.copy(TOP / f, out)
    text = READ_ME.format(name=name, stamp=stamp, extract=EXTRACT if windows else '', credit=CREDIT if 'COPYRIGHT.md' in terms else '')
    if windows:
        (out / 'Play a pack.bat').write_bytes(BAT.replace('NAME', name).replace('\n', '\r\n').encode())
        text += 'Windows warns about an app it does not know: choose More info, then Run anyway.\nYou can also drop a .pack.zip file onto "Play a pack.bat" to start it directly.\n'
    else: text += 'macOS blocks an app it does not know: open System Settings, Privacy & Security, and choose Open Anyway.\nIt runs on Apple silicon and Intel Macs.\n'
    machine.write(out / 'READ ME.txt', text)
    made = work / f'player-{args[0]}.zip'; made.unlink(missing_ok=True)
    if MAC: run('zip', '-q', '-r', '-y', made.name, out.name, '-x', '*.DS_Store', cwd=work)  # keeps the links and permissions a Mac app needs
    else: shutil.make_archive(str(made.with_suffix('')), 'zip', work, out.name)
    print(f'made {out}'); print(*sorted(f'  {f.name}' for f in out.iterdir()), sep='\n'); print(f'{made} {made.stat().st_size // 2**20} MB')
if __name__ == '__main__': main(sys.argv[1:])
