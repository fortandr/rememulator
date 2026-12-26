# Rememulator. Copyright (C) 2026 Andrew Fort. GPL-3.0-or-later, with added terms: see COPYRIGHT.md.
extends SceneTree
# godot --headless --path player -s tests/menu_test.gd        the menu's checks, without a window
# godot --path player -s tests/menu_test.gd -- --stills DIR   the same in a window, with a picture of every page
# The menu over a game (a small ROM made here), what it changes, and that a restart begins a new recording.
var bad = 0
var stills = ""
func check(what: String, ok: bool): print(what, ": ", ok); bad += 0 if ok else 1
func rom() -> PackedByteArray: # counts at $6001 on a battery cartridge
	var r = PackedByteArray([0x4E, 0x45, 0x53, 0x1A, 1, 1, 2, 0]); r.resize(16)
	var prg = PackedByteArray(); prg.resize(0x4000); prg.fill(0xEA); var code = [0xEE, 0x01, 0x60, 0x4C, 0x00, 0xC0]
	for i in code.size(): prg[i] = code[i]
	for v in [0x3FFA, 0x3FFC, 0x3FFE]: prg[v] = 0; prg[v + 1] = 0xC0
	r.append_array(prg); var chr = PackedByteArray(); chr.resize(0x2000); r.append_array(chr); return r
func wait(s := 0.1): await create_timer(s).timeout
func key(k: int, down := true):
	var e = InputEventKey.new(); e.keycode = k; e.physical_keycode = k; e.pressed = down; Input.parse_input_event(e); await process_frame; await process_frame
func tap(k: int): await key(k); await key(k, false)
func pad(b: int):
	for down in [true, false]: var e = InputEventJoypadButton.new(); e.button_index = b; e.pressed = down; Input.parse_input_event(e); await process_frame; await process_frame
func still(name: String):
	if stills != "": await wait(0.2); await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png(stills + "/" + name + ".png")
func find(m, starts: String) -> Button:
	for c in m._all(m.column): if c is Button and c.text.begins_with(starts): return c
	return null
func _init():
	create_timer(50.0).timeout.connect(func(): print("did not finish: false"); quit(1))
	run.call_deferred()
func run():
	var a = OS.get_cmdline_user_args(); if "--stills" in a: stills = a[a.find("--stills") + 1]
	var Played = load("res://kit/played.gd"); var S = load("res://kit/settings.gd"); var P = load("res://kit/pause_menu.gd")
	var d = OS.get_temp_dir().path_join("nesr-menu-%d" % OS.get_process_id()); DirAccess.make_dir_recursive_absolute(d); Played.dir = d; S.forget()
	# Controls
	var bits = func(kind, p):
		var o = {}
		for b in S.table(kind, p): o[b[0]] = b[1]
		return o
	check("usual keys", bits.call("keys", 0) == {KEY_UP: 16, KEY_DOWN: 32, KEY_LEFT: 64, KEY_RIGHT: 128, KEY_X: 1, KEY_Z: 2, KEY_TAB: 4, KEY_SHIFT: 4, KEY_ENTER: 8} and bits.call("keys", 1).is_empty())
	check("a key moves, and the two change places", S.bind("keys", 0, "A", KEY_Z) and S.bound("keys", 0)["A"] == [KEY_Z] and S.bound("keys", 0)["B"] == [KEY_X])
	S.bind("keys", 0, "B", KEY_TAB); check("one of two keys is given up", S.bound("keys", 0)["SELECT"] == [KEY_SHIFT])
	S.bind("keys", 1, "A", KEY_ENTER); check("one keyboard for both players", S.bound("keys", 1)["A"] == [KEY_ENTER] and not KEY_ENTER in S.bound("keys", 0)["START"])
	check("the menu's own keys are refused", not S.bind("keys", 0, "A", KEY_ESCAPE) and not S.bind("pad", 0, "A", S.MENU_PAD))
	S.bind("pad", 1, "A", JOY_BUTTON_Y); check("each pad has its own", S.bound("pad", 1)["A"] == [JOY_BUTTON_Y] and S.bound("pad", 0)["A"] == [JOY_BUTTON_A])
	S.forget(); check("kept for next time", S.bound("pad", 1)["A"] == [JOY_BUTTON_Y]); S.usual_controls(); check("usual controls back", bits.call("keys", 0).get(KEY_X) == 1 and bits.call("pad", 1).get(JOY_BUTTON_A) == 1)
	# Over a game
	var f = FileAccess.open(d + "/t.nes", FileAccess.WRITE); f.store_buffer(rom()); f.close(); Played.next_rom = d + "/t.nes"
	var n = load("res://nesr_blocks.gd").new(); n.args["work"] = d; root.add_child(n); await wait(0.5); await still("0-game")
	check("playing", n.running and n.frame > 5)
	await tap(KEY_ESCAPE); check("Esc opens it and the game stands still", n.pause_menu != null and paused); var at = n.frame; await wait(0.3); check("no step while it is up", n.frame == at)
	var m = n.pause_menu; await still("1-menu")
	m.show_page("sound"); await still("2-sound"); var slider = m._all(m.column).filter(func(c): return c is HSlider)[0]; slider.value = 50
	check("volume", is_equal_approx(AudioServer.get_bus_volume_db(0), linear_to_db(0.5)) and S.value("volume", 100) == 50.0)
	find(m, "Sound").pressed.emit(); check("mute", AudioServer.is_bus_mute(0) and find(m, "Sound").text == "Sound: Off"); find(m, "Sound").pressed.emit()
	m.back(); check("back lights the page it left", find(m, "Sound").has_focus())
	m.show_page("picture"); await still("3-picture"); var had = root.msaa_3d; var was = n.want_3d
	find(m, "Graphics").pressed.emit(); check("low graphics", root.msaa_3d == Viewport.MSAA_DISABLED and root.scaling_3d_scale == 0.75); find(m, "Graphics").pressed.emit(); check("and high again", root.msaa_3d == had and root.scaling_3d_scale == 1.0)
	# With no pack: pixel 3D, blocks or the original, kept for next time
	const PLAIN = "3D for games without a pack"; check("opens in pixel 3D", was and n.plain_view() == "pixels" and find(m, PLAIN).text.ends_with("Pixel 3D") and find(m, "View") == null)
	find(m, PLAIN).pressed.emit(); check("then blocks", n.want_3d and not n.pixel_view and S.plain() == "blocks" and find(m, PLAIN).text.ends_with("Blocks"))
	find(m, PLAIN).pressed.emit(); check("then off", not n.want_3d and n.blend == 0.0 and S.plain() == "off" and find(m, PLAIN).text.ends_with("Off"))
	m.close(); await wait(0.1); await tap(KEY_F1); check("F1 switches for the moment only", n.want_3d and S.plain() == "off"); await tap(KEY_F1); await tap(KEY_ESCAPE); m = n.pause_menu
	S.forget(); check("kept for next time too", S.plain() == "off"); S.keep("plain", "odd"); check("a value nobody chose is the usual one", S.plain() == "pixels")
	for v in ["blocks", "off"]:
		S.keep("plain", v); var next = load("res://nesr_blocks.gd").new(); next.args["no-record"] = ""; root.add_child(next); check("the next game opens in " + v, next.running and next.plain_view() == v); next.free()
	S.keep("plain", "pixels"); n.set_plain_view("pixels"); check("and back", n.plain_view() == "pixels" and n.blend == 1.0)
	var packed = Runner.new(); m.runner = packed; m.show_page("picture"); check("a game with its own view has no such choice", find(m, PLAIN) == null and find(m, "View") != null); m.runner = n; packed.free()
	m.show_page("controls"); await still("4-controls")
	for c in m._all(m.column): if c.has_meta("bind") and c.get_meta("bind") == ["keys", "A"]: c.pressed.emit()
	await still("5-waiting"); await tap(KEY_F1); check("a taken key asks again", not m.waiting.is_empty()); await tap(KEY_Q); check("a pressed key is taken", S.bound("keys", 0)["A"] == [KEY_Q] and m.waiting.is_empty() and m.page == "controls")
	find(m, "Player 1").pressed.emit(); check("player two's page", m.who == 1); await tap(KEY_ESCAPE); check("Esc goes back a page", m.page == "" and n.pause_menu == m)
	m.show_page("help"); await still("6-help"); m.show_page("")
	# Back to the game, with a button still down
	await key(KEY_Q); m.close(); await wait(0.1); check("a button held from the menu is not the game's", not paused and n._played() == 0 and n.held_over == 1)
	await key(KEY_Q, false); await wait(0.1); await key(KEY_Q); check("pressed again it is", n._played() == 1); await key(KEY_Q, false)
	await pad(S.MENU_PAD); check("left shoulder opens it", n.pause_menu != null); await pad(S.MENU_PAD); check("and closes it", n.pause_menu == null and not paused)
	# The whole menu from a controller
	await pad(S.MENU_PAD); m = n.pause_menu; await pad(JOY_BUTTON_DPAD_DOWN); check("pad moves down the menu", find(m, "Sound").has_focus())
	await pad(JOY_BUTTON_A); check("A chooses", m.page == "sound"); await pad(JOY_BUTTON_B); check("B goes back", m.page == "" and find(m, "Sound").has_focus())
	await pad(JOY_BUTTON_START); check("Start chooses too", m.page == "sound"); await pad(JOY_BUTTON_B)
	m.show_page("controls"); var bind_at = func(kind, name): for c in m._all(m.column): if c.has_meta("bind") and c.get_meta("bind") == [kind, name]: c.grab_focus()
	bind_at.call("pad", "B"); await pad(JOY_BUTTON_A); check("A asks for a new button", m.waiting == ["pad", "B"])
	await pad(JOY_BUTTON_Y); check("and the next one is taken", S.bound("pad", 0)["B"] == [JOY_BUTTON_Y] and m.waiting.is_empty() and m.page == "controls")
	bind_at.call("keys", "B"); await pad(JOY_BUTTON_A); await pad(JOY_BUTTON_Y); check("a key is not taken from a pad", m.waiting == ["keys", "B"])
	await pad(S.MENU_PAD); check("left shoulder leaves it as it was", m.waiting.is_empty() and m.page == "controls" and n.pause_menu == m)
	S.usual_controls(); await pad(JOY_BUTTON_B); m.show_page(""); await pad(JOY_BUTTON_A); check("A resumes, and the game is not given it", n.pause_menu == null and not paused and n._played() == 0)
	# Sent the way Godot sends it: through every node, which may not be given children meanwhile.
	root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT); await wait(0.1)
	check("leaving the window pauses, with the menu to be seen", paused and n.pause_menu != null and n.pause_menu.is_inside_tree())
	await key(KEY_ESCAPE); check("and Esc goes back to the game", n.pause_menu == null and not paused)
	n.open_menu()
	# Restart
	m = n.pause_menu; var one = n.recording_path; find(m, "Restart").pressed.emit(); check("asked twice", n.pause_menu != null and m.said.text != "")
	await still("7-sure"); find(m, "Restart").pressed.emit(); await wait(0.4)
	check("restarted", n.running and not paused and n.recording_path != one and FileAccess.file_exists(one)); check("saves carried over", not n.started_from.is_empty())
	var steps = Inputs.parse(FileAccess.get_file_as_string(one)).size(); check("the first recording is whole", steps == n.recorded_from and steps > 5)
	n.queue_free(); await wait(0.1)
	# From the start screen, with no game
	var start = load("res://nesr_start.gd").new(); root.add_child(start); await still("8-start"); start._settings(); await wait(0.1); await still("9-settings")
	var alone = start.get_child(start.get_child_count() - 1); check("no game, no game choices", find(alone, "Resume") == null and find(alone, "Quit") == null and find(alone, "Controls") != null)
	alone.show_page("picture"); find(alone, "3D for games").pressed.emit(); check("chosen before any game", S.plain() == "blocks"); S.keep("plain", "pixels"); alone.show_page("picture"); await still("9-picture"); alone.show_page("")
	await pad(JOY_BUTTON_B); await wait(0.1); check("back to the start screen", start.buttons.any(func(b): return b.text == "Settings" and b.has_focus()))
	await pad(JOY_BUTTON_A); check("A opens the settings from the start screen", start.get_child(start.get_child_count() - 1).get("page") == ""); await pad(JOY_BUTTON_B); await wait(0.1)
	if stills != "": root.size = Vector2i(2200, 900); await still("10-start-wide"); start._settings(); start.get_child(start.get_child_count() - 1).show_page("controls"); await still("11-controls-wide")
	start.queue_free(); await wait(0.1)
	for sub in ["/saves", "/recordings", ""]:
		for p in DirAccess.get_files_at(d + sub): DirAccess.remove_absolute(d + sub + "/" + p)
		DirAccess.remove_absolute(d + sub)
	quit(1 if bad else 0)
