# Rememulator. Copyright (C) 2026 Andrew Fort. GPL-3.0-or-later, with added terms: see COPYRIGHT.md.
extends "res://kit/ui.gd"
## What is shown while a pack opens. Godot draws nothing while it loads a pack and builds its shaders, up to a minute the
## first time on a computer, so this is put up first and stays as the last picture drawn. It has nothing that moves,
## because it would stand still and look like a crash.
const QUICK = 0.1 # seconds: a frame no longer than this had nothing to wait for
const ENOUGH = 3; const AT_MOST = 60 # quick frames in a row before it goes, and frames in all
var opened = false # the game is running behind it
var quick = 0; var frames = 0; var last = 0

func _init(name_: String): name = "Cover"; set_meta("pack", name_)

func _ready():
	super._ready(); mouse_filter = MOUSE_FILTER_STOP
	var back = ColorRect.new(); back.color = Color(0.05, 0.05, 0.07); back.set_anchors_and_offsets_preset(PRESET_FULL_RECT); add_child(back)
	var column = _column(760)
	var logo = TextureRect.new(); logo.texture = preload("res://logo.png"); logo.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	column.add_child(logo); _grow(logo, 0, 0, 190)
	_line(column, "", 20, 20)
	_line(column, "Preparing %s" % get_meta("pack"), 26)
	_line(column, "The first time can take a minute or more.", 18).modulate = Color(1, 1, 1, 0.75)

## Goes once the game behind it draws without waiting. Timed by the clock: Godot's delta never passes 133 ms.
func _process(_delta):
	if not opened: return
	var now = Time.get_ticks_usec()
	if last > 0: frame_took((now - last) / 1e6)
	last = now
func frame_took(seconds: float):
	frames += 1; quick = quick + 1 if seconds <= QUICK else 0
	if quick >= ENOUGH or frames >= AT_MOST: get_parent().queue_free() if get_parent() is CanvasLayer else queue_free()
