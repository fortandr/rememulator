# Effects

Read this before you draw anything that is not a model or scenery: shots, explosions, trails, pickup glows,
hit flashes, damage marks, smoke. It tells you how large an effect may be, what an effect may add that the
original could not show, how to make one that repeats exactly in stills and replays, the Godot traps this kit's
first project fell into, and how to check the result. Models are in `05-making-a-model.md`; how things move is in
`06-animating-from-game-state.md`. Read the owner's look book (`lookbook/README.md`) first: the look is theirs.

## 1. The game decides what happens; the effect only shows it

- Start, place and end every effect from the game's state: the frame a shot appears in the snapshot, the frame
  an object's kind turns into the game's explosion, the frame a hit flag is set. Never start one from a guess
  such as "the shot should have arrived by now", because the game can slow down or cancel the event.
- Before you draw an event, list every time it happens in a capture: frame, slot, position, what the object was
  before, how many frames it lasts. The kit has no tool for this yet; write a small script over a capture using
  `kit/tools/mem.py` and your memory map. The list tells you how long the effect may last and where it starts.
- An effect never writes to the game and never changes what hits what. If the replay hash moves, you broke this.

## 2. Keep the effect inside the original sprite's size

The game tests hits against a box about the size of the sprite it drew. The player judges "that touched me" and
"that missed" by what is on screen. So the part of your effect that reads as the solid thing must fill the
sprite's box and no more.

1. Measure the sprite: `rom stills <rom> <script> <out-dir> <frame>...` writes the sprites alone for each frame.
   Write down its width and height in NES pixels at its largest frame.
2. Convert to your world units with the one conversion function your view uses (see Traps), and write the
   allowed size beside the effect's code.
3. Things that do not read as the body may go outside the box: a trail behind the direction of travel, smoke
   that has been left behind, light cast on scenery, sparks after an impact. Nothing may lead ahead of the body.
4. Check it in a still with the original sprite laid over the effect at the same frame.

In the project this kit came from, a fire weapon was first drawn far larger than its sprite. The flames would
have swept past enemies without hurting them, which looks like a broken game. It was redrawn as a shell the size
of the sprite with the fire, smoke and glowing gas streaming out behind it.

## 3. Show what the hardware could not, and keep the cues the original gave

The NES drew flat sprites, a few to a line, upright or mirrored. Some of what you see in the original is a limit
of the machine, and some is information the player relies on. Tell them apart before you change anything.

- **What the game implies but could not draw.** Ask the owner what the thing is meant to be, and look at what
  its motion suggests. One game drew an enemy that circles a platform always upright, because the hardware could
  not turn a sprite; the owner's ruling was that it should turn to face the surface it travels round. Its
  position still came from the game every frame; only the turn was added.
- **What the game does that looks wrong in 3D.** One game flies certain shots straight through solid blocks and
  simply draws the shot over the wall. In 3D the shot would vanish inside the block, and the player would lose
  sight of something that can still hit. The owner wanted the cue kept. What stayed, after several tries, was a
  burned hole with sparks and smoke on the face where the shot goes in and comes out, and a dim line of heat
  showing through the block where the shot is. Find such cases by counting, in a capture, the frames on which
  a shot's position is inside a solid tile.
- **Rule:** you may add to what the player is told (a turn, a trail, a glow that warns before an attack). You may
  not take away or delay anything the original told them: where a shot is, when an enemy is about to fire, that
  a hit landed. If the original flashes on a hit, your effect shows the hit on the same frame.
- Write each ruling the owner gives into the look book's README, so the next session does not ask again.

## 4. Step by game frames, with seeded randomness

An effect that runs on the wall clock or on unseeded random numbers gives a different still every time, so
nobody can compare two versions or reproduce a fault.

- Give every effect an `advance(steps)` function. The view calls it once per drawn frame with the number of game
  frames that passed (`_draw(state, steps)` in `kit/godot/runner.gd` hands you `steps`). Age, position and fading
  are all computed from the sum of steps. Do not use `_process(delta)`, timers, tweens, `AnimationPlayer` on its
  own clock, or `TIME` in a shader. Pass age or a step count to shaders as a uniform.
- When `_paused(state)` is true, call `advance(0)`: the runner still reports steps while the game shows its own
  pause. Everything freezes where it is, as the original does.
- Seed each effect's `RandomNumberGenerator` from something the game gives: the event's number in the run, the
  object's slot, or the game's step count (`rng.seed = number * 7919 + 5`). For something that flickers, reseed
  from the step count divided by a few frames, so the same step always draws the same shape.
- Build shared shapes (debris pieces, noise textures) once, with a fixed seed, and share them between instances.
- Keep a fixed pool of effect nodes and reuse them; do not create and free nodes during play. When a pool slot is
  reused, clear all of its state. One game reuses shot slots, and a slot's leftover "inside a wall" flag
  fired a false exit burst at the muzzle of the next shot.

## 5. Comps before a look goes in

Do not put a new look, or a change of color or size, straight into the game. Make two to four versions, take a
still of each at the same frame, and lay them out with the original and the relevant look-book item:

```
python3 kit/tools/approval_page.py stills <out.html> Original=<png> A=<png> B=<png> C=<png>
```

Say in one line each what differs. The owner picks by letter, often a blend ("B, with the trail from C"). Build
only what was picked. `10-working-with-the-owner.md` has the full method.

## 6. How to check an effect

1. **It parses.** `godot --headless --path <game folder> --quit-after 2` must print no error. Do this first, every
   time (see Traps).
2. **Stills at chosen frames beside the original.** Run the replay in a window with the runner's options
   `--script <file> --shots <dir> --every <n> --from <frame> --size <w>x<h>` (full paths), pick the frames that
   show the start, the peak and the end, and take the same frames from the original with `rom stills`. Look at
   them yourself, then put them on an approval page.
3. **Run it twice.** The same frame from two runs must be the same picture. If not, something is on the wall
   clock or unseeded.
4. **The replay hash is unchanged**, and so is the changed-tiles count, on every recorded script
   (`04-proving-nothing-changed.md`).
5. **No shader errors in a windowed run.** Search the run's output for `ERROR` and `SHADER`. A headless run cannot
   tell you this.
6. **Sound still keeps up.** A real-time run (`--realtime` with the script) prints `sound gaps`; it must be 0. Run
   it twice after a shader change, because the first run compiles the shader and may show one gap.

## Done when

- The body of the effect fits the sprite's box in a still with the original laid over it.
- Two runs of the same replay give identical stills at the chosen frames, and a paused frame does not move.
- Every recorded replay keeps its hash and its changed-tiles count.
- A windowed run prints no shader or script errors, and a real-time run has 0 sound gaps.
- The owner picked the look from comps, and has seen stills of the result beside the original.
- Your note lists "checked" and "not checked" separately. "Not seen in motion" is the usual honest entry: stills
  do not show whether an effect moves well, so ask the owner to play that moment.

## Traps

Godot, each as trap then fix:

- **A GDScript parse error makes a scripted run hang forever.** Run the headless `--quit-after 2` check before
  every scripted run. macOS has no `timeout` command to rescue you.
- **A `#` comment on a one-line `if cond: a; b` swallows the statements after it.** Put comments on their own
  line, or do not write one-line `if` with several statements.
- **Top-level effect nodes are culled when the camera looks away from their origin.** Particles you place by
  hand in a `MultiMesh`, or a card that is moved in code, keep a bounding box at the node's origin. Give such
  nodes a very large `custom_aabb`.
- **A headless run does not compile shaders.** A shader error shows only in a window. One shader used `half` as
  a variable name, which is a reserved word in Godot's shader language; every headless check passed.
- **Creating a noise texture for each part of an effect caused sound gaps.** Make one and share it.
- **A mark laid flat on a surface was hidden** by scenery trim that stood out further than the mark. Find what is
  in front of the surface before you choose a depth, and check from the game's camera, not a free one.
- **The original sprite showed behind the new effect** because the area cut out of the sprite layer was the
  sprite's box and the game draws that shot a little outside it. Widen the rectangle (`_own_shapes`, or
  `_cut_outs` if your game overrides it) for that kind of object and check a still.
- **Sizes drift when every file converts pixels its own way.** NES pixels are not square in world units. Keep one
  function that turns game x, y into a position and use it everywhere.

Method:

- **An effect on the event the original only implies.** One game sets off many blasts on a beaten boss; drawing
  debris for each one buried the scene. The owner cut the debris and kept the blasts. More is not better: when
  one event repeats quickly, make each instance small.
- **Wreckage left lying about** was turned down: nothing in the original stays, and it hid what the player
  stands on. Pieces burn up in the air.
- **A mark on the wrong face.** A burn was first drawn on the front of a block the shot never touches. Put a mark
  where the event happens in the game's own geometry, even if it is only in view from some angles.
- **Stating that a still "looks right" when the run stalled.** If the windowed run could not be made, write "not
  viewed" in your note. Do not describe a picture you have not looked at.
