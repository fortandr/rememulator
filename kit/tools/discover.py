# Rememulator. Copyright (C) 2026 Andrew Fort. GPL-3.0-or-later, with added terms: see COPYRIGHT.md.
"""A first guess at where a game keeps things, from one capture of ordinary play, written as a draft memory map.

  discover.py <capture> [--out draft-memory-map.md] [--marks marks.json]

It looks for three kinds of thing, and every line it writes is a candidate to be confirmed, never a fact:
  - memory that follows the sprites drawn in each of the four sprite palettes, across and down (a position);
  - memory that changes on the frame after a button goes down, and seldom otherwise (an action, a shot, a jump);
  - memory that counts steadily up or down (a timer).
--marks writes the best position found for each sprite palette as a file the prototype draws boxes from
(`prototype.py <rom> --marks marks.json`), so a guess can be watched against the game.
The capture should be a minute or so of play in which things move in both directions and each button is pressed
several times with gaps between. It cannot find what the play did not exercise.
"""
import sys, numpy as np, mem, find_address
import machine  # letters of any language can be printed, on Windows too
BUTTONS = {'A': 1, 'B': 2, 'SELECT': 4, 'START': 8, 'UP': 16, 'DOWN': 32, 'LEFT': 64, 'RIGHT': 128}

def after_presses(c, bit, least=3):
    """(address, share of presses followed by a change, changes at other times) for memory that answers a button."""
    both, addrs = mem.memory(c); held = (c['inputs'] & bit) != 0
    downs = [f for f in range(1, len(held) - 2) if held[f] and not held[f - 1]]
    if len(downs) < least: return []
    changed = both[1:] != both[:-1]                      # changed[f] is: frame f+1 differs from frame f
    near = np.zeros(len(changed), bool)
    for f in downs: near[f:f + 2] = True                 # the frame of the press and the one after
    hits = np.array([changed[f:f + 2].any(axis=0) for f in downs]).mean(axis=0)
    elsewhere = changed[~near].sum(axis=0)
    out = [(addrs[i], float(hits[i]), int(elsewhere[i])) for i in np.nonzero((hits >= 0.75) & (elsewhere <= len(downs)))[0]]
    return sorted(out, key=lambda r: (-r[1], r[2]))

def sprite_table_copy(c):
    """The start of a 256-byte page of memory that holds the game's own copy of the sprite table, or None. Nearly
    every game keeps one and sends it to the video chip each frame; it follows every sprite exactly and says nothing
    about where the game keeps its objects."""
    oam = c['oam'].reshape(len(c['oam']), 256)
    for page in range(0, 2048, 256):
        for lag in (1, 0):
            same = (c['ram'][:len(oam) - lag, page:page + 256] == oam[lag:]).all(axis=1)
            if len(same) and same.mean() >= 0.9 and len(np.unique(oam, axis=0)) > 8: return page
    return None

def find(c):
    table = sprite_table_copy(c)
    if table is not None:  # blank it, so that nothing below offers it as a position or a counter
        c = dict(c); c['ram'] = c['ram'].copy(); c['ram'][:, table:table + 256] = 0
    sprites = {}
    for palette in range(4):
        rows = find_address.follows_sprite(c, palette)
        if not rows: continue
        sprites[palette] = {}
        for axis in 'xy':
            best = {}  # an address can match with and without a frame's lag: keep the better
            for a, addr, off, lag, share in rows:
                if a == axis and addr not in best: best[addr] = (addr, off, lag, share)
            sprites[palette][axis] = list(best.values())[:4]
    buttons = {name: r[:4] for name, bit in BUTTONS.items() if (r := after_presses(c, bit))}
    return {'sprite_table': table, 'sprites': sprites, 'buttons': buttons, 'up': find_address.counts(c, 'up')[:8], 'down': find_address.counts(c, 'down')[:8]}

def draft(found, frames):
    a = lambda addr: f'`${addr:04X}`'
    out = ['# Draft memory map (candidates only)', '',
           f'Written by `kit/tools/discover.py` from one capture of {frames} frames. Nothing here is confirmed: each line is a',
           'place to look. Confirm it as the guide "Finding the game\'s facts" says before anything is built on it.', '',
           '| Address | What it may be | Evidence | Confidence |', '|---|---|---|---|']
    if found['sprite_table'] is not None:
        out.append(f"| {a(found['sprite_table'])}-{a(found['sprite_table'] + 255)} | the game's own copy of the sprite table (four bytes a sprite: y, tile, attributes, x) |"
                   ' equals the sprite table on at least 90% of frames | likely; left out of everything below |')
    for palette, axes in found['sprites'].items():
        for axis, rows in axes.items():
            for addr, off, lag, share in rows:
                out.append(f'| {a(addr)} | {"across" if axis == "x" else "down"} position of what is drawn in sprite palette {palette} | equals the sprite\'s {axis}'
                           f' plus {off} on {share:.0%} of frames{", one frame ahead of the picture" if lag else ""} | candidate |')
    for name, rows in found['buttons'].items():
        for addr, share, other in rows:
            out.append(f'| {a(addr)} | something {name} does | changed right after {share:.0%} of presses, and {other} times otherwise | candidate |')
    for way in ('up', 'down'):
        for addr in found[way]: out.append(f'| {a(addr)} | a counter going {way} | steps steadily {way} | candidate |')
    out += ['', '## Not yet known', '', '- Which of the candidates above are real, and what each value means.',
            '- Where the scroll position is kept (find it with `find_address.py`, then build the stage map). While the level',
            '  scrolls, a position kept as a place in the level does not match the sprite on screen, so it will be missing',
            '  above until the scroll is known: then use `find_address.py follows-sprite ... --scroll`.',
            '- Where objects other than the ones that moved in this capture are kept, and how the game marks a slot as empty.',
            '- The sound request addresses.', '']
    return '\n'.join(out)

def marks(found):
    """The best across and down candidate for each sprite palette, as marks for the prototype to draw (--marks):
    a box at the place memory says, to be watched against the thing it is meant to follow."""
    signed = lambda off: -(off if off < 128 else off - 256)   # memory is the sprite plus off, so the sprite is memory less off
    out = []
    for palette, axes in found['sprites'].items():
        if axes.get('x') and axes.get('y') and axes['x'][0][0] != axes['y'][0][0]:  # one byte cannot be both
            (xa, xo, _, _), (ya, yo, _, _) = axes['x'][0], axes['y'][0]
            out.append({'name': f'sprite palette {palette}', 'x': f'0x{xa:04X}', 'y': f'0x{ya:04X}', 'dx': signed(xo), 'dy': signed(yo), 'w': 16, 'h': 16})
    return out

def main(a):
    if not a or a[0].startswith('-'): print(__doc__); return 1
    c = mem.load(a[0]); found = find(c); text = draft(found, len(c['ram']))
    if '--marks' in a:
        import json; json.dump(marks(found), open(a[a.index('--marks') + 1], 'w', encoding='utf-8'), indent=1)
    if '--out' in a: open(a[a.index('--out') + 1], 'w', encoding='utf-8').write(text)
    else: print(text)
    return 0

if __name__ == '__main__': sys.exit(main(sys.argv[1:]))
