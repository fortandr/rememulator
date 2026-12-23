# Scenery

Read this when you are ready to replace a level's background: after the player's model is in and animating. The
method is to capture what the game draws as a map of tiles, say what each tile is, build the new scenery from
that map so its outline is exactly the game's, and fall back to blocks or the original picture wherever the map
does not hold. Until then, a replaced sprite stands on the prototype's blocks or on the original background
(step 1).

## 1. Before any scenery: blocks, or the picture without sprites

A pack's main script extends `Prototype`, so its first model stands among the prototype's tile blocks with nothing
about the level understood yet. To stand it on the original background instead, use `game.background_picture()`, the
current picture with the sprites taken out: it returns 256 x 240 RGBA bytes, so each `_draw` make
`Image.create_from_data(256, 240, false, Image.FORMAT_RGBA8, game.background_picture())`, update an `ImageTexture`
with it, and show that on a flat quad 256 by 240 units at the play plane, behind the model. Then override
`_tile_blocks()` to return false, so no tile gets a block (sprite blocks and marks stay), and override `_cut_outs`
if the other original sprites should be drawn over the view (`06-animating-from-game-state.md`, step 9). Its limit
is in "Limits".

## 2. Find the scroll and record the level

1. Find where the game keeps how far the level has scrolled, in pixels, low byte and high byte
   (`03-finding-the-games-facts.md`). In a made-up example they are `$001C` and `$001D`.
2. Record input scripts that travel the whole level. Live play is recorded for you (`kit/README.md`, "Input
   scripts"), so play through once and keep the file. Take two or three different runs of the same level.
3. Capture each: `kit/core/target/release/rom capture <rom> <script> <out-dir>`. It writes memory, the sprite table
   and the tile maps for every frame.

## 3. Gather the map

```
python3 kit/tools/stage_map.py <capture> --scroll LO[,HI] [--scroll-y LO[,HI] [--screen 240]]
        [--from F] [--to F] [--lag N] --out map.npy [--png map.png]
```

For the made-up game: `python3 kit/tools/stage_map.py <capture> --scroll 1c,1d --from 600 --out level1.npy`.
Addresses are hex. The map has one row of 30 tile numbers for each 8-pixel column of the level, and -1 for a
column never seen. For a level that also scrolls up and down, give `--scroll-y` the addresses of how far it has
scrolled down: the map is then (columns, rows) with every tile placed by both scrolls. Its high byte is taken
to count screens of 240 pixels; `--screen 256` is for a game that counts in 256s. `--png` needs Pillow.

- `--from` and `--to` are how you keep out frames that are not this level: the title, loading, a fade, the next
  stage. The tool knows nothing of game modes. Find the frame range from the mode and stage values in memory.
- `--lag` is 0 or 1: how many frames after the scroll value the tile map is read. Try both and keep the one
  that reports fewer changed columns; the wrong one smears every column by one.
- It prints `columns A..B, seen N, changed C` (with `--scroll-y`, `rows R` before `changed`). `seen` short of
  the level's length means a run did not reach the end, or frames were excluded. `changed` is the number of
  columns that held more than one thing while on screen; see step 6.
- Run it on each recording and compare the maps where they overlap. The kit has no tool for comparing or
  joining maps; write a few lines of numpy. Columns seen by several runs must agree.
- Print the map as text, one character per tile number or kind, and look at it. Mistakes are obvious there.

## 4. Classify the tiles

A tile number says which drawing; you need what it is: open wall, solid, a platform that can be jumped through,
a hazard, decoration. Write a small script that turns the map into the game's level file. The kit has no tool
for this, because the rule is different in every game.

- Classify by tile number ranges and, where the same drawing is used in two colors for two things, by palette.
  The palette of each tile is in the attribute bytes, the last 64 of each 1024-byte tile map in the capture
  (`nt` in `kit/tools/mem.py`); `stage_map.py` does not keep them.
- Prove what is solid from play, not from looks. Walk and jump at each kind and see where the player's position
  stops; better, find the game's own collision test. In one game a decorative-looking band over a corridor was
  a solid ceiling, found only when the player was thrown upward into it.
- Save, for each column, the kind of every tile and the tile numbers themselves (step 6 needs the numbers), with
  the stage number, the column count, and the furthest scroll the map is good for.
- Keep the rule in the script and regenerate the file. Do not patch the data file by hand.

## 5. Build the scenery from the map

- Use the project's one scale: a tile is 8 pixels, so a fixed size in world units. Place geometry from column
  and row, never by eye.
- The outline is the game's. Everything solid must fill exactly the solid tiles: merge neighboring tiles of
  one kind into as few boxes as possible, and keep added detail (girders, flanges, bolts) inside the tiles of
  the thing they belong to. A ledge that sticks out half a tile makes the player appear to stand on air.
- Give each kind its depth: walls behind the play plane, solid ground through it, foreground in front.
- Kinds that get their own treatment (a jump-through platform, spikes) are drawn by their own code; for the
  wall builder they count as whatever wall is behind them.
- Vary by seed, per stage: bay sizes, panel types, wear. The same level must look the same on every run.
- Build some columns past each end of the map, so the camera never sees the edge of the world.
- Background life (lamps, machines moving) runs on the game's step count, so it stops on pause.
- Things the game draws into the background that you replace with a model (a boss made of tiles) are classed as
  open wall, and the model is drawn there.
- Show the owner comps of the look before building it out: two or three treatments of one screen, beside the
  original screen and the look-book items, on a page made with `python3 kit/tools/approval_page.py stills`.

## 6. Fall back wherever the map does not hold

The view must never show scenery that disagrees with the game.

- **No map, no scenery.** Build scenery only in a stage that has a map and only up to the scroll the map is
  good for. Elsewhere either leave the prototype's blocks (call `super._draw`), or override `_in_stage()` and
  `_in_section()` (`Prototype` returns true for both) so the runner shows the original picture there. Either
  way the whole game stays playable while one level is done.
- **Check the live game against the map.** Each step, for every column fully on screen, compare
  `game.background(column)` with the map's tile numbers and count the differences; return the count
  from `_changed_tiles()`. Skip the two columns at each edge, which the game is still drawing while it scrolls.
  A scripted run ends by printing `frames N hash H changed tiles T`. T must be 0.
- **Tiles that change in play** (doors, breakable blocks, a wiped screen) show up twice: as `changed` above 0
  from `stage_map.py`, and as changed tiles in a run. For each, either find the memory that says its state and
  draw it as an object, or leave that stretch of the level to the blocks or the original picture. Never ignore
  the count.

## Limits (from `kit/README.md`)

- `stage_map.py --scroll-y` maps a level that scrolls both ways, but it has not been tried on a real game.
  `game.background(column)`, which the changed-tiles check reads through, is sideways-only: it reads the two
  side-by-side tile maps in turn, and a pack cannot change that. Say so to the owner before promising scenery for a
  level that scrolls up and down.
- The picture without sprites is wrong under sprites wherever the game changes scroll, graphics or palette
  part-way down the screen (a status bar is the usual case), in the part drawn before the change. Look at
  `rom stills` output for a frame with sprites over that area before relying on it there.

## Done when

- `stage_map.py` reports every column of the level seen, and maps from separate recordings agree.
- Every replay script through the level ends with its recorded hash and `changed tiles 0`.
- A still of the new view beside the original at the same frame shows every solid edge in the same place.
- Leaving the mapped part (next stage, past the map's end) shows blocks or the original picture, not empty space.
- The owner approved the look from comps. The report lists what was checked and what was not.

## Traps

- A frame filter that was too strict (it dropped every frame after the player had been hit) left a map short
  without any error. Compare `seen` with the level's real length.
- The last columns at a locked screen were missing, because edge columns were never trusted. They can be read
  once the picture has stood still for half a second.
- A demo or ending that wipes the screen writes blank tiles over good columns. Exclude those frames.
- A boss room may have its own tile set, where the same numbers mean different things. Classify it separately.
- The map script wrote its output through a link onto another drive, and the game went on reading the old
  file. Write the level file beside the game's data and check its date.
- Decals drawn as camera-facing cards slid against the blocks as the camera moved. Fix marks to the geometry.
- Engines often do not compile shaders without a window. A headless run that passes says nothing about how the
  scenery looks; take a windowed still, and report the look as not checked if you could not.
