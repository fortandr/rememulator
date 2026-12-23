# Rememulator. Copyright (C) 2026 Andrew Fort. GPL-3.0-or-later, with added terms: see COPYRIGHT.md.
class_name Inputs
const BITS = {"A": 1, "B": 2, "SELECT": 4, "START": 8, "UP": 16, "DOWN": 32, "LEFT": 64, "RIGHT": 128}
## Reads the same input scripts as kit/core/src/script.rs: `<frames> <buttons joined by +, or ->`, with a second
## controller's buttons after a `|`. Each entry has controller one in its low byte and controller two in the next.
static func parse(text: String) -> PackedInt32Array:
	var out = PackedInt32Array()
	for line in text.split("\n"):
		line = line.split("#")[0].strip_edges()
		if line.is_empty(): continue
		var count = line.get_slice(" ", 0)
		var pads = line.substr(count.length()).split("|")
		var v = 0
		for i in mini(pads.size(), 2):
			var held = pads[i].strip_edges()
			if held != "-":
				for n in held.split("+"): v |= BITS[n] << (8 * i)
		for i in int(count): out.append(v)
	return out

## The same inputs as script lines, one line for each run of frames with the same buttons held. parse() reads
## this back exactly.
static func write(inputs: PackedInt32Array) -> String:
	var out = ""; var i = 0
	while i < inputs.size():
		var n = 1
		while i + n < inputs.size() and inputs[i + n] == inputs[i]: n += 1
		out += line(n, inputs[i]); i += n
	return out

## One script line: `frames` frames of `held`.
static func line(frames: int, held: int) -> String:
	var s = "%d %s" % [frames, names(held & 0xFF)]
	if held >> 8: s += " | " + names(held >> 8)
	return s + "\n"

static func names(held: int) -> String:
	var n = PackedStringArray()
	for k in BITS: if held & BITS[k]: n.append(k)
	return "-" if n.is_empty() else "+".join(n)
