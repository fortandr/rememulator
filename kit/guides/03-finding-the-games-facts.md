# Finding the game's facts

Read this before you write anything that reads the game's memory, and again whenever you need a fact you do not
have. It gives the method for finding an address, proving it and writing it down, then the traps every NES game
sets. Every example below is from a made-up game; none of its addresses are real.

**The rule:** state nothing about the game that is not in its memory map with evidence; otherwise find it or
say "not yet known". The project this kit came from twice told its owner a guess as fact; both were wrong.

## 1. Record input scripts

The format is in `kit/README.md`, "Input scripts": one line for each run of frames, such as `300 RIGHT` or `1
RIGHT+A`. Make each script show one thing and note the frames on which it happens; the searches below ask for
them. A jump pressed on a script's 422nd frame is capture row 421 and still 000422 (see "Frame numbers"). The
quickest way to get a script is to ask the owner to play (you cannot): every live session is written to
`recordings/` in the working folder in this format. Trim it and keep it in the pack's `scripts/`.
If its first lines say it began from saves (a game with a battery), it replays only with `--saves`, and `rom capture` and `rom stills` cannot
use it: capture recordings that began without any.

## 2. Capture

`kit/core/target/release/rom capture <rom> <script> <out-dir> [--set ADDR=VALUE@FRAME]...` writes the console's
RAM, cartridge RAM, the sprite table, the tile maps and the inputs for every frame; `kit/tools/mem.py` loads them
(`sys.path.insert(0, 'kit/tools'); import mem; c = mem.load(dir)`; the top of `mem.py` says what `c` holds).
A capture takes a few seconds for a minute of play; one that takes minutes is being slowed by something else. Put captures in the working folder
(`kit/tools/workdir.py` prints it), not the pack. The tool is the same for every game and knows nothing of the
pack: it takes `--set` but no named cheats, and the hash it prints always counts cartridge RAM, so it equals the
pack's only if `pack.json` says `"uses_cart_ram": true`. Record expected hashes from scripted runs of the pack.

**Frame numbers.** Two ways of counting are in use. Capture rows, and every frame number given to
`find_address.py` and `stage_map.py`, count from 0: row N is the state after N+1 frames. `rom stills`, `rom
palette`, the runner's `--shots` file names and the `@FRAME` of `--set` count from 1: frame N is
the state after N frames. Still N is capture row N-1.

**A first pass.** `python3 kit/tools/discover.py <capture> --out <draft.md> --marks <marks.json>` lists
candidates from one capture of ordinary play: a position for what is drawn in each sprite palette, memory that
answers each button, counters, and the game's own copy of the sprite table (not where objects are kept). It
cannot find a place in the level before the scroll is known. A line reaches the memory map only when confirmed.

## 3. Search by what the value must do

Say what the value has to do, then ask `kit/tools/find_address.py` which addresses do it. The four modes:

**It follows a sprite.** The made-up hero is drawn in sprite palette 1 and walks and jumps in the capture:

```
python3 kit/tools/find_address.py follows-sprite cap/walk --palette 1 --from 130 --to 600
x 0x00a3 offset 4 lag 1 match 0.97
y 0x00a6 offset 0 lag 1 match 0.99
```

`offset` is the memory value less the sprite's left (or top) edge, modulo 256: 4 means memory is 4 more than the
sprite, 255 means 1 less. The edge is the smallest x (or y) of any sprite in that palette. `lag 1` means the
sprites are one frame behind memory, `match` is the share of frames that fit. The sprite must reach at least 8
different places. Once the level scrolls, a game usually keeps the place in the level, not on the screen: find
the scroll first (it counts up as you walk right), then add `--scroll 1c` or, with a high byte, `--scroll 1c,1d`.
`counts` gives dozens of addresses for one walk: run it over two or three separate walks and keep what is in all
of them, then keep the one that stands still on the rows where the picture does. A game's own copy of the sprite
table (a 256-byte page; `discover.py` names it) fills the list with perfect matches: ignore that page.

**Check it on every frame.** Once an address is found, `agrees` compares it with the sprites on every frame and
lists the stretches that do not fit; the memory map has to explain each one (a title card, a death, another thing
drawn in the same palette):

```
python3 kit/tools/find_address.py agrees cap/walk --palette 1 --x a3,a4 --y a6 --scroll 1c,1d --lag 1
x offset 4: 2210 of 2260 frames fit; not on 1480-1529
y offset 0: 2260 of 2260 frames fit
```

**High bytes.** List the rows where the low byte wraps (255 to 0 going up) and give them to `changes-at`: the
address that changes on exactly those rows is the high byte.

**It changes on rows you know.** The hero jumped on rows 421 and 655 and did nothing else unusual:

```
python3 kit/tools/find_address.py changes-at cap/walk 421 655 --from 400 --to 700
0x00b0 0x03b0
```

Only addresses that change on exactly those rows and no others in the range are listed, so keep the range
to a stretch where you know everything that happened. Every row you list must lie inside `--from`/`--to`; one
outside is silently misread. To see everything that changed on one row F, use `F --from F --to F+1`.

**It holds values you know.** The screen showed 3 lives at row 200 and 2 at row 900:
`python3 kit/tools/find_address.py equals cap/die 200=3 900=2` prints `0x0031`. Values are decimal, or hex with
`0x`. Try other encodings before giving up: one less than shown, a digit a byte.

**It counts.** A timer, a frame counter, the scroll while walking one way:
`python3 kit/tools/find_address.py counts cap/walk up --from 130 --to 600` prints `0x001c 0x00f4`, the addresses
that only ever went that way, at least four times; a wrap from 255 to 0 still counts as up.

A search gives candidates, not facts: a short capture in which little happens matches many addresses. Two
captures that differ in the one thing you care about (walked left, not right) cut the list fastest.

## 4. Confirm each candidate

Use one of these, and write down which:

- **Trace the code.** Find the instructions that read or write the address. This is the strongest evidence and
  the only way to learn what every value of a mode or kind byte means. The kit has no disassembler and no
  write-watch: you would write a 6502 disassembler over the program part of the ROM file (after the 16-byte
  header; which bank sits where depends on the mapper `rom report` names). Try the other ways first.
- **A throwaway write.** Set the byte and watch what the game does: `--set a3=80@500` on the capture command
  (repeat `--set` for more), or on a scripted run of the pack (several joined by commas). Address and value are
  hex, the frame decimal. Writes work only in scripted runs; the player refuses them in live play, so a test
  cannot leak into the game. Delete the write once you have the answer.
- **Agreement over a long capture.** At the least, check the value against the sprite table on every frame of
  a minute or more of play, and explain each frame that disagrees.
- **Watch it.** Put the address in `docs/marks.json` and run the pack with `--marks <full
  path>/docs/marks.json`: a named box is drawn where memory says, over the game. A mark is `{"name": "hero", "x":
  "0x00A3", "x_high": "0x00A4", "y": "0x00A6", "scroll": ["0x001C", "0x001D"], "dx": -4, "dy": 0, "w": 16,
  "h": 24}`; only `x` and `y` are needed. This shows a candidate is plausible; it does not replace the others.

## 5. Write it in the memory map

The memory map is `docs/memory-map.md`, started from `kit/guides/templates/memory-map.md`. One row for each
address: size, what it is, the values seen, the evidence, and how sure you are. Evidence names something a
reader can rerun: the script and frames, the code address, the test write. A value seen but not understood goes
in the "Not yet known" list, not into the table with a guess. Only two files may use the addresses: `facts.gd`,
and `pack.json` for sound and test writes.

## 6. Describe the game to the player

**`facts.gd`** has one function, called after every frame with `w`, the console's 2 KB of RAM (`w[0x00A3]` is the
byte at `$00A3`). It returns a dictionary, which the main script's `_draw(state, steps)` receives. Give positions
in level coordinates, objects as a list, and names, not raw numbers, for modes and kinds. The runner itself reads
three names: `complete` (false on a frame the game did not finish), and `music` and `sound` (the song and effect
asked for, 0 for none). The rest is yours. For the made-up game:

```gdscript
extends RefCounted
const MODE = 0x0020; const BUSY = 0x0021; const SCROLL = 0x001C; const HERO_X = 0x00A3; const HERO_Y = 0x00A6
const ON = 0x0380; const X = 0x0388; const Y = 0x0390; const KIND = 0x0398; const SLOTS = 8
const MODES = {0: "title", 1: "play", 2: "paused", 3: "dying"}; const KINDS = {1: "crab", 2: "drone"}

func snapshot(w: PackedByteArray) -> Dictionary:
	var scroll = w[SCROLL] + 256 * w[SCROLL + 1]
	var d = {"complete": w[BUSY] == 0, "mode": MODES.get(w[MODE], "other"), "scroll": scroll, "enemies": []}
	if d.mode != "title": d["player"] = {"x": w[HERO_X] + 256 * w[HERO_X + 1], "y": w[HERO_Y]}
	for i in SLOTS:
		if w[ON + i] & 0x80 == 0: continue  # an empty slot keeps stale values
		d.enemies.append({"slot": i, "kind": KINDS.get(w[KIND + i], "other"), "x": scroll + w[X + i], "y": w[Y + i]})
	return d
```

**`pack.json`** holds `name`, `rom_sha1` (a list; `rom report` prints the value), `uses_cart_ram`, and optionally `version` (any words; shown on the Help page and in fault reports),
`sound` and `cheats` (named test writes for scripted runs: `kit/README.md`, "Test writes", and
`04-proving-nothing-changed.md`). An address or value is a whole number, or text holding one in hex (`"0x00F0"`).
The `sound` section (why it is needed: `09-music-and-sound.md`):

```
"sound": {"song_request": "0x00F0", "replaced_songs": [33, 40],
          "effect_channels": {"address": "0x0300", "step": 16, "mask": "0x80"},
          "silence": [{"bit": 1, "request": ["0x00F2", 21], "channels": [[1, "0x0308", "0xB240", "0xB29C"]]}]}
```

- `song_request`: the address where the game asks for a song. A value of 0 or 255 there means no request.
- `replaced_songs`: the song numbers that have a replacement. The game's music is dropped only while one plays.
- `effect_channels`: how to tell that an effect has taken a channel. Channel 0 to 3 (pulse 1, pulse 2,
  triangle, noise) is taken while the byte at `address + channel * step` has any bit of `mask` set.
- `silence`: one rule for each of the game's effects that has a replacement. `bit` is the rule's own bit (1, 2,
  4, 8...), which the main script's `_quiet()` returns to switch it on. `request` is `[address, value]`: the
  effect is starting while that address holds that value. Each of `channels` is `[channel, pointer address, from,
  to]`: it is playing on that channel while the two-byte pointer there (low byte first) is in `from` up to, not
  including, `to`.

## Done when

- Every value `snapshot` returns, and every address in `pack.json`, has a row in the memory map with evidence;
  no other file holds an address.
- Over at least one capture of a minute or more of play, every drawn object's reported position matches its
  sprites on every complete frame, allowing the one-frame lag. Fail if any frame is unexplained.
- The "Not yet known" list names everything you have seen and not understood.

## Traps

- **Half-updated memory during slowdown.** When a game cannot finish a frame in time, the picture is shown
  again and memory holds a mix of old and new positions. Most games keep a flag or counter that says so; find
  it and put `complete` (false on those frames) in the snapshot. The runner then holds the last complete one.
- **Picture and sprites one frame behind memory.** The game works out a frame and draws it on the next. Expect
  `lag 1`, and compare the original picture with the previous snapshot, as the runner does.
- **Flags that flicker.** In the project this kit came from, a walking enemy's mirror flag toggled every frame
  while it stood still. Take a change as real only when it lasts.
- **Positions that need two bytes.** A level position has a high byte, and an object that leaves the bottom of
  the screen may wrap and return at the top. Read both; with no high byte, find the flag that says "off screen".
- **Object tables.** Enemies, shots and items usually live in parallel arrays indexed by slot. Find one object,
  then the same pattern at the next addresses. Find what marks a slot empty first; dead slots keep stale values.
- **Cartridge RAM.** If searches of the console's 2 KB find nothing, the game may keep state at `$6000-$7FFF`.
  Captures and searches cover it, and `"uses_cart_ram": true` in `pack.json` adds it to the hash. `snapshot` is
  not given it yet: read it a byte at a time in the main script with `game.peek(address)`, and tell the owner.
