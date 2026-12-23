# The first three steps

Every remaster starts with the same three steps, in this order, each ending at a gate that passes or fails: prove
the data, a blockout of plain shapes, then the first real asset. Read this after `kit/START-HERE.md` has made the
pack and before you make anything in it. Commands are run from the engine folder; a path that does not start with
`kit/`, `player/` or `packs/` is inside the pack folder, `packs/<name>/`. The order exists so that the project can
fail cheaply: if the game's state cannot be read reliably, or the controls lag, no model will save it, and you want
to know before a day has gone into art.

Write a short plan for each step before starting it and show the owner the gate in one sentence. Report the
result as pass or fail, with "checked" and "not checked" as two lists.

## Step 1: prove the data

**No art, model, shader or sound is made until this passes.** The question is only: can the game's memory tell
you, on every frame, what is on screen?

1. **Choose a section** with the owner: the start of the first stage, three or four screens of play, with the
   player, one common enemy, and one of whatever makes the game distinctive (a transformation, a special move).
2. **Start from the pack.** `kit/tools/new_pack.py` made `pack.json`, with the game's name and the accepted
   ROM's SHA-1, and `facts.gd`, whose `snapshot` says nothing yet. Captures come from the shared tool,
   `kit/core/target/release/rom capture <rom> <script> <out-dir>`. First test: the pack refuses a ROM that is
   not the one it was made for (try another game's ROM if the owner has one; never make a changed copy of this
   one, and say so if it was not tried), and two captures of the same script give identical `ram.bin` files.
3. **Gather input scripts** (format in `kit/README.md`) in `scripts/`: one that boots to the start of play;
   three different runs of the section that differ in timing, with one that includes a death; and short
   single-purpose scripts (stand still, walk each way, jump, fire, the special move). Start from the recording
   made in START-HERE and from later recordings of the owner playing, trimmed; write the single-purpose ones
   yourself by trying inputs with no window. Confirm each by looking at stills from
   `kit/core/target/release/rom stills <rom> <script> <out-dir> <frame>...`.
4. **Find each fact** with `rom capture` and `kit/tools/find_address.py`, confirm it, and record it in
   `docs/memory-map.md` with its evidence. Begin with the draft that `kit/tools/discover.py` wrote in
   START-HERE: every line of it is a candidate to confirm, not a fact. The method is in
   `03-finding-the-games-facts.md`. Then write it into `facts.gd`. The first snapshot needs:
   whether the game is in normal play (not title, demo, pause, between stages), the stage, the scroll, the player's
   position, facing and state, each enemy's kind and position, the shots, and the song being asked for.
5. **Write a test for each way the snapshot could lie**, then make them pass:
   - title screen, demo or pause is not reported as normal play;
   - a dead or respawning player is reported as such, not at a stale position;
   - an empty object slot still holding old data is not reported as an enemy;
   - the position in the level keeps rising when the scroll passes a 256-pixel boundary.
6. **Check the snapshot against the picture.** For every sampled frame of all three runs, the player's and
   enemy's positions from the snapshot must sit at one constant offset from their sprites in the sprite table.
   Make this an automated test (capture row N is still N+1; see "Frame numbers" in guide 03). Then put the
   addresses in `docs/marks.json` and run the pack in a window with `--marks <full path>/docs/marks.json --script
   <full path> --shots <dir> --every 30`: a named box is drawn where memory says. Look at the stills yourself.
7. **Capture the section's background** with `kit/tools/stage_map.py` and confirm the three runs agree.

**Gate.** Pass: across three different recorded runs, player position, state, scroll, background layout and
the chosen enemy's kind and position match what is on screen in every sampled frame, and the stage's song
request is identified. Fail: stop and tell the owner. The alternatives to discuss are deriving positions from
the sprite table alone, or another emulator core. Report anything not proven (in the project this kit came
from: "vertical scroll left out, the section never scrolls vertically"; "one object undrawn in one slowdown
frame").

## Step 2: blockout

Plain shapes that move exactly in step with the original, in a window the owner can play. Still no art.

1. **The app already exists.** The pack folder is a Godot project whose main script (`main.gd`) extends
   `Prototype` (`kit/godot/prototype.gd`), which extends `Runner`; the game itself comes from the player, so
   nothing is built. Run it with
   `godot --path packs/<name> -- --rom "$(cat packs/<name>/rom-path.local)" --work "$(python3 kit/tools/workdir.py)"`; add
   `--headless` before `--path` for no window. First test: a scripted run (`--script <full path>`) ends on the
   same hash twice, and on the hash `rom capture` prints for the same script if `pack.json` says
   `"uses_cart_ram": true` (that tool always counts cartridge RAM). Paths given to the app must be full paths.
   Then record what each script ends on, for every later check to be held to:
   `python3 packs/<name>/tools/check_replays.py --record walk run-a run-b` (names in `scripts/`, without `.txt`). A script that needs
   options must first have a line in `scripts/expected.txt`: `boss | --set 2e=03@400 | | |`.
2. **Draw boxes from the snapshot, over the blocks.** The prototype's blocks come from the picture, so they
   prove nothing about your data. Override `_draw(state, steps)`, call `super._draw(state, steps)`, then place
   one bright box for the player, each enemy and each shot from the snapshot alone. First count the sprites that
   make the thing up and measure them in a capture: a small hero may still be eight sprites, 16 by 32. Then return
   from `_own_shapes()` a list with one four-number list `[x, y, width, height]` (picture pixels) for each, so
   those sprites get no block. `_own_shapes()` takes nothing: read the runner's `previous`, the snapshot of the
   frame the picture shows, not `current` or the `state` being drawn, which is a frame newer; a rectangle from
   the newer one misses the sprite whenever it moves. No engine
   physics, no smoothing between frames (smoothing adds delay). "The first box, whole" below is a complete `main.gd`.
3. **Fix the scale once.** In the prototype's view, under its `level` node (add your own nodes there; it is
   stretched by `WIDE` so the view is the same shape as the original picture), one picture pixel is one unit, x is
   `screen_x - 128` and y is `120 - screen_y`, where screen x is the level x less the scroll. Put the conversion in
   one function and use it everywhere; `Prototype.block(rect, front, depth)` takes a `Rect2` in picture pixels and gives
   the `Transform3D` for a `BoxMesh` of size 1 whose front face is seen exactly on that rectangle; `front` is how
   far forward the face stands and `depth` how thick the box is. For where the sprite blocks stand, pass
   `SPRITE_FRONT + SPRITE_DEPTH` and `SPRITE_DEPTH`. The play area stays 4:3 at any window size.
4. **The fallback is the prototype.** Anything the snapshot has not identified stays as the game's pixel art stood
   out in 3D (or a plain block: F3, or `--blocks`), and F1 shows the original picture. Put `complete` in the
   snapshot (false on a frame the game did not finish); the runner then keeps the previous one.
5. **What a main script may override** (all in `kit/godot/runner.gd`, but `_own_shapes` and `_tile_blocks`, which are in
   `prototype.gd`; `Prototype` already fills the first six, and a
   pack has no `_new_game()`: the runner makes the game): `_build_view()` and `_layout_view(size, area)` make and
   size the view; `_in_stage()` and `_in_section()` say where the view can be shown; `_cut_outs(before, now)` says
   which original sprites to leave out; `_draw(state, steps)` draws a snapshot; `_own_shapes()` and `_tile_blocks()`
   (which blocks to leave out); `_complete(state)` and `_paused(state)`; `_changed_tiles()` (guide 08);
   `_song_request`, `_sound_requests`, `_music_silent` and `_quiet` (guide 09); `_cheats()` (guide 04);
   `_view_button()` and `_controllers()`.
6. **Checks to run:**
   - switching views constantly does not change the game: `--script <file> --toggle 7` ends on the same hash;
   - stills of the original, the new view and the overlay at the same frames, from all three runs
     (`--shots <dir> --every N`, with `--overlay` and `--original`), with the boxes on the sprites throughout;
   - real-time speed: `--script <file> --realtime` prints seconds taken, seconds expected and sound gaps.
     Pass within 0.05 s of the expected time, 0 sound gaps, 0 dropped; rerun once on a busy machine before
     blaming a change;
   - the window resized and very wide; the app left and come back to (it pauses with its menu up, and must
     not fast-forward when resumed).
7. **Input-lag check.** Two parts, and say plainly which you did.
   - *Counted by you.* In a capture of a script that stands still and then presses a direction, find the frame
     the button is sent, the first frame the player's position changes in memory, and the first frame the
     sprite table changes. Then confirm your view shows a snapshot no later than the original picture shows
     it. The kit has no tool for this yet; write a small script over the capture (`kit/tools/mem.py` loads
     it). In the project this kit came from, the new view turned out to show each state one frame *earlier*
     than the original picture, because sprites are drawn a frame behind memory.
   - *Judged by the owner.* Counting frames inside the app does not measure the delay from button to screen;
     that needs a camera or a side-by-side comparison. Ask the owner to play it and, if they have another
     emulator they trust, compare the feel. The limit to hold to: no more than one frame (about 17 ms) worse.

**Gate.** Pass: all three runs end on their recorded hashes with views switched throughout; speed and sound are
clean; the boxes sit on the sprites in the overlay stills; the owner has played it and says the controls feel right.
Fail on lag: fix it before any art; do not add buffering to hide it.

### The first box, whole

This is all of `main.gd` for one box on the hero. It needs `player` (level `x`, `y`) and `scroll` from `facts.gd`; the
two sizes are made up, so measure yours. Press F3 in play to see the plain blocks, where a missed sprite is easiest to spot.

```gdscript
extends Prototype
const SIZE = Vector2(16, 24)  # the hero's sprites together, in picture pixels
const CORNER = Vector2(-4, 0) # from the position in memory to their top-left corner
var hero: MeshInstance3D

func _build_view():
	super._build_view()
	hero = MeshInstance3D.new(); hero.mesh = BoxMesh.new(); level.add_child(hero)
	var paint = StandardMaterial3D.new(); paint.albedo_color = Color.ORANGE; hero.material_override = paint

# Where the hero is on the picture, in any snapshot. The only place this is worked out.
func _hero_rect(s: Dictionary) -> Rect2: return Rect2(Vector2(s.player.x - s.scroll, s.player.y) + CORNER, SIZE)

func _draw(state: Dictionary, steps: int):
	super._draw(state, steps)
	hero.visible = state.has("player")
	if hero.visible: hero.transform = block(_hero_rect(state), SPRITE_FRONT + SPRITE_DEPTH, SPRITE_DEPTH)

func _own_shapes() -> Array:
	if not previous.has("player"): return []
	var r = _hero_rect(previous).grow(1)
	return [[r.position.x, r.position.y, r.size.x, r.size.y]]
```

A strip of the original sprite showing beside the box means `SIZE` or `CORNER` is off, or the sprite is a different size in that
pose: measure it again on that frame. This goes for every model that later takes the box's place.

## Step 3: the first real asset

One thing, taken all the way: the player's sprite, unless the owner chose otherwise.

1. Read the look book, then follow `05-making-a-model.md` and `06-animating-from-game-state.md`.
2. Show the owner a comparison (the model beside the original sprite, and the look-book reference) before it goes
   into the game, as lettered options if there is a choice. See `10-working-with-the-owner.md`.
3. Put it in, return its rectangle from `_own_shapes()` so its sprites get no block, and leave everything else
   as it is.

**Gate.** Pass: every recorded run still ends on its recorded hash; the model covers the sprite's outline
closely enough in the overlay that hits look fair; its position never comes from anything but the game; the
owner approved the look from the comparison and has played it. After that, work proceeds one asset at a time
by the same loop: read, make, compare, approve, put in, prove nothing changed
(`04-proving-nothing-changed.md`).

## Traps

- **Art before the gate.** A model made in step 1 gets built on addresses that later prove wrong. Refuse
  politely if asked, and say what the gate is and how far off it is.
- **A snapshot that is right when sampled by eye and wrong on frame 4,000.** The gate says every sampled frame
  of three runs, automated. One run that looks right is not a pass.
- **Half-updated frames.** When the game runs out of time, memory is half updated for a frame. Have the
  snapshot say whether the frame is complete and hold the last complete one.
- **Sprites lag memory by a frame.** Compare a snapshot with the sprite table of the *next* frame, or the
  constant offset will not be constant.
- **One byte of a two-byte position.** Things reappear at the opposite edge of the screen. Read both.
- **Reporting the lag check as done when only frames were counted.** Say "counted in memory; button-to-screen
  delay not measured" unless it was.
- **A scripted run that never ends.** A parse error in a script can make the engine sit forever. Before
  any scripted run, `godot --headless --path packs/<name> --quit-after 2` must print no line with ERROR (the run itself
  prints only that it wants a ROM); and
  never start a run without a way to stop it.
- **A capture script that clears its output folder.** In the project this kit came from, one wiped every
  capture; it now refuses to run without a name. Write to a named sub-folder of the working folder
  (`kit/tools/workdir.py` prints it).
