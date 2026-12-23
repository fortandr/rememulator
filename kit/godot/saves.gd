# Rememulator. Copyright (C) 2026 Andrew Fort. GPL-3.0-or-later, with added terms: see COPYRIGHT.md.
extends RefCounted
## The game's own saves: what a cartridge's battery keeps. One file for each ROM, by its SHA-1, in the app's own folder.
const Played = preload("played.gd")
const EVERY = 300 # steps between looks; a change is written then, and when the game ends
var game: Object
var path = ""
var last = PackedByteArray()
var steps = 0

## Puts this ROM's saves back into the game, before its first step. `from` names a file to start from instead (a
## replayed recording); nothing is then written. Returns the bytes the game was given, empty if none.
func open(for_game: Object, from := "") -> PackedByteArray:
	game = for_game; path = ""; last = game.battery(); steps = 0
	if last.is_empty(): return PackedByteArray()
	if from == "": path = Played.dir.path_join("saves").path_join(game.rom_sha1() + ".sav")
	var kept = FileAccess.get_file_as_bytes(path if from == "" else from) if FileAccess.file_exists(path if from == "" else from) else PackedByteArray()
	if kept.is_empty(): return kept
	if not game.set_battery(kept):
		push_warning("The saved game does not fit this cartridge, so it was not used; it is kept beside the new one.")
		if from == "": DirAccess.copy_absolute(path, path + ".old")
		return PackedByteArray()
	last = kept; return kept

func step():
	steps += 1
	if steps % EVERY == 0: write()

## Written beside the old file and moved over it, so a crash or a full disk cannot leave half a save.
func write():
	if path == "": return
	var now: PackedByteArray = game.battery()
	if now == last: return
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f = FileAccess.open(path + ".new", FileAccess.WRITE)
	var ok = f != null and f.store_buffer(now)
	if f != null: f.close()
	if ok and DirAccess.rename_absolute(path + ".new", path) == OK: last = now
	else: push_warning("The game's save could not be written.")
