# Look book for <game>

Reference material for how this remaster should look and sound. It lives in the game's pack, at
`packs/<name>/lookbook/`. Every agent reads this file before it makes a model, an effect, a scene or a sound,
and shows the items it drew on beside its result when asking for approval.

The look book is for the people making the pack. It is not part of the pack that is shared: see
`kit/guides/13-sharing-a-pack.md`.

## The look, in the owner's words

<What the game is to you and what the remaster should feel like. A few sentences. Keep the owner's own words.>

## Direction given since

<Dated lines added by agents when the owner says something in chat that will matter again, for example
"2031-04-02: stars only in the sky, no nebulae". Newest first.>

## Items

One entry for every file in the look book, including those in `private/`.

### <folder/file name>

- **What it is:**
- **Take from it:** <for example: the proportions and the rifle on the forearm>
- **Ignore:** <for example: the pose, and the colors, which are the printer's>
- **Where it came from:** <who made it and where you got it. This is what says whether it can be shared.>
- **Can be shared:** yes / no (then it lives in `private/`) / not known (treat as no)

## Folders

| Folder | What goes in it |
|---|---|
| `concept/` | concept drawings and sketches, yours or commissioned |
| `manual/` | manual and box imagery |
| `screenshots/` | the original game, and other works whose look is wanted |
| `textures/` | example surfaces: metal, paint, wear, cloth |
| `palettes/` | color palettes, as swatch images and as lists of values |
| `sound/` | reference recordings for how things should sound |
| `private/` | anything that may not be shared; ignored by Git, never committed |

Keep the empty file `.gdignore` in this folder: it stops Godot from importing the pictures here into the pack.

## Filling it from the game

Run from the engine folder:

- Screenshots, each with the sprites alone and the background alone:
  `kit/core/target/release/rom stills <rom> <script> packs/<name>/lookbook/private/screenshots <frame>...`
- The game's own colors at a moment:
  `kit/core/target/release/rom palette <rom> <script> <frame> --png packs/<name>/lookbook/private/palettes/<name>.png`

Both write into `private/`, because pictures taken from the game are the game's art. Move one out only when the
owner says it may be shared.
