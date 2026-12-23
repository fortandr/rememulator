# Rememulator. Copyright (C) 2026 Andrew Fort. GPL-3.0-or-later, with added terms: see COPYRIGHT.md.
extends SceneTree
# godot --headless --path player -s tests/play_test.gd
# What happens once a game is started, on small ROMs made here: saves kept and put back, a game that stops, zips with
# several ROMs, buttons, a pack that cannot start, a report without the user's name. Exits 1 if a check fails.
var bad = 0
func check(what: String, ok: bool): print(what, ": ", ok); bad += 0 if ok else 1
func zip(path: String, files: Dictionary):
	var z = ZIPPacker.new(); z.open(path)
	for f in files: z.start_file(f); z.write_file(files[f] if files[f] is PackedByteArray else files[f].to_utf8_buffer()); z.close_file()
	z.close()
## Counts at $6001 on a battery cartridge, or runs into an opcode that halts the console.
func rom(halts: bool) -> PackedByteArray:
	var r = PackedByteArray([0x4E, 0x45, 0x53, 0x1A, 1, 1, 2, 0]); r.resize(16)
	var prg = PackedByteArray(); prg.resize(0x4000); prg.fill(0xEA)
	var code = [0x02] if halts else [0xEE, 0x01, 0x60, 0x4C, 0x00, 0xC0]
	for i in code.size(): prg[i] = code[i]
	for v in [0x3FFA, 0x3FFC, 0x3FFE]: prg[v] = 0; prg[v + 1] = 0xC0
	r.append_array(prg); var chr = PackedByteArray(); chr.resize(0x2000); r.append_array(chr); return r
func _init():
	create_timer(30.0).timeout.connect(func(): print("did not finish: false"); quit(1))
	run.call_deferred()
func run():
	var Played = load("res://kit/played.gd"); var Saves = load("res://kit/saves.gd"); var Report = load("res://kit/report.gd"); Report.install()
	var d = OS.get_temp_dir().path_join("nesr-play-%d" % OS.get_process_id()); DirAccess.make_dir_recursive_absolute(d); Played.dir = d
	var new = func(bytes): var c = ClassDB.instantiate("Console"); check("small ROM loads", c.load_rom_bytes(bytes) == ""); return c
	# Saves
	var a = new.call(rom(false)); var s = Saves.new(); check("no saves the first time", s.open(a).is_empty())
	for i in 5: a.step(0)
	s.write(); var kept = a.battery(); var file = d + "/saves/" + a.rom_sha1() + ".sav"
	check("save written", kept.size() == 8192 and kept[1] != 0 and FileAccess.get_file_as_bytes(file) == kept)
	var b = new.call(rom(false)); var t = Saves.new(); check("save put back", t.open(b) == kept and b.battery() == kept)
	for i in 5: b.step(0)
	check("hidden copy has it too", b.effects_in_step()); t.write(); check("save goes on", FileAccess.get_file_as_bytes(file) == b.battery() and b.battery() != kept)
	var other = FileAccess.open(d + "/odd.sav", FileAccess.WRITE); other.store_string("short"); other.close()
	var c = new.call(rom(false)); check("a save that does not fit is refused", Saves.new().open(c, d + "/odd.sav").is_empty())
	# A game that stops
	var h = new.call(rom(true)); var went = true
	for i in 3: went = went and h.step(0)
	check("a halted game says why", not went and h.stopped() != "")
	# Zips
	var right = rom(false); var sha = a.rom_sha1(); var only = '{"name": "T", "player": 1, "rom_sha1": ["%s"]}' % sha
	zip(d + "/several.zip", {"__MACOSX/._T.nes": "x", "wrong.nes": rom(true), "right.nes": right}); var k = ClassDB.instantiate("Console"); k.configure(only)
	check("the right ROM of several", Runner.open_rom(k, d + "/several.zip") == "" and k.rom_sha1() == sha)
	zip(d + "/none.zip", {"wrong.nes": rom(true), "worse.nes": "x"}); check("none of several", Runner.open_rom(k, d + "/none.zip").contains("None of the 2"))
	# Buttons
	var blocks = load("res://nesr_blocks.gd").new()
	check("SELECT is the game's without a pack", blocks._view_button() == 0); check("a second pad is player two", Runner.combine(1, [2, 8], blocks._controllers(), 16) == 0x1803); blocks.free()
	# Reports
	var home = OS.get_environment("HOME") if OS.get_environment("HOME") != "" else OS.get_environment("USERPROFILE")
	push_warning("could not write " + OS.get_user_data_dir() + "/x and " + home + "/y"); var text = Report.text()
	check("a report names no folder of the user's", text.contains("could not write <") and not text.contains(home))
	# A real run: a ROM that halts must end on a message, not a repeating frame
	var f = FileAccess.open(d + "/halt.nes", FileAccess.WRITE); f.store_buffer(rom(true)); f.close(); Played.next_rom = d + "/halt.nes"
	var n = load("res://nesr_blocks.gd").new(); n.args["no-record"] = ""; root.add_child(n); await create_timer(0.5).timeout
	check("a halted game is shown as stopped", not n.running and n.message.text.contains("stopped") and n.frame == 0); n.queue_free()
	# A pack whose first scene cannot run. Last: it stays mounted.
	zip(d + "/bad.pack.zip", {"pack.json": only, "pack_classes.cfg": "list=[]", "main.tscn": "[gd_scene format=3]\n[node name=\"Main\" type=\"Node\"]\n"})
	var boot = load("res://nesr_boot.gd").new(); root.add_child.call_deferred(boot); await process_frame; await process_frame
	check("no window: the game's own screen is not asked for", boot._unattended())
	boot._show_start(""); boot.screen.dead_end("X could not be started"); await process_frame
	check("a dead end offers a way on", boot.screen.buttons.size() == 2 and boot.screen.buttons[0].text == "Start again" and boot.screen.said.text.contains("could not"))
	for p in DirAccess.get_files_at(d + "/saves"): DirAccess.remove_absolute(d + "/saves/" + p)
	DirAccess.remove_absolute(d + "/saves")
	for p in DirAccess.get_files_at(d): DirAccess.remove_absolute(d.path_join(p))
	DirAccess.remove_absolute(d); quit(1 if bad else 0)
