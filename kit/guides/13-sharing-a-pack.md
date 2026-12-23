# Sharing a pack

Read this before the pack is given to anyone as a file. A pack is shared as one file, `<name>.pack.zip`, which
someone else plays in the player with their own ROM. Sharing is outward-facing: it happens only when the owner
says go, after they have seen what the file holds (`10-working-with-the-owner.md`, `12-rights.md`).

## What it is, and its limits

- The file holds the pack's scripts, scenes, models, shaders, sounds, `pack.json` and `assets.json`, with the
  copies Godot made of them when it imported the pack. Nothing is compressed.
- It holds no compiled code, and it must hold nothing from the ROM.
- **Packs are not sandboxed.** A pack carries script, and that script can do whatever a program on the machine
  can: read files, use the network. The player mounts a pack beneath its own files, so a pack cannot replace
  the player's code, but nothing stops what the pack's own scripts do. Tell everyone the file goes to: load only
  packs from people you trust. Say the same to the owner about packs they are sent.
- `python3 kit/tools/package_player.py <mac|windows>` makes the player as a stand-alone app. Whoever plays the pack opens it,
  chooses "Play with a pack", and needs only the pack file and their own ROM. Say which systems it has really been
  run on: a build that was only made is not a build that works. The Mac app can only be made on a Mac; the Windows one on either.
- One game has been through a pack so far. Treat a first shared file as a trial and say so.

## What goes in, and what never does

`kit/tools/make_pack.py` takes everything in the pack folder except these, at the top of the folder:

| Left out | Why |
|---|---|
| `rom-path.local` | the ROM's place on the maker's machine |
| `lookbook/`, `art/`, `docs/`, `scripts/`, `tests/`, `tools/`, `AGENTS.md`, `CLAUDE.md`, `RULES.md`, `HANDOFF.md`, `README.md` | the maker's own papers |
| `kit`, `console`, `bridge`, `project.godot`, every `*.gdextension` file | they belong to the player |
| `.git`, `.gitignore`, any `*.pack.zip` | Git's files and earlier pack files |
| most of `.godot/` | only the imported copies and the list of script classes are kept |

Everything else goes in, whatever it is. So:

- **Never the ROM,** and nothing taken from it. The pack folder should hold neither; check anyway (below).
- **Nothing from `lookbook/private/`.** The folder is left out, but Godot's imported copies of pictures are not:
  if Godot ever imported a picture in the look book, a copy is in `.godot/imported/` and would be shared. The
  empty file `lookbook/.gdignore` prevents the import. Check that it is there.
- **Keep run-time files out of the left-out folders.** A script, scene or data file the pack needs must not live
  in `docs/`, `scripts/`, `tests/`, `tools/`, `art/` or `lookbook/`: it would be missing from the file. Keep the pack's own code
  at the top or in folders of other names.
- **Keep everything else out of the pack folder.** Source recordings, Blender files, notes and tools you wrote
  are all taken unless they are in a left-out folder. Keep working files in the working folder
  (`kit/tools/workdir.py`).
- **A file derived from the ROM** (a stage map the scenery is built from) is game data. Whether it may be in the
  file is the owner's decision, made with `12-rights.md` in hand, before the pack is built to need it.

## The player version

`pack.json` holds `"player": N`, the version of the player the pack was made for; `new_pack.py` writes the
current one. A player refuses a pack whose number is higher than its own, with a message saying so. There is no
rule yet for a pack made for an older player: it is loaded and may not work. Write the engine folder's commit
in the brief's "Stack" table, and tell whoever gets the file which version it was made with.

`rom_sha1` lists the SHA-1 (without header) of every ROM the pack accepts. The player refuses any other file by
name of the game, so the person playing needs the same release. Say which release in whatever you send with
the file; never say where to get one.

## Method

1. **Pass the checks.** Every replay matches (`04-proving-nothing-changed.md`). The rights lists of
   `12-rights.md`, "Before anything is shared", are made for the files that will be in the pack.
2. **Make the imported copies fresh,** so nothing deleted or private lingers in them. Tell the owner first: this
   removes Godot's cache for the pack, which is rebuilt in a minute or two.
   Delete the folder `packs/<name>/.godot`, then run `godot --headless --path packs/<name> --import`.
3. **Build the file:** `python3 kit/tools/make_pack.py packs/<name> "$(python3 kit/tools/workdir.py)/<name>.pack.zip"`.
   It prints the number of files and the size. (Inside the pack folder, `*.pack.zip` is ignored by Git.)
4. **Read what is in it:** `python3 -m zipfile -l "$(python3 kit/tools/workdir.py)/<name>.pack.zip"`. Read the whole list. Look for
   any `.nes` file, anything from the look book, captures, stills of the original, source files, and anything
   you cannot account for. `make_pack.py` refuses a ROM, a saved game or a `.local` file wherever it is, but nothing else.
5. **Test the file in the player,** not the pack folder, with no window first:
   `godot --headless --path player -- --pack "$(python3 kit/tools/workdir.py)/<name>.pack.zip" --rom "$(cat packs/<name>/rom-path.local)" --script "$PWD/packs/<name>/scripts/walk.txt"`
   It must print `pack <name> loaded from <file>` and end on the hash recorded for that script in
   `scripts/expected.txt`. The hash covers the game, not the view: it is the same with any pack or none, so the
   first line is what shows your pack was the one running. A script that needs a named
   cheat or `--set` needs the same options here. Then run two or three more scripts, one with `--realtime`
   in a window.
6. **Try the menu over it** (Esc): Low graphics must still look right, and Restart must come back to the title with the
   pack's view working.
7. **Have the owner play the file** in the player (tell them a window will open):
   `godot --path player -- --pack "$(python3 kit/tools/workdir.py)/<name>.pack.zip" --rom "$(cat packs/<name>/rom-path.local)"`
8. **Give the owner the list from step 4 and the rights lists,** say what was and was not checked, and wait for
   their go. They send the file; you do not, unless they ask you to and say where.

## Done when

- The file's list was read in full; it holds no ROM, nothing from the look book, and nothing unexplained.
- The file, played in the player, ends two or more scripts on their recorded hashes, and the owner has played it.
- The owner has the file list, the rights lists and the limits above (not sandboxed; needs the player app; one
  release of the game), and has said go.
- The hand-off log records which commit of the pack and of the engine the file was built from.

## Traps

- **Testing the pack folder and sharing the file.** The folder has files the pack file leaves out. A script
  kept in `scripts/` works in the folder and is missing in the file. Only step 5 proves the file.
- **A stale file.** The file is a copy made when `make_pack.py` ran. Rebuild it after any change, and never
  send one whose build you did not test.
- **Imported copies of private pictures.** See above; a missing `lookbook/.gdignore` is how the first one gets
  in. A picture referenced by a scene from inside `lookbook/` is the other way: move what the game needs out of
  the look book, with the owner's word that it may be shared.
- **Calling a pack safe.** You cannot say a pack is safe to load, yours or anyone's. Say what it is: script
  that runs with the user's own rights.
- **Bundling the ROM "to make it easy".** Never, in the file, beside it, or as a link.
