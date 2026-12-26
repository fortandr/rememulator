# Rememulator. Copyright (C) 2026 Andrew Fort. GPL-3.0-or-later, with added terms: see COPYRIGHT.md.
extends "ui.gd"
## The menu over the game (Esc, or the left shoulder button). The game stands still while it is up: the whole tree is
## paused, and only this goes on. Also opened from the player's start screen, with no game behind it, for the settings.
const Settings = preload("settings.gd")
const Report = preload("report.gd")
signal closed
var runner: Runner # null on the start screen
var column: VBoxContainer
var said: Label
var page = ""
var who = 0           # whose controls are shown
var waiting = []      # [kind, NES button] while a new key or button is awaited
var sure = ""         # the choice that needs a second press
var came_from = ""    # the page just left, so its button is the one lit

func _ready():
	process_mode = PROCESS_MODE_ALWAYS; super._ready()
	var shade = ColorRect.new(); shade.color = Color(0.02, 0.02, 0.04, 0.82 if runner else 1.0); shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT); add_child(shade)
	column = _column(640); show_page("")

func show_page(name: String):
	came_from = page; page = name; waiting = []; sure = ""
	for c in column.get_children(): column.remove_child(c); c.queue_free()
	_fit()
	_line(column, {"": "PAUSED" if runner else "SETTINGS", "sound": "SOUND", "picture": "PICTURE", "controls": "CONTROLS", "help": "HELP"}[name], 34)
	match name:
		"": _main()
		"sound": _sound()
		"picture": _picture()
		"controls": _controls()
		"help": _help()
	said = _line(column, "", 17, 26); said.modulate = Color(1.0, 0.75, 0.4)
	if name != "": _press(column, "Back", back)
	for c in _all(column): if c is Button and c.has_meta("page") and c.get_meta("page") == came_from: c.grab_focus(); return
	for c in _all(column): if c.focus_mode == FOCUS_ALL: c.grab_focus(); return

func _all(from: Node) -> Array:
	var out = []
	for c in from.get_children(): out.append(c); out.append_array(_all(c))
	return out

func _go(text: String, to: String): _press(column, text, show_page.bind(to)).set_meta("page", to)

func _main():
	if runner: _press(column, "Resume", close)
	_go("Sound", "sound"); _go("Picture", "picture"); _go("Controls", "controls"); _go("Help", "help")
	if not runner: _press(column, "Back", close); return
	_twice("Restart the game", "restart", func(): runner.restart(); close())
	if ResourceLoader.exists("res://nesr_boot.tscn"): _twice("Main menu", "main", func(): Settings.start_again(get_tree()))
	_twice("Quit", "quit", func(): get_tree().quit())

## What would lose the game in progress has to be pressed twice.
func _twice(text: String, name: String, does: Callable):
	var b = _press(column, text, func(): pass)
	b.pressed.connect(func():
		if sure == name: does.call(); return
		sure = name; said.text = "Anything the game has not saved is lost. Press again to go ahead.")
	b.focus_exited.connect(func(): if sure == name: sure = ""; said.text = "")

func _sound():
	var level = _line(column, "", 22); var s = HSlider.new(); s.max_value = 100; s.step = 5; s.value = Settings.value("volume", 100); s.focus_mode = FOCUS_ALL
	column.add_child(s); _grow(s, 0, 0, 36)
	var show_it = func(): level.text = ("<  Volume %d%%  >" if s.has_focus() else "Volume %d%%") % s.value # the arrows say it is the one lit
	show_it.call(); s.value_changed.connect(func(v): Settings.keep("volume", v); Settings.apply_sound(); show_it.call())
	s.focus_entered.connect(show_it); s.focus_exited.connect(show_it)
	_switch("Sound", func(): return not Settings.value("mute", false), func(on): Settings.keep("mute", not on); Settings.apply_sound(), "On", "Off")

func _switch(text: String, now: Callable, to: Callable, yes: String, no: String):
	var b = _press(column, "", func(): pass); var show_it = func(): b.text = "%s: %s" % [text, yes if now.call() else no]
	show_it.call(); b.pressed.connect(func(): to.call(not now.call()); show_it.call())

func _picture():
	var w = get_tree().root
	_switch("Window", func(): return Settings.value("full", false), func(on): Settings.set_full(w, on), "Full screen", "In a window")
	if runner == null or runner.plain_view() != "": _plain()
	else: _switch("View", func(): return runner.want_3d, func(_on): runner.switch_view(), "New", "Original")
	_switch("Graphics", func(): return not Settings.value("low", false), func(on): Settings.keep("low", not on); if runner: runner.set_low(not on), "High", "Low")
	_line(column, "Low is for a computer that cannot keep up: the picture is softer and the game runs the same.", 16).modulate = Color(1, 1, 1, 0.7)

## How ROMs with no pack are shown. In a game it says what is on now, which F1 or F3 may have changed.
func _plain():
	var b = _press(column, "", func(): pass); var now = func(): return runner.plain_view() if runner else Settings.plain()
	var show_it = func(): for p in Settings.PLAIN: if p[0] == now.call(): b.text = "3D for games without a pack: " + p[1]
	show_it.call(); b.pressed.connect(func():
		var all = Settings.PLAIN.map(func(p): return p[0]); var next = all[(all.find(now.call()) + 1) % all.size()]
		Settings.keep("plain", next); if runner: runner.set_plain_view(next)
		show_it.call())
	_line(column, "Pixel 3D stands the game's own art out. Blocks are plain shapes. Off is the original picture.", 16).modulate = Color(1, 1, 1, 0.7)

func _controls():
	if runner == null or runner._controllers() > 1: _press(column, "Player %d   (press for player %d)" % [who + 1, 2 - who], func(): who = 1 - who; show_page("controls"), 20, 40)
	var g = GridContainer.new(); g.columns = 3; column.add_child(g); _grow(g, 0)
	for t in ["", "Keyboard", "Controller"]: _grow_wide(_line(g, t, 16), t)
	for n in Settings.NAMES:
		_grow_wide(_line(g, n, 18, 34), "")
		for kind in ["keys", "pad"]:
			var b = _press(g, Settings.said(kind, Settings.bound(kind, who)[n]), func(): pass, 17, 34, 250); b.set_meta("bind", [kind, n])
			b.pressed.connect(func(): waiting = [kind, n]; b.text = "press one..."; said.text = "Press the new %s for %s. Esc or left shoulder leaves it as it was." % ["key" if kind == "keys" else "controller button", n])
	_press(column, "Put back the usual controls", func(): Settings.usual_controls(); show_page("controls"); said.text = "The usual controls are back.", 18, 38)
func _grow_wide(l: Label, t: String): l.autowrap_mode = TextServer.AUTOWRAP_OFF; _grow(l, 16 if t != "" else 18, 110, 24)

func _help():
	_line(column, "F1 or right shoulder: new view or original\nEsc or left shoulder: this menu     F11: full screen     F9: fault report", 17)
	_press(column, "Copy a fault report", func():
		if runner: hide(); await runner.report(); show()
		else: DisplayServer.clipboard_set(Report.text())
		said.text = "Copied. Paste it into your message.")
	_press(column, "Open the folder of saves and reports", func(): OS.shell_open(ProjectSettings.globalize_path("user://")))
	_line(column, Report.label() + ("\n" + Report.pack_label() if Report.pack_label() != "" else ""), 14).modulate = Color(1, 1, 1, 0.6)

func back():
	if page == "": close()
	else: show_page("")
func close(): closed.emit()

func _input(e):
	if not e.is_pressed() or e.is_echo(): return
	if not waiting.is_empty(): _take(e); return
	if e is InputEventKey and Settings.full_key(e): Settings.set_full(get_tree().root, not Settings.is_full(get_tree().root)); show_page(page)
	elif e is InputEventJoypadButton and e.button_index == Settings.MENU_PAD: close()
	elif e.is_action("ui_cancel"): back()
	else: return
	if is_inside_tree(): get_viewport().set_input_as_handled()

func _take(e):
	var kind = waiting[0]; var name = waiting[1]
	var leave = e is InputEventKey and e.physical_keycode == KEY_ESCAPE or e is InputEventJoypadButton and e.button_index == Settings.MENU_PAD
	if not leave and not (e is InputEventKey if kind == "keys" else e is InputEventJoypadButton): return
	get_viewport().set_input_as_handled()
	var done = leave or Settings.bind(kind, who, name, e.physical_keycode if kind == "keys" else e.button_index)
	if not done: said.text = "The player uses that one itself. Press another."; return
	show_page("controls")
	for c in _all(column): if c.has_meta("bind") and c.get_meta("bind") == [kind, name]: c.grab_focus()
