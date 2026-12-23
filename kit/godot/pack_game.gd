# Rememulator. Copyright (C) 2026 Andrew Fort. GPL-3.0-or-later, with added terms: see COPYRIGHT.md.
class_name PackGame
extends RefCounted
## The game a pack's scene asks the player for. It is the player's console, told by the pack's pack.json which ROM
## it accepts and what the game's sound facts are, with the pack's own script (its "facts") saying what is
## happening each frame. The runner makes one itself when the project is a pack; a pack's main script does not.
const PLAYER = 1 # what a pack's "player" number is checked against
static var manifest: Dictionary
static var file = "" # the pack file the player mounted; "" for a pack run from its folder
static var manifest_text: String # as written in the file: Godot reads every number as a fraction
## Whether this project is a pack: the player has mounted one, or the project is a pack being made (it has a
## pack.json of its own). The runner then makes its game here and does not ask the main script.
static func active() -> bool:
	if manifest.is_empty() and FileAccess.file_exists("res://pack.json"):
		manifest_text = FileAccess.get_file_as_string("res://pack.json"); var read = JSON.parse_string(manifest_text)
		if read is Dictionary: manifest = read
	return not manifest.is_empty()

var console: Object
var facts: Object

func _init():
	console = ClassDB.instantiate("Console")
	var wrong = console.configure(manifest_text)
	if wrong != "": push_error("pack.json: " + wrong)
	facts = load("res://" + manifest.get("facts", "facts.gd")).new()

func snapshot() -> Dictionary: return facts.snapshot(console.ram())
func load_rom(path): return console.load_rom(path)
func load_rom_bytes(rom): return console.load_rom_bytes(rom)
func step(buttons): return console.step(buttons)
func stopped(): return console.stopped()
func rom_sha1(): return console.rom_sha1()
func battery(): return console.battery()
func set_battery(kept): return console.set_battery(kept)
func picture(): return console.picture()
func background_picture(): return console.background_picture()
func heights(): return console.heights()
func set_layers(on): console.set_layers(on)
func audio(): return console.audio()
func effects_audio(): return console.effects_audio()
func effects_in_step(): return console.effects_in_step()
func quiet(which): console.quiet(which)
func background(column): return console.background(column)
func sprites(): return console.sprites()
func peek(addr): return console.peek(addr)
func ram(): return console.ram()
func shapes(): return console.shapes()
func sprite_layer(skip): return console.sprite_layer(skip)
func state_hash(): return console.state_hash()
func scripted(on): console.scripted(on)
func test_set(at, to): return console.test_set(at, to)
func cheat(name, arg): return console.cheat(name, arg)
