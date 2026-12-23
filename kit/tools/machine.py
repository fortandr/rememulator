# Rememulator. Copyright (C) 2026 Andrew Fort. GPL-3.0-or-later, with added terms: see COPYRIGHT.md.
"""machine.py: what the kit's tools share: where things are, finding the programs, and the links between folders.
Works on macOS, Windows and Linux, with nothing but Python."""
import glob, os, re, shutil, stat, subprocess, sys
from pathlib import Path

KIT = Path(__file__).resolve().parent.parent
TOP = KIT.parent
WINDOWS = sys.platform == 'win32'
MAC = sys.platform == 'darwin'
PYTHON = 'python' if WINDOWS else 'python3'  # what a person types

for stream in (sys.stdout, sys.stderr):  # Windows would stop at a letter its old code page lacks
    if hasattr(stream, 'reconfigure'): stream.reconfigure(encoding='utf-8', errors='replace')

def _look_further():
    """Programs are often installed without being on the PATH, or after this terminal was opened."""
    home = Path.home(); places = [home / '.cargo/bin']
    if WINDOWS:
        places += [Path(os.environ.get('LOCALAPPDATA', home / 'AppData/Local')) / 'Microsoft/WinGet/Links']
        places += [Path(p) for p in sorted(glob.glob(os.path.join(os.environ.get('ProgramFiles', r'C:\Program Files'), 'Blender Foundation', 'Blender*')), reverse=True)]
    else: places += [Path('/opt/homebrew/opt/rustup/bin'), Path('/usr/local/opt/rustup/bin')]
    have = os.environ.get('PATH', '').split(os.pathsep)
    os.environ['PATH'] = os.pathsep.join(have + [str(p) for p in places if p.is_dir() and str(p) not in have])
_look_further()

def winget_godot(root):
    """Godot's console program where winget unpacks it: without administrator rights winget gives it no short name."""
    found = glob.glob(os.path.join(glob.escape(str(root)), 'GodotEngine.GodotEngine_*', 'Godot_v*_console.exe'))
    return max(found, key=lambda p: [int(n) for n in re.findall(r'\d+', os.path.basename(p).split('-')[0])], default=None)

def godot():
    """The Godot program, or None. On Windows the console one: the other prints nothing to a terminal."""
    if os.environ.get('GODOT'): return os.environ['GODOT']
    if not WINDOWS: return shutil.which('godot')
    return shutil.which('godot_console') or winget_godot(Path(os.environ.get('LOCALAPPDATA', '')) / 'Microsoft/WinGet/Packages') or shutil.which('godot')

def need(name):
    """The full path of cargo or godot; stops with what to do if it is not there."""
    found = godot() if name == 'godot' else shutil.which(name)
    return found or sys.exit(f"'{name}' was not found. Run {PYTHON} kit/tools/setup.py to see what is missing.")

def workdir():
    """Where captures, recordings and other working files go: the path in work-path.local, else captures/."""
    named = TOP / 'work-path.local'
    path = named.read_text(encoding='utf-8-sig').strip() if named.exists() else ''
    return Path(path) if path else TOP / 'captures'

def read_path(file):
    return Path(file).read_text(encoding='utf-8-sig').strip()

def write(path, text):
    with open(path, 'w', encoding='utf-8', newline='\n') as f: f.write(text)

def build(folder, *options):
    if subprocess.run([need('cargo'), 'build', '--quiet', *options], cwd=folder).returncode: sys.exit('The build failed; the messages above say why.')

def import_project(folder):
    """Godot must meet a project's files once. The first time, it complains of classes it has not met yet."""
    subprocess.run([need('godot'), '--headless', '--path', str(folder), '--import'], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

# Links. The player, the prototype and every pack see kit/godot/ as a folder of their own. On Windows such a link is a
# junction, which needs no administrator rights. It holds a full path, so it breaks when the engine folder is moved.

def is_link(path):
    try: s = os.lstat(path)
    except OSError: return False
    return stat.S_ISLNK(s.st_mode) or getattr(s, 'st_reparse_tag', 0) == 0xA0000003  # a junction

def remove_link(path):
    """Removes the link and never what it points to."""
    if not is_link(path): raise ValueError(f'{path} is not a link')
    try: os.unlink(path)
    except OSError: os.rmdir(path)

def _hide_from_git(path):
    """Git holds a link where Windows now has a junction. Tell it to leave that alone, or it offers to commit the kit twice."""
    git = lambda *a: subprocess.run(['git', *a], cwd=path.parent, capture_output=True, text=True, encoding='utf-8', errors='replace')
    if not shutil.which('git') or git('ls-files', '--error-unmatch', path.name).returncode: return
    git('update-index', '--skip-worktree', path.name)
    inside = git('rev-parse', '--show-prefix').stdout.strip(); exclude = path.parent / git('rev-parse', '--git-path', 'info/exclude').stdout.strip()
    line = f'/{inside}{path.name}/'; old = exclude.read_text(encoding='utf-8') if exclude.exists() else ''
    if line not in old.splitlines():
        exclude.parent.mkdir(parents=True, exist_ok=True); write(exclude, old + ('' if not old or old.endswith('\n') else '\n') + line + '\n')

def link(path, target):
    """Makes path a link to the folder target. Repairs a broken link, and the text file Git leaves on Windows in place of
    one. Never touches a real folder. Returns True if anything was changed."""
    path, target = Path(path), Path(target); target.mkdir(parents=True, exist_ok=True)
    if path.is_dir() and os.path.samefile(path, target): return False
    if is_link(path): remove_link(path)
    elif path.is_file() and path.stat().st_size < 200 and path.read_text(encoding='utf-8', errors='replace').strip().startswith('..'): path.unlink()
    elif path.exists(): sys.exit(f'{path} should be a link to {target}, but something else is there. Move it away and run this again.')
    if WINDOWS:
        import _winapi
        _winapi.CreateJunction(str(target), str(path)); _hide_from_git(path)
    else: os.symlink(os.path.relpath(target, path.parent), path)
    return True

def link_pack(pack):
    return [p for p, t in ((pack / 'kit', KIT / 'godot'), (pack / 'console', TOP / 'player/bridge/target')) if link(p, t)]

def link_all():
    """Every link of the engine folder, and of the packs that use the player's console."""
    made = [p for p in (KIT / 'prototype/kit', TOP / 'player/kit') if p.parent.is_dir() and link(p, KIT / 'godot')]
    for ext in sorted(TOP.glob('packs/*/console.gdextension')): made += link_pack(ext.parent)
    return made
