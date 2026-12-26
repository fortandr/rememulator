# Rememulator. Copyright (C) 2026 Andrew Fort. GPL-3.0-or-later, with added terms: see COPYRIGHT.md.
extends Node
## The player's first scene. With `--pack <file>` it mounts that pack and starts the pack's own scene, which runs on
## the player's copy of the kit; with `--rom <file>` alone it shows that ROM as its own pixel art in 3D. Opened with
## neither, it shows the start screen (nesr_start.gd), where both are chosen.
## A pack cannot replace any of the player's own files: it is mounted beneath them.
const Start = preload("res://nesr_start.gd")
const Played = preload("res://kit/played.gd")
const Settings = preload("res://kit/settings.gd")
const Cover = preload("res://nesr_cover.gd")
var screen: Control
var cover: Control # up while a pack opens

func _ready():
	preload("res://kit/report.gd").install() # before anything can go wrong, so a report can say what did
	var a = OS.get_cmdline_user_args(); var at = a.find("--pack")
	if not _unattended(): Settings.apply_sound(); if not "--size" in a: Settings.open_window(get_tree().root)
	if at >= 0 and at + 1 < a.size():
		# With somebody there and no ROM named, the start screen finds the pack's ROM or asks for it.
		if "--rom" in a or _unattended(): _play(a[at + 1], "")
		else: _show_start(""); screen._pack_chosen(a[at + 1])
	elif "--rom" in a or _unattended(): _play("", "")
	else: _show_start("")

## A scripted run, or one with no window: there is nobody to read a message or choose a file.
func _unattended() -> bool: return "--script" in OS.get_cmdline_user_args() or DisplayServer.get_name() == "headless"

func _show_start(why: String):
	if screen == null: screen = Start.new(); add_child(screen); screen.play.connect(_play)
	screen.say(why)

## Starts a game. `rom` is "" when the runner is to find it: from --rom, or the one last used.
func _play(pack: String, rom: String):
	if cover != null: return # already starting one
	Played.next_rom = rom
	if pack.is_empty():
		if screen != null: screen.queue_free(); screen = null
		var n = Node.new(); n.set_script(load("res://nesr_blocks.gd")); add_child(n); return
	var read = Start.read_pack(pack)
	if read.has("error"): return _fail(read.error)
	if not _unattended(): await _put_up_cover(read.manifest.get("name", "the pack"))
	if not ProjectSettings.load_resource_pack(pack, false): return _fail("Could not open the pack %s" % pack.get_file())
	_register_classes()
	PackGame.manifest = read.manifest; PackGame.manifest_text = read.text; PackGame.file = pack
	print("pack %s loaded from %s" % [read.manifest.get("name", "(unnamed)"), pack.get_file()])
	if read.manifest.get("screen_space_aa", false): get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	_enter.call_deferred(read.manifest.get("scene", "res://main.tscn"))

## Starts the pack's scene, if it is one the player can run. Checked here: a script with a mistake in it loads as a
## scene with no script, which would leave an empty window and no F9.
func _enter(path: String):
	if cover != null and ResourceLoader.exists(path): await _load_behind_cover(path)
	var scene = load(path) if ResourceLoader.exists(path) else null
	var node = scene.instantiate() if scene is PackedScene else null
	if not node is Runner:
		if node != null: node.free()
		var why = "%s could not be started: %s. It may be damaged, or made for another version of the player." % [PackGame.manifest.get("name", "The pack"), "its first scene is missing" if scene == null else "its main script does not run"]
		push_error(why)
		if _unattended(): print(why); get_tree().quit(1); return
		_take_cover_down(); _show_start(""); screen.dead_end(why); return
	if cover != null: cover.graphics(); for i in 2: await get_tree().process_frame # drawn before the window stands still
	get_tree().root.add_child(node); get_tree().current_scene = node; queue_free()
	if cover != null: cover.opened = true # it takes itself away

func _fail(why: String):
	push_error(why); print(why)
	if _unattended(): get_tree().quit(1)
	else: _take_cover_down(); _show_start(why)

var held: Resource # keeps the scene in memory until it is started
## Loads the pack's scene, and all it names, on another thread while the bar moves. Godot's own figure for how far it is
## leaves out what a script names, so the pack's models, pictures and sounds already in memory are counted too.
func _load_behind_cover(path: String):
	var zip = ZIPReader.new(); var things = []
	if zip.open(PackGame.file) == OK:
		for f in zip.get_files(): if f.ends_with(".import"): things.append("res://" + f.trim_suffix(".import"))
		zip.close()
	if ResourceLoader.load_threaded_request(path, "", true) != OK: return
	var so_far = []
	while ResourceLoader.load_threaded_get_status(path, so_far) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		var there = things.filter(func(t): return ResourceLoader.has_cached(t)).size()
		cover.loaded(maxf(so_far[0], float(there) / maxi(things.size(), 1))); await get_tree().process_frame
	held = ResourceLoader.load_threaded_get(path) # null if it would not load; _enter says so

## Up, and drawn: what follows holds the window still. Kept outside this scene, which goes when the game starts.
func _put_up_cover(pack_name: String):
	var layer = CanvasLayer.new(); layer.layer = 100
	cover = Cover.new(pack_name); layer.add_child(cover); get_tree().root.add_child.call_deferred(layer)
	for i in 3: await get_tree().process_frame
func _take_cover_down():
	if cover != null: cover.get_parent().queue_free(); cover = null

## Godot knows script classes by name only from one list file. The pack brings its own list (pack_classes.cfg);
## the two are joined, the player's entries winning, and mounted over the player's.
func _register_classes():
	var mine = ConfigFile.new(); var theirs = ConfigFile.new()
	if theirs.load("res://pack_classes.cfg") != OK: return
	mine.load("res://.godot/global_script_class_cache.cfg")
	var all: Array = mine.get_value("", "list", []); var known = all.map(func(c): return c["class"])
	for c in theirs.get_value("", "list", []): if not c["class"] in known: all.append(c)
	mine.set_value("", "list", all)
	var zip = ZIPPacker.new(); var path = OS.get_user_data_dir().path_join("classes.zip")
	zip.open(path); zip.start_file(".godot/global_script_class_cache.cfg"); zip.write_file(mine.encode_to_text().to_utf8_buffer()); zip.close_file(); zip.close()
	ProjectSettings.load_resource_pack(path, true)
