# Rememulator. Copyright (C) 2026 Andrew Fort. GPL-3.0-or-later, with added terms: see COPYRIGHT.md.
extends SceneTree
## godot --headless --path kit/prototype -s tests/marks_test.gd : where a mark is drawn, from made-up memory.
func _init():
	var memory = {0x10: 100, 0x11: 60, 0x20: 44, 0x21: 1, 0x30: 40, 0x31: 0}
	var peek = func(a): return memory.get(a, 0)
	var ok = true
	# On-screen position kept directly, with the sprite 4 left of and 1 below what memory says.
	ok = check("screen position", Prototype.mark_rect({"x": "0x0010", "y": "0x0011", "dx": -4, "dy": 1}, peek), Rect2(96, 61, 16, 16)) and ok
	# A place in the level (two bytes) less how far the level has scrolled (two bytes): 300 - 40 = 260, off the right.
	ok = check("level position", Prototype.mark_rect({"x": "0x0020", "x_high": "0x0021", "y": 17, "scroll": ["0x0030", "0x0031"], "w": 8, "h": 24}, peek), Rect2(260, 60, 8, 24)) and ok
	ok = check("plain numbers for addresses", Prototype.mark_rect({"x": 16, "y": 17}, peek), Rect2(100, 60, 16, 16)) and ok
	# The original is shown 4:3, so 256 pixels across must come out as wide as 320 square ones.
	print("picture is 4:3: %s" % is_equal_approx(256.0 * Prototype.WIDE / 240.0, 4.0 / 3.0)); ok = is_equal_approx(256.0 * Prototype.WIDE / 240.0, 4.0 / 3.0) and ok
	# A block that stands nearer the camera is drawn smaller and nearer the middle, so that the camera, which
	# enlarges near things, shows its front face exactly where the sprite is in the picture.
	var d = 120.0 / tan(deg_to_rad(Prototype.FOV / 2.0)); var front = 22.0
	var b = Prototype.block(Rect2(200, 180, 16, 16), front, 6.0)
	var seen = Vector2(b.origin.x, b.origin.y) * d / (d - front)
	var size = b.basis.get_scale() * d / (d - front)
	var lands = seen.is_equal_approx(Vector2(208 - 128, 120 - 188)) and is_equal_approx(size.x, 16.0) and is_equal_approx(size.y, 16.0) and is_equal_approx(b.origin.z, front - 3.0) and is_equal_approx(b.basis.get_scale().z, 6.0)
	print("front face lands on the sprite: %s" % lands); ok = lands and ok
	quit(0 if ok else 1)

func check(what: String, got: Rect2, want: Rect2) -> bool:
	print("%s: %s" % [what, got == want]); if got != want: print("  got ", got, " wanted ", want)
	return got == want
