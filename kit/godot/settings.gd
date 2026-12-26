# Rememulator. Copyright (C) 2026 Andrew Fort. GPL-3.0-or-later, with added terms: see COPYRIGHT.md.
extends RefCounted
## What the person playing has chosen: sound, picture, and which key or controller button is which. Kept in the app's own
## folder. A scripted run never reads any of it, so a replay or a still is the same on every machine.
const Played = preload("played.gd")
const NAMES = ["UP", "DOWN", "LEFT", "RIGHT", "A", "B", "SELECT", "START"]
# Keys go by where they are, named as on a US keyboard, so A and B are side by side on every layout. Tab is SELECT too:
# Windows asks about Sticky Keys when Shift is pressed five times. Player two has no keys until some are chosen.
const KEYS = [{"A": [KEY_X], "B": [KEY_Z], "SELECT": [KEY_TAB, KEY_SHIFT], "START": [KEY_ENTER], "UP": [KEY_UP], "DOWN": [KEY_DOWN], "LEFT": [KEY_LEFT], "RIGHT": [KEY_RIGHT]}, {}]
# The left stick always works as the cross as well.
const PAD = {"A": [JOY_BUTTON_A], "B": [JOY_BUTTON_X], "SELECT": [JOY_BUTTON_BACK], "START": [JOY_BUTTON_START], "UP": [JOY_BUTTON_DPAD_UP], "DOWN": [JOY_BUTTON_DPAD_DOWN], "LEFT": [JOY_BUTTON_DPAD_LEFT], "RIGHT": [JOY_BUTTON_DPAD_RIGHT]}
const MENU_PAD = JOY_BUTTON_LEFT_SHOULDER  # opens the menu, as Esc does; no NES button is on the shoulders
const VIEW_PAD = JOY_BUTTON_RIGHT_SHOULDER # switches views, as F1 does
const TAKEN_KEYS = [KEY_ESCAPE, KEY_F1, KEY_F2, KEY_F3, KEY_F4, KEY_F9, KEY_F11]
const TAKEN_PADS = [MENU_PAD, VIEW_PAD, JOY_BUTTON_GUIDE]
# How a ROM with no pack is shown: what is kept, and what it is called in the menu.
const PLAIN = [["pixels", "Pixel 3D"], ["blocks", "Blocks"], ["off", "Off"]]
static var store: ConfigFile
static var bits = {} # "keys0" and so on: [[code, NES button bit], ...], worked out once

static func _file() -> String: return Played.dir.path_join("settings.cfg")
static func forget(): store = null; bits = {} # tests, after changing Played.dir
static func _open(): if store == null: store = ConfigFile.new(); store.load(_file())
static func value(name: String, usual):
	_open(); return store.get_value("settings", name, usual)
static func keep(name: String, v):
	_open(); store.set_value("settings", name, v); bits = {}
	if store.save(_file()) != OK: push_warning("Your settings could not be saved.")

## What each NES button is on for a player (0 or 1): name -> list of codes. `kind` is "keys" or "pad".
static func bound(kind: String, player: int) -> Dictionary:
	var usual = KEYS[player] if kind == "keys" else PAD; var mine = value("%s%d" % [kind, player], {}); var out = {}
	for n in NAMES: out[n] = (mine.get(n, usual.get(n, [])) if mine is Dictionary else usual.get(n, [])).duplicate()
	return out
static func table(kind: String, player: int) -> Array:
	var k = "%s%d" % [kind, player]
	if not bits.has(k):
		var all = []; var b = bound(kind, player)
		for n in NAMES: for c in b[n]: all.append([int(c), Inputs.BITS[n]])
		bits[k] = all
	return bits[k]

## Gives a button a new key or controller button. Whatever had it before gives it up, and takes the old one if it would
## have none left, so no NES button is ever lost by accident. False if the code is one the player keeps for itself.
static func bind(kind: String, player: int, name: String, code: int) -> bool:
	if code in (TAKEN_KEYS if kind == "keys" else TAKEN_PADS): return false
	var sets = [bound(kind, 0), bound(kind, 1)]; var old: Array = sets[player][name]
	for p in ([0, 1] if kind == "keys" else [player]): # two pads may use the same button; there is only one keyboard
		for n in NAMES:
			if (p == player and n == name) or not code in sets[p][n]: continue
			sets[p][n].erase(code)
			if sets[p][n].is_empty(): sets[p][n] = old.filter(func(c): return c != code)
	sets[player][name] = [code]
	for p in 2: keep("%s%d" % [kind, p], sets[p])
	return true
static func usual_controls(): for p in 2: for kind in ["keys", "pad"]: keep("%s%d" % [kind, p], {})

static func said(kind: String, codes: Array) -> String:
	var out = PackedStringArray()
	for c in codes:
		if kind == "pad": out.append(PAD_NAMES.get(int(c), "Button %d" % c)); continue
		var here = DisplayServer.keyboard_get_keycode_from_physical(c) if DisplayServer.get_name() != "headless" else 0
		out.append(OS.get_keycode_string(here if here != 0 else c))
	return " or ".join(out) if not out.is_empty() else "none"
const PAD_NAMES = {JOY_BUTTON_A: "A / Cross", JOY_BUTTON_B: "B / Circle", JOY_BUTTON_X: "X / Square", JOY_BUTTON_Y: "Y / Triangle", JOY_BUTTON_BACK: "Back / Share",
	JOY_BUTTON_START: "Start / Options", JOY_BUTTON_LEFT_STICK: "Left stick press", JOY_BUTTON_RIGHT_STICK: "Right stick press",
	JOY_BUTTON_DPAD_UP: "Pad up", JOY_BUTTON_DPAD_DOWN: "Pad down", JOY_BUTTON_DPAD_LEFT: "Pad left", JOY_BUTTON_DPAD_RIGHT: "Pad right"}

static func plain() -> String:
	var v = value("plain", "pixels"); return v if PLAIN.any(func(p): return p[0] == v) else "pixels"

static func apply_sound():
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(float(value("volume", 100)) / 100.0, 0.0001))); AudioServer.set_bus_mute(0, value("mute", false))

# ---- The window ----
static func is_full(w: Window) -> bool: return w.mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]
static func set_full(w: Window, on: bool): w.mode = Window.MODE_FULLSCREEN if on else Window.MODE_WINDOWED; keep("full", on)
static func full_key(e) -> bool: return e.keycode == KEY_F11 or (e.keycode == KEY_ENTER and e.alt_pressed)

## Opens the window as it was left. The first time, at 1280 by 720 of the screen's own points: a pixel on a sharp screen is
## far smaller. Never larger than the screen.
static func open_window(w: Window):
	var screen = DisplayServer.screen_get_usable_rect(w.current_screen)
	var sharp = DisplayServer.screen_get_scale(w.current_screen) if OS.get_name() == "macOS" else maxf(1.0, DisplayServer.screen_get_dpi(w.current_screen) / 96.0)
	var size = Vector2(value("window", Vector2(1280, 720) * sharp)); var most = Vector2(screen.size) * 0.95
	if size.x > most.x or size.y > most.y: size *= minf(most.x / size.x, most.y / size.y)
	size = size.max(Vector2(480, 270)); w.min_size = Vector2i(480, 270)
	w.size = Vector2i(size); w.position = screen.position + (screen.size - Vector2i(size)) / 2
	if value("full", false): w.mode = Window.MODE_FULLSCREEN
	var last = [w.size]
	w.size_changed.connect(func(): if w.mode == Window.MODE_WINDOWED: last[0] = w.size)
	w.tree_exiting.connect(func(): keep("window", last[0]))

## Closes the app and opens it again at its start screen. The only way back there: a pack cannot be taken out.
static func start_again(tree: SceneTree):
	OS.set_restart_on_exit(true, ["--path", ProjectSettings.globalize_path("res://")] if OS.has_feature("editor") else [])
	tree.quit()
