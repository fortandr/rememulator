# Rememulator. Copyright (C) 2026 Andrew Fort. GPL-3.0-or-later, with added terms: see COPYRIGHT.md.
extends AudioStreamPlayer
## Plays replacement sound effects when the game asks for the original ones. They are listed in assets.json by the
## game's own effect number, so a sound can be swapped without changing
## code. A name in place of a number is a sound the original never had, started from here with start().
const KEEP = 6 # tails of one effect left ringing at once
var table: Dictionary = assets().get("effects", {})

## The game's assets.json, or nothing if it has none: a game need not replace any sound.
static func assets() -> Dictionary:
	var d = JSON.parse_string(FileAccess.get_file_as_string("res://assets.json")) if FileAccess.file_exists("res://assets.json") else null
	return d if d is Dictionary else {}
var sounds = {}
var again = 0 # frames within which a repeated request for the same effect is taken as one
var voices: AudioStreamPlaybackPolyphonic
var last = {} # effect number: frame it last started
var seen = {} # effect number: the last frame the game asked for it
var tails = {} # effect number: its voices still ringing, oldest first

func _ready():
	for k in table:
		var w = AudioStreamWAV.load_from_file(table[k].file)
		if w == null: push_warning("Missing sound file: " + table[k].file); continue
		sounds[k] = w
	var p = AudioStreamPolyphonic.new(); p.polyphony = 32; stream = p

func has(effect) -> bool: return sounds.has(str(effect))

## Call once per game frame with the effect the game asked for (0 for none).
func update(number: int, frame: int, wanted: bool):
	if number == 0: return
	var effect = str(number)
	var held = frame - seen.get(effect, -99) <= 1; seen[effect] = frame # a request the driver has not taken yet stays up for several frames
	if held or not wanted or frame - last.get(effect, -99) < again: return
	last[effect] = frame; start(effect)

## Plays a sound by its key in the table.
func start(effect: String):
	if not sounds.has(effect): return
	if not playing: play(); voices = get_stream_playback()
	# Rapid fire: each new one pushes the tails of the earlier ones down, and the oldest are let go, so a held
	# trigger (ten shots a second) never runs out of voices or builds into a roar.
	var level = table[effect].volume_db; var ring: Array = tails.get_or_add(effect, [])
	for i in ring.size(): voices.set_stream_volume(ring[i], level - 8.0 * (ring.size() - i))
	while ring.size() >= KEEP: voices.stop_stream(ring.pop_front())
	var id = voices.play_stream(sounds[effect], 0.0, level)
	if id != AudioStreamPlaybackPolyphonic.INVALID_ID: ring.append(id)
	if OS.has_environment("KIT_SOUND_LOG"): print("sound ", effect, " voice ", id & 0xffff, " tails ", ring.size())
