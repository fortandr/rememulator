# Memory map: <game name> (<region>)

Found with <emulator core and version>, starting <date>. `facts.gd` and `pack.json` are the only
files that use these addresses. ROM SHA-1 without header: `<from rom report>`.

How to read this file:

- **Address**: CPU address in hex. `$0000-$07FF` is the console's RAM, `$6000-$7FFF` cartridge RAM. Name a bit
  where only a bit matters. For a table, give slot 0 and the step to the next slot.
- **Size**: bytes, or "N slots of 1". For a two-byte value say which byte is low.
- **Values seen**: only what a capture or the code showed, not what seems likely.
- **Evidence**: something a reader can rerun: a script and frame numbers, the address of the code that reads or
  writes it, a test write and what it did.
- **Confidence**: *traced* (the code was read), *tested* (a write or a long comparison confirmed it), or *seen*
  (it fits the captures so far and nothing more). Do not build on a *seen* row without saying so.

Never state a fact about the game that is not in this file. Add the row first, then use it. The draft that
`kit/tools/discover.py` writes is kept apart, in `docs/draft-memory-map.md`: a line of it moves here only once it has
evidence of its own.

## General

| Address | Size | What it is | Values seen | Evidence | Confidence |
|---|---|---|---|---|---|
| `$00A3` (example, made up) | 2, low byte first | Hero's x in the level, pixels | 0 to 3071 | `find_address.py follows-sprite` on `walk.txt`, match 0.97, lag 1; `--set a3=80@500` moved the hero | tested |
| `$0031` (example, made up) | 1 | Lives left, as shown on screen | 0 to 5 | `equals` on `die.txt` rows 200 and 900; code at `$C412` takes 1 off on death | traced |
|  |  |  |  |  |  |

Delete the two example rows when the first real row goes in.

## Frame state

The flag or counter that says the game did not finish this frame, the mode (title, play, pause, dying), the stage.

| Address | Size | What it is | Values seen | Evidence | Confidence |
|---|---|---|---|---|---|
|  |  |  |  |  |  |

## Scroll

| Address | Size | What it is | Values seen | Evidence | Confidence |
|---|---|---|---|---|---|
|  |  |  |  |  |  |

## Objects

Slots: <how many>. Slot 0 is <the player?>. A slot is empty when <address and value>.
Sprites are drawn <0 or 1> frames after the state they come from. An object's top-left sprite is at <offset>.

| Address (slot 0) | Step | What it is | Values seen | Evidence | Confidence |
|---|---|---|---|---|---|
|  |  |  |  |  |  |

Kinds:

| Value | What it is | Evidence | Confidence |
|---|---|---|---|
|  |  |  |  |

## Items and weapons

| Address | Size | What it is | Values seen | Evidence | Confidence |
|---|---|---|---|---|---|
|  |  |  |  |  |  |

## Sound

Where a song or a sound effect is asked for, and the request numbers.

| Address | Size | What it is | Values seen | Evidence | Confidence |
|---|---|---|---|---|---|
|  |  |  |  |  |  |

| Request | What is heard | Where it was triggered (script, frame) | Judged by |
|---|---|---|---|
|  |  |  | the owner; the agent cannot hear |

## Background

Tile numbers that matter (solid, deadly, changing during play), and how the tile maps are laid out.

| Tile or address | What it is | Evidence | Confidence |
|---|---|---|---|
|  |  |  |  |

## Stages

| Stage | Reached by (script) | Length | Notes |
|---|---|---|---|
|  |  |  |  |

## Not yet known

Everything seen and not understood, and everything not yet looked at. One line each, with where it was seen and
whether anything waits on it. Move a line into a table above only when it has evidence.

- (example, made up) What `$00C4` counts down from 200 after an item is taken. Seen in `items.txt` from frame
  1210. Needed before that item gets an effect.
-
