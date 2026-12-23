# Animating from game state

Read this when a model is approved (`05-making-a-model.md`) and you are about to put it in the game and make it
move. The game decides everything that happens; your code only decides how it looks. Every rule here exists so
that the new picture never disagrees with the game underneath it and a recorded run always looks the same.

## 1. Position always comes from the game

Each step, place the model's root where memory says the object is, converted from pixels with the project's one
scale. Nothing you add may move it: no easing of position, no lag, no physics of your own. A model that trails
the game by two pixels gets hit by shots that appear to miss.

- Read both bytes of a position. Reading one made off-screen objects reappear at the other edge.
- Anything the game aims with stays exact too: put a muzzle on the line the game's shots actually travel.
- Body motion you add for weight (step 6) is laid over the root and kept small. In the project this kit came
  from, a hauled machine surged on each pull but never strayed more than half a pixel from the game's position.

**From box to model.** The box of guide 02 hangs under `level`, which is stretched sideways; a jointed model must not, or
its limbs shear as they turn. Hang it under `stage`, which is not, and give it one even scale. With the model's origin at the sprite's
center, standing `HIGH` units tall in its own file (guide 05, step 3), this replaces the box in that script:

```gdscript
const HIGH = 2.4 # the model's height in its own units, for the sprite's SIZE.y pixels
var hero: Node3D

func _build_view():
	super._build_view()
	hero = load("res://models/hero.glb").instantiate(); stage.add_child(hero)

func _draw(state: Dictionary, steps: int):
	super._draw(state, steps)
	hero.visible = state.has("player")
	if not hero.visible: return
	var r = _hero_rect(state); var b = block(r, SPRITE_FRONT, 1.0)
	hero.position = Vector3(b.origin.x * WIDE, b.origin.y, SPRITE_FRONT)
	hero.scale = Vector3.ONE * (b.basis.y.length() / HIGH) # b.basis.y is the sprite's height, less what being nearer adds
```

After adding a model file run `godot --headless --path packs/<name> --import` once, or it will not be found.

## 2. Pose comes from the game's own numbers

The game already knows what the object is doing: it keeps an action number and a counter for which drawing to
show. Find them (`03-finding-the-games-facts.md`; `kit/tools/find_address.py` finds the address that changes on
the frames the drawing changes) and add them to the snapshot. Do not guess the action from movement.

A made-up example: a game keeps the player's action at `$00B0` (0 run, 2 aim up, 7 stand) and the drawing counter
at `$00B1` (0 to 7 while running). Then:

- map each action to a target pose, a set of named values such as lean, knee bend and aim;
- for cycles, take the phase from the game: from its drawing counter, or from distance traveled (step 7);
- ease toward the target over about three steps. The original snaps between drawings; a short ease reads as
  mass and still never looks late. Feet and aim are not eased once a run is under way;
- do not delay a reaction to make room for anticipation. Lift off on the step the game does, and play the
  push-off during the first frames of the rise.

## 3. Advance by game steps, never by wall time

The runner hands your view the snapshot and how many game steps have passed: `_draw(state, steps)`. Drive every
animation from `steps`. It is never 0 (`_draw` is not called when no game step ran) and can be more than 1 (the
display fell behind). The game's own pause does not stop the steps: the game still runs frames while paused.

- Counters add `steps`. Eases use a form that is correct for any count, such as `1.0 - pow(0.55, steps)`.
- Never read the clock, `delta`, or a frame counter of the engine's. Do not use engine animation players on
  their own timing; seek them to a frame computed from game steps (one frame of a 64-frame loop per step).
- Override `_paused(state)` and, when it is true, advance your animations by 0. A paused picture must be the
  same on every frame.
- During slowdown the game's memory is half updated for a frame; the runner keeps the last complete snapshot
  (`_complete`). Do not animate from an incomplete one.

## 4. Seed all randomness

Sparks, debris, flicker and scenery variation use a generator seeded from something the game fixes: the step
count, the stage number, the object's slot. Never the global random functions and never the time. Then a
scripted run throws the same sparks every time, two stills of one frame are identical, and a difference between
two runs means a real change.

## 5. Ignore flag changes that are not real

Flags in memory serve the original's drawing code, not yours, and they change for reasons that are not events.
Measure before you trust one: print the flag, position and action for every frame of a recording. Found in the
project this kit came from:

- A walking enemy's mirror flag toggled every frame while it stood still, and stayed toggled all through a fall.
  Taking the heading from it spun the model. Fix: take the heading from the flag only on steps where the object
  actually moved sideways and is on the ground.
- On the frame after it let go of a surface the game shifted it one pixel sideways; that is not walking.
- A fall began so slowly that the height held still for several frames; that is not a landing. Count a landing
  only after it has moved at least a few pixels and then stopped.
- A hit-flash countdown stopped part-way while another event froze the game, and never ran out under steady
  fire, which left the model white. Start your own timed flash from the hit and ignore the game's count.
- The game reuses object slots. Give each model an identity (spawn number and slot) and reset all its animation
  state when the identity changes or the position jumps by more than a sprite's width.

## 6. Weight: secondary motion layered on top

The original turns a sprite round in one frame and stops a falling one dead. A 3D model doing that looks like
cardboard. Add weight as layers that leave the true position alone:

- Heavy parts (torso lean, shoulders, hanging armor, a carried weapon) follow their targets as masses on
  springs: each has a speed and a damping below 1, so it starts slowly, passes the target a little and settles.
- A turn takes a fixed number of steps (9 to 12 worked), body first and legs a little behind.
- An event the game shows as one mirrored or flipped drawing (a roll, a flip to a ceiling) becomes a real
  rotation over a set number of steps. It must be complete by the time the game lands the object, however short
  the fall; if the landing comes early, finish what is left in a few steps.
- A landing is taken up by the legs: the hips drop in about four steps, deeper the further it fell (measure the
  fall from the game's positions), then push back up slowly. Emit a signal for dust and sound.
- Ask the owner before letting anything but the player shake the camera.

## 7. Planted feet stay planted

A foot on the ground must not move over the ground. Drive the walk phase from the distance the game moved the
object this step, not from time: `phase += abs(dx) * cycle_length * contact_share / stride_length`. During
contact the foot travels back at exactly ground speed; the swing takes whatever is left. If the game's speed
needs a longer stride than the legs can reach, make it a run with an airborne phase, or ask for longer legs. Do
not let the feet slide. Lay a landing dip over the walk by re-solving the leg (two fixed-length bones) with the
hip lowered and the ankle held where the walk has it.

How it was measured, as a headless test that needs no ROM: create the model, move it at the game's speed for
400 steps calling its pose function each step, and each step find the lowest corner of each sole in world space.
Whenever the same corner is on the floor on two steps running, add its horizontal movement. Report the average
slide per planted step beside how far the ground moves in a step, and the lowest point any sole reached (it must
never go below the floor). Run it facing both ways. Do the same for fixed-length limbs: report how far an arm
falls short of its grip and the largest elbow jump between steps.

## 8. One model for several sprites or slots

Games build big things from pieces. One game held a large machine as two objects at one position, and drew a
boss as background tiles with three moving sprite objects. Show each as one model: draw it from one object (or
from the fixed place in the room), move its sub-parts from the other objects' positions, and hide the sprites
of all of them. The reverse also happens: the game turns an object into its explosion in the same slot, so
remember what each slot last held to choose the right effect.

## 9. Hide the stand-in only where the replacement shows

A pack's main script extends `Prototype`, so in the new view everything not yet replaced is a plain block, and
F1 shows the original picture. Return from `_own_shapes()` the rectangles (x, y, width, height in
picture pixels) your models cover; a sprite whose top-left corner is inside one gets no block.

- Add a rectangle only for a kind of object that has a model, and only for the variants the model covers.
- Size it to the sprite plus a pixel or two. Too large, and it removes a neighbor that has no model yet.
- The sprite table is one frame behind memory, so cover where the runner's `previous` snapshot has things. During
  slowdown it can hold both, so cover the current place as well; this leaves no stray block beside its model.

A game that wants the original sprites and background as its fallback, not blocks, overrides three things:
`_cut_outs(before, now) -> PackedInt32Array` returns x, y, width, height for each rectangle, one after another,
and every original sprite whose top-left corner is inside one is left out of the sprite layer drawn over the
view (`Prototype` leaves them all out); `_in_stage()` and `_in_section()` say where the view can be shown at
all, and elsewhere the runner shows the original picture. The backdrop is then yours to draw (`08-scenery.md`).

## Done when

- Every existing replay script gives the same hash as before, with 0 changed tiles
  (`04-proving-nothing-changed.md`); your code reads the game and writes nothing.
- The same script run twice gives identical stills, and two stills taken while paused are identical.
- The foot test reports a slide per planted step that is a small fraction of the ground's movement per step.
- Frame-by-frame stills of each turn, flip and landing in a recording show no snap and no stray sprite.
- The owner has seen it in motion and approved. List what you did not see (rare falls, live play) as not checked.

## Traps

- A parse error in a script makes a scripted run hang instead of fail. Load the project once headless first.
- Stills look right while motion is wrong. Report "not seen in motion" rather than implying it was.
- A model that sets its own rotation fights a parent that also turns it. Decide which owns heading and flip.
- Animation numbers copied between the model generator and the game drift. Keep one source or a check.
