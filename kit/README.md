# The Rememulator kit

What packs for Rememulator are made with, called "the kit" throughout these documents and kept in the folder `kit/`. With the player beside it (`player/`, the app "Rememulator"), it runs an unmodified NES game in an
emulator, reads what the game is doing from its memory, and lets a pack replace what is seen and heard.

## If you are a person, start here

You make the choices and judge the result; an AI coding agent (Claude Code, Codex or another that can run commands
on your computer) does the technical work, with as much of your own hand in it as you like. You need a Mac or a Windows PC, your own ROM file of the game, and that agent.

1. Open the agent in the engine folder, the one that holds `kit/`, `player/` and `packs/`.
2. Say: **"Read kit/START-HERE.md and help me remaster my game."**

It checks the machine and tells you what to install, asks for your ROM, and within the first session shows you your own
game standing out in 3D, before anything has been made for it. Then it goes in this order, and stops for you at each:

| Step | What you see | What you are asked |
|---|---|---|
| Prove the data | named boxes following things in the game | to play for a minute while it records |
| Blockout | a plain box moving exactly with your hero | whether the controls feel right |
| First model | your hero in 3D, beside the original sprite | to pick from lettered pictures |
| Then one thing at a time | enemies, effects, scenery, music, sound | to pick each one by eye or ear |

Side-scrolling games suit it best (see Scope). Nothing you make changes the game itself, and nothing is shared or
published unless you say so.

- `core/`: the emulator wrapper and the `rom` program.
- `bridge/`: what the player's console is made of.
- `godot/`: the runner, the prototype view built on it, and `PackGame`, the game a pack is given.
- `tools/`, `guides/`, `prototype/`, `lookbook-template/` (the look book a new pack starts with).

Nothing in this folder may name or depend on a particular game.

Starting a new game? Read `START-HERE.md`. The method is in `guides/`. Run every command from the engine folder,
the one that holds `kit/`, `player/` and `packs/`. Frame numbers: `rom stills`, `rom palette`, `--shots` file
names and the `@FRAME` of `--set` count from 1 (frame N is the state after N frames); rows of a capture, and
frame numbers given to `find_address.py` and `stage_map.py`, count from 0.

## Set up the computer

| | Mac | Windows 10 or 11 (64-bit) |
|---|---|---|
| Python 3 | `brew install python`, or python.org | `winget install Python.Python.3.14` |
| git | `xcode-select --install` | `winget install Git.Git` |
| Rust | <https://rustup.rs>, then `rustup default stable` | `winget install Rustlang.Rustup` |
| C++ build tools | come with the line for git | `winget install Microsoft.VisualStudio.2022.BuildTools --override "--wait --passive --add Microsoft.VisualStudio.Workload.VCTools --includeRecommended"` (several GB; asks for administrator rights) |
| Godot 4.8 or newer | `brew install godot` | `winget install GodotEngine.GodotEngine`, in a terminal opened with "Run as administrator" (without that it gets no short name to type) |
| numpy | `python3 -m pip install numpy`, or `brew install numpy` | `python -m pip install numpy` |
| Later: Blender, ffmpeg | blender.org; `brew install ffmpeg` | `winget install BlenderFoundation.Blender`; `winget install Gyan.FFmpeg` |

Put Python in first, open a new terminal, and in the engine folder run `python3 kit/tools/setup.py` (Windows: `python kit/tools/setup.py`).
It says what is still missing, and makes the links between folders. Run it again after moving the engine folder, and after
putting a pack from somewhere else in `packs/`.

**On Windows, three things differ in every command in these documents:**

- Write `python` where they say `python3`.
- Write `godot_console` where they say `godot`. Both are installed; `godot` prints nothing to the terminal and does not wait.
- Use PowerShell or Git Bash, not the old Command Prompt: `"$(cat file)"` works in the first two only. If the path of your
  ROM or folders holds letters outside English, use Git Bash or PowerShell 7; the PowerShell that comes with Windows misreads them.

## The pieces

| Piece | What it is |
|---|---|
| The player (`player/`) | The one app. It holds the emulator, the runner, sound and input, and loads a ROM and the pack that matches it. |
| The kit (`kit/`) | The making side: the prototype, the tools that find addresses, capture and replay, and the guides. |
| A pack (`packs/<name>/`) | Everything about one game: what its memory means, its scenes and scripts, models, sound. No compiled code and nothing from the ROM. Its maker's own Git repository. |
| The ROM | The user's own file. Never part of any of the above. |

## The prototype

`tools/prototype.py <rom>` plays any NES ROM with nothing known about it, in real time, in two views worked out
from the picture alone (`core/src/shapes.rs`):

- **Pixel art** (the view it opens in): the game's own pixel art stood out in 3D, everything by the same amount,
  with a status bar left flat so it stays readable. It does not guess what is level and what is scenery: sorting
  those into layers is the first thing a pack does. (F4, or `--layers`, switches on an experimental guess that
  sets back whatever characters walk in front of. It is wrong somewhere in most games.)
- **Blocks** (F3, or `--blocks`): one plain block for each background tile and one for each sprite, where the game
  draws them. The clearer view for seeing what is a tile and what is a sprite.

In the player, Settings, Picture keeps one of the two, or the original picture, for ROMs without a pack.
F1 switches between the new view and the original picture; F2 lays the original over the new view.
Tab or Shift is SELECT, and Esc opens the menu. The player shows the same thing for a ROM
that has no pack: `godot --path player -- --rom <rom>` (once `tools/new_pack.py` has been run, which gets the player ready).

`prototype.py <rom> --marks <full path>/marks.json` also draws a named box wherever memory says a thing is, from
a file written by `tools/discover.py --marks` or by hand (the format is at `mark_rect` in `godot/prototype.gd`).
The ROM may be a `.zip` here; the other tools need the `.nes` file.

## A pack

`tools/new_pack.py <rom> <Name>` builds the shared tools and makes `packs/<name>/`, a Godot project:

- `pack.json`: `name`; `rom_sha1`, a list of the SHA-1 (without header) of each ROM accepted; `uses_cart_ram`;
  `player`, the player version the pack needs; `facts`, the facts script. Optional: `sound` (where a song is
  asked for, which songs are replaced, which channels effects have taken, when a replaced effect's channel is
  left out; see `guides/09-music-and-sound.md`), `cheats` (named test-only writes), `scene` (the main scene,
  `res://main.tscn` if not given) and `screen_space_aa`. An address or value is a whole number, or text holding
  one in hex (`"0x00F0"`).
- `facts.gd`: `func snapshot(w: PackedByteArray) -> Dictionary`, where `w` is the console's 2 KB of RAM after a
  frame. It returns what is happening as named values (`guides/03-finding-the-games-facts.md`).
- `main.gd` and `main.tscn`: the main script `extends Prototype` (plain blocks for whatever it does not yet draw
  itself) and overrides the functions listed at the top of `godot/runner.gd` (`_own_shapes` and `_tile_blocks` are in `godot/prototype.gd`). The runner makes the game itself
  when the project has a `pack.json`; a pack has no `_new_game()`.
- The pack's own scripts, models, shaders, sound and `assets.json`, and the maker's documents.

Run it while making it: `godot --path packs/<name> -- --rom "$(cat packs/<name>/rom-path.local)" --work
"$(python3 kit/tools/workdir.py)"`, with the options below. Share it: `python3 kit/tools/make_pack.py packs/<name> <out>.pack.zip` builds one file, played with
`godot --path player -- --pack <file> --rom <rom>` (`guides/13-sharing-a-pack.md`).

## Before a pack exists

- `tools/setup.py`: which of the programs above are present, how to install the rest, and the links between folders.
- `core/target/release/rom` (build with `cargo build --release --manifest-path kit/core/Cargo.toml --bin rom`):
  `rom report <rom> [--still out.png] [--frames N]`, `rom stills <rom> <script> <out-dir> <frame>...`,
  `rom palette <rom> <script> <frame> [--png out.png]`, `rom capture <rom> <script> <out-dir>`. See
  `core/src/rom.rs`.
- `lookbook-template/`: the look book, a folder of reference material for a game's look and sound, which
  `new_pack.py` copies to `packs/<name>/lookbook/`.

## Input scripts

One line for each run of frames: `<frames> <buttons joined by +, or ->`, with `#` starting a comment. A second
controller's buttons follow a `|`. The buttons are A, B, SELECT, START, UP, DOWN, LEFT and RIGHT. Put one space
between the count and the buttons:

```
60 -
12 RIGHT+A
30 RIGHT | B+LEFT
```

A scripted run (`--script file`) plays one and ends by printing `effects in step true` and then
`frames N hash H changed tiles T`. The hash is FNV-1a over the console's RAM, the cartridge RAM if the pack says
`uses_cart_ram`, and the sprite table. Record it; it must come out the same every time, on any machine.

**Live play is recorded.** Every played session writes what was pressed, in this format, to `recordings/` in the
working folder, and prints `recorded <file> frames N hash H` in the terminal when the game closes. Replaying the
file with `--script` reaches the same point. `--no-record` turns this off.

## The menu, which every pack gets

Esc or a pad's left shoulder button pauses the game and opens it: volume, full screen, the two views, high or low graphics,
keys and buttons for each player, restart, fault report. The game also pauses when its window is left. A pack does
nothing for this, and must keep out of its way: do not use Esc, F1 to F4, F9, F11 or the shoulder buttons. What a pack may do:

- A pack starts with two controllers, and player two has a page of controls. For a game with one player, override
  `_controllers()` to return 1: then every connected pad plays as player one.
- `_view_button()` gives a game button to switching views, and keeps it from the game. Return it only during play, or a title
  screen that uses it stops working: `return Inputs.BITS.SELECT if current.get("mode") == "play" else 0`.
- **Low graphics** turns off smoothing and contact shading, draws 3D at three quarters size and makes shadows
  coarser. A pack with costly parts of its own overrides `set_low(low)`, calls `super.set_low(low)`, and switches them too. Try
  both before sharing.
- Do not set the volume or mute of the `Master` bus or `get_tree().paused`; the menu owns them. The pack's own nodes stop
  with the game as long as they are left at the usual process mode.
- Scripted runs never open it and never read the person's settings, so replays and stills are the same everywhere.

## The working folder

Captures, recordings and other working files go in the folder named in `work-path.local` in the engine folder
(one line, a path; not committed), or `captures/` there without that file. `tools/workdir.py` prints it, and
`prototype.py` records there. A pack run from its own folder finds `work-path.local`,
but without that file its recordings go to Godot's own folder for the app: give it `--work "$(python3 kit/tools/workdir.py)"` always.

## Test writes

`--set ADDR=VALUE@FRAME` (hex address and value; several joined by commas) and a pack's named cheats write to
memory. A cheat is listed in `pack.json` and made from the main script's `_cheats()` with
`game.cheat(name, arg)`. Both work only in a scripted run: the console refuses them until `scripted(true)` is
called, which the runner does only for `--script`. They are made to the game and to the hidden copy that yields
sound effects, so the two stay in step.

```
"cheats": {"lives": [{"writes": [["0x0031", 9]]}], "item":  [{"arg": 1, "writes": [["0x00C2", "0x80"], ["0x00C3",
{"copy": "0x00C5"}]]}, {"writes": [["0x00C2", 0]]}]}
```

(Made-up addresses.) A name's first entry whose `arg` matches, or that has none, is applied; each write is
`[address, value]` or `[address, {"copy": address}]`.

## The picture without sprites

`game.background_picture()` gives the current picture with the sprites taken out, so that a replacement for one
sprite can be shown on the original background. The pixels under each sprite are drawn again from video memory
as it stands at the end of the frame.

## Tools

- `core/target/release/rom capture <rom> <script> <out-dir>` writes memory, the sprite table, the tile maps and
  the inputs for every frame. It takes `--set`, not cheats. The hash it prints always covers cartridge RAM, so
  it can differ from the pack's own.
- `tools/find_address.py`: finds where a game keeps something, from a capture: the address that follows a
  sprite, that changes on given frames, that holds given values, or that counts.
- `tools/stage_map.py`: gathers a level's background tiles from a capture, given where the game keeps its scroll
  (`--scroll`, and `--scroll-y` for a level that also scrolls up and down).
- `tools/approval_page.py`: one page of stills side by side, or of sounds with a player each, to pick from.
- `tools/discover.py`: a first guess at positions, button responses and counters from one capture, written as a
  draft memory map of candidates and, with `--marks`, a marks file.
- `tools/mem.py`: loads a capture into arrays, for a script of your own.
- `tools/make_pack.py`: builds the one file a pack is shared as.
- `tools/test_tools.py`: checks the capture tools on made-up captures.
- `tools/test_kit.py`: goes from a ROM to a shared pack, with no window, on a ROM made there and then. Run it after changing
  the kit, on each system you have.
- `tools/machine.py`: what the tools share: folders, finding programs, links.
- `tools/notices.py`: writes `THIRD-PARTY-NOTICES.txt` again. Run it when the Rust packages or the Godot version change.

## Runner options

After `--`: `--rom FILE`, `--script FILE`, `--set ...`, `--shots DIR --every N --from N`, `--size WxH`,
`--toggle N`, `--overlay`, `--original`, `--blocks`, `--marks FILE`, `--realtime`, `--record out.wav`, `--saves FILE`
(start from this saved game; a recording's first lines say if it needs one),
`--slow-frames`, `--work DIR`, `--no-record`, `--no-pause` (play on when the window is left); in the player, `--pack FILE`. See `godot/runner.gd`. Give every
file and folder as a full path: a relative one is read against the Godot project.

## Scope

The kit is built for 2D side-scrolling games first: levels that scroll sideways, with or without a fixed score
bar. Levels that scroll up and down are partly covered (see Limits). Top-down and single-screen games run, and
the prototype shows them, but nothing has been tried on one.

## Limits

- Packs have been made on macOS only. On Windows, GitHub's test machines go the whole way with a tiny made-up ROM and no
  window: set-up, a new pack, replays, the shared file, the player. Nobody has yet made a pack, or seen the picture, heard the sound or
  used a controller, on a real Windows PC.
- `tools/package_player.py <mac|windows>` makes the player as a stand-alone app. The Windows one has been run under Wine
  and, with no window, on GitHub's Windows machines; not yet on a real Windows PC.
- Packs are not sandboxed. A pack carries script, which can read files and use the network; load only packs
  from people you trust.
- Two games have been through the prototype, and one through a pack.
- Creators write no Rust, but Rust is needed once to build the shared tools, which `new_pack.py` does.
- `facts.gd` is given the console's 2 KB of RAM only. Cartridge RAM can be read a byte at a time from the main
  script with `game.peek(address)`.
- The prototype follows the picture, not the game's objects: a thing drawn with six sprites is six blocks, and
  a wall drawn with patterned tiles stands as far out as the floor. A band the game holds still while the level
  scrolls sideways (a score bar) keeps its own grid; a band scrolled differently up and down does not yet.
- Up-and-down scrolling: `stage_map.py --scroll-y` builds a map of a level that scrolls both ways, and the
  prototype follows the whole picture's scroll either way. `game.background(column)`, which a pack's view reads
  its level through, is sideways-only, and a pack cannot change that. None of this has been tried on a real
  game that scrolls up and down.
- The picture without sprites is wrong under sprites wherever a game changes scroll, graphics or palette
  part-way down the screen, in the part drawn before the change.
- Two controllers, no other devices. The second connected pad is controller two, unless the pack overrides `_controllers()`
  to return 1.
- Test writes to cartridge RAM do not reach boards that answer reads of that memory themselves.
