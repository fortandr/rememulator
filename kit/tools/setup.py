#!/usr/bin/env python3
# Rememulator. Copyright (C) 2026 Andrew Fort. GPL-3.0-or-later, with added terms: see COPYRIGHT.md.
"""setup.py: gets this computer ready for the kit, on macOS, Windows or Linux. Run it from the engine folder, once at the start
and again after moving the folder, or after putting a pack from elsewhere in packs/.

It says which of the programs the kit uses are here and how to install the others (it installs nothing itself), and
makes the links between folders. Rust, Godot, Python with numpy, and git are needed to run anything; on Windows so are
Microsoft's C++ build tools, which Rust uses. Blender (models) and ffmpeg (clips and sound samples) are needed only when
that work starts. Exit status 1 if a needed one is missing."""
import os, re, shutil, subprocess, sys
import machine
from machine import MAC, WINDOWS

missing = []
def version(program, *args):
    if not program: return ''
    try: r = subprocess.run([program, *(args or ['--version'])], capture_output=True, text=True, encoding='utf-8', errors='replace', timeout=60)
    except (OSError, subprocess.TimeoutExpired): return ''
    return (r.stdout.strip().splitlines() or [''])[0] if r.returncode == 0 else ''
def report(name, found, needed, how):
    if found: print(f'found    {name}: {found}')
    else:
        print(f'{"MISSING " if needed else "missing "} {name} ({"needed" if needed else "needed later"}): {how}')
        if needed: missing.append(name)
def how(mac, windows, other): return mac if MAC else 'run  ' + windows if WINDOWS else other
def cpp_tools():
    where = os.path.join(os.environ.get('ProgramFiles(x86)', r'C:\Program Files (x86)'), 'Microsoft Visual Studio', 'Installer', 'vswhere.exe')
    return version(where, '-latest', '-products', '*', '-requires', 'Microsoft.VisualStudio.Component.VC.Tools.x86.x64', '-property', 'displayName') if os.path.exists(where) else ''

rust = version(shutil.which('cargo'))
report('Rust', rust, True, how('install rustup from https://rustup.rs, then: rustup default stable', 'winget install Rustlang.Rustup', 'install rustup from https://rustup.rs, then: rustup default stable'))
if WINDOWS and '-gnu' not in subprocess.run(['rustc', '-vV'], capture_output=True, text=True).stdout if rust else WINDOWS:
    report('C++ build tools', cpp_tools(), True, 'run  winget install Microsoft.VisualStudio.2022.BuildTools --override "--wait --passive --add Microsoft.VisualStudio.Workload.VCTools --includeRecommended"   (several GB; asks for administrator rights)')
g = version(machine.godot())
report('Godot', g, True, how("install Godot 4.8 or newer from https://godotengine.org and put 'godot' on the PATH (or: brew install godot)", 'winget install GodotEngine.GodotEngine   (in a terminal opened with "Run as administrator", which it needs for the short name godot_console)', "install Godot 4.8 or newer from https://godotengine.org and put 'godot' on the PATH"))
if WINDOWS and g and not shutil.which('godot_console'):
    print('         the kit\'s tools will find it, but the guides\' commands need the name godot_console. To have it: winget uninstall GodotEngine.GodotEngine,\n'
          '         then install it again in a terminal opened with "Run as administrator".')
v = re.match(r'(\d+)\.(\d+)', g)
if v and (int(v[1]), int(v[2])) < (4, 8): print(f'TOO OLD  Godot {g}: the kit needs 4.8 or newer'); missing.append('Godot')
report('Python', sys.version.split()[0], True, '')
try: import numpy; n = numpy.__version__
except ImportError: n = ''
report('numpy', n, True, how('python3 -m pip install numpy (if it says externally managed: brew install numpy)', 'python -m pip install numpy', "python3 -m pip install numpy, or your system's python3-numpy package"))
report('git', version(shutil.which('git')), True, how('xcode-select --install', 'winget install Git.Git', "install git with your system's package manager"))
report('Blender', version(shutil.which('blender')), False, how("install Blender from https://www.blender.org and put 'blender' on the PATH", 'winget install BlenderFoundation.Blender', "install Blender from https://www.blender.org and put 'blender' on the PATH"))
report('ffmpeg', version(shutil.which('ffmpeg'), '-version'), False, how('brew install ffmpeg', 'winget install Gyan.FFmpeg', "install ffmpeg with your system's package manager"))

made = machine.link_all()
print('links    ' + (', '.join(str(p.relative_to(machine.TOP)) for p in made) + ' made' if made else 'all in place'))
if missing: print(f'\nInstall what is missing ({", ".join(missing)}), open a new terminal, and run this again.'); sys.exit(1)
