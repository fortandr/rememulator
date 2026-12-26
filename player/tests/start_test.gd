# Rememulator. Copyright (C) 2026 Andrew Fort. GPL-3.0-or-later, with added terms: see COPYRIGHT.md.
extends SceneTree
# godot --headless --path player -s tests/start_test.gd
# The start screen's checks and what is remembered, without a window. Exits 1 if a check fails.
var bad = 0
func check(what: String, ok: bool): print(what, ": ", ok); bad += 0 if ok else 1
func zip(path: String, files: Dictionary):
	var z = ZIPPacker.new(); z.open(path)
	for f in files: z.start_file(f); z.write_file(files[f].to_utf8_buffer()); z.close_file()
	z.close()
func rom() -> PackedByteArray: # a small ROM made here: counts at $6001
	var r = PackedByteArray([0x4E, 0x45, 0x53, 0x1A, 1, 1, 2, 0]); r.resize(16)
	var prg = PackedByteArray(); prg.resize(0x4000); prg.fill(0xEA); var code = [0xEE, 0x01, 0x60, 0x4C, 0x00, 0xC0]
	for i in code.size(): prg[i] = code[i]
	for v in [0x3FFA, 0x3FFC, 0x3FFE]: prg[v] = 0; prg[v + 1] = 0xC0
	r.append_array(prg); var chr = PackedByteArray(); chr.resize(0x2000); r.append_array(chr); return r
func _init():
	create_timer(30.0).timeout.connect(func(): print("did not finish: false"); quit(1)) # a script error must not leave it running
	run.call_deferred()
func run():
	var Start = load("res://nesr_start.gd"); var Played = load("res://kit/played.gd")
	var d = OS.get_temp_dir().path_join("nesr-start-%d" % OS.get_process_id()); DirAccess.make_dir_recursive_absolute(d); Played.dir = d
	FileAccess.open(d + "/right.nes", FileAccess.WRITE).store_buffer(rom()); var a = [d + "/right.nes"]
	var c0 = ClassDB.instantiate("Console"); check("small ROM loads", c0.load_rom_bytes(rom()) == ""); var sha = c0.rom_sha1()
	var real = JSON.stringify({"name": "Made Up", "rom_sha1": [sha], "player": 1, "facts": "facts.gd"})
	zip(d + "/good.pack.zip", {"pack.json": real}); zip(d + "/none.zip", {"other.txt": "x"}); zip(d + "/broken.zip", {"pack.json": "{"})
	zip(d + "/newer.zip", {"pack.json": '{"name": "N", "player": 99}'}); zip(d + "/empty.zip", {"pack.json": '{"player": 1}'})
	FileAccess.open(d + "/text.zip", FileAccess.WRITE).store_string("not a zip")
	check("good pack read", Start.read_pack(d + "/good.pack.zip").get("manifest", {}).get("name") == "Made Up")
	for c in [["missing.zip", "Could not find"], ["text.zip", "not a pack"], ["none.zip", "not a pack"], ["broken.zip", "no readable"], ["newer.zip", "newer player"], ["empty.zip", "needs a name"]]:
		check(c[0] + " refused", Start.read_pack(d.path_join(c[0])).get("error", "").contains(c[1]))
	check("nothing mounted by checking", not FileAccess.file_exists("res://pack.json"))
	FileAccess.open(d + "/junk.nes", FileAccess.WRITE).store_string("junk")
	check("junk ROM refused", Start.rom_error(d + "/junk.nes", "") != "")
	check("missing ROM refused", Start.rom_error(d + "/gone.nes", "").contains("Could not find"))
	check("right ROM accepted", Start.rom_error(a[0], real) == "")
	check("nothing remembered at first", Played.last().is_empty() and Played.rom_for("") == "")
	FileAccess.open(d + "/rom_path.txt", FileAccess.WRITE).store_string("/old.nes")
	check("earlier build's ROM found", Played.rom_for("A") == "/old.nes")
	Played.remember("/a.zip", "A", "/a.nes"); Played.remember("", "", "/b.nes")
	check("a ROM for each pack", Played.rom_for("A") == "/a.nes" and Played.rom_for("") == "/b.nes")
	check("last game", Played.last() == {"pack": "", "name": "", "rom": "/b.nes"})
	Played.remember("rel.zip", "R", "/r.nes")
	check("relative pack not offered", Played.last().rom == "/b.nes" and Played.rom_for("R") == "/r.nes")
	# The screen itself: what each button leads to.
	Played.remember(d + "/good.pack.zip", "Made Up", d + "/junk.nes")
	var s = Start.new(); root.add_child(s); var got = []; s.play.connect(func(p, r): got.append([p, r]))
	check("four buttons, the last game first", s.buttons.size() == 4 and s.buttons[0].text == "Continue: Made Up" and s.buttons[0].has_focus())
	s.buttons[0].pressed.emit(); check("wrong ROM stays on the screen", got.is_empty() and s.said.text != "")
	Played.remember(d + "/moved.zip", "Made Up", "/x.nes"); s._continue(Played.last()); check("moved pack says so", got.is_empty() and s.said.text.contains("moved.zip"))
	Played.remember(d + "/good.pack.zip", "Made Up", a[0]); s._continue(Played.last()); check("continue starts it", got == [[d + "/good.pack.zip", a[0]]])
	s._pack_chosen(d + "/good.pack.zip"); check("a pack finds its own ROM", got.size() == 2 and got[1][1] == a[0])
	# A pack whose ROM is not known: the screen names the ROM it wants, and opens no file window by itself.
	Played.remember(d + "/good.pack.zip", "Made Up", d + "/gone.nes"); s._pack_chosen(d + "/good.pack.zip")
	var texts = func(): return s.find_children("*", "Button", true, false).filter(func(b): return b.is_visible_in_tree()).map(func(b): return b.text)
	var windows = func(): return s.get_children().filter(func(n): return n is FileDialog).size()
	check("asks for the pack's ROM by name", texts.call() == ["Load Made Up ROM", "Back"] and root.gui_get_focus_owner().text == "Load Made Up ROM")
	check("only the game is named, not the pack's edition", Start.game_name("Made Up (alpha: level 1)") == "Made Up" and Start.game_name("(odd)") == "(odd)")
	check("no file window until asked", got.size() == 2 and windows.call() == 0)
	s._try_rom(d + "/good.pack.zip", Start.read_pack(d + "/good.pack.zip"), d + "/junk.nes"); check("a wrong ROM says so and can be chosen again", s.said.text != "" and texts.call()[0] == "Load Made Up ROM" and got.size() == 2)
	var b_button = InputEventJoypadButton.new(); b_button.button_index = JOY_BUTTON_B; b_button.pressed = true; root.push_input(b_button)
	check("B goes back to the first buttons", s.step == null and s.said.text == "" and texts.call().size() == 4 and root.gui_get_focus_owner().text == "Play with a pack")
	s._pack_chosen(d + "/good.pack.zip"); s._try_rom(d + "/good.pack.zip", Start.read_pack(d + "/good.pack.zip"), a[0]); check("the right ROM starts it", got.size() == 3 and got[2] == [d + "/good.pack.zip", a[0]])
	s.dead_end("why"); check("no ROM step left when a pack will not start", s.step == null and texts.call().has("Start again") and not texts.call().has("Load Made Up ROM"))
	# What is up while a pack opens: it says which, and goes only when the game draws without waiting.
	var layer = CanvasLayer.new(); var c = load("res://nesr_cover.gd").new("Some Game"); layer.add_child(c); root.add_child(layer)
	check("cover names the pack", c.find_children("*", "Label", true, false).any(func(l): return l.text == "Preparing Some Game"))
	c.loaded(0.5); var half = c.bar.value; c.loaded(0.2); check("the bar follows the loading and never goes back", half > 0.0 and half < 0.6 and c.bar.value == half)
	c.graphics(); check("the bar is not full before the graphics are ready", c.bar.value == 0.6 and c.doing.text.contains("stand still"))
	for i in 9: await process_frame
	check("cover stays while the pack opens", c.frames == 0 and not layer.is_queued_for_deletion())
	paused = true; check("cover still goes when the game is paused behind it", c.can_process()); paused = false
	for t in [0.01, 0.01, 9.0, 0.01, 0.01]: c.frame_took(t)
	check("cover stays through a long wait", not layer.is_queued_for_deletion())
	c.frame_took(0.01); check("cover goes when the game runs, the bar full", c.bar.value == 1.0 and layer.is_queued_for_deletion())
	var splash = ProjectSettings.get_setting("application/boot_splash/image"); check("starts with its own picture, on the cover's colour", FileAccess.file_exists(splash) and ProjectSettings.get_setting("application/boot_splash/bg_color") == Color(0.05, 0.05, 0.07))
	for f in DirAccess.get_files_at(d): DirAccess.remove_absolute(d.path_join(f))
	DirAccess.remove_absolute(d); quit(1 if bad else 0)
