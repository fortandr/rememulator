# Proving nothing changed

Read this before your first change after the game's state can be read, and before every report that says
something works. The remaster must play exactly as the original does: new pictures and sounds sit on top of a
game that is not altered. This guide says how to prove after each change that the game still reaches the same
state, the picture still matches, and it still runs at speed with unbroken sound, and how to report what you
did and did not prove.

## 1. Replay hashes

A scripted run plays an input script with no one at the controls and ends by printing two lines (the values
here and below are made up):

```
godot --headless --path packs/<name> -- --rom "$ROM" --script "$PWD/packs/<name>/scripts/walk.txt"
effects in step true
frames 1480 hash 5d1e0c9a47b2f386 changed tiles 0
```

`$ROM` is `$(cat packs/<name>/rom-path.local)`. Give the app full paths for `--rom`, `--script`, `--shots`,
`--marks` and `--record`; a relative one is read against the Godot project, not the folder you are in.

The hash is FNV-1a over the console's RAM, the cartridge RAM if `pack.json` says the game uses it, and the sprite
table. It covers the game's state, so it proves the game was not disturbed. It does not cover the picture, the
sound, or anything your own view draws; those need the checks below. The same script must give the same hash every
time, on any machine. If two runs of one build differ, something outside the inputs is reaching the game; stop and
find it before anything else.

Keep the expected results in `scripts/expected.txt`, which a check asserts against, one line for each script:

```
# name | extra options | frames | hash | changed tiles
walk  |                      | 1480 | 5d1e0c9a47b2f386 | 0
boss  | --set 2e=03@400      | 5230 | a07c33e19b54d2f1 | 0
```

Re-record a line only on purpose: when the script itself changed, when a test write it uses
changed, or when the player's emulator was updated. Say so in the hand-off note with the reason, and check immediately
before the change that every script still matched. Never re-record to make a failing check pass; a hash that
moved when you changed only how things look means your change reached the game.

Add a script whenever something new is covered: each stage section, each enemy, a death, a pause, the title left
idle. Scripts that use a test write to reach a late point carry the write in the options column.

## 2. Changed tiles

The last number is the pack's own count of background tiles that differ from the map its view was built from
(`_changed_tiles()` in `kit/godot/runner.gd`; 0 until your main script overrides it). It catches scenery that no
longer matches what the game is showing: a door that opened, a block destroyed, a stage whose map was captured
wrong. Record it beside the hash. A count that rises after a scenery change is a failure unless you can name the
tiles and the view shows the original there (see `08-scenery.md`).

## 3. Stills beside the original

The hash cannot see the picture. Take stills from scripted runs in a window (a run with no window draws
nothing useful and does not compile shaders):

- `--shots DIR --every N` saves a still every N frames; `--from F` starts later.
- `--original` shows the original picture only (F1 in live play); `--blocks` starts in the prototype's
  plain-block view (F3); `--overlay` lays the original
  picture over your view at half strength, drawn from the snapshot of the same frame (F2 in live play);
  `--toggle N` switches views every N frames, which tests the switch itself.
- `rom stills <rom> <script> <out-dir> <frame>...` gives the original picture, the picture without sprites and
  the sprites alone for chosen frames, with no Godot at all.

Use them two ways. For a new or changed look, put your view beside the original at the same frames
(`python3 kit/tools/approval_page.py stills out.html original=a.png new=b.png`), look at it yourself, and show the owner
before it goes in. For a change that should not alter the look (a refactor, a new version of the kit or player),
take the same stills before and after and compare the pixels with a small script of your own (the kit has none
yet). Two takes of one version are not always pixel-identical where effects use time or randomness, so take the
old one twice first and treat that difference as the floor.

## 4. Real time: speed and sound gaps

Scripted runs go as fast as they can. Add `--realtime` to run a script at the console's speed with sound; it
then also prints:

```
seconds 20.00 expected 20.02 sound gaps 0 dropped 0
```

Pass within 0.05 s of the expected time, 0 sound gaps, 0 dropped; rerun once on a busy machine before blaming a
change. Each gap also prints `sound gap at frame N`. `--slow-frames` prints every frame that took over 25 ms,
which tells you where. `--realtime --record /full/path/out.wav` keeps what was heard (without `--realtime` a
scripted run makes no game sound, so the file is silent), for comparing before and after, and for the owner: you
cannot hear, so a clean number proves no gaps, not that it sounds right.

These numbers depend on the machine. In the project this kit came from, the same build gave 0 gaps in three runs
and several in a fourth while other work was running. Before blaming a change: stop other heavy programs (ask the
owner whether anything else is running), rerun three times, and run the previous version the same way. If you
cannot get a quiet machine, report real time as not checked, with the reason.

## 5. Tests of the game's facts

Keep tests in the pack's `tests/` folder (it is left out of the shared file) that replay scripts with no window
and assert on what `facts.gd` reports: the snapshot's positions match the sprite table; empty slots are ignored;
the scroll never jumps; title, demo and pause are not reported as play; each item and weapon is reported when
taken; a wrong ROM is refused. Each is a script run with `-s`, which gets the same game the runner does:

```gdscript
extends SceneTree  # godot --headless --path packs/<name> -s tests/facts_test.gd -- <rom> <full path to a script>
func _init(): go.call_deferred()
func go():
	var a = OS.get_cmdline_user_args(); var ok = true
	PackGame.active(); var game = PackGame.new()
	if game.load_rom(a[0]) != "": print("ROM refused"); quit(1); return
	for buttons in Inputs.parse(FileAccess.get_file_as_string(a[1])):
		game.step(buttons); var s = game.snapshot(); var sprites = game.sprites()  # 64 sprites of y, tile, flags, x
		# compare s with sprites here, and set ok to false with a printed line when they disagree
	print("facts agree: ", ok); quit(0 if ok else 1)
```

`python3 kit/tools/test_tools.py` and `cargo test --release --manifest-path kit/core/Cargo.toml` check the kit itself; run them after
a new version of the kit, not after work on the pack.

## 6. Bugs found by playing become scripts

Live play is recorded: every session writes its inputs to `recordings/` in the working folder and prints the
file and final hash on closing. When the owner finds a bug by playing, take that recording, replay it with
`--script` until you see the bug, trim it, add it to the scripts with its expected line, and keep it after the
fix. Ask the owner to say roughly when it happened; do not ask them to reproduce it.

## 7. The game's own check script

The kit has no single check command; each pack has one script that runs everything and is run before every
commit. Adapt this skeleton, kept as `tools/check_all.py` in the pack (`tools/` is left out of the shared file; see
`13-sharing-a-pack.md`):

```python
"""check_all.py: any line saying DIFFERENT, FAILED or ERROR, or ending in false, is a failure."""
import re, subprocess, sys
from pathlib import Path
pack = Path(__file__).resolve().parent.parent; sys.path.insert(0, str(pack.parent.parent / 'kit/tools'))
import machine
rom = machine.read_path(pack / 'rom-path.local')  # the owner's ROM stays outside the pack; this file is not committed
walk = str(pack / 'scripts/walk.txt')
def show(title, wanted, *args, limit=300):
    print('==', title, flush=True)
    try: out = subprocess.run([machine.need('godot'), *args], cwd=pack, timeout=limit, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, encoding='utf-8', errors='replace').stdout
    except subprocess.TimeoutExpired: print('FAILED: stopped after', limit, 's'); return
    print('\n'.join(l for l in out.splitlines() if re.search(wanted, l)))
show('loads', 'ERROR', '--headless', '--path', '.', '--quit-after', '2')  # a script error would hang every run below
print('== replays', flush=True); subprocess.run([sys.executable, str(pack / 'tools/check_replays.py')])
show('facts', 'ERROR|: (true|false)$', '--headless', '--path', '.', '-s', 'tests/facts_test.gd', '--', rom, walk)
show('realtime', 'ERROR|^seconds|^frames|sound gap', '--path', '.', '--', '--rom', rom, '--script', walk, '--realtime')
```

`tools/check_replays.py` is put in a new pack by `new_pack.py` (from `kit/guides/templates/check_replays.py`);
change it as the game needs. For each line of the expected file, it runs the script with no
window and its extra options (split on spaces, so none may hold a space), under a time limit, take the last `frames … hash … changed tiles …` line, and
prints `ok` or `DIFFERENT` with what was found and expected. A run with any `ERROR` line, `effects in step false`
or no result line fails. `--record <name>` writes a new expected line for named scripts only. A minute of play replays in well under
half a minute with no window. A script
that deletes anything must refuse to run without its argument.

## Done when

- Every script in the expected file matches on frames, hash and changed tiles, after a fresh import.
- The pack's tests pass.
- A real-time run on a quiet machine is within 0.05 s of the expected time with 0 sound gaps and 0 dropped, or
  is reported as not checked.
- For anything that changed the look: stills beside the original were looked at, and the owner has seen them.
- The report lists "Checked" (with the numbers) and "Not checked" (with the reason) as two separate lists.

## Traps

- **Reporting a check you did not run.** "Should be unaffected" goes under "Not checked". Later sessions trust
  earlier notes only because the two lists were kept apart. Typical not-checked items: live play, a real
  controller, sound by ear, a section no script reaches.
- **A script error hangs a scripted run forever.** Run the project for two frames first, and put a time limit
  on every run in the check; do it in the script, as `check_replays.py` does.
- **No window means no shaders.** A shader error shows only in a windowed run. After touching a shader, take
  windowed stills.
- **Stale import.** After adding or changing a model, sound or texture, let Godot import
  (`godot --headless --path packs/<name> --import`) before checking, or you test the old files.
- **Test writes hide.** A script that needs `--set` to reach its point gives a different hash without it; keep
  the options in the expected file. A named cheat (`pack.json` "cheats") is made by the main script's
  `_cheats()`, which calls `game.cheat("name", arg)` on a chosen `frame` of a chosen script; say which in a
  comment on the expected line. `rom capture` cannot make one, so a capture of such a script needs `--set`.
