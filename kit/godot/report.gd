# Rememulator. Copyright (C) 2026 Andrew Fort. GPL-3.0-or-later, with added terms: see COPYRIGHT.md.
extends RefCounted
## What someone testing a build sends back when something looks wrong: which build, which machine and graphics
## card, and the errors Godot reported. The runner makes one on F9. It names no file or folder of the user's.
const KEPT = 16 # different errors listed; the rest are only counted
const WARNINGS = 4 # warnings are rarely the fault: a few are listed, after the errors

## Keeps the errors Godot reports, so a report can list them. Godot may call it from any thread.
class Catcher extends Logger:
	var lock = Mutex.new()
	var seen = {} # text -> how many times
	var order = PackedStringArray()
	var mild = PackedStringArray()
	var more = 0
	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array):
		var kind = ["error", "warning", "script error", "shader error"][clampi(error_type, 0, 3)]
		var text = "%s: %s (%s:%d %s)" % [kind, code if rationale.is_empty() else rationale, file.get_file(), line, function]
		lock.lock()
		if seen.has(text): seen[text] += 1
		elif error_type == 1 and mild.size() < WARNINGS: seen[text] = 1; mild.append(text)
		elif error_type != 1 and order.size() < KEPT: seen[text] = 1; order.append(text)
		else: more += 1
		lock.unlock()
	func lines() -> PackedStringArray:
		var out = PackedStringArray()
		lock.lock()
		for t in order + mild: out.append(t if seen[t] == 1 else "%s  [%d times]" % [t, seen[t]])
		if more > 0: out.append("and %d more of other kinds" % more)
		lock.unlock()
		return out

static var catcher: Catcher

## Start keeping errors. Safe to call more than once; the first call counts.
static func install():
	if catcher != null: return
	catcher = Catcher.new(); OS.add_logger(catcher)

## One line naming the build: the app, its version, what it was packaged from, and the player number packs check.
static func label() -> String:
	var version = str(ProjectSettings.get_setting("application/config/version", ""))
	var build = FileAccess.get_file_as_string("res://build.txt").strip_edges() if FileAccess.file_exists("res://build.txt") else "run from its folder"
	return "%s %s (%s), player %d" % [ProjectSettings.get_setting("application/config/name", "?"), version, build, PackGame.PLAYER]

## The pack being played and its version, "" with none.
static func pack_label() -> String:
	var pack = PackGame.manifest if PackGame.active() else {}
	return "" if pack.is_empty() else ("%s %s" % [pack.get("name", "?"), pack.get("version", "(no version)")])

## The whole report. `state` is the runner's own lines (frame, view, sound).
static func text(state: PackedStringArray = PackedStringArray()) -> String:
	var out = PackedStringArray([label()])
	if pack_label() != "": out.append("Pack: " + pack_label())
	out.append("Godot %s" % Engine.get_version_info().string)
	out.append("System: %s %s, %s, %d GB" % [OS.get_name(), OS.get_version(), OS.get_processor_name(), roundi(OS.get_memory_info().get("physical", 0) / 1073741824.0)])
	out.append("Graphics card: %s (%s)" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_vendor()])
	out.append("Graphics driver: %s; %s %s, %s" % [" ".join(OS.get_video_adapter_driver_info()), RenderingServer.get_current_rendering_driver_name(), RenderingServer.get_video_adapter_api_version(), RenderingServer.get_current_rendering_method()])
	var w = DisplayServer.window_get_size()
	out.append("Window %d x %d, %d pictures a second" % [w.x, w.y, roundi(Engine.get_frames_per_second())])
	out.append_array(state)
	var errors = catcher.lines() if catcher != null else PackedStringArray(["(errors were not being kept)"])
	out.append("Errors and warnings: none" if errors.is_empty() else "Errors and warnings:")
	for e in errors: out.append("  " + e)
	return nameless("\n".join(out) + "\n")

## Takes out of a report the folders that carry the user's name.
static func nameless(text: String) -> String:
	for v in [[OS.get_user_data_dir(), "<app folder>"], [OS.get_environment("USERPROFILE"), "<home>"], [OS.get_environment("HOME"), "<home>"]]:
		if v[0].length() > 3: text = text.replacen(v[0].replace("\\", "/"), v[1]).replacen(v[0].replace("/", "\\"), v[1])
	return text
