# Rememulator. Copyright (C) 2026 Andrew Fort. GPL-3.0-or-later, with added terms: see COPYRIGHT.md.
extends Prototype
## What the player shows for a ROM that has no pack: its pixel art stood out in 3D, plain blocks, or the original picture, as
## chosen in Settings. F3 and F1 switch for the moment, without changing what was chosen.
func _new_game() -> Object: return Console.new()
func plain_view() -> String: return "off" if not want_3d else "pixels" if pixel_view else "blocks"
func set_plain_view(to: String):
	want_3d = to != "off"; blend = 1.0 if want_3d and _in_section() else 0.0
	if want_3d: pixel_view = to == "pixels"
