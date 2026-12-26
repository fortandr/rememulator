# Rememulator. Copyright (C) 2026 Andrew Fort. GPL-3.0-or-later, with added terms: see COPYRIGHT.md.
extends "res://kit/ui.gd"
## What is shown while a pack opens: a bar that follows what has really been loaded, and a line saying what is being done.
## Godot draws nothing while it builds a game's shaders, up to a minute the first time on a computer. The bar stands
## still for that, so the line says it will.
const LOADED = 0.6 # how far along the bar is when everything is loaded and only the graphics are left
const QUICK = 0.1 # seconds: a frame no longer than this had nothing to wait for
const ENOUGH = 3; const AT_MOST = 60 # quick frames in a row before it goes, and frames in all
var opened = false # the game is running behind it
var quick = 0; var frames = 0; var last = 0
var bar: ProgressBar; var doing: Label

func _init(name_: String): name = "Cover"; set_meta("pack", name_)

func _ready():
	process_mode = PROCESS_MODE_ALWAYS # the game may be paused behind it, if the window was left meanwhile
	super._ready(); mouse_filter = MOUSE_FILTER_STOP
	var back = ColorRect.new(); back.color = Color(0.05, 0.05, 0.07); back.set_anchors_and_offsets_preset(PRESET_FULL_RECT); add_child(back)
	var column = _column(760)
	var logo = TextureRect.new(); logo.texture = preload("res://logo.png"); logo.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	column.add_child(logo); _grow(logo, 0, 0, 190)
	_line(column, "", 20, 20)
	_line(column, "Preparing %s" % get_meta("pack"), 26)
	bar = ProgressBar.new(); bar.max_value = 1.0; bar.step = 0.0; bar.show_percentage = false; column.add_child(bar); _grow(bar, 0, 760, 14)
	for part in [["background", Color(1, 1, 1, 0.14)], ["fill", Color(0.35, 0.75, 0.95)]]:
		var look = StyleBoxFlat.new(); look.bg_color = part[1]; look.set_corner_radius_all(4); bar.add_theme_stylebox_override(part[0], look)
	doing = _line(column, "Opening the pack", 18, 56); doing.modulate = Color(1, 1, 1, 0.75)

## How much of the pack has been loaded, 0 to 1. It never goes back.
func loaded(part: float): bar.value = maxf(bar.value, clampf(part, 0.0, 1.0) * LOADED); doing.text = "Loading models, pictures and sound"
func graphics(): bar.value = LOADED; doing.text = "Preparing the graphics\nThe first time, the bar can stand still here for a minute or more."

## Goes once the game behind it draws without waiting. Timed by the clock: Godot's delta never passes 133 ms.
func _process(_delta):
	if not opened: return
	var now = Time.get_ticks_usec()
	if last > 0: frame_took((now - last) / 1e6)
	last = now
func frame_took(seconds: float):
	frames += 1; quick = quick + 1 if seconds <= QUICK else 0
	bar.value = maxf(bar.value, lerpf(LOADED, 1.0, float(quick) / ENOUGH))
	if quick >= ENOUGH or frames >= AT_MOST: get_parent().queue_free() if get_parent() is CanvasLayer else queue_free()
