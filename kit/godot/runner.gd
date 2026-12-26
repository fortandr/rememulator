# Rememulator. Copyright (C) 2026 Andrew Fort. GPL-3.0-or-later, with added terms: see COPYRIGHT.md.
class_name Runner extends Node
## Runs the real game, then shows it as the original picture or as a game's own view of it.
##
## A game makes a script that extends this one and overrides the functions in the "For a game to override" part.
## Nothing here knows any particular game.
const NES_RATE = 60.0988
const MAX_CATCH_UP = 4
const FADE_SECONDS = 0.5
const NES_GAIN = 4.0 # the emulator's output is quiet; its peaks stay below 1.0 at this level
const Effects = preload("effects.gd")
const Saves = preload("saves.gd")
const Settings = preload("settings.gd") # what the person playing has chosen; never used in a scripted run
const PauseMenu = preload("pause_menu.gd")
var pause_menu: Control # while it is up
var held_over = 0 # buttons still down from the menu, kept from the game until they are let go
var opened_rom = "" # the ROM being played
var as_made = {} # the picture settings the view was built with, while Low is on
var saves = Saves.new()
var started_from = PackedByteArray() # the saves this session began with
var asking = false # the ROM chooser is open
var stopped = "" # why the game stopped by itself, if it did
const Report = preload("report.gd")
const Played = preload("played.gd")
const NOTICE_SECONDS = 8.0

var game: Object # the game's bridge object, from _new_game()
var running = false
var time_owed = 0.0
var want_3d = true
var overlay = false
var blend = 0.0 # 0 original, 1 the game's own view
var current = {}  # newest complete snapshot
var previous = {} # the one before, which is what the original picture shows
var backdrop: ColorRect
var original: TextureRect
var sprites: TextureRect
var sides: Array[TextureRect] = []
var message: Label
var notice: Label # a small line at the foot of the window: the build at the start, then what F9 did
var notice_shown = 0 # counts notices, so an older one's timer does not clear a newer one
var player: AudioStreamPlayer
var effects # replacement sound effects
var sound: AudioStreamGeneratorPlayback
# Scripted runs, for tests: -- --rom X --script Y [--shots DIR --every N] [--toggle N] [--overlay] [--original]
# Live play: [--work DIR] where recordings go, [--no-record] to keep none, [--no-pause] to play on when the window is left
# [--report-at N] makes the F9 report at frame N of a scripted run, without touching the clipboard
var script_inputs = PackedInt32Array()
var frame = 0
var dropped = 0 # frames of sound that did not fit the buffer
var gaps = 0
var music: Music
var recorder: AudioEffectRecord
var started = 0
var start_frame = 0
var args = {}
# A live session's inputs, written as a script so that anything seen while playing can be replayed.
var recording: FileAccess
var recording_path = ""
var recorded_from = 0 # the frame it began on
## The recording is written by a thread of its own: a disk that is slow to answer (an external drive waking, say)
## must never hold up the game.
var record_thread: Thread
var record_lock = Mutex.new()
var record_wake = Semaphore.new()
var record_lines = PackedStringArray()
var record_done = false
var run_held = 0   # the buttons of the run being counted
var run_frames = 0 # how long it has lasted since it was last written out
var recording_over = false # set when the session has been asked to close; nothing is played or recorded after

# ---- For a game to override ----

## The game's bridge object. Required.
func _new_game() -> Object: return null
## Shown until a ROM has been chosen.
func _rom_prompt() -> String: return "Choose your %s ROM file." % PackGame.manifest.name if PackGame.active() and PackGame.manifest.has("name") else "Choose your ROM file."
## Called first of all, before any flat layer exists: add the game's own view here. `effects`, `music` and
## `message` do not exist yet; anything connected here may use them later, when it fires.
func _build_view(): pass
## Called after the original picture has been added and before the message label: anything the game draws over it.
func _build_overlays(_layer: CanvasLayer): pass
## Called whenever the window changes size, with the 4:3 area the original picture fills.
func _layout_view(_size: Vector2, _area: Rect2): pass
## Called once, after the options on the command line have been read into `args` and before `overlay` and
## `want_3d` are set from them.
func _configure(): pass
## How a game with no pack is shown now, one of Settings.PLAIN; "" for a game with a view of its own, which has no such choice.
func plain_view() -> String: return ""
func set_plain_view(_to: String): pass
## How many controllers the game reads: 1 or 2. With 1, every connected pad plays as controller one; with 2, the
## second connected pad is controller two.
func _controllers() -> int: return 1
## The controller bit that switches views while _in_stage(), where the button is not passed on to the game.
## 0 for none. Only safe for a button the game ignores during play.
func _view_button() -> int: return 0
## Whether the game is somewhere the game's own view can be shown at all.
func _in_stage() -> bool: return false
## Whether it is in a part that view covers.
func _in_section() -> bool: return false
## Which of the game's own sound effects to leave out of what is heard, as bits for the bridge's quiet().
func _quiet() -> int: return 0
## The song the game asks for in this snapshot, 0 for none.
func _song_request(s: Dictionary) -> int: return int(s.get("music", 0))
## The sound effects the game asks for in this snapshot, 0 for none.
func _sound_requests(s: Dictionary) -> Array: return [int(s.get("sound", 0))]
## False when the game ran out of time and its memory is half updated; the last finished snapshot is kept.
func _complete(s: Dictionary) -> bool: return s.get("complete", true)
## The game has gone silent without asking (a title screen, say).
func _music_silent(_s: Dictionary) -> bool: return false
func _paused(_s: Dictionary) -> bool: return false
## Scripted runs only: called right after each game step, with `frame` already counted, for the game's test writes.
func _cheats(): pass
## Stage changes and the like. Return true while the game is holding `blend` itself.
func _between_stages(_dt: float) -> bool: return false
## Called after the original picture has been updated, each time one is shown.
func _shown(_steps: int): pass
## Draw this snapshot in the game's own view.
func _draw(_state: Dictionary, _steps: int): pass
## The parts of the original sprite layer to leave out, as x, y, width, height, because the view draws them.
func _cut_outs(_before: Dictionary, _now: Dictionary) -> PackedInt32Array: return PackedInt32Array()
## For the last line of a scripted run: background tiles that differ from the map the view was built from.
func _changed_tiles() -> int: return 0

# ---- The runner ----

func _ready():
	Report.install()
	Input.use_accumulated_input = false
	game = PackGame.new() if PackGame.active() else _new_game() # a pack's game comes from the player
	_build_view()
	var layer = CanvasLayer.new(); add_child(layer)
	for i in 2:
		# Nothing is shown beyond the original screen's edge: the view is the emulator's picture area and no more
		var g = Gradient.new(); g.set_color(0, Color.BLACK); g.set_color(1, Color.BLACK)
		var t = GradientTexture2D.new(); t.gradient = g; t.width = 256; t.height = 4; t.fill_from = Vector2(1 - i, 0); t.fill_to = Vector2(i, 0)
		var c = TextureRect.new(); c.texture = t; c.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; c.stretch_mode = TextureRect.STRETCH_SCALE; c.mouse_filter = Control.MOUSE_FILTER_IGNORE; layer.add_child(c); sides.append(c)
	sprites = _picture_rect(layer)
	backdrop = ColorRect.new(); backdrop.color = Color.BLACK; layer.add_child(backdrop)
	original = _picture_rect(layer)
	_build_overlays(layer)
	message = Label.new(); message.add_theme_font_size_override("font_size", 22); message.position = Vector2(40, 40); layer.add_child(message)
	notice = Label.new(); notice.add_theme_font_size_override("font_size", 15); notice.modulate = Color(1, 1, 1, 0.7); notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; layer.add_child(notice)
	player = AudioStreamPlayer.new()
	var g = AudioStreamGenerator.new(); g.mix_rate = 48000; g.buffer_length = 0.12
	player.stream = g; add_child(player)
	music = Music.new(); add_child(music)
	effects = Effects.new(); add_child(effects)
	# Effects and music together can exceed full level for a moment.
	var limiter = AudioEffectHardLimiter.new(); limiter.ceiling_db = -1.0; AudioServer.add_bus_effect(0, limiter)
	get_tree().root.size_changed.connect(_layout); _layout()
	var a = OS.get_cmdline_user_args()
	for i in a.size():
		if a[i].begins_with("--"): args[a[i].substr(2)] = a[i + 1] if i + 1 < a.size() and not a[i + 1].begins_with("--") else ""
	if args.has("size"): get_tree().root.size = Vector2i(int(args.size.split("x")[0]), int(args.size.split("x")[1]))
	if args.has("script"): script_inputs = Inputs.parse(FileAccess.get_file_as_string(args.script))
	game.scripted(args.has("script")) # only a scripted run may write to the game's memory
	if args.has("record"): recorder = AudioEffectRecord.new(); AudioServer.add_bus_effect(0, recorder); recorder.set_recording_active(true)
	_configure()
	if not args.has("script"): _say(Report.label() + "   Esc or left shoulder: menu") # never in a scripted run: stills must not change
	overlay = args.has("overlay"); want_3d = not args.has("original")
	if not args.has("script"): Settings.apply_sound(); set_low(Settings.value("low", false)); if not (args.has("original") or args.has("blocks")): set_plain_view(Settings.plain())
	_load_rom(args.get("rom", Played.next_rom if Played.next_rom != "" else Played.rom_for(_pack_name())))

## Where working files go: --work, else the folder named in work-path.local beside the project, else Godot's
## own folder for this app.
func work_dir() -> String:
	if args.has("work"): return args.work
	# Beside the project's folder, or for a pack (packs/<name>) two folders up, where the kit's tools look too.
	for up in ["../work-path.local", "../../work-path.local"]:
		var named = ProjectSettings.globalize_path("res://").path_join(up)
		if not FileAccess.file_exists(named): continue
		var d = FileAccess.get_file_as_string(named).strip_edges()
		if not d.is_empty(): return d
	return OS.get_user_data_dir()

func _record(held: int):
	if recording_over: return
	if recording == null:
		var d = work_dir().path_join("recordings"); DirAccess.make_dir_recursive_absolute(d)
		recording_path = d.path_join(Time.get_datetime_string_from_system().replace("-", "").replace(":", "").replace("T", "-") + ".txt")
		if FileAccess.file_exists(recording_path): recording_path = recording_path.get_basename() + "-again.txt" # restarted within the second
		recording = FileAccess.open(recording_path, FileAccess.WRITE); recorded_from = frame
		if recording == null: args["no-record"] = ""; push_warning("could not record this session's inputs in " + d); return
		recording.store_string("# Recorded from live play. Replay with --script.\n# %s\n# Pack: %s. ROM SHA-1 without its header: %s\n" % [Report.label(), Report.pack_label() if Report.pack_label() != "" else "none", game.rom_sha1()]); run_held = held
		# A game with saves plays on from them, so a replay needs the same ones.
		if not started_from.is_empty():
			var kept = FileAccess.open(recording_path.get_basename() + ".sav", FileAccess.WRITE)
			if kept != null: kept.store_buffer(started_from); recording.store_string("# It began from saves: replay with --saves <the .sav file of the same name> too.\n")
		record_thread = Thread.new(); record_thread.start(_record_writer)
	# A run is also written out once a second, so a session that ends badly loses a second at most.
	if held != run_held or run_frames >= 60: _write_run()
	run_held = held; run_frames += 1

func _write_run():
	if recording == null or run_frames == 0: return
	record_lock.lock(); record_lines.append(Inputs.line(run_frames, run_held)); record_lock.unlock(); record_wake.post(); run_frames = 0

func _record_writer():
	while true:
		record_wake.wait()
		record_lock.lock(); var lines = record_lines; record_lines = PackedStringArray(); var done = record_done; record_lock.unlock()
		for l in lines: recording.store_string(l)
		if not lines.is_empty(): recording.flush()
		if done: return

## Ends the recording and says where it is, and stops the game there so the file is the whole session. Called
## when the session ends.
func finish_recording():
	if recording_over: return
	recording_over = true
	if recording == null: return
	running = false; _end_recording()

func _end_recording():
	if recording == null: return
	_write_run(); record_lock.lock(); record_done = true; record_lock.unlock(); record_wake.post()
	record_thread.wait_to_finish(); recording.close(); recording = null
	record_done = false
	print("recorded ", recording_path, " frames ", frame - recorded_from, " hash ", game.state_hash())

func _exit_tree(): finish_recording(); saves.write()
func _notification(what):
	if what == NOTIFICATION_WM_CLOSE_REQUEST: finish_recording(); saves.write()
	# Deferred: Godot is still telling every node, and none can be given the menu until it has.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and not args.has("no-pause"): open_menu.call_deferred()

## The original sound, or only its effects when a replacement song is playing.
func _mixed_audio() -> PackedVector2Array:
	var a = game.audio(); var m = music.mix
	if m > 0.0:
		var e = game.effects_audio()
		for i in mini(a.size(), e.size()): a[i] = a[i].lerp(e[i], m)
	for i in a.size(): a[i] *= NES_GAIN
	return a

## A little silence up front absorbs uneven frame times.
func _prime_sound():
	var quiet = PackedVector2Array(); quiet.resize(1920)
	if sound.can_push_buffer(1920): sound.push_buffer(quiet)

func _picture_rect(parent) -> TextureRect:
	var t = TextureRect.new()
	t.texture = ImageTexture.create_from_image(Image.create(256, 240, false, Image.FORMAT_RGBA8))
	t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	parent.add_child(t)
	return t

## Accepts a .nes file, or a .zip containing one.
static func open_rom(into: Object, path: String) -> String:
	if path.get_extension().to_lower() != "zip": return into.load_rom(path)
	var zip = ZIPReader.new()
	if zip.open(path) != OK: return "Could not open that zip file."
	var wrong = "That zip file has no .nes file in it."; var tried = 0
	for f in zip.get_files():
		# A Mac puts a small file of its own beside each one it zips.
		if f.get_extension().to_lower() != "nes" or f.begins_with("__MACOSX/") or f.get_file().begins_with("._"): continue
		var said = into.load_rom_bytes(zip.read_file(f)); tried += 1
		if said == "": return ""
		wrong = said
	return wrong if tried < 2 else "None of the %d ROMs in that zip file can be used here. The last one: %s" % [tried, wrong]

func _pack_name() -> String: return PackGame.manifest.get("name", "") if PackGame.active() else ""

func _load_rom(path: String):
	var error = _rom_prompt() if path.is_empty() else open_rom(game, path)
	running = error.is_empty()
	message.text = error
	if running:
		opened_rom = path
		# A scripted run must always go the same way, so it has no saves unless they are named.
		if args.has("saves") or not args.has("script"): started_from = saves.open(game, args.get("saves", ""))
		if not args.has("rom"): Played.remember(PackGame.file, _pack_name(), path)
		return
	# With no window there is nobody to choose a file.
	if args.has("script") or DisplayServer.get_name() == "headless": printerr(error); get_tree().quit(1); return
	_ask_for_rom()

func _ask_for_rom():
	var d = FileDialog.new(); asking = true
	d.file_mode = FileDialog.FILE_MODE_OPEN_FILE; d.access = FileDialog.ACCESS_FILESYSTEM
	d.use_native_dialog = true; d.filters = ["*.nes,*.zip ; NES ROM or zipped ROM"]
	d.file_selected.connect(func(p): d.queue_free(); asking = false; _load_rom(p))
	d.canceled.connect(func(): d.queue_free(); asking = false; message.text = _rom_prompt() + "\nPress O to choose one.")
	add_child(d); d.popup_centered(Vector2i(800, 500))

## Keeps the play area 4:3 and centered, as the original picture is shown, with black beyond it.
func _layout():
	var size = Vector2(get_tree().root.size)
	var h = min(size.y, size.x * 3.0 / 4.0)
	var area = Rect2((size - Vector2(h * 4.0 / 3.0, h)) / 2.0, Vector2(h * 4.0 / 3.0, h))
	for t in [original, sprites]: t.position = area.position; t.size = area.size
	backdrop.position = Vector2.ZERO; backdrop.size = size
	sides[0].position = Vector2.ZERO; sides[0].size = Vector2(area.position.x, size.y)
	sides[1].position = Vector2(area.end.x, 0); sides[1].size = Vector2(size.x - area.end.x, size.y)
	var k = clampf(minf(size.x / 1280.0, size.y / 720.0), 0.6, 4.0) # words keep their size beside the picture on any window
	notice.add_theme_font_size_override("font_size", roundi(15 * k)); message.add_theme_font_size_override("font_size", roundi(22 * k))
	notice.position = Vector2(40, size.y - 76 * k); notice.size = Vector2(size.x - 80, 60 * k)
	_layout_view(size, area)

## The menu, with the game standing still behind it. Nothing is recorded meanwhile, so a replay runs straight through.
func open_menu():
	if pause_menu != null or args.has("script") or asking or (not running and stopped == ""): return
	saves.write(); pause_menu = PauseMenu.new(); pause_menu.runner = self; pause_menu.closed.connect(close_menu)
	var layer = CanvasLayer.new(); layer.layer = 100; layer.process_mode = PROCESS_MODE_ALWAYS; add_child(layer); layer.add_child(pause_menu)
	get_tree().paused = true
func close_menu():
	if pause_menu == null: return
	pause_menu.get_parent().queue_free(); pause_menu = null; get_tree().paused = false; held_over = _buttons()

## The console switched off and on. The recording ends and a new one begins, since a script always starts from there.
func restart():
	saves.write(); _end_recording()
	var error = open_rom(game, opened_rom)
	if error != "": message.text = error; running = false; return
	started_from = saves.open(game); stopped = ""; running = true; message.text = ""; time_owed = 0.0
	current = {}; previous = {}; music.song = 0; music.stop(); effects.stop(); effects.last = {}; effects.seen = {}; effects.tails = {}

## Low graphics: what costs most and is missed least. High puts back what the view was made with. A pack with costly parts
## of its own adds to this.
func set_low(low: bool):
	var root = get_tree().root; var worlds = find_children("*", "WorldEnvironment", true, false)
	if low and as_made.is_empty():
		as_made = {msaa = root.msaa_3d, soft = root.screen_space_aa, scale = root.scaling_3d_scale, ssao = worlds.map(func(w): return w.environment.ssao_enabled if w.environment else false)}
		root.msaa_3d = Viewport.MSAA_DISABLED; root.scaling_3d_scale = 0.75
		if as_made.soft != Viewport.SCREEN_SPACE_AA_DISABLED: root.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA # cheap, and all that is left to smooth edges
		for w in worlds: if w.environment: w.environment.ssao_enabled = false
		RenderingServer.directional_shadow_atlas_set_size(2048, true)
	elif not low and not as_made.is_empty():
		root.msaa_3d = as_made.msaa; root.screen_space_aa = as_made.soft; root.scaling_3d_scale = as_made.scale
		for i in worlds.size(): if worlds[i].environment and i < as_made.ssao.size(): worlds[i].environment.ssao_enabled = as_made.ssao[i]
		RenderingServer.directional_shadow_atlas_set_size(4096, true); as_made = {}

## The fault report, from the menu: the picture must be the game's, so it waits for one without the menu.
func report(): await RenderingServer.frame_post_draw; await RenderingServer.frame_post_draw; _report(true)

func switch_view(): want_3d = not want_3d; blend = 1.0 if want_3d and _in_section() else 0.0
func _unhandled_input(e):
	if not e is InputEventJoypadButton or not e.pressed: return
	if e.button_index == Settings.VIEW_PAD: switch_view()
	if e.button_index == Settings.MENU_PAD: open_menu(); get_viewport().set_input_as_handled()

func _unhandled_key_input(e):
	if not e.pressed or e.echo: return
	if e.keycode == KEY_F1: switch_view()
	if e.keycode == KEY_ESCAPE: open_menu(); get_viewport().set_input_as_handled()
	if Settings.full_key(e): Settings.set_full(get_tree().root, not Settings.is_full(get_tree().root)); held_over |= Inputs.BITS.START if e.keycode == KEY_ENTER else 0
	if e.keycode == KEY_O and not running and not asking and stopped == "": _ask_for_rom()
	if e.keycode == KEY_F2: overlay = not overlay
	if e.keycode == KEY_F9: _report(true)

## A line at the foot of the window for a few seconds.
func _say(text: String):
	notice.text = text; notice_shown += 1; var mine = notice_shown
	get_tree().create_timer(NOTICE_SECONDS).timeout.connect(func(): if notice_shown == mine: notice.text = "")

## What a tester sends when something looks wrong: the report as text, on the clipboard and in a file, and the
## picture as it is now beside it. Both go in the app's own folder, under reports/.
func _report(to_clipboard: bool):
	var text = Report.text(PackedStringArray([
		"Frame %d, %s view%s" % [frame, "the game's own" if blend > 0.5 else "the original", ", not started" if not running else ""],
		"Sound gaps %d, dropped %d" % [sound.get_skips() if sound != null else 0, dropped]]))
	var d = OS.get_user_data_dir().path_join("reports"); DirAccess.make_dir_recursive_absolute(d)
	var stem = d.path_join(Time.get_datetime_string_from_system().replace("-", "").replace(":", "").replace("T", "-"))
	var f = FileAccess.open(stem + ".txt", FileAccess.WRITE)
	if f != null: f.store_string(text); f.close()
	var picture = get_viewport().get_texture().get_image() # none when there is no window
	if picture != null and not picture.is_empty(): picture.save_png(stem + ".png")
	if recording != null: # what was pressed, so the fault can be played back; the writer has all but the last second
		DirAccess.copy_absolute(recording_path, stem + "-inputs.txt")
		if not started_from.is_empty(): DirAccess.copy_absolute(recording_path.get_basename() + ".sav", stem + "-inputs.sav")
	if to_clipboard: DisplayServer.clipboard_set(text)
	print("report ", stem + ".txt")
	_say("Report copied: paste it into your message. The picture and what you pressed are saved in " + d)

## A game may give one controller button to switching views while a stage is being played (see _view_button).
## There it is not passed on to the game; anywhere else it is passed on untouched.
var view_button_held = false
func _played() -> int:
	var v = _buttons(); held_over &= v; v &= ~held_over
	var b = _view_button(); var down = v & b != 0
	if _in_stage():
		if down and not view_button_held: switch_view()
		v &= ~b
	view_button_held = down
	return v

func _buttons() -> int:
	var keys = [0, 0]; var pads = []; var all = Input.get_connected_joypads()
	for p in 2: for k in Settings.table("keys", p): if Input.is_physical_key_pressed(k[0]): keys[p] |= k[1]
	for i in all.size(): pads.append(_pad(all[i], 1 if i == 1 and _controllers() >= 2 else 0))
	return combine(keys[0], pads, _controllers(), keys[1])

## What the game is given: controller one in the low byte, controller two in the next. `pads` holds what each
## connected pad is pressing, in the order they are connected. `second` is what player two has on the keyboard, if anything.
static func combine(keyboard: int, pads: Array, controllers: int, second := 0) -> int:
	var one = keyboard; var two = second if controllers >= 2 else 0
	for i in pads.size():
		if controllers >= 2 and i == 1: two |= pads[i]
		else: one |= pads[i]
	return _possible(one) | _possible(two) << 8

func _pad(p: int, who: int) -> int:
	var v = 0
	for b in Settings.table("pad", who): if Input.is_joy_button_pressed(p, b[0]): v |= b[1]
	var x = Input.get_joy_axis(p, JOY_AXIS_LEFT_X); var y = Input.get_joy_axis(p, JOY_AXIS_LEFT_Y)
	if x > 0.5: v |= 128
	if x < -0.5: v |= 64
	if y > 0.5: v |= 32
	if y < -0.5: v |= 16
	return v

## A real NES pad cannot press opposite directions together.
static func _possible(v: int) -> int:
	if v & 192 == 192: v &= ~192
	if v & 48 == 48: v &= ~48
	return v

## `delta` will not do here: Godot never lets it pass 133 ms, however long the game really stood still.
var frame_began = 0; var built = 0
func _time_frame():
	var now = Time.get_ticks_usec(); var all = 0
	for i in [RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW]: all += RenderingServer.get_rendering_info(i)
	if frame_began > 0 and now - frame_began > 25000: print("slow frame ", frame, " ", snappedf((now - frame_began) / 1000.0, 0.1), " ms, shaders built ", all - built)
	if frame_began == 0: print("first frame %.1f s after launch, shaders built %d" % [now / 1e6, all])
	frame_began = now; built = all

func _process(delta):
	if not running: return
	if args.has("slow-frames"): _time_frame()
	var steps = 1
	if script_inputs.is_empty() or args.has("realtime"):
		time_owed = min(time_owed + delta, MAX_CATCH_UP / NES_RATE)
		steps = int(time_owed * NES_RATE)
		time_owed -= steps / NES_RATE
	if args.has("script"): steps = mini(steps, script_inputs.size() - frame)
	for i in steps:
		if stopped != "": break
		if script_inputs.is_empty():
			var held = _played()
			if not args.has("script") and not args.has("no-record"): _record(held)
			_step(held)
		else: _step(script_inputs[frame])
	if steps > 0: _show(steps)
	var dt = 1.0 / NES_RATE if args.has("script") else delta
	var held = _between_stages(dt)
	var target = blend if held else 1.0 if want_3d and _in_section() else 0.0
	blend = move_toward(blend, target, dt / FADE_SECONDS)
	original.modulate.a = 1.0 - blend if not (overlay and blend == 1.0) else 0.5
	backdrop.color.a = 1.0 - blend
	if args.has("script"): _after_scripted_frame()

## The emulator cannot go on: the ROM is damaged, or does something the emulator does not know. Said on screen and in
## the F9 report. Without this the last picture and the last scrap of sound would be repeated for ever.
func _stopped():
	stopped = game.stopped(); running = false; saves.write()
	push_error("the game stopped at frame %d: %s" % [frame, stopped])
	if args.has("script"): get_tree().quit(1); return
	message.text = "The game stopped and cannot go on. The ROM file may be damaged, or not work in this player.\nEsc opens the menu, where you can restart it, play something else or copy a fault report."

func _step(buttons: int):
	if sound == null: player.play(); sound = player.get_stream_playback(); _prime_sound() # only once there is sound to play
	if not game.step(buttons): _stopped(); return
	saves.step(); frame += 1
	if args.has("script"):
		_cheats()
		if args.has("set"): # tests only: ADDRESS=VALUE@FRAME in hex, hex and decimal, comma-separated
			for one in args.set.split(","):
				if frame == int(one.get_slice("@", 1)): game.test_set(one.get_slice("=", 0).hex_to_int(), one.get_slice("=", 1).get_slice("@", 0).hex_to_int())
	var s = game.snapshot()
	music.update(_song_request(s), _music_silent(s), _paused(s), want_3d, 1.0 / NES_RATE / FADE_SECONDS)
	# A replacement sound goes with the game's own view; the original view keeps the original sound.
	game.quiet(_quiet())
	for n in _sound_requests(s): effects.update(n, frame, want_3d)
	if _complete(s): previous = current; current = s # otherwise keep the last finished frame
	if not args.has("script") or args.has("realtime"):
		var a = _mixed_audio()
		if sound.get_skips() > gaps: print("sound gap at frame ", frame); gaps = sound.get_skips(); _prime_sound()
		if sound.can_push_buffer(a.size()): sound.push_buffer(a)
		else: dropped += 1

func _show(steps: int):
	original.texture.update(Image.create_from_data(256, 240, false, Image.FORMAT_RGBA8, game.picture()))
	_shown(steps)
	# Keep the view moving while it fades out past the end of the section.
	if not _in_stage() or (blend == 0.0 and not (want_3d and _in_section())): return
	# The original picture is one frame behind memory, so the overlay compares like with like.
	_draw(previous if overlay and not previous.is_empty() else current, steps)
	sprites.texture.update(Image.create_from_data(256, 240, false, Image.FORMAT_RGBA8, game.sprite_layer(_cut_outs(previous, current))))

func _after_scripted_frame():
	if args.has("toggle") and frame % int(args.toggle) == 0: want_3d = not want_3d
	var done = frame >= script_inputs.size()
	if args.has("report-at") and frame == int(args["report-at"]): _report(false)
	if args.has("shots") and frame % int(args.get("every", "60")) == 0 and frame >= int(args.get("from", "0")):
		set_process(false)
		await RenderingServer.frame_post_draw
		DirAccess.make_dir_recursive_absolute(args.shots)
		get_viewport().get_texture().get_image().save_png("%s/%06d.png" % [args.shots, frame])
		set_process(true)
	if started == 0: started = Time.get_ticks_usec(); start_frame = frame
	if done and args.has("realtime"): print("seconds %.2f" % ((Time.get_ticks_usec() - started) / 1e6), " expected %.2f" % ((frame - start_frame) / NES_RATE), " sound gaps ", sound.get_skips(), " dropped ", dropped)
	if done and recorder: recorder.set_recording_active(false); recorder.get_recording().save_to_wav(args.record)
	if done: print("effects in step ", game.effects_in_step())
	if done: print("frames ", frame, " hash ", game.state_hash(), " changed tiles ", _changed_tiles()); set_process(false); get_tree().quit()
