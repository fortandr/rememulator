# Rememulator. Copyright (C) 2026 Andrew Fort. GPL-3.0-or-later, with added terms: see COPYRIGHT.md.
extends Control
## Plain lines and buttons for the player's own screens. Sizes are given for a window 1280 by 720 and follow the window.
var sized = [] # [control, font size, least width, least height]

func _ready():
	pads_choose(); set_anchors_and_offsets_preset(PRESET_FULL_RECT); resized.connect(_fit); _fit()

## Godot's own list of controls lets a controller move between buttons, but not press one or go back.
static func pads_choose():
	for one in [["ui_accept", JOY_BUTTON_A], ["ui_accept", JOY_BUTTON_START], ["ui_cancel", JOY_BUTTON_B]]:
		var e = InputEventJoypadButton.new(); e.button_index = one[1]; e.device = -1 # any controller
		if not InputMap.action_has_event(one[0], e): InputMap.action_add_event(one[0], e)

func _scale() -> float: return maxf(minf(size.x / 1280.0, size.y / 720.0), 0.35) if size.x > 0 else 1.0
func _fit():
	sized = sized.filter(func(s): return is_instance_valid(s[0]) and not s[0].is_queued_for_deletion())
	for s in sized: _size(s)
func _size(s: Array):
	var k = _scale()
	if s[1] > 0: s[0].add_theme_font_size_override("font_size", roundi(s[1] * k))
	s[0].custom_minimum_size = Vector2(s[2], s[3]) * k
	if s[0] is BoxContainer or s[0] is GridContainer:
		for n in ["separation", "h_separation", "v_separation"]: s[0].add_theme_constant_override(n, roundi(10 * k))
func _grow(c: Control, font: int, wide := 0.0, high := 0.0): var s = [c, font, wide, high]; sized.append(s); _size(s)

## A column in the middle of the window, for the rest to go in.
func _column(wide: float) -> VBoxContainer:
	var middle = CenterContainer.new(); middle.set_anchors_and_offsets_preset(PRESET_FULL_RECT); add_child(middle)
	var c = VBoxContainer.new(); middle.add_child(c); _grow(c, 0, wide); return c
func _line(to: Control, text: String, font: int, high := 0.0) -> Label:
	var l = Label.new(); l.text = text; l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; to.add_child(l); _grow(l, font, 0, high); return l
func _press(to: Control, text: String, does: Callable, font := 22, high := 48.0, wide := 0.0) -> Button:
	var b = Button.new(); b.text = text; b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	b.pressed.connect(does); to.add_child(b); _grow(b, font, wide, high); return b
