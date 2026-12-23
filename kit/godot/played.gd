# Rememulator. Copyright (C) 2026 Andrew Fort. GPL-3.0-or-later, with added terms: see COPYRIGHT.md.
extends RefCounted
## What was played last, and which ROM goes with each pack, kept in the app's own folder. Paths only; nothing is copied.
static var dir = "user://" # tests point this somewhere else
static var next_rom = ""   # set by the player's start screen just before it starts a game; the runner opens it

static func _read() -> ConfigFile: var c = ConfigFile.new(); c.load(dir.path_join("played.cfg")); return c
static func _key(pack_name: String) -> String: return "none" if pack_name.is_empty() else pack_name.md5_text()

## The ROM last used with this pack ("" for no pack), or "" if there is none. Before anything is remembered here, the one
## file that earlier builds kept for every game.
static func rom_for(pack_name: String) -> String:
	var kept = _read().get_value("roms", _key(pack_name), "")
	if kept != "": return kept
	var old = dir.path_join("rom_path.txt")
	return FileAccess.get_file_as_string(old) if FileAccess.file_exists(old) else ""

## {pack, name, rom} of the last game played, or {} if there is none. `pack` and `name` are "" when it had no pack.
static func last() -> Dictionary:
	var c = _read()
	if not c.has_section("last"): return {}
	return {"pack": c.get_value("last", "pack", ""), "name": c.get_value("last", "name", ""), "rom": c.get_value("last", "rom", "")}

static func remember(pack: String, pack_name: String, rom: String):
	var c = _read(); c.set_value("roms", _key(pack_name), rom)
	# A pack named by a relative path could not be found again from another folder, so it is not offered as the last game.
	if pack.is_empty() or pack.is_absolute_path():
		c.set_value("last", "pack", pack); c.set_value("last", "name", pack_name); c.set_value("last", "rom", rom)
	c.save(dir.path_join("played.cfg"))
