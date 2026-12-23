# Making a model

Read this before you model anything that replaces a sprite: the player, an enemy, a boss, a prop. It covers
the work from reading the original sprite to a model file the game can load and pose. Putting the model in the
game and moving it is `06-animating-from-game-state.md`. Do not start until the first two steps
of `02-first-three-steps.md` (prove the data, blockout) have passed: the measurements below need proven data.

## 1. Read the look book

Read `lookbook/README.md` in the pack folder and every item it lists for this object before opening Blender. Each
entry says what to take from an item and what to ignore; follow that, because a reference picture is usually right
about proportions and wrong about pose, or the reverse. If the owner gives direction in chat that will matter again
("no face, a sensor cluster"), write it into the look book's README the same day.

## 2. Read the sprite

1. Write or reuse an input script (`kit/README.md`, "Input scripts") that brings the object on screen and makes
   it do everything it does: move, turn, fire, be hit, be destroyed.
2. Capture pictures of it: `kit/core/target/release/rom stills <rom> <script> <out-dir> <frame>...` writes, for
   each frame, the picture, the picture without sprites, and the sprites alone. Use the sprites-alone picture
   for measuring. `rom palette <rom> <script> <frame> --png out.png` gives the colors in use.
3. Capture the same script (`kit/core/target/release/rom capture`) and find every distinct drawing of the object. The
   kit has no tool for this yet; write a small script. Method: load the capture with `kit/tools/mem.py`, take
   the object's position from memory on row N-1 and the sprite table of row N (the table is one frame behind
   memory; row N is still N+1), collect the sprites within the object's box as (offset x, offset y, tile,
   attributes), and keep each distinct set once, with the frame it first appeared on and how many frames it was
   seen.
4. Measure in pixels, and write the numbers down: the whole box; how many hardware sprites make it; where the
   feet, hips, weapon and muzzle are; what share of the height is legs; how far it moves each game step; how
   many steps each drawing is held; which parts change between drawings and which never do.
5. Print one drawing as a grid of characters, one per pixel, by color. Outlines and proportions are far easier
   to compare as text than by eye.

Then write two short lists in the asset's notes (step 8):

- **What the game shows.** Only what the pixels and memory prove, such as (for a made-up turret) "three 8 x 16
  sprites, a 24 x 16 box; the top part turns through an oblique, a frontal and a mirrored drawing in 8 steps;
  the base never moves."
- **What it leaves open.** Everything you will have to invent: the back, the far side, how a part returns after
  firing, what joins two shapes. Mark each invention as your interpretation, so the owner can overrule it.

## 3. Fix the scale and the axes first

Choose one scale for the whole project and state it at the top of every generator: so many pixels to a unit
across, so many down. NES pixels are wider than they are tall on a 4:3 picture, so the two numbers differ; the
project this kit came from used 8 pixels across and 10 down to one unit. State the axes too (which is forward,
which is up, which side faces the camera) and where the origin is (the sprite's center, or the feet). Build the
standing pose to the sprite's measured box. A model built to a private scale needs a magic scale factor in the
game, and every later offset is then a guess.

## 4. Build by script

Write one Blender Python file per model that builds everything from an empty scene and exports it, run without
a window: `blender -b --factory-startup -P packs/<name>/art/<model>.py -- packs/<name>/models/<model>.glb [preview.png]`. No model file is edited
by hand, because a hand edit cannot be reviewed, repeated or merged by a second agent.

- Start from factory settings and an empty scene, so the user's Blender preferences cannot change the result.
- Give yourself a few helpers (an extruded side outline, a box, a rod, a hose) and compose parts from them, each
  call with a comment naming the part. The side outline comes straight from the sprite's measurements.
- Seed any random numbers. No time, no unseeded generators: running the script twice must give the same file.
- Render a preview picture from the camera the game uses, in the same run, and look at it.

## 5. Wear and materials

Clean factory paint reads as a toy. Build wear as a procedural material (faded paint, chips gathered on edges
showing primer then metal, grime in recesses running down, dust low, soot at exhausts and muzzles), then bake it
to two textures: color, and one holding roughness and metal in separate channels. Rules that mattered:

- Tie the wear pattern to each part's own coordinates, so it travels with the plate when the part moves.
- Bake at one fixed resolution with a low sample count and no denoising; it is flat color data, not a render.
- Turn back-face culling on. The game mirrors the model to face the other way, and two-sided materials light
  wrongly when mirrored.
- Check each small part's volume and flip it if negative; tiny parts can come out inside out.

## 6. Show it beside the sprite and get approval

The owner approves a look before it goes into the game. Make a comparison, not a beauty render:

- The sprite and the model side by side at the same scale and from the same side-on camera, with a line every
  4 pixels across both, for at least the standing pose and one moving pose.
- The look-book items the model drew on, beside them.
- For anything that moves, a clip: the original's frames on one side, the model on the other, twice at game
  speed, then at half speed. The kit has no tool for clips; assemble frames with ffmpeg.
- `python3 kit/tools/approval_page.py stills <out.html> <label>=<png> [<label>=<png> ...]` puts stills, or lettered
  options, on one page for the owner to pick from.

Say what the comparison does not show (the far side, the destroyed state). Do not integrate until the owner
says yes; note the approval and its date in the asset's notes.

## 7. Export rules

These made integration painless. A model that breaks one costs the animating agent a day.

- **Rigid named parts.** Every part that moves on its own is one object with a stable, meaningful name (made-up
  examples: `ThighL`, `Claw2`), never `Part33`. The game finds parts by name. Use letters and digits only: Godot
  removes dots and some other characters from names on import.
- **Pivots at the joints.** Each part's origin is the point it turns about, and parts are parented in a chain
  (hip, knee, ankle), so the game poses a joint by setting one rotation.
- **One unit scale**, the one from step 3, with transforms applied. No per-model scale to remember.
- **Lights, glow cards, flashes, projectiles and effects are left out.** The game makes its own from game
  state; exported ones double up or fire at the wrong time.
- **No baked travel.** Any animation that ships plays in place, one frame per game step, with the root still;
  the game supplies position. Where the game must place feet or claws itself, export the limb as separate
  parts with pivots, not a baked walk.
- **Parts that will be lit or moved separately stay separate** (a lens apart from its housing, each strip of a
  running light with its own material name).
- **Deterministic re-export.** The exporter is a script that reads the source and writes the model and textures,
  never changes the source, and gives the same part names and order every time. Splitting a part changes the
  texture layout, so always re-export model and textures together.

## 8. Keep notes per asset

One markdown file beside each generator, with these headings: what it is and where in the game it appears; the
script and frames it was captured from; what the game shows; what was interpreted; which look-book items it drew on
and what was taken from each; the frame ranges of any preview animation; how to rebuild and re-export; what was
checked and what was not; approval and date. Keep ROM-derived pictures out of anything you publish
(`12-rights.md`).

## 9. When an approved reference will not fit the live rig

If the owner approves new art for an object that already has a working rig, and fitting the art to that rig
bends its proportions, stop. Do not force it. In the project this kit came from, forcing an illustration
onto the live player rig distorted it and the result was rejected. Instead: keep the live model untouched; build
the new art on a rig of its own with pivots where its own joints are; show static and moving comparisons; list
what would have to change in the game to adopt it (limb lengths, grip points, pivots); and let the owner decide.
A reference drawn from one view also leaves the far side thin on detail. Say so.

## Done when

- Running the generator twice gives the same model, and no file was edited by hand.
- The standing pose fills the sprite's measured box at the project scale, within one pixel.
- Every moving part is a named object with its origin at its joint; the file holds no lights or effects.
- The owner has approved the side-by-side comparison, and the notes file records it and the look-book items used.
- Your report lists "checked" and "not checked" separately.

## Traps

- Legs drawn from the reference came out too short; in the sprite they were half the height. Measure first.
- A walk baked into the model could not keep feet planted at the game's speed. Export limbs, solve in the game.
- Numbers kept in two places (a stride length in the generator and in the game) drift apart. Keep one source,
  or write a check that compares them.
- A model set back in depth behind the play plane looks smaller under a perspective camera and sits off the
  game's positions. Compensate in the game from the camera's geometry, and check it against stills.
- Showing only a three-quarter beauty render hides errors in the outline. The game's camera angle is the test.
