# Rememulator. Copyright (C) 2026 Andrew Fort. GPL-3.0-or-later, with added terms: see COPYRIGHT.md.
class_name Music extends AudioStreamPlayer
## Plays replacement songs when the game asks for the original ones. Songs are listed in assets.json
## by the game's own song number, so a track can be swapped without changing code. A song with "loop": false plays once.
var table: Dictionary = preload("effects.gd").assets().get("music", {})
var songs = {} # loaded tracks
var song = 0  # what the game last asked for
var mix = 0.0 # 0 original music, 1 replacement

## Call once per game frame. `request` is the song the game asks for (0 for none); `silent` is true where the
## game has stopped its music without asking; `wanted` is whether replacements are to be heard at all.
func update(request: int, silent: bool, paused: bool, wanted: bool, fade_step: float):
	if request != 0:
		song = request; stop()
		if songs.has(song): stream = songs[song]; play()
	if silent: song = 0; stop()
	var ready = songs.has(song)
	# A new song starts at full level. Switching views fades.
	mix = move_toward(mix, 1.0 if wanted and ready else 0.0, 1.0 if request != 0 else fade_step)
	stream_paused = paused
	if ready: volume_db = table[str(song)].volume_db + linear_to_db(maxf(mix, 0.0001))

func _ready():
	# Load everything up front, so starting a song never interrupts the game.
	for k in table:
		var e = table[k]; var w = AudioStreamWAV.load_from_file(e.file)
		if w == null: push_warning("Missing music file: " + e.file); continue
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD if e.get("loop", true) else AudioStreamWAV.LOOP_DISABLED; w.loop_begin = int(e.loop_begin); w.loop_end = int(w.get_length() * w.mix_rate)
		songs[int(k)] = w
