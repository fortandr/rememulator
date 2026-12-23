# Start here

You are an AI coding agent, and someone has asked you to help them remaster an NES game with the
Rememulator kit ("the kit" from here on). Read this file first and do what it says, in order. Ask one question at a time,
in plain words, and in more technical ones if that is how they write to you.

**Only what is under `kit/`, and your own pack, is about your game.** The `README.md`, `CONTRIBUTING.md` and
`COPYRIGHT.md` beside it are about the kit and the player themselves: leave them alone for this work.

**If a folder under `packs/` already holds an `AGENTS.md`, that pack has been started.** Ask the owner
whether to go on with that game or begin another; for another, carry on below. To go on, read that file, and come back here only for the steps its "Set-up" list shows as not done. If there is no such folder but the working
folder (`kit/tools/workdir.py` prints it) holds `set-up-notes.md`, a session stopped before step 5: read the
notes and go on from the first step they do not cover.

**What the kit does.** The owner's own, unmodified ROM runs in an emulator inside one shared app, the player
("Rememulator"). Every frame the player reads what the game is doing from its memory, and a pack you build
with the owner shows and sounds it anew. A pack is everything about one game: what its memory means, its 3D
scenes and scripts, models and sound. It holds no compiled code and nothing from the ROM. The game is never
changed. Whatever is not yet replaced shows as plain blocks in the new view, and one key (F1) switches
to the original picture at any time. The ROM is the owner's file: record where it is, never copy it into a
pack, never commit it, and never look for or download a ROM for anyone.

**What it suits.** Side-scrolling games first. Levels that scroll up and down are partly covered: the stage-map
tool reads them, but they have not been tried on a real game. Say so to the owner if their game is of another
kind.

**Layout.** One folder, the engine folder, holds `kit/` (this folder: tools, guides, the prototype), `player/`
(the app) and `packs/` (one folder for each game). Run every command in this file and in the guides from the
engine folder. The pack you make will be `packs/<name>/`; it is the owner's own Git repository, which the
engine's repository ignores. In the guides, a path that does not start with `kit/`, `player/` or `packs/` is
inside the pack folder.

**The machine, and what is not there yet.** macOS and Windows; people have made packs
on macOS only so far (`kit/README.md`, Limits). **On Windows, read "Set up the computer" in `kit/README.md` first:** commands here
are written `python3` and `godot`, which there are `python` and `godot_console`. The first
builds download Rust packages, so they need a network and take several minutes each; tell the owner before
starting one. You and the owner write no Rust: it is needed only to build the shared tools once. While a pack is
being made the player runs through the Godot program; for the people it is shared with,
`kit/tools/package_player.py` makes a stand-alone app for Mac or Windows. Packs are not sandboxed: a pack's
scripts can do anything a program can, so only packs from people the owner trusts should be loaded. Two games
have been through the prototype and one through a pack.

## 1. Check the machine

1. Run `python3 kit/tools/setup.py`. It also makes the links between folders. (No Python at all? Install that first: `kit/README.md`,
   "Set up the computer".) Tell the owner what is missing and how to install it. Rust, Godot,
   Python with numpy and `git` are needed now, and on Windows the C++ build tools; Blender and ffmpeg only when models, clips or sound
   samples are made.
2. Build the ROM tool: `cargo build --release --manifest-path kit/core/Cargo.toml --bin rom`. If `cargo` is not found although the
   check found Rust, use the folder it is in, usually `~/.cargo/bin`, or open a new terminal.
3. There is no example pack to run yet: the owner's own game in step 3 is the first thing they will see working.

## 2. Ask about the ROM

1. Ask where large working files (captures, stills, recordings) should go. If they name a folder, write its
   full path (from `/`, or `C:\` on Windows; not `~`), alone on one line, into `work-path.local` in the engine folder. Otherwise it is `captures/` there.
   `kit/tools/workdir.py` prints whichever it is. Until the pack exists (step 5), write every answer into
   `set-up-notes.md` in that folder as you get it, so a later session can resume where this one stops.
2. Ask which game it is and, if they know, which release (region and revision).
3. Ask where the file is on their machine. The tools need the `.nes` file itself: if theirs is a `.zip`, ask
   them to unzip it beside the original and give you that path.
4. Find out the rest yourself:
   `kit/core/target/release/rom report <rom> --still "$(python3 kit/tools/workdir.py)/title.png"`.
   It prints the SHA-1 without the header, the mapper, whether there is a battery, whether cartridge RAM was
   written, and 60 or 50 Hz, and writes a still. Show the owner the still. If the report fails (not an NES
   file, or a mapper the emulator does not have), say so now, before any work is spent.

## 3. Show them the prototype

Tell the owner a window will open, then run `python3 kit/tools/prototype.py <rom>`. **Run it, and every
command that opens the game to be played, in the background or with a long time limit:** it ends only when the owner closes the
window, and the first run builds for some minutes before it opens. They play their game with nothing
known about it yet, in either of two views worked out from the picture alone:

- **Pixel art** (the view it opens in): the game's own pixel art stood out in 3D, everything by the same amount.
  It does not guess what is level and what is scenery; that is for the pack to say. (F4 switches on an
  experimental guess, which is wrong somewhere in most games.)
- **Blocks** (F3, or start with `python3 kit/tools/prototype.py <rom> --blocks`): one plain block for each background tile
  and one for each sprite, where the game puts them, moving as they play.

Keys: arrow keys, Z is B, X is A, Enter is START; a connected pad also works. Tab or Shift is
SELECT. F1, or a pad's right shoulder button, switches between the new view and the original picture; F2 lays the original
over the new view. Esc, or the left shoulder button, opens the menu: sound, picture, controls, restart. The game
pauses by itself when its window is left. A second pad is player two. A pack whose game ignores SELECT during play may give it to switching views
(`_view_button()`, `kit/README.md`).

Ask them to play about a minute of the first stage: move both ways, jump, and press each button several times
with a pause between. Then close the window.

Say what it is and is not. It is the mapping the remaster is built on, shown before anything is known about the
game. It is not a look. From here the two of you replace things a kind at a time.

When the window closes, the command prints `recorded <file> frames N hash H`. Keep that file: it is the first
input script, and replaying it reaches exactly the same point. (No such line? Take the newest file in `recordings/` in the
working folder: it is written as they play.)

## 4. Ask what they want

1. What the game is to them, and what the remaster should feel like, in their own words. Keep their words.
2. What reference material they have for the look: concept drawings, manual or box imagery, screenshots,
   textures, palettes. Only ask and note it now; it goes into the pack's look book in step 5.
3. What to replace first. Suggest the player's sprite in the first stage.
4. Whether one agent or two will work on the pack. The hand-off log is made either way; with two it gets a
   notes section and a table row for each.

## 5. Make the pack

1. Run `python3 kit/tools/new_pack.py <rom> <Name>`, where `<Name>` is the game's name as one word with a capital first
   (`SuperMario` makes `packs/super-mario/`). It builds the shared tools, then makes the pack: a Godot project
   holding `pack.json` (the game's name, the SHA-1 of the ROM it accepts, the player version it needs), `facts.gd`
   (what the game's memory means: nothing yet), `main.gd` (which extends `Prototype`, so the pack starts as the
   prototype), `rom-path.local` (the ROM's path), a `.gitignore`, the project's papers, an empty `scripts/`, and `lookbook/` (the
   look book: reference material for the look and sound, from `kit/lookbook-template/`).
2. Make it the owner's repository: `git -C packs/<name> init`. Check:
   `git -C packs/<name> check-ignore -v rom-path.local` prints a rule.
3. The pack already holds its papers, made from `kit/guides/templates/`: `AGENTS.md` (the project brief),
   `docs/memory-map.md`, `RULES.md`, `HANDOFF.md`, and a `CLAUDE.md` that points to them. Fill in
   `AGENTS.md` from `set-up-notes.md` and tick its "Set-up" list; from now on answers go there. Mark your own
   guesses as guesses. Copy the recording of step 3 into `packs/<name>/scripts/`.
4. Fill in the look book, `packs/<name>/lookbook/`. Read `kit/guides/12-rights.md` first. Leave the
   empty file `lookbook/.gdignore` where it is: it stops Godot from importing reference pictures, which would
   otherwise put copies of them into the shared pack file. Put what the owner supplies where it belongs and write an
   entry for each item with them. Offer to add screenshots and the game's own colors (the commands are in the look
   book's README). Scans, other people's art and anything taken from the ROM go in `lookbook/private/`, which Git
   ignores, unless they know they may share it. Check: `git -C packs/<name> check-ignore -v lookbook/private/x`
   prints a rule.
5. Make a first guess at the game's memory from the recording of step 3:
   - `kit/core/target/release/rom capture "$(cat packs/<name>/rom-path.local)" <recording> "$(python3 kit/tools/workdir.py)/first-capture"`
   - `python3 kit/tools/discover.py "$(python3 kit/tools/workdir.py)/first-capture" --out packs/<name>/docs/draft-memory-map.md --marks packs/<name>/docs/marks.json`

   Every line it writes is a candidate, not a fact. Nothing goes into `docs/memory-map.md` until it is
   confirmed.
6. Show the owner the pack running, with the guesses drawn (a window opens):
   `godot --path packs/<name> -- --rom "$(cat packs/<name>/rom-path.local)" --work "$(python3 kit/tools/workdir.py)" --marks "$PWD/packs/<name>/docs/marks.json"`.
   A named box is drawn where memory says each thing is. Boxes that follow things are the first visible sign
   that the game's memory can be read. **In a level that scrolls, the hero's box is often missing or wrong at this point,
   and `marks.json` may be just `[]`.** That is no failure: a place in the level cannot be recognized before the scroll is
   known. Tell the owner so before the window opens, then find the scroll first (guide 03, section 3) and add the mark by
   hand (section 4). This is the command for running the pack from now on; `--work` says where
   recordings of play go, and the runner's other options (`kit/README.md`) follow it.

7. Offer the owner a first commit, and offer again after each gate passed: say it is a save point on their own computer
   that nobody else sees. Make it only on their yes, after the checks in guide 12.

## 6. Start the first three steps

Tell the owner in a few lines what "prove the data" is and why no art is made before it passes, then begin it.
The method is in `kit/guides/`, in reading order; `kit/guides/README.md` says what each guide is for.

Tell them too what comes after, so the road is in view: a box that follows their hero (guide 02, step 2, has the whole
script), then the hero's model, then one thing at a time: enemies, effects, scenery, music and sound. Ask now whether
they will want new music or sounds and have a way to make them; guide 09, section 7, recommends the Suno MCP, and setting it
up can wait.

## Later: sharing the pack

A pack is shared as one file, made with `python3 kit/tools/make_pack.py packs/<name> <out>.pack.zip` and played
with `godot --path player -- --pack <full path to the file> --rom <rom>`. The file never holds the ROM. Before
anyone else gets it, follow `kit/guides/13-sharing-a-pack.md` and `kit/guides/12-rights.md`, and have the
owner's word.
