# <Name of the project>

<!-- kit/tools/new_pack.py puts this in a new pack (packs/<name>/) as AGENTS.md. Fill it in. How to fill and keep it:
     kit/guides/01-project-brief.md. Delete these comments as you fill each part. Write "not yet known" where
     that is the truth. Mark anything the agent chose or inferred with [my call]. -->

<One or two sentences: which game, and what this project does to it.>

Read `HANDOFF.md` before starting any task, and update your section of it after each set of changes. Standing
rules for working with the owner are in `RULES.md`; read them too.

## Set-up (delete this part when every box is ticked)

<!-- kit/START-HERE.md fills these in as it goes, from set-up-notes.md in the working folder for the steps
     before the pack existed. A session that finds a box empty resumes there. -->

- [ ] machine checked
- [ ] ROM reported (`rom report`); working folder set: <path, or "captures/">
- [ ] prototype shown; first recording: <file>
- [ ] what the owner wants (written below)
- [ ] first thing to replace: <...>
- [ ] one agent or two: <...>
- [ ] pack made (`kit/tools/new_pack.py`) and made a Git repository; templates copied
- [ ] look book filled in; `lookbook/private/` shown as ignored
- [ ] first capture, draft memory map and marks: <files>

## What we are building and why

<Which game and which release. What is replaced (picture, sound) and what stays (the original game decides
everything that happens). What the owner wants it to feel like, in their own words where you have them.>

## The story and the look

<The setting and story as a few bullets. Give the source of each fact; where sources disagree, say so.>

- **When and where:**
- **What is at stake:**
- **Who the player is:**
- **How the game is laid out:** <stages, bosses, ending>

**The look the owner asked for:** <their words, quoted, with dates>

**What this means for how things look** (the agent's reading, not the owner's decision):

- <one inference per bullet; remove the mark from any the owner confirms>

Reference material is in the look book, `lookbook/` (`lookbook/README.md` has one entry per item). Read it before
making any model, effect, scene or sound.

Sources: <links or document names>

## How it works

```
<a small diagram: ROM -> the player (emulator) -> facts.gd (what memory means) -> the runner and prototype
 (kit/godot) -> this pack's view (main.gd and its scripts); anything not yet replaced stays a plain block
 there, and F1 shows the original picture>
```

- **The game is the only source of truth.** Every address is in `docs/memory-map.md`, with its evidence, and
  is used only in `facts.gd` and `pack.json`.
- **Mixing old and new.** <how the original picture and the new view are combined; the key that switches>
- **Scenery.** <where stage maps come from, if any yet>
- **Sound.** <what plays from the original, what is replaced; the table is `docs/sound-inventory.md`>
- **Testing.** Recorded inputs are in `scripts/`; their expected hashes are in `scripts/expected.txt`.

## Stack

| Piece | Version | Notes |
|---|---|---|
| Player and kit | | <the engine folder's commit; the `player` number in `pack.json`> |
| Godot | | |
| Models | | |
| Tools | | |
| Machine | | |

Accepted ROM: <release, region, mapper, program and graphics sizes, cartridge RAM or none, from `rom report`>.
Other files are refused, because memory addresses may differ between releases.

What is finished and what is open is kept current in `HANDOFF.md`, under "Where things stand".

## Hard rules

- The ROM is never copied into this pack, bundled, or committed. `rom-path.local` holds the path to the
  owner's copy.
- Nothing writes to the played game's memory. Test writes are for scripted runs only.
- No scan or photograph of a box, manual or other published artwork is committed. Such material goes in
  `lookbook/private/`, which Git ignores and the shared pack file leaves out.
- <the owner's own rules about the result, each with its date and "owner's rule">

## Layout

This file is at the top of the pack, `packs/<name>/` in the engine folder, which also holds `kit/` (tools and
guides) and `player/` (the app). Nothing about this game is ever added to those two. Paths below are in the pack;
commands are run from the engine folder.

| Path | What it is |
|---|---|
| `pack.json` | The game's name, the accepted ROM's SHA-1, the player version needed, sound rules, test writes. |
| `facts.gd` | What the game's memory means. With `pack.json`, the only place that holds addresses. |
| `main.gd`, `main.tscn` | The view. It extends the kit's `Prototype`. |
| `assets.json` | The replacement songs and sound effects. |
| `scripts/` | Recorded inputs, and `expected.txt` with their hashes. Not in the shared file. |
| `docs/` | `memory-map.md`, `sound-inventory.md`, `marks.json`. Not in the shared file. |
| `tests/` | Tests of the facts. Not in the shared file. |
| `lookbook/` | Reference material for the look and sound. `lookbook/private/` is never committed. |
| `kit`, `console` | Links to the kit's scripts and the player's console. Never edited here. |
| | |

Working files (captures, recordings) go in <the folder `kit/tools/workdir.py` prints>.

## Build, run, check

```
godot --path packs/<name> -- --rom "$(cat packs/<name>/rom-path.local)" --work "$(python3 kit/tools/workdir.py)"
                           # play; keys: Esc menu, F1 switch views, F2 overlay
godot --headless --path packs/<name> --import    # after adding or changing a model, sound or texture
<test command>
<replay check command>     # what a passing run prints
```

<One or two sentences: what must never change between runs, and where the expected values are recorded.>

## Things that bite

- <a specific trap, and the way round it; one line each; add at once, delete when its cause is fixed>
