# Rememulator. Copyright (C) 2026 Andrew Fort. GPL-3.0-or-later, with added terms: see COPYRIGHT.md.
class_name Prototype extends Runner
## Shows any game as plain untextured shapes, before anything is known about it: one block for each background
## tile and one for each sprite, placed where the game draws them and moving as it plays. F1 switches between
## this and the original picture; F2 lays the original over it at half strength.
##
## It is worked out from the picture alone (see the bridge's `shapes()`), so it needs no knowledge of the game.
## A game's own main script extends this one and takes things over a kind at a time: return the rectangles it
## draws itself from `_own_shapes()`, and everything else stays as blocks.
const FOV = 30.0
const TILE_DEPTH = 24.0   # how far a full tile stands out from the far layer, in picture pixels
const SPRITE_DEPTH = 6.0
const SPRITE_FRONT = 30.0 # sprites stand in front of the tiles
## The console's pixels are wider than tall: the original picture is shown 4:3, so 256 across fill what 320
## square ones would. Everything placed in picture pixels goes under `level`, which is stretched to match.
const WIDE = (4.0 / 3.0) / (256.0 / 240.0)

var stage: Node3D
var level: Node3D
var camera: Camera3D
var tiles: MultiMeshInstance3D
var things: MultiMeshInstance3D
var sky: Environment # its background is the color the game draws behind everything

## The view it opens in: the game's own pixel art stood out in 3D (F3, or --blocks, for the plain blocks). The picture is drawn on a stack of
## thin sheets, one behind another; each pixel is drawn on as many sheets as its tile stands out (everything the same, but for a far layer of one
## sheet and a status bar, which is flat), so it reads as a
## solid shape in the game's own colors. It costs two textures a frame however much is on screen.
const SLICES = 26        # sheets for the background, one picture pixel apart
const SPRITE_SLICES = 6
const PIXEL_SHADER = """shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D picture : filter_nearest, repeat_disable, source_color;
uniform sampler2D heights : filter_nearest, repeat_disable;
uniform float layer;   // 0 at the back to 1 at the front
uniform float step_size;
uniform bool sprite;
void fragment() {
	vec4 c = texture(picture, UV);
	float h = sprite ? 1.0 : texture(heights, UV).r;
	// 254 of 255 marks a status bar: on the front sheet alone, so it has no sides and stays easy to read.
	bool bar = !sprite && abs(h * 255.0 - 254.0) < 0.5;
	if (sprite ? c.a < 0.5 : (bar ? layer < 0.999 : layer > h + 0.001)) discard;
	// The sheet nearest the camera shows the art as it is; those behind it are the darker sides.
	ALBEDO = c.rgb * (bar || layer + step_size > h + 0.001 ? 1.0 : 0.55);
}"""
var pixel_view = false
var layers = false # F4 or --layers: experimental guessing of what is scenery
var pixels: Node3D
var pixel_textures: Array[ImageTexture] = [] # background picture, heights, sprites
var pixel_materials: Array[ShaderMaterial] = []

## Places in memory to watch, drawn as bright boxes with their names: a list of dictionaries read from the file
## named by --marks (written by kit/tools/discover.py, or by hand). See mark_rect() for what each may hold.
var marks: Array = []
var mark_nodes: Array = []

## For a game to override: a list of [x, y, width, height] lists, in picture pixels, for what it draws itself.
## Sprites whose top-left corner is inside one get no block. Take them from the runner's `previous`, the snapshot of
## the frame the picture shows; `current` is a frame newer and misses a sprite that is moving.
func _own_shapes() -> Array: return []

## For a game to override: false once it draws the background itself, so that no tile gets a block.
func _tile_blocks() -> bool: return true

func _build_view():
	stage = Node3D.new(); add_child(stage)
	level = Node3D.new(); level.scale = Vector3(WIDE, 1, 1); stage.add_child(level)
	camera = Camera3D.new(); camera.fov = FOV; camera.keep_aspect = Camera3D.KEEP_HEIGHT; stage.add_child(camera)
	var sun = DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-35, -30, 0); sun.shadow_enabled = true; sun.light_energy = 0.8; stage.add_child(sun)
	var env = Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.05, 0.05, 0.06)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color.WHITE; env.ambient_light_energy = 0.3
	sky = env
	var world = WorldEnvironment.new(); world.environment = env; stage.add_child(world)
	tiles = _blocks(33 * 31); things = _blocks(64)
	pixels = Node3D.new(); pixels.visible = false; level.add_child(pixels)
	var shader = Shader.new(); shader.code = PIXEL_SHADER
	for f in [Image.FORMAT_RGBA8, Image.FORMAT_L8, Image.FORMAT_RGBA8]: pixel_textures.append(ImageTexture.create_from_image(Image.create_empty(256, 240, false, f)))
	for i in SLICES + SPRITE_SLICES:
		var sprite = i >= SLICES; var n = i - SLICES + 1 if sprite else i + 1
		var z = SPRITE_FRONT + n * SPRITE_DEPTH / SPRITE_SLICES if sprite else float(n)
		var m = ShaderMaterial.new(); m.shader = shader; m.set_shader_parameter("sprite", sprite)
		m.set_shader_parameter("picture", pixel_textures[2 if sprite else 0]); m.set_shader_parameter("heights", pixel_textures[1])
		m.set_shader_parameter("layer", float(n) / (SPRITE_SLICES if sprite else SLICES)); m.set_shader_parameter("step_size", 1.0 / (SPRITE_SLICES if sprite else SLICES))
		var sheet = MeshInstance3D.new(); sheet.mesh = QuadMesh.new(); sheet.material_override = m
		# Every sheet of a stack is the size that puts the stack's front sheet exactly on the picture; those behind
		# it then look smaller, as the far end of a solid thing does, which is what shows its sides.
		var b = block(Rect2(0, 0, 256, 240), SPRITE_FRONT + SPRITE_DEPTH if sprite else float(SLICES), 1.0); sheet.transform = Transform3D(b.basis, Vector3(b.origin.x, b.origin.y, z))
		pixels.add_child(sheet); pixel_materials.append(m)

func _configure():
	layers = args.has("layers")
	pixel_view = not args.has("blocks") # pixel art is the view it opens in; --blocks or F3 for plain blocks
	if not args.has("marks"): return
	var read = JSON.parse_string(FileAccess.get_file_as_string(args.marks))
	if not read is Array: push_error("--marks: %s is not a list of marks" % args.marks); return
	marks = read
	for m in marks:
		var node = Node3D.new(); var box = MeshInstance3D.new(); box.mesh = BoxMesh.new(); node.add_child(box)
		var mat = StandardMaterial3D.new(); mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(1, 0.1, 0.9, 0.55); mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; box.mesh.material = mat
		# The name sits above the box at a fixed size, whatever size the box is.
		var label = Label3D.new(); label.text = str(m.get("name", "")); label.pixel_size = 0.2; label.font_size = 32; label.outline_size = 8
		label.no_depth_test = true; label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM; node.add_child(label)
		level.add_child(node); mark_nodes.append(node)

## Where a mark is on the picture, in pixels from its top-left corner. A mark holds:
##   x, y            addresses (a number, or text such as "0x03AD") of the low bytes of its position
##   x_high, y_high  addresses of the high bytes, if the position is wider than a byte
##   scroll          [low, high] addresses of how far the level has scrolled across, taken off x, if x is a place
##                   in the level and not on the screen
##   dx, dy          added afterwards (the thing is drawn this far from what memory says)
##   w, h            the box's size, 16 by 16 if not given
static func mark_rect(m: Dictionary, peek: Callable) -> Rect2:
	var at = func(key): return (int(str(m[key]).hex_to_int()) if str(m[key]).begins_with("0x") else int(m[key])) if m.has(key) else -1
	var value = func(low, high): return (peek.call(low) if low >= 0 else 0) + (256 * peek.call(high) if high >= 0 else 0)
	var x = value.call(at.call("x"), at.call("x_high")); var y = value.call(at.call("y"), at.call("y_high"))
	if m.has("scroll"):
		var s = m.scroll; var low = int(str(s[0]).hex_to_int()) if str(s[0]).begins_with("0x") else int(s[0])
		var high = -1 if s.size() < 2 else (int(str(s[1]).hex_to_int()) if str(s[1]).begins_with("0x") else int(s[1]))
		x -= value.call(low, high)
	return Rect2(x + int(m.get("dx", 0)), y + int(m.get("dy", 0)), int(m.get("w", 16)), int(m.get("h", 16)))

func _blocks(most: int) -> MultiMeshInstance3D:
	var mm = MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true
	mm.mesh = BoxMesh.new(); mm.instance_count = most; mm.visible_instance_count = 0
	var mat = StandardMaterial3D.new(); mat.vertex_color_use_as_albedo = true; mat.roughness = 0.8; mm.mesh.material = mat
	var node = MultiMeshInstance3D.new(); node.multimesh = mm; level.add_child(node)
	return node

func _layout_view(_size: Vector2, _area: Rect2):
	# The original picture fills the window's height, so the same 240 lines must fill the camera's.
	camera.position = Vector3(0, 0, 120.0 / tan(deg_to_rad(FOV / 2.0)))

## Any game may be played here, so SELECT is the game's (F1, or the right shoulder button, switches views) and a second
## pad is player two.
func _controllers() -> int: return 2
func _in_stage() -> bool: return not current.is_empty() or running
func _in_section() -> bool: return _in_stage()
## Every original sprite is left out of the picture laid over the view: the blocks stand for them.
func _cut_outs(_before: Dictionary, _now: Dictionary) -> PackedInt32Array: return PackedInt32Array([-64, -64, 400, 400])

func _unhandled_key_input(e):
	if e.pressed and not e.echo and e.keycode == KEY_F3: pixel_view = not pixel_view
	# Experimental: guess which tiles are scenery and set them back. Wrong somewhere in most games.
	if e.pressed and not e.echo and e.keycode == KEY_F4: layers = not layers
	super._unhandled_key_input(e)

func _draw_pixels(s: PackedInt32Array, own: Array):
	pixel_textures[0].update(Image.create_from_data(256, 240, false, Image.FORMAT_RGBA8, game.background_picture()))
	# The depths come from the picture alone: see Diorama in the kit's core.
	game.set_layers(layers)
	pixel_textures[1].update(Image.create_from_data(256, 240, false, Image.FORMAT_L8, game.heights()) if _tile_blocks() else Image.create_empty(256, 240, false, Image.FORMAT_L8))
	var skip = PackedInt32Array(); for r in own: skip.append_array(PackedInt32Array([r[0], r[1], r[2], r[3]]))
	pixel_textures[2].update(Image.create_from_data(256, 240, false, Image.FORMAT_RGBA8, game.sprite_layer(skip)))

## Where a block goes for a rectangle of the picture (x right from the left edge, y down from the top) whose
## front face stands `front` units toward the camera. The camera enlarges what is nearer, so the block is made
## smaller and moved toward the middle by the same amount: its front face is then seen exactly on the rectangle.
static func block(r: Rect2, front: float, depth: float) -> Transform3D:
	var d = 120.0 / tan(deg_to_rad(FOV / 2.0)); var k = (d - front) / d
	var c = r.get_center()
	return Transform3D(Basis.from_scale(Vector3(r.size.x * k, r.size.y * k, depth)), Vector3((c.x - 128.0) * k, (120.0 - c.y) * k, front - depth / 2.0))

func _draw(_state: Dictionary, _steps: int):
	if args.has("toggle-pixels") and frame % int(args["toggle-pixels"]) == 0: pixel_view = not pixel_view # tests only
	var s: PackedInt32Array = game.shapes()
	var own = _own_shapes()
	var count = [0, 0]
	for i in range(0, s.size(), 10):
		var kind = s[i]; var x = s[i + 1]; var y = s[i + 2]; var w = s[i + 3]; var h = s[i + 4]
		var color = Color8(s[i + 5], s[i + 6], s[i + 7])
		if kind == 2: sky.background_color = color; continue
		if pixel_view: continue
		var depth: float; var front: float
		if kind == 0 and not _tile_blocks(): continue
		if kind == 0:
			depth = 1.0 if s[i + 9] == 0 else 2.0 + TILE_DEPTH * s[i + 8] / 255.0
			front = depth
		else:
			if own.any(func(r): return x >= r[0] and x < r[0] + r[2] and y >= r[1] and y < r[1] + r[3]): continue
			depth = SPRITE_DEPTH; front = SPRITE_FRONT + SPRITE_DEPTH
		var mm: MultiMesh = (tiles if kind == 0 else things).multimesh
		if count[kind] >= mm.instance_count: continue
		mm.set_instance_transform(count[kind], block(Rect2(x, y, w, h), front, depth))
		mm.set_instance_color(count[kind], color)
		count[kind] += 1
	tiles.multimesh.visible_instance_count = count[0]; things.multimesh.visible_instance_count = count[1]
	tiles.visible = not pixel_view; things.visible = not pixel_view; pixels.visible = pixel_view
	if pixel_view: _draw_pixels(s, own)
	for i in marks.size():
		var r = mark_rect(marks[i], func(a): return game.peek(a))
		mark_nodes[i].get_child(0).scale = Vector3(r.size.x, r.size.y, 2.0); mark_nodes[i].get_child(1).position = Vector3(0, r.size.y / 2.0 + 1.0, 1.0)
		var b = block(r, SPRITE_FRONT + SPRITE_DEPTH + 2.0, 2.0); mark_nodes[i].position = Vector3(b.origin.x, b.origin.y, SPRITE_FRONT + SPRITE_DEPTH + 2.0)
