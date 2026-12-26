# Rememulator. Copyright (C) 2026 Andrew Fort. GPL-3.0-or-later, with added terms: see COPYRIGHT.md.
extends "res://kit/ui.gd"
## The first screen when the player is opened by itself: carry on with the last game, play a ROM, or choose a pack.
## Everything is checked here before a pack is mounted, because a mounted pack cannot be taken out again.
signal play(pack: String, rom: String) # pack is "" for a ROM by itself
const Played = preload("res://kit/played.gd")
const Report = preload("res://kit/report.gd")
const Settings = preload("res://kit/settings.gd")
const PauseMenu = preload("res://kit/pause_menu.gd")
var said: Label
var buttons: Array[Button] = []
var step: VBoxContainer # up while a pack waits for its ROM, in place of the buttons

## A pack file's manifest: {text, manifest}, or {error} saying in plain words why it cannot be used.
static func read_pack(path: String) -> Dictionary:
	if not FileAccess.file_exists(path): return {"error": "Could not find %s. It may have been moved or deleted." % path.get_file()}
	var zip = ZIPReader.new()
	if zip.open(path) != OK or not zip.file_exists("pack.json"): return {"error": "%s is not a pack." % path.get_file()}
	var text = zip.read_file("pack.json").get_string_from_utf8(); zip.close()
	var manifest = JSON.parse_string(text)
	if not manifest is Dictionary: return {"error": "The pack has no readable pack.json"}
	if int(manifest.get("player", 0)) > PackGame.PLAYER: return {"error": "This pack needs a newer player (%d; this is %d)" % [manifest.player, PackGame.PLAYER]}
	var wrong = ClassDB.instantiate("Console").configure(text)
	if wrong != "": return {"error": "pack.json: " + wrong}
	return {"text": text, "manifest": manifest}

## Why this ROM cannot be played, with the pack whose pack.json is given ("" for none), or "" if it can.
static func rom_error(path: String, pack_text: String) -> String:
	if not FileAccess.file_exists(path): return "Could not find %s. It may have been moved or deleted." % path.get_file()
	var console = ClassDB.instantiate("Console")
	if pack_text != "": console.configure(pack_text)
	return Runner.open_rom(console, path)

func _ready():
	super._ready()
	var back = ColorRect.new(); back.color = Color(0.05, 0.05, 0.07); back.set_anchors_and_offsets_preset(PRESET_FULL_RECT); add_child(back)
	var column = _column(560)
	var logo = TextureRect.new(); logo.texture = preload("res://logo.png"); logo.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	column.add_child(logo); _grow(logo, 0, 0, 190)
	var last = Played.last()
	if not last.is_empty(): _button(column, "Continue: " + (last.name if last.name != "" else last.rom.get_file().get_basename()), _continue.bind(last))
	_button(column, "Play a ROM", _choose_rom.bind("", {}))
	_button(column, "Play with a pack", _choose_pack)
	_button(column, "Settings", _settings)
	said = _line(column, "", 20, 60); said.modulate = Color(1.0, 0.75, 0.4)
	_line(column, "Load only packs from people you trust.\nA pack can run code on your computer.", 17).modulate = Color(1, 1, 1, 0.75)
	_line(column, "Created by Andrew Fort, Lukantan Games\n" + Report.label(), 13).modulate = Color(1, 1, 1, 0.5)
	buttons[0].grab_focus()

## The game's own menu, with no game behind it: sound, picture, controls, help.
func _settings():
	var m = PauseMenu.new(); add_child(m)
	m.closed.connect(func(): m.queue_free(); for b in buttons: if b.text == "Settings": b.grab_focus())

func say(text: String): said.text = text

## A pack was mounted and then would not start. It cannot be taken out again, so nothing else can be played in this run.
func dead_end(why: String):
	_leave_step(); say(why)
	for b in buttons: b.queue_free()
	var column = said.get_parent(); buttons = []
	_button(column, "Start again", func(): Settings.start_again(get_tree()))
	_button(column, "Copy a fault report", _copy_report)
	for i in 2: column.move_child(buttons[i], 1 + i)
	buttons[0].grab_focus()

func _copy_report(): DisplayServer.clipboard_set(Report.text()); say("Report copied: paste it into your message.")
func _unhandled_key_input(e):
	if not e.pressed or e.echo: return
	if e.keycode == KEY_F9: _copy_report()
	if Settings.full_key(e): Settings.set_full(get_tree().root, not Settings.is_full(get_tree().root))

func _button(to: Control, text: String, does: Callable): buttons.append(_press(to, text, does, 24, 56))

func _continue(last: Dictionary):
	if last.pack == "": return _try_rom("", {}, last.rom)
	var pack = read_pack(last.pack)
	if pack.has("error"): return say(pack.error)
	_try_rom(last.pack, pack, last.rom)

func _choose_pack(): _choose("Choose a pack", "*.zip ; Pack", _pack_chosen)
func _pack_chosen(path: String):
	var pack = read_pack(path)
	if pack.has("error"): return say(pack.error)
	# The ROM used with this pack before, if it is still good; otherwise ask for one.
	var known = Played.rom_for(pack.manifest.get("name", ""))
	if known != "" and rom_error(known, pack.text) == "":
		play.emit(path, known); return
	_ask_rom(path, pack)

## The pack is chosen and its ROM is not. Said here, with a button of its own: a Mac's file window shows no title, so one
## that opened by itself after the pack's would not say what it is for.
func _ask_rom(path: String, pack: Dictionary):
	_leave_step(); var game = game_name(pack.manifest.get("name", ""))
	step = VBoxContainer.new(); var column = said.get_parent(); column.add_child(step); column.move_child(step, 1); _grow(step, 0)
	_line(step, "Pack chosen: " + pack.manifest.get("name", ""), 26)
	_line(step, "It needs your own %s ROM file: .nes or .zip" % game, 18, 40)
	var load_rom = _press(step, "Load %s ROM" % game, _choose_rom.bind(path, pack), 24, 56)
	_press(step, "Back", _step_back, 24, 56)
	for b in buttons: b.hide()
	load_rom.grab_focus()

## The game a pack is for: its name without anything in brackets after it, "Some Game (test)".
static func game_name(pack_name: String) -> String:
	var game = pack_name.get_slice("(", 0).strip_edges(); return game if game != "" else pack_name

func _leave_step():
	if step == null: return
	step.get_parent().remove_child(step); step.queue_free(); step = null
	for b in buttons: b.show()
func _step_back():
	_leave_step(); say("")
	for b in buttons: if b.text == "Play with a pack": b.grab_focus()
func _unhandled_input(e):
	if step != null and e.is_action_pressed("ui_cancel"): get_viewport().set_input_as_handled(); _step_back()

func _choose_rom(pack_path: String, pack: Dictionary):
	var title = "Choose your %s ROM file" % game_name(pack.manifest.get("name", "")) if not pack.is_empty() else "Choose your ROM file"
	_choose(title, "*.nes,*.zip ; NES ROM or zipped ROM", func(p): _try_rom(pack_path, pack, p))

func _try_rom(pack_path: String, pack: Dictionary, rom: String):
	var wrong = rom_error(rom, pack.get("text", ""))
	if wrong != "": return say(wrong)
	play.emit(pack_path, rom)

func _choose(title: String, filter: String, then: Callable):
	var d = FileDialog.new(); d.title = title
	d.file_mode = FileDialog.FILE_MODE_OPEN_FILE; d.access = FileDialog.ACCESS_FILESYSTEM; d.use_native_dialog = true; d.filters = [filter]
	d.file_selected.connect(func(p): d.queue_free(); say(""); then.call(p))
	d.canceled.connect(func(): d.queue_free(); say(""))
	add_child(d); d.popup_centered(Vector2i(800, 500))
